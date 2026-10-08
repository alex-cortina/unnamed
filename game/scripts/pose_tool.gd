class_name PoseTool
extends Node
## The pose tool (dev tool, key P; the user's ask, 2026-10-06: "make one frame of the animation ... so I can show you
## what I mean instead of trying to describe it"). The game pauses, and the nearest Shackled freezes in the frame he is
## in, whatever he is doing (the user's ask, 2026-10-08: "P just pauses the game in whatever frame of the animation
## he's in, and just let me pose him"; a Shackled appears if there is none: main.gd). The user poses his body parts to
## show Claude what they mean: a sketch, never part of the game; on P he goes back to the frozen frame and on from
## there. Ctrl+S keeps the sketch for Claude: a picture (SKETCH_PNG) and the posed bones with the clip and time
## (SKETCH_CFG). (His punch's saved pose, Shackled.POSE_FILE, made with the tool's first version, still plays.)
## Left-drag a body part: its far end follows the mouse (it swings at its joint, like a puppet's), at its own depth, so
## turning the camera (right-drag) and dragging again moves it in depth. Shift + left-drag: it twists about itself.
## Wheel: zoom. R: the selected part back to the frozen pose. Ctrl+Z: undo. H: hide the skeleton's lines, the words,
## the fog and the colour grade (and show them again), to see just him for a screenshot (the user's ask, 2026-10-08).
## P or Esc: back to the game.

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
const TWIST_RATE := 0.5    # degrees per pixel, Shift-dragging
const ORBIT_RATE := 0.006  # radians per pixel, right-dragging
const VIEW := 3.6          # metres the view spans top to bottom, at first
const HELP := "Left-drag a body part: swing it at its joint\nShift + left-drag: twist it\n" \
	+ "Right-drag: turn the camera   ·   Wheel: zoom\nR: reset the part   ·   Ctrl+Z: undo   ·   H: hide all this\n" \
	+ "Ctrl+S: save a picture for Claude   ·   P: back to the game"
const SKETCH_PNG := "user://pose_sketch.png"
const SKETCH_CFG := "user://pose_sketch.cfg"

var active := false
var _shackled: Shackled
var _game_camera: Camera3D
var _camera: Camera3D
var _layer: CanvasLayer
var _overlay: Control
var _title: Label
var _help: Label
var _bones: PackedInt32Array = []  # per part: its bone (-1: none)
var _ends: PackedInt32Array = []   # ... the bone at its far end
var _selected := -1
var _hover := -1
var _drag := 0  # 0: none, 1: swinging the selected part, 2: twisting it, 3: turning the camera
var _undo: Array[Dictionary] = []
var _yaw := 0.0
var _pitch := 0.0
var _sketch: Dictionary[String, Quaternion] = {}  # bone -> its posed rotation (the rest stay as frozen)
var _clip := ""  # what he was frozen in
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
	_title = _label(22)
	_title.position = Vector2(24.0, 16.0)
	_help = _label(17)
	_help.text = HELP
	_help.position = Vector2(24.0, 54.0)  # (under the title: the health bars sit at the bottom)


