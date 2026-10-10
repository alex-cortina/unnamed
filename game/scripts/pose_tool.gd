class_name PoseTool
extends Node
## The pose tool (dev tool, key P; the user's ask, 2026-10-06: "make one frame of the animation ... so I can show you
## what I mean instead of trying to describe it"). The game pauses, and every enemy on screen freezes in the frame it
## is in, whatever it is doing (the user's ask, 2026-10-08: "P just pauses the game in whatever frame of the animation
## he's in, and just let me pose him"; 2026-10-09: "let me pose whatever enemies are on screen instead of spawning
## shackled. This includes the Bloomrot"). No enemy on screen: it says so, and the game goes on. The user poses their
## body parts to show Claude what they mean: a sketch, never part of the game; on P they go back to the frozen frame
## and on from there. Ctrl+S keeps the sketch for Claude: a picture (SKETCH_PNG) and the posed bones of each enemy with
## its clip and time (SKETCH_CFG). (The Shackled's punch pose, Shackled.POSE_FILE, made with the tool's first version,
## still plays.)
## The view starts as the game's. Left-drag a body part (of any of them): its far end follows the mouse (it swings at
## its joint, like a puppet's), at its own depth, so turning the camera (right-drag) and dragging again moves it in
## depth. Ctrl + left-drag: it twists about itself. Shift + left-drag: the view moves with the mouse (pans, as Shift +
## middle-drag does in Blender; the user's ask, 2026-10-09). Wheel: zoom, toward the mouse. R: the selected part back to the
## frozen pose. Ctrl+Z: undo. H: hide the skeleton's lines, the words, the fog and the colour grade (and show them
## again), to see just them for a screenshot (the user's ask, 2026-10-08). P or Esc: back to the game.

## The parts (no fingers: Meshy joined them, and they melt when bent), each with the bone at its far end.
const PART_BONES: PackedStringArray = ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "LeftArm",
	"LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg",
	"LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]
const PART_ENDS: PackedStringArray = ["Spine", "Spine1", "Spine2", "Neck", "Head", "HeadTop_End", "LeftArm",
	"LeftForeArm", "LeftHand", "LeftHandMiddle1", "RightArm", "RightForeArm", "RightHand", "RightHandMiddle1", "LeftLeg",
	"LeftFoot", "LeftToeBase", "RightLeg", "RightFoot", "RightToeBase"]
const PART_NAMES: PackedStringArray = ["hips", "lower back", "middle back", "chest", "neck", "head", "left shoulder",
	"left upper arm", "left forearm", "left hand", "right shoulder", "right upper arm", "right forearm", "right hand",
	"left thigh", "left shin", "left foot", "right thigh", "right shin", "right foot"]
const PICK_PX := 24.0      # a click this close to a part's line (on screen, at 1080 high) picks it
const TWIST_RATE := 0.5    # degrees per pixel, Ctrl-dragging
const ORBIT_RATE := 0.006  # radians per pixel, right-dragging
const MIN_VIEW := 1.2      # metres the view spans top to bottom, zoomed in all the way
const NONE := Vector2i(-1, -1)  # no part: (enemy, part)
const HELP := "Left-drag a body part: swing it at its joint\nCtrl + left-drag: twist it\n" \
	+ "Shift + left-drag: move the view   ·   Right-drag: turn the camera   ·   Wheel: zoom\nR: reset the part   ·   Ctrl+Z: undo   ·   H: hide all this\n" \
	+ "Ctrl+S: save a picture for Claude   ·   P: back to the game"
const SKETCH_PNG := "user://pose_sketch.png"
const SKETCH_CFG := "user://pose_sketch.cfg"
const TOAST_TIME := 2.0  # seconds the "no enemy" note stays


## One frozen enemy: its skeleton, the frame it was frozen in, and the user's sketch on it.
class Target:
	var node: Node3D
	var label := ""  # its name, on screen
	var sk: Skeleton3D
	var bones: PackedInt32Array = []  # per part: its bone (-1: none)
	var ends: PackedInt32Array = []   # ... the bone at its far end
	var frozen_pos: PackedVector3Array = []  # per bone, as frozen: its position ...
	var frozen_rot: Array[Quaternion] = []   # ... rotation ...
	var frozen_scale: PackedVector3Array = []  # ... and scale
	var clip := ""  # what it was frozen in
	var sketch: Dictionary[String, Quaternion] = {}  # bone -> its posed rotation (the rest stay as frozen)


var active := false
var _targets: Array[Target] = []
var _game_camera: Camera3D
var _camera: Camera3D
var _center := Vector3.ZERO  # the point the camera turns round (the screen's middle, at first)
var _max_view := 14.0
var _layer: CanvasLayer
var _overlay: Control
var _title: Label
var _help: Label
var _toast: Label
var _toast_count := 0
var _selected := NONE
var _hover := NONE
var _drag := 0  # 0: none, 1: swinging the selected part, 2: twisting it, 3: turning the camera, 4: moving the view
var _undo: Array[Dictionary] = []  # {"t": the enemy, "sketch": its sketch before}
var _yaw := 0.0
var _pitch := 0.0
var _dirty := false
var _note := ""
var _shown := true  # the skeleton's lines and the words (H)


func _ready() -> void:
	name = "PoseTool"
	process_mode = Node.PROCESS_MODE_ALWAYS  # (it runs while the game is paused)
	_layer = CanvasLayer.new()
	_layer.layer = 20
	_layer.visible = false
	add_child(_layer)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_parts)
	_layer.add_child(_overlay)
	_title = _label(22, _layer)
	_title.position = Vector2(24.0, 16.0)
	_help = _label(17, _layer)
	_help.text = HELP
	_help.position = Vector2(24.0, 54.0)  # (under the title: the health bars sit at the bottom)
	var toast_layer := CanvasLayer.new()
	toast_layer.layer = 20
	add_child(toast_layer)
	_toast = _label(22, toast_layer)
	_toast.position = Vector2(24.0, 16.0)
	_toast.visible = false


func _label(size: int, layer: CanvasLayer) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(label)
	return label


## Pauses the game and freezes every enemy `game_camera` sees, for posing; `game_camera` comes back on close.
## False (and a short note, the game going on) when it sees none.
func open(game_camera: Camera3D) -> bool:
	_targets.clear()
	var seen: Dictionary[String, int] = {}
	for n in get_tree().get_nodes_in_group(&"enemies"):
		var node := n as Node3D
		if node == null or not node.is_visible_in_tree() \
				or not game_camera.is_position_in_frustum(node.global_position + Vector3.UP):
			continue
		var target := _target_for(node)
		if target == null:
			continue
		var count: int = seen.get(target.label, 0)
		seen[target.label] = count + 1
		if count > 0:
			target.label += " %d" % (count + 1)
		_targets.append(target)
	if _targets.is_empty():
		_show_toast("Pose tool: no enemy on screen")
		return false
	_game_camera = game_camera
	active = true
	_selected = NONE
	_hover = NONE
	_drag = 0
	_undo.clear()
	_dirty = false
	_note = ""
	_show(true)
	get_tree().paused = true
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = game_camera.keep_aspect
	_camera.size = game_camera.size
	_camera.near = game_camera.near
	_camera.far = game_camera.far
	_max_view = maxf(14.0, game_camera.size * 1.5)
	game_camera.get_parent().add_child(_camera)
	var back := game_camera.global_basis.z  # (the game camera's view, to start)
	_pitch = clampf(asin(clampf(back.y, -1.0, 1.0)), -0.3, 1.45)
	_yaw = atan2(back.x, back.z)
	_center = game_camera.global_position - back * CameraRig.ISO_DIST
	_place_camera()
	_camera.make_current()
	_layer.visible = true
	_toast.visible = false
	_refresh_text()
	return true