func _label(size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(label)
	return label


## Pauses the game and holds `shackled` in his punch for posing; `game_camera` comes back on close.
func open(shackled: Shackled, game_camera: Camera3D) -> void:
	_shackled = shackled
	_game_camera = game_camera
	active = true
	_selected = -1
	_hover = -1
	_drag = 0
	_sketch.clear()
	_undo.clear()
	_note = ""
	_show(true)
	get_tree().paused = true
	var sk := shackled.skeleton()
	_bones.clear()
	_ends.clear()
	for i in PART_BONES.size():
		_bones.append(_find(sk, PART_BONES[i]))
		_ends.append(_find(sk, PART_ENDS[i]))
	shackled.begin_freeze()
	_clip = shackled.frozen_clip()
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = VIEW
	_camera.near = 0.05
	_camera.far = 200.0
	shackled.get_parent().add_child(_camera)
	var back := game_camera.global_basis.z  # (the game camera's angle, to start)
	_pitch = clampf(asin(clampf(back.y, -1.0, 1.0)), -0.3, 1.45)
	_yaw = atan2(back.x, back.z)
	_place_camera()
	_camera.make_current()
	_layer.visible = true
	_refresh_text()


func close() -> void:
	active = false
	_layer.visible = false
	_drag = 0
	if not _shown:
		_show(true)   # (the fog and the colour grade back)
	if is_instance_valid(_shackled):
		_shackled.end_freeze()
	if is_instance_valid(_camera):
		_camera.queue_free()
	if is_instance_valid(_game_camera):
		_game_camera.make_current()
	get_tree().paused = false


func _find(sk: Skeleton3D, bone_name: String) -> int:
	for prefix: String in ["mixamorig_", "mixamorig:"]:
		var b := sk.find_bone(prefix + bone_name)
		if b >= 0:
			return b
	return -1


func _place_camera() -> void:
	var center := _shackled.global_position + Vector3.UP * (Shackled.HEIGHT * 0.55)
	var back := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	_camera.look_at_from_position(center + back * 30.0, center, Vector3.UP)


func _process(_delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(_shackled):
		close()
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
			_camera.size = maxf(1.2, _camera.size * 0.9)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			_camera.size = minf(14.0, _camera.size / 0.9)
		elif button.button_index == MOUSE_BUTTON_RIGHT:
			_drag = 3 if button.pressed else 0
		elif button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_selected = _pick(button.position)
				if _selected >= 0:
					_push_undo()
					_drag = 2 if button.shift_pressed else 1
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
			_:
				_hover = _pick(motion.position)


## A part's joint and far end, in the world.
func _ends_of(part: int) -> PackedVector3Array:
	var sk := _shackled.skeleton()
	var xf := sk.global_transform
	return PackedVector3Array([xf * sk.get_bone_global_pose(_bones[part]).origin,
		xf * sk.get_bone_global_pose(_ends[part]).origin])


## The part whose line on screen is nearest `mouse` (within PICK_PX), or -1.
func _pick(mouse: Vector2) -> int:
	var best := -1
	var best_d := PICK_PX * _overlay.get_viewport_rect().size.y / 1080.0
	for i in _bones.size():
		if _bones[i] < 0 or _ends[i] < 0:
			continue
		var line := _ends_of(i)
		var p := Geometry2D.get_closest_point_to_segment(mouse, _camera.unproject_position(line[0]),
			_camera.unproject_position(line[1]))
		var d := p.distance_to(mouse)
		if d < best_d:
			best_d = d
			best = i
	return best


## The selected part swings at its joint so its far end goes under the mouse, at the far end's own depth.
func _swing(mouse: Vector2) -> void:
	if _selected < 0:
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
	_turn(_bones[_selected], Quaternion(have, want))


## The selected part twists about itself, `dx` pixels' worth.
func _twist(dx: float) -> void:
	if _selected < 0:
		return
	var line := _ends_of(_selected)
	_turn(_bones[_selected], Quaternion((line[1] - line[0]).normalized(), deg_to_rad(dx * TWIST_RATE)))


## Turns bone `b` by `q_world` (a turn in the world), and keeps it in the pose.
func _turn(b: int, q_world: Quaternion) -> void:
	var sk := _shackled.skeleton()
	var skel_rot := sk.global_basis.get_rotation_quaternion()
	var q := skel_rot.inverse() * q_world * skel_rot
	var parent := sk.get_bone_parent(b)
	var parent_rot := Quaternion.IDENTITY
	if parent >= 0:
		parent_rot = sk.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var turned := q * sk.get_bone_global_pose(b).basis.get_rotation_quaternion()
	_sketch[sk.get_bone_name(b)] = (parent_rot.inverse() * turned).normalized()
	_changed()


## Shows the sketch: the frozen pose, with the posed bones turned.
func _changed() -> void:
	_dirty = true
	_note = ""
	var sk := _shackled.skeleton()
	for b in sk.get_bone_count():
		var bone_name := sk.get_bone_name(b)
		sk.set_bone_pose_rotation(b, _sketch[bone_name] if _sketch.has(bone_name) else _shackled.frozen_rotation(b))


func _push_undo() -> void:
	_undo.append(_sketch.duplicate())
	if _undo.size() > 200:
		_undo.pop_front()


func _undo_step() -> void:
	if _undo.is_empty():
		return
	var last: Dictionary[String, Quaternion] = _undo.pop_back()
	_sketch = last
	_changed()


func _reset_part() -> void:
	if _selected < 0:
		return
	var bone_name := _shackled.skeleton().get_bone_name(_bones[_selected])
	if not _sketch.has(bone_name):
		return
	_push_undo()
	_sketch.erase(bone_name)
	_changed()


## Keeps the sketch for Claude: a picture of it (the tool's lines and words hidden) and its bones.
func _save() -> void:
	_layer.visible = false
	RenderingServer.frame_post_draw.connect(_save_after_draw, CONNECT_ONE_SHOT)  # (the next frame drawn without them)


func _save_after_draw() -> void:
	var error := get_viewport().get_texture().get_image().save_png(SKETCH_PNG)
	_layer.visible = true
	var file := ConfigFile.new()
	file.set_value("frozen", "clip", _clip)
	for bone_name: String in _sketch:
		file.set_value("bones", bone_name, _sketch[bone_name])
	if error == OK:
		error = file.save(SKETCH_CFG)
	if error == OK:
		_dirty = false
		_note = "saved for Claude"
	else:
		_note = "could not save (error %d)" % error
	_refresh_text()


func _refresh_text() -> void:
	var part := PART_NAMES[_selected] if _selected >= 0 else "click a body part"
	_title.text = "Pose tool  ·  frozen: %s  ·  %s%s%s" % [_clip, part, "  ·  not saved" if _dirty else "",
		("  ·  " + _note) if _note != "" else ""]


## The skeleton's lines and the words, shown or hidden (H); hidden, the fog and the colour grade go too (the user's
## ask, 2026-10-08: "there's a filter over the screen ... can the Hide key also remove that filter?"; measured: the
## tool's camera sits 30 m from him, the game's 20, so he stood in more of the fog's haze), to see him plainly.
func _show(on: bool) -> void:
	_shown = on
	_title.visible = on
	_help.visible = on
	Stage.plain_view(not on)
	_overlay.queue_redraw()


func _draw_parts() -> void:
	if not active or not _shown or not is_instance_valid(_shackled):
		return
	var sk := _shackled.skeleton()
	for i in _bones.size():
		if _bones[i] < 0 or _ends[i] < 0:
			continue
		var line := _ends_of(i)
		var a := _camera.unproject_position(line[0])
		var c := _camera.unproject_position(line[1])
		var color := Color(1.0, 1.0, 1.0, 0.35)
		var width := 3.0
		if _sketch.has(sk.get_bone_name(_bones[i])):
			color = Color(0.55, 0.85, 1.0, 0.75)  # (posed)
		if i == _hover:
			color = Color(1.0, 1.0, 1.0, 0.95)
			width = 4.0
		if i == _selected:
			color = Color(1.0, 0.82, 0.25, 1.0)
			width = 5.0
		_overlay.draw_line(a, c, color, width, true)
		_overlay.draw_circle(a, width + 1.5, color)