## `node` frozen in the frame it is in, or null if it has no Mixamo body.
func _target_for(node: Node3D) -> Target:
	var target := Target.new()
	target.node = node
	target.label = "Bloomrot" if node is Zombie else String(node.name)
	for s in node.find_children("*", "Skeleton3D", true, false):
		if _find(s as Skeleton3D, "Hips") >= 0:
			target.sk = s as Skeleton3D
			break
	if target.sk == null:
		return null
	for i in PART_BONES.size():
		target.bones.append(_find(target.sk, PART_BONES[i]))
		target.ends.append(_find(target.sk, PART_ENDS[i]))
	for b in target.sk.get_bone_count():
		target.frozen_pos.append(target.sk.get_bone_pose_position(b))
		target.frozen_rot.append(target.sk.get_bone_pose_rotation(b))
		target.frozen_scale.append(target.sk.get_bone_pose_scale(b))
	target.clip = "no clip"
	for a in node.find_children("*", "AnimationPlayer", true, false):
		var anim := a as AnimationPlayer
		if anim.current_animation != "":
			target.clip = "%s at %.2f s" % [anim.current_animation, anim.current_animation_position]
			break
	return target


func close() -> void:
	active = false
	_layer.visible = false
	_drag = 0
	if not _shown:
		_show(true)   # (the fog and the colour grade back)
	for target in _targets:
		if not is_instance_valid(target.sk):
			continue
		for b in target.frozen_rot.size():   # (back to the frozen frame, and on from there)
			target.sk.set_bone_pose_position(b, target.frozen_pos[b])
			target.sk.set_bone_pose_rotation(b, target.frozen_rot[b])
			target.sk.set_bone_pose_scale(b, target.frozen_scale[b])
	_targets.clear()
	if is_instance_valid(_camera):
		_camera.queue_free()
	if is_instance_valid(_game_camera):
		_game_camera.make_current()
	get_tree().paused = false


## A short note on screen, while the game goes on.
func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_count += 1
	var mine := _toast_count
	get_tree().create_timer(TOAST_TIME).timeout.connect(func() -> void:
		if mine == _toast_count:
			_toast.visible = false)


static func _find(sk: Skeleton3D, bone_name: String) -> int:
	for prefix: String in ["mixamorig_", "mixamorig:"]:
		var b := sk.find_bone(prefix + bone_name)
		if b >= 0:
			return b
	return -1


func _place_camera() -> void:
	var back := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	_camera.look_at_from_position(_center + back * CameraRig.ISO_DIST, _center, Vector3.UP)


## Zooms by `factor`, keeping the point under `mouse` where it is.
func _zoom(mouse: Vector2, factor: float) -> void:
	var plane := Plane(_camera.global_basis.z, _center)
	var before: Variant = plane.intersects_ray(_camera.project_ray_origin(mouse), _camera.project_ray_normal(mouse))
	_camera.size = clampf(_camera.size * factor, MIN_VIEW, _max_view)
	var after: Variant = plane.intersects_ray(_camera.project_ray_origin(mouse), _camera.project_ray_normal(mouse))
	if before != null and after != null:
		var was: Vector3 = before
		var now: Vector3 = after
		_center += was - now
		_place_camera()


## Moves the view `relative` pixels' worth, so the scene follows the mouse.
func _pan(relative: Vector2) -> void:
	var metres := _camera.size / _overlay.get_viewport_rect().size.y   # (the view keeps its height: KEEP_HEIGHT)
	_center += (-_camera.global_basis.x * relative.x + _camera.global_basis.y * relative.y) * metres
	_place_camera()


func _process(_delta: float) -> void:
	if not active:
		return
	_overlay.queue_redraw()


func _input(event: InputEvent) -> void:
	if not active:
		return
	get_viewport().set_input_as_handled()  # (the game waits)
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		match key.keycode:
			KEY_P, KEY_ESCAPE:
				close()
				return
			KEY_Z:
				if key.ctrl_pressed:
					_undo_step()
			KEY_S:
				if key.ctrl_pressed:
					_save()
			KEY_R:
				_reset_part()
			KEY_H:
				_show(not _shown)
		_refresh_text()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			_zoom(button.position, 0.9)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			_zoom(button.position, 1.0 / 0.9)
		elif button.button_index == MOUSE_BUTTON_RIGHT:
			_drag = 3 if button.pressed else 0
		elif button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed and button.shift_pressed:
				_drag = 4   # (the selection stays as it is)
			elif button.pressed:
				_selected = _pick(button.position)
				if _selected != NONE:
					_push_undo()
					_drag = 2 if button.ctrl_pressed else 1
			else:
				_drag = 0
		_refresh_text()
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		match _drag:
			1:
				_swing(motion.position)
			2:
				_twist(motion.relative.x)
			3:
				_yaw -= motion.relative.x * ORBIT_RATE
				_pitch = clampf(_pitch + motion.relative.y * ORBIT_RATE, -0.3, 1.45)
				_place_camera()
			4:
				_pan(motion.relative)
			_:
				var hover := _pick(motion.position)
				if hover != _hover:
					_hover = hover
					_refresh_text()


## A part's joint and far end, in the world (`at`: enemy, part).
func _ends_of(at: Vector2i) -> PackedVector3Array:
	var target := _targets[at.x]
	var xf := target.sk.global_transform
	return PackedVector3Array([xf * target.sk.get_bone_global_pose(target.bones[at.y]).origin,
		xf * target.sk.get_bone_global_pose(target.ends[at.y]).origin])


## The part (of any enemy) whose line on screen is nearest `mouse` (within PICK_PX), or NONE.
func _pick(mouse: Vector2) -> Vector2i:
	var best := NONE
	var best_d := PICK_PX * _overlay.get_viewport_rect().size.y / 1080.0
	for t in _targets.size():
		if not is_instance_valid(_targets[t].sk):
			continue
		for i in PART_BONES.size():
			if _targets[t].bones[i] < 0 or _targets[t].ends[i] < 0:
				continue
			var line := _ends_of(Vector2i(t, i))
			var p := Geometry2D.get_closest_point_to_segment(mouse, _camera.unproject_position(line[0]),
				_camera.unproject_position(line[1]))
			var d := p.distance_to(mouse)
			if d < best_d:
				best_d = d
				best = Vector2i(t, i)
	return best


## The selected part swings at its joint so its far end goes under the mouse, at the far end's own depth.
func _swing(mouse: Vector2) -> void:
	if _selected == NONE:
		return
	var line := _ends_of(_selected)
	var plane := Plane(_camera.global_basis.z, line[1])
	var hit: Variant = plane.intersects_ray(_camera.project_ray_origin(mouse), _camera.project_ray_normal(mouse))
	if hit == null:
		return
	var at: Vector3 = hit
	var have := (line[1] - line[0]).normalized()
	var want := (at - line[0]).normalized()
	if want.is_zero_approx() or have.dot(want) < -0.999 or have.dot(want) > 0.999999:
		return
	_turn(_selected, Quaternion(have, want))


## The selected part twists about itself, `dx` pixels' worth.
func _twist(dx: float) -> void:
	if _selected == NONE:
		return
	var line := _ends_of(_selected)
	_turn(_selected, Quaternion((line[1] - line[0]).normalized(), deg_to_rad(dx * TWIST_RATE)))


## Turns part `at`'s bone by `q_world` (a turn in the world), and keeps it in the pose.
func _turn(at: Vector2i, q_world: Quaternion) -> void:
	var target := _targets[at.x]
	var sk := target.sk
	var b := target.bones[at.y]
	var skel_rot := sk.global_basis.get_rotation_quaternion()
	var q := skel_rot.inverse() * q_world * skel_rot
	var parent := sk.get_bone_parent(b)
	var parent_rot := Quaternion.IDENTITY
	if parent >= 0:
		parent_rot = sk.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var turned := q * sk.get_bone_global_pose(b).basis.get_rotation_quaternion()
	target.sketch[sk.get_bone_name(b)] = (parent_rot.inverse() * turned).normalized()
	_changed(at.x)


## Shows enemy `t`'s sketch: the frozen pose, with the posed bones turned.
func _changed(t: int) -> void:
	_dirty = true
	_note = ""
	var target := _targets[t]
	for b in target.sk.get_bone_count():
		var bone_name := target.sk.get_bone_name(b)
		target.sk.set_bone_pose_rotation(b, target.sketch[bone_name] if target.sketch.has(bone_name)
			else target.frozen_rot[b])


func _push_undo() -> void:
	_undo.append({"t": _selected.x, "sketch": _targets[_selected.x].sketch.duplicate()})
	if _undo.size() > 200:
		_undo.pop_front()


func _undo_step() -> void:
	if _undo.is_empty():
		return
	var last: Dictionary = _undo.pop_back()
	var t: int = last["t"]
	var sketch: Dictionary[String, Quaternion] = last["sketch"]
	_targets[t].sketch = sketch
	_changed(t)


func _reset_part() -> void:
	if _selected == NONE:
		return
	var target := _targets[_selected.x]
	var bone_name := target.sk.get_bone_name(target.bones[_selected.y])
	if not target.sketch.has(bone_name):
		return
	_push_undo()
	target.sketch.erase(bone_name)
	_changed(_selected.x)


## Keeps the sketch for Claude: a picture of it (the tool's lines and words hidden) and each enemy's bones.
func _save() -> void:
	_layer.visible = false
	RenderingServer.frame_post_draw.connect(_save_after_draw, CONNECT_ONE_SHOT)  # (the next frame drawn without them)


func _save_after_draw() -> void:
	var error := get_viewport().get_texture().get_image().save_png(SKETCH_PNG)
	_layer.visible = true
	var file := ConfigFile.new()
	for target in _targets:
		var section := "enemy %s" % target.label
		file.set_value(section, "clip", target.clip)
		for bone_name: String in target.sketch:
			file.set_value(section + " bones", bone_name, target.sketch[bone_name])
	if error == OK:
		error = file.save(SKETCH_CFG)
	if error == OK:
		_dirty = false
		_note = "saved for Claude"
	else:
		_note = "could not save (error %d)" % error
	_refresh_text()


func _refresh_text() -> void:
	var at := _selected if _selected != NONE else _hover
	var part := "click a body part"
	if at != NONE:
		var target := _targets[at.x]
		part = "%s's %s (frozen: %s)" % [target.label, PART_NAMES[at.y], target.clip]
	_title.text = "Pose tool  ·  %d frozen  ·  %s%s%s" % [_targets.size(), part, "  ·  not saved" if _dirty else "",
		("  ·  " + _note) if _note != "" else ""]


## The skeleton's lines and the words, shown or hidden (H); hidden, the fog and the colour grade go too (the user's
## ask, 2026-10-08: "there's a filter over the screen ... can the Hide key also remove that filter?"), to see them
## plainly.
func _show(on: bool) -> void:
	_shown = on
	_title.visible = on
	_help.visible = on
	Stage.plain_view(not on)
	_overlay.queue_redraw()


func _draw_parts() -> void:
	if not active or not _shown:
		return
	for t in _targets.size():
		var target := _targets[t]
		if not is_instance_valid(target.sk):
			continue
		for i in PART_BONES.size():
			if target.bones[i] < 0 or target.ends[i] < 0:
				continue
			var at := Vector2i(t, i)
			var line := _ends_of(at)
			var a := _camera.unproject_position(line[0])
			var c := _camera.unproject_position(line[1])
			var color := Color(1.0, 1.0, 1.0, 0.35)
			var width := 3.0
			if target.sketch.has(target.sk.get_bone_name(target.bones[i])):
				color = Color(0.55, 0.85, 1.0, 0.75)  # (posed)
			if at == _hover:
				color = Color(1.0, 1.0, 1.0, 0.95)
				width = 4.0
			if at == _selected:
				color = Color(1.0, 0.82, 0.25, 1.0)
				width = 5.0
			_overlay.draw_line(a, c, color, width, true)
			_overlay.draw_circle(a, width + 1.5, color)
