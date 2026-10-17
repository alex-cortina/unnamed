class_name PoseTool
extends Node
## The pose tool (dev tool, key C, OPEN_KEY; it was P until 2026-10-16, the user's call; the user's ask, 2026-10-06: "make one frame of the animation ... so I can show you
## what I mean instead of trying to describe it"). The game pauses, and every enemy on screen freezes in the frame it
## is in, whatever it is doing (the user's ask, 2026-10-08: "P just pauses the game in whatever frame of the animation
## he's in, and just let me pose him"; 2026-10-09: "let me pose whatever enemies are on screen instead of spawning
## shackled. This includes the Bloomrot"). The wanderer freezes too (the user's ask, 2026-10-14: "make it so that the
## pose tool also lets me repose the wanderer so I can also show you what I kind of expect to see in the animation").
## Nobody on screen: it says so, and the game goes on. The user poses their
## body parts to show Claude what they mean: a sketch, never part of the game; on P they go back to the frozen frame
## and on from there. Ctrl+S keeps the sketch for Claude: a picture (SKETCH_PNG) and the posed bones of each one with
## its clip and time (SKETCH_CFG); for the wanderer also where his hands and elbows are (_measure). (The Shackled's punch pose, Shackled.POSE_FILE, made with the tool's first version,
## still plays.)
## The view starts as the game's. Left-drag a body part (of any of them): its far end follows the mouse (it swings at
## its joint, like a puppet's), at its own depth, so turning the camera (right-drag) and dragging again moves it in
## depth. Ctrl + left-drag: it twists about itself. Shift + left-drag: the view moves with the mouse (pans, as Shift +
## middle-drag does in Blender; the user's ask, 2026-10-09). W, A, S, D held: the view slides over the ground, away,
## left, toward, right as the camera faces (the user's ask, 2026-10-14: "so I can move around"), WALK_RATE of the view's
## height a second, Shift WALK_FAST times that. Wheel: zoom, toward the mouse. R: the selected part back to the
## frozen pose. Ctrl+Z: undo. H: hide the skeleton's lines, the words, the fog and the colour grade (and show them
## again), to see just them for a screenshot (the user's ask, 2026-10-08). P or Esc: back to the game.

## The animation editor (the user's call, 2026-10-16: "if I launch the move in the game, I can just press P and then
## just start interacting with that move immediately"): the timeline along the bottom holds the move the wanderer is in
## as P is pressed (or the one he did last), its playhead at that moment; click a Bloomrot or a Shackled and it holds
## theirs. Each body records its moves as they play (MovePlayer). Posing a part at the playhead keys the change there
## (as Blender's auto-key); the changes are laid on the move, from none at its start to none at its end (Move), on the
## tool's own copy only: they are never saved, and the game's moves never change (for references only, as Claude is
## asked; the user, 2026-10-16). Click or drag the bar to move the playhead; drag a key's diamond to
## move it in time. Space plays the move, looping, at the game's speed.

## The Claude chat (the user's call, 2026-10-16: "have this app come and take up some percentage of the screen, maybe
## the bottom right"): as the tool opens, the Claude app's own window moves over the game's bottom right corner
## (CHAT_SIZE of the screen), on top, the game keeping the keyboard (click it to type); as it closes, the window goes
## back where it was, behind the game (tools/claude_window.ps1). So the user talks to Claude while they pose, and the
## game takes Claude's changes in live (LiveReload). Windows only; not in an exported game.

## Shared with Claude as it happens (the user's ask, 2026-10-16: "pose the character and then prompt you straight
## into what I want, so I don't have to save it"): while it is open, what it shows is written to LIVE_CFG (the body,
## its move, the playhead, the selected part, each part's turn, the move's change there, and for the wanderer where
## his arms are) and a picture of the screen, as the user sees it, to LIVE_JPG: as it opens, as a drag ends, and as
## the playhead or a key changes. Only the latest is kept.

## Drawing on the screen (the user's ask, 2026-10-16: "a way that I can draw circles and arrows and stuff"): Alt +
## left-drag draws a free line, Alt + right-drag an arrow (from the press to the release); Backspace takes the last
## one off, Shift + Backspace all. They stay on the screen (not on the bodies) till the tool closes, and they are in
## the picture shared with Claude (LIVE_JPG).

## The parts (no fingers: Meshy joined them, and they melt when bent), each with the bone at its far end.
const PART_BONES: PackedStringArray = ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "LeftArm",
	"LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg",
	"LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]
const PART_ENDS: PackedStringArray = ["Spine", "Spine1", "Spine2", "Neck", "Head", "HeadTop_End", "LeftArm",
	"LeftForeArm", "LeftHand", "LeftHandMiddle1", "RightArm", "RightForeArm", "RightHand", "RightHandMiddle1", "LeftLeg",
	"LeftFoot", "LeftToeBase", "RightLeg", "RightFoot", "RightToeBase"]
## ... or, where a body has no such bone (the wanderer's hands have only the index finger and thumb), this one
const PART_ENDS_ELSE: Dictionary[String, String] = {"LeftHandMiddle1": "LeftHandIndex1",
	"RightHandMiddle1": "RightHandIndex1"}
const PART_NAMES: PackedStringArray = ["hips", "lower back", "middle back", "chest", "neck", "head", "left shoulder",
	"left upper arm", "left forearm", "left hand", "right shoulder", "right upper arm", "right forearm", "right hand",
	"left thigh", "left shin", "left foot", "right thigh", "right shin", "right foot"]
const PICK_PX := 24.0      # a click this close to a part's line (on screen, at 1080 high) picks it
const TWIST_RATE := 0.5    # degrees per pixel, Ctrl-dragging
const ORBIT_RATE := 0.006  # radians per pixel, right-dragging
const MIN_VIEW := 1.2      # metres the view spans top to bottom, zoomed in all the way
const WALK_RATE := 0.6     # W A S D: the view slides this many times its height a second ...
const WALK_FAST := 3.0     # ... this many times faster with Shift
const NONE := Vector2i(-1, -1)  # no part: (enemy, part)
const HELP := "Left-drag a body part: swing it at its joint\nCtrl + left-drag: twist it\n" \
	+ "Shift + left-drag or W A S D: move the view (Shift: faster)   ·   Right-drag: turn the camera   ·   Wheel: zoom\n" \
	+ "R: reset the part   ·   Ctrl+Z: undo   ·   H: hide all this\n" \
	+ "Ctrl+S: save a picture for Claude   ·   C: back to the game (poses are for reference only: the game's moves stay)\n" \
	+ "Timeline:  Space: play   ·   Left/Right: a frame (Shift: to a key)   ·   K: key the pose   ·   Delete: remove the key\n" \
	+ "Ctrl+Delete: undo all changes to this move   ·   T: the hit lands here   ·   Ctrl+C / Ctrl+V: copy / paste the pose\n" \
	+ "Draw:  Alt + left-drag: a line   ·   Alt + right-drag: an arrow   ·   Backspace: take the last off (Shift: all)"
const CHAT_SCRIPT := "res://tools/claude_window.ps1"
const CHAT_SIZE := Vector2(0.4, 0.55)  # of the screen's usable width and height, at its bottom right
const OPEN_KEY := KEY_C  # opens and closes it (main.gd; Ctrl+C in it copies a pose)
const TIMELINE_H := 46.0       # px (at 1080 high): the bar ...
const TIMELINE_BOTTOM := 64.0  # ... this far up from the screen's bottom ...
const TIMELINE_SIDE := 110.0   # ... and in from each side
const KEY_PICK_PX := 10.0      # a click this near a key's diamond takes the key
const SKETCH_PNG := "user://pose_sketch.png"
const SKETCH_CFG := "user://pose_sketch.cfg"
const LIVE_CFG := "user://pose_live.cfg"
const LIVE_JPG := "user://pose_live.jpg"
const TOAST_TIME := 2.0  # seconds the "nobody on screen" note stays


## One frozen body (an enemy, or the wanderer): its skeleton, the frame it was frozen in, and the user's sketch on it.
class Target:
	var node: Node3D
	var wizard: Wizard  # (the wanderer: his arms are measured on save) or null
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
var _move: Move = null    # the changes to the move on the timeline
var _take: Move.Take      # ... the move as it played (its own pose at each time)
var _move_t := -1         # ... on this target
var _head := 0.0          # the playhead (s)
var _playing := false
var _drag_key: Move.KeyPose = null
var _clipboard: Dictionary[String, Quaternion] = {}
var _strokes: Array[PackedVector2Array] = []  # the drawings (screen points, at 1080 high) ...
var _arrows: Array[bool] = []                # ... each an arrow (its first point to its last) or a free line
var _chat_shown := false  # (the Claude app's window over the game's corner)
var _chat_pipe: FileAccess  # ... the helper that moves it (tools/claude_window.ps1, "serve"), started with the tool, ...
var _chat_pid := -1         # ... its process (it does each move at once, in order)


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
	_start_chat_helper.call_deferred()


func _label(size: int, layer: CanvasLayer) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(label)
	return label


## Pauses the game and freezes the wanderer (`player`) and every enemy `game_camera` sees, for posing; `game_camera`
## comes back on close. False (and a short note, the game going on) when it sees nobody.
func open(game_camera: Camera3D, player: Node3D = null) -> bool:
	_targets.clear()
	var seen: Dictionary[String, int] = {}
	var bodies: Array[Node] = []
	if player != null:
		bodies.append(player)
	bodies.append_array(get_tree().get_nodes_in_group(&"enemies"))
	for n in bodies:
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
		_show_toast("Pose tool: nobody on screen")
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
	if game_camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		# the Tab close-up (InspectCamera): it sits a few metres off, so the view's middle is there, at the wanderer's
		# depth, not ISO_DIST off (that put it under the ground, and the screen's bottom half saw nothing), and the
		# view spans what the close-up saw at that depth (the user's report, 2026-10-14)
		var depth := 3.0
		if player != null:
			depth = maxf(0.5, (player.global_position + Vector3.UP * InspectCamera.LOOK_Y - game_camera.global_position).dot(-back))
		_center = game_camera.global_position - back * depth
		_camera.size = clampf(2.0 * depth * tan(deg_to_rad(game_camera.fov) * 0.5), MIN_VIEW, _max_view)
	_place_camera()
	_camera.make_current()
	_layer.visible = true
	_toast.visible = false
	_playing = false
	MovePlayer.editing = true
	var wizard := player as Wizard
	if wizard != null:  # (his mana full again: to try a spell straight after posing; the user's ask, 2026-10-16)
		wizard.mana = wizard.max_mana
	_show_bars(false)
	_show_effects(false)
	_show_chat(true)
	_load_move(_default_target())
	_refresh_text()
	_share()
	return true


## `node` frozen in the frame it is in, or null if it has no Mixamo body.
func _target_for(node: Node3D) -> Target:
	var target := Target.new()
	target.node = node
	target.label = "Bloomrot" if node is Zombie else String(node.name)
	if node is Wizard:
		target.wizard = node as Wizard
		target.label = "Wanderer"
	for s in node.find_children("*", "Skeleton3D", true, false):
		if _find(s as Skeleton3D, "Hips") >= 0:
			target.sk = s as Skeleton3D
			break
	if target.sk == null:
		return null
	for i in PART_BONES.size():
		target.bones.append(_find(target.sk, PART_BONES[i]))
		var end := _find(target.sk, PART_ENDS[i])
		if end < 0 and PART_ENDS_ELSE.has(PART_ENDS[i]):
			end = _find(target.sk, PART_ENDS_ELSE[PART_ENDS[i]])
		target.ends.append(end)
	for b in target.sk.get_bone_count():
		target.frozen_pos.append(target.sk.get_bone_pose_position(b))
		target.frozen_rot.append(target.sk.get_bone_pose_rotation(b))
		target.frozen_scale.append(target.sk.get_bone_pose_scale(b))
	target.clip = "no clip"
	if target.wizard != null:
		target.clip = target.wizard.pose_note()
		return target
	for a in node.find_children("*", "AnimationPlayer", true, false):
		var anim := a as AnimationPlayer
		if anim.current_animation != "":
			target.clip = "%s at %.2f s" % [anim.current_animation, anim.current_animation_position]
			break
	return target


func close() -> void:
	active = false
	_playing = false
	MovePlayer.editing = false
	_strokes.clear()
	_arrows.clear()
	_show_bars(true)
	_show_effects(true)
	_show_chat(false)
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


## The health and mana bars (and the enemies' under them), hidden while the tool is open (the user's ask, 2026-10-16:
## "it doesn't even need to be there").
func _show_bars(on: bool) -> void:
	for n in get_tree().root.find_children("*", "Control", true, false):
		if n is HealthBar or n is EnemyBars:
			(n as Control).visible = on


## The spells' effects (the fireball and its glow, fire and smoke, rocks, bolts, the Lightning Rod, Maelstrom...),
## hidden while the tool is open, to see the bodies clearly (the user's ask, 2026-10-16).
func _show_effects(on: bool) -> void:
	var main := get_tree().current_scene as Main
	if main == null:
		return
	for n: Node in [main._fire, main._smoke, main._effects, main._caster, main._rocks, main._abilities]:
		var shown := n as Node3D
		if shown != null:
			shown.visible = on


## The Claude app's window over the game's bottom right corner, or back where it was (tools/claude_window.ps1).
func _show_chat(on: bool) -> void:
	if on == _chat_shown or OS.get_name() != "Windows" or OS.has_feature("template") 			or DisplayServer.get_name() == "headless":
		return
	_chat_shown = on
	_start_chat_helper()
	if _chat_pipe == null:
		return
	if on:
		var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var size := Vector2i((Vector2(area.size) * CHAT_SIZE).round())
		var at := area.end - size
		_chat_pipe.store_line("show %d %d %d %d" % [at.x, at.y, size.x, size.y])
	else:
		_chat_pipe.store_line("hide")
	_chat_pipe.flush()


## The helper that moves the Claude window, running and waiting (started as the game starts, so the first P is quick).
func _start_chat_helper() -> void:
	if OS.get_name() != "Windows" or OS.has_feature("template") or DisplayServer.get_name() == "headless":
		return
	if _chat_pipe != null and OS.is_process_running(_chat_pid):
		return
	var run := OS.execute_with_pipe("powershell.exe", PackedStringArray(["-NoProfile", "-ExecutionPolicy", "Bypass",
		"-WindowStyle", "Hidden", "-File", ProjectSettings.globalize_path(CHAT_SCRIPT), "-Mode", "serve"]), false)
	if run.is_empty():
		return
	_chat_pipe = run["stdio"]
	_chat_pid = run["pid"]


## The screen's width the timeline may use (left of the Claude window, when it is over the corner).
func _view_width() -> float:
	var size := _overlay.get_viewport_rect().size
	return size.x * (1.0 - CHAT_SIZE.x) if _chat_shown else size.x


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


func _process(delta: float) -> void:
	if not active:
		return
	_walk(delta)
	if _playing and _move != null:
		_head = fposmod(_head + delta, maxf(_move.length, 0.05))
		_show_head()
	_overlay.queue_redraw()


## W, A, S, D held (not with Ctrl: Ctrl+S saves): the view slides over the ground, as the camera faces.
func _walk(delta: float) -> void:
	if Input.is_key_pressed(KEY_CTRL):
		return
	var step := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	if step == Vector2.ZERO:
		return
	var right := _camera.global_basis.x
	right = Vector3(right.x, 0.0, right.z).normalized()
	var away := Vector3.UP.cross(right)  # (flat, away from the camera)
	var rate := WALK_RATE * _camera.size * (WALK_FAST if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	_center += (right * step.x + away * step.y).normalized() * rate * delta
	_place_camera()


func _input(event: InputEvent) -> void:
	if not active:
		return
	get_viewport().set_input_as_handled()  # (the game waits)
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed:
			return
		if key.keycode in [KEY_LEFT, KEY_RIGHT]:  # (held: steps on)
			_step(1 if key.keycode == KEY_RIGHT else -1, key.shift_pressed)
			_refresh_text()
			_share()
			return
		if key.echo:
			return
		match key.keycode:
			KEY_K:
				_key_pose()
			KEY_SPACE:
				_toggle_play()
			KEY_DELETE, KEY_X:
				if key.ctrl_pressed:
					_clear_move()
				else:
					_delete_key()
			KEY_T:
				_toggle_hit()
			KEY_C:
				if key.ctrl_pressed:
					_copy_pose()
				else:
					close()
					return
			KEY_V:
				if key.ctrl_pressed:
					_paste_pose()
			KEY_ESCAPE:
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
			KEY_BACKSPACE:
				if key.shift_pressed:
					_strokes.clear()
					_arrows.clear()
				elif not _strokes.is_empty():
					_strokes.pop_back()
					_arrows.pop_back()
		_refresh_text()
		if key.keycode in [KEY_K, KEY_SPACE, KEY_DELETE, KEY_X, KEY_T, KEY_V, KEY_Z, KEY_R, KEY_BACKSPACE]:
			_share()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			_zoom(button.position, 0.9)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			_zoom(button.position, 1.0 / 0.9)
		elif button.alt_pressed and button.pressed and button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			var arrow := button.button_index == MOUSE_BUTTON_RIGHT
			_strokes.append(PackedVector2Array([_to_ref(button.position), _to_ref(button.position)]))
			_arrows.append(arrow)
			_drag = 8 if arrow else 7
		elif _drag in [7, 8] and not button.pressed:
			_drag = 0
			_share()
		elif button.button_index == MOUSE_BUTTON_RIGHT:
			_drag = 3 if button.pressed else 0
		elif button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed and _timeline_rect().has_point(button.position):
				_timeline_press(button.position)
			elif button.pressed and button.shift_pressed:
				_drag = 4   # (the selection stays as it is)
			elif button.pressed:
				_selected = _pick(button.position)
				if _selected != NONE and _selected.x != _move_t:
					_load_move(_selected.x)  # (another body: its move on the timeline)
				if _selected != NONE:
					_push_undo()
					_drag = 2 if button.ctrl_pressed else 1
			else:
				if _drag == 5 and _move != null:
					pass  # (a key moved in time: on the tool's own copy only)
				if _drag in [1, 2, 5, 6]:
					_share()
				_drag = 0
		_refresh_text()
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		match _drag:
			5:
				_drag_key_to(motion.position.x)
			6:
				_set_head(_time_at(motion.position.x))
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
			7:
				var at := _to_ref(motion.position)
				if at.distance_to(_strokes[-1][_strokes[-1].size() - 1]) > 3.0:
					_strokes[-1].append(at)
			8:
				_strokes[-1][1] = _to_ref(motion.position)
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


## Enemy `t`'s sketch changed: shown, and on the move's body keyed at the playhead (once the move has its first key).
func _changed(t: int) -> void:
	_dirty = true
	_note = ""
	if _move != null and t == _move_t and not _playing:
		_move.set_key(_head, _deltas_shown())
		pass  # (the tool's own copy only: never saved)
	_apply_sketch(t)


## Shows enemy `t`'s sketch: the frozen pose, with the posed bones turned.
func _apply_sketch(t: int) -> void:
	var target := _targets[t]
	for b in target.sk.get_bone_count():
		var bone_name := target.sk.get_bone_name(b)
		target.sk.set_bone_pose_rotation(b, target.sketch[bone_name] if target.sketch.has(bone_name)
			else target.frozen_rot[b])


func _push_undo(t := -1) -> void:
	if t < 0:
		t = _selected.x
	var entry := {"t": t, "sketch": _targets[t].sketch.duplicate()}
	if _move != null:
		entry["keys"] = _move.copy_keys()
		entry["length"] = _move.length
		entry["events"] = _move.events.duplicate()
	_undo.append(entry)
	if _undo.size() > 200:
		_undo.pop_front()


func _undo_step() -> void:
	if _undo.is_empty():
		return
	var last: Dictionary = _undo.pop_back()
	var t: int = last["t"]
	var sketch: Dictionary[String, Quaternion] = last["sketch"]
	_targets[t].sketch = sketch
	if _move != null and last.has("keys"):
		var keys: Array[Move.KeyPose] = last["keys"]
		_move.keys = keys
		_move.length = last["length"]
		var events: Dictionary[String, float] = last["events"]
		_move.events = events
		pass  # (the tool's own copy only: never saved)
	_dirty = true
	_apply_sketch(t)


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


## What it shows now, for Claude (LIVE_CFG), and a picture of the screen as the user sees it (LIVE_JPG), drawn next
## frame (as it is now: its lines and words on).
func _share() -> void:
	if not active:
		return
	var file := ConfigFile.new()
	var t := _move_t if _move != null else (_selected.x if _selected != NONE else _default_target())
	file.set_value("now", "time", Time.get_datetime_string_from_system())
	# (the view, so a mark on the picture can be found in the world: the camera, its size and the screen's)
	file.set_value("view", "camera", _camera.global_transform)
	file.set_value("view", "ortho_size", _camera.size)
	file.set_value("view", "screen", _overlay.get_viewport_rect().size)
	for ti in _targets.size():
		file.set_value("view", "body %d" % ti, _targets[ti].sk.global_transform)
	if t >= 0 and t < _targets.size():  # (every bone as shown, the cloak's chains too: the frame can be rebuilt)
		var sk := _targets[t].sk
		for b in sk.get_bone_count():
			file.set_value("all bones", sk.get_bone_name(b), Transform3D(Basis(sk.get_bone_pose_rotation(b)),
				sk.get_bone_pose_position(b)))
	if _selected != NONE:
		file.set_value("now", "selected", "%s's %s" % [_targets[_selected.x].label, PART_NAMES[_selected.y]])
	if _move != null:
		file.set_value("now", "move", "%s/%s" % [_move.kind, _move.id])
		file.set_value("now", "playhead", _head)
		file.set_value("now", "length", _move.length)
		var times := PackedFloat32Array()
		for k in _move.keys:
			times.append(k.t)
		file.set_value("now", "keys", times)
		file.set_value("now", "file", Move.path_for(_move.kind, _move.id))
		var d := _move.delta_at(_head)
		for part: String in d:
			if not d[part].is_equal_approx(Quaternion.IDENTITY):
				file.set_value("change here", part, d[part])
	if t >= 0 and t < _targets.size():
		var target := _targets[t]
		file.set_value("now", "body", target.label)
		file.set_value("now", "frozen in", target.clip)
		var pose := _pose_of(target)
		for part: String in pose:
			file.set_value("bones", part, pose[part])
		if target.wizard != null:
			var m := measure(target)
			for key: String in m:
				file.set_value("measures", key, m[key])
	file.save(LIVE_CFG)
	if not RenderingServer.frame_post_draw.is_connected(_share_picture):
		RenderingServer.frame_post_draw.connect(_share_picture, CONNECT_ONE_SHOT)


func _share_picture() -> void:
	if not active:  # (closed before the frame was drawn: that frame is the game's, not what the user saw)
		return
	var image := get_viewport().get_texture().get_image()
	if image != null:
		image.save_jpg(LIVE_JPG, 0.85)


## Keeps the sketch for Claude: each one's bones (at once) and a picture of it (the tool's lines and words hidden).
func _save() -> void:
	var file := ConfigFile.new()
	for target in _targets:
		var section := ("enemy %s" % target.label) if target.wizard == null else "wanderer"
		file.set_value(section, "clip", target.clip)
		for bone_name: String in target.sketch:
			file.set_value(section + " bones", bone_name, target.sketch[bone_name])
		if target.wizard != null:
			var m := measure(target)
			for key: String in m:
				file.set_value(section + " measures", key, m[key])
	var error := file.save(SKETCH_CFG)
	if error != OK:
		_note = "could not save (error %d)" % error
		_refresh_text()
		return
	_layer.visible = false
	RenderingServer.frame_post_draw.connect(_save_after_draw, CONNECT_ONE_SHOT)  # (the next frame drawn without them)


func _save_after_draw() -> void:
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png(SKETCH_PNG) if image != null else ERR_UNAVAILABLE
	_layer.visible = true
	if error == OK:
		_dirty = false
		_note = "saved for Claude"
	else:
		_note = "could not save (error %d)" % error
	_refresh_text()


## The wanderer's arms as they stand, in his own terms (m from the middle of his shoulders: up, ahead along his facing,
## out to his left): each shoulder, elbow, wrist and knuckle (the index finger's root), and each elbow's bend (degrees).
func measure(target: Target) -> Dictionary[String, Variant]:
	var sk := target.sk
	var ahead := Vector3(sin(target.wizard.yaw), 0.0, cos(target.wizard.yaw))
	var left := Vector3.UP.cross(ahead)
	var mid := (_at(sk, "LeftArm") + _at(sk, "RightArm")) * 0.5
	var names: Dictionary[String, String] = {"Arm": "shoulder", "ForeArm": "elbow", "Hand": "wrist",
		"HandIndex1": "knuckle"}
	var out: Dictionary[String, Variant] = {}
	for side: String in ["Left", "Right"]:
		for part: String in names:
			var p := _at(sk, side + part) - mid
			out["%s %s" % [side.to_lower(), names[part]]] = Vector3(p.dot(Vector3.UP), p.dot(ahead), p.dot(left))
		var a := _at(sk, side + "Arm")
		var b := _at(sk, side + "ForeArm")
		var c := _at(sk, side + "Hand")
		out["%s elbow bend" % side.to_lower()] = rad_to_deg((b - a).angle_to(c - b))
	return out


## Bone `bone_name`'s place in the world.
static func _at(sk: Skeleton3D, bone_name: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(_find(sk, bone_name)).origin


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
	_show_chat(on and active)
	Stage.plain_view(not on)
	_overlay.queue_redraw()


func _draw_parts() -> void:
	if not active or not _shown:
		return
	_draw_timeline()
	_draw_strokes()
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


# =====================================================================
# The animation editor: the timeline
# =====================================================================

## Which kind of body a target is (its moves' changes are kept under it: Move.DIR).
static func _kind(target: Target) -> String:
	if target.wizard != null:
		return "wanderer"
	if target.node is Zombie:
		return "bloomrot"
	if target.node is Shackled:
		return "shackled"
	return String(target.node.name).to_snake_case()


static func _player(target: Target) -> MovePlayer:
	for c in target.sk.get_children():
		if c is MovePlayer:
			return c as MovePlayer
	return null


## The body whose move opens first: the wanderer, if he has done one; else the first body that has.
func _default_target() -> int:
	var first := -1
	for t in _targets.size():
		var p := _player(_targets[t])
		if p == null or p.take_to_edit().is_empty():
			continue
		if _targets[t].wizard != null:
			return t
		if first < 0:
			first = t
	return first


## Target `t`'s move (the one it is in, or did last) on the timeline, the playhead at the frozen moment.
func _load_move(t: int) -> void:
	_playing = false
	_move = null
	_take = null
	_move_t = -1
	if t < 0 or t >= _targets.size():
		return
	var target := _targets[t]
	var p := _player(target)
	if p == null:
		return
	var info := p.take_to_edit()
	if info.is_empty():
		return
	var id: String = info[0]
	_take = info[1]
	var now: float = info[2]
	_move_t = t
	# the tool's own copy of the move's changes: posing never changes the game's moves (the user, 2026-10-16: "the pose
	# tool shouldn't be changing animations. It's just for references for a new prompt only": it had saved every pose
	# into the move on the timeline, and a pose made while he ran changed his run)
	var shared := Move.changes_for(p.kind, id)
	_move = Move.new()
	_move.id = id
	_move.kind = p.kind
	if shared != null:
		_move.keys = shared.copy_keys()
		_move.events = shared.events.duplicate()
	_move.length = _take.duration()
	_head = clampf(Move.snap(now), 0.0, _move.length)
	target.sketch.clear()
	_show_head()


## The move at the playhead on its body: its own pose with the changes on it.
func _show_head() -> void:
	if _move == null or _move_t < 0:
		return
	var target := _targets[_move_t]
	var base := _take.pose_at(_head)
	var d := _move.delta_at(_head)
	for i in PART_BONES.size():
		var b := target.bones[i]
		var part := PART_BONES[i]
		if b >= 0 and base.has(part):
			var q: Quaternion = base[part]
			if d.has(part):
				q = (q * d[part]).normalized()
			target.sketch[target.sk.get_bone_name(b)] = q
	_apply_sketch(_move_t)


## Each part's turn from the move's own pose, as shown now.
func _deltas_shown() -> Dictionary[String, Quaternion]:
	var out: Dictionary[String, Quaternion] = {}
	var base := _take.pose_at(_head)
	var shown := _pose_of(_targets[_move_t])
	for part: String in shown:
		if base.has(part):
			var q: Quaternion = base[part]
			out[part] = (q.inverse() * shown[part]).normalized()
	return out


## The pose of target's parts as shown now (each part's bone by its plain name -> its local rotation).
func _pose_of(target: Target) -> Dictionary[String, Quaternion]:
	var out: Dictionary[String, Quaternion] = {}
	for i in PART_BONES.size():
		var b := target.bones[i]
		if b < 0:
			continue
		var bone_name := target.sk.get_bone_name(b)
		out[PART_BONES[i]] = target.sketch[bone_name] if target.sketch.has(bone_name) else target.frozen_rot[b]
	return out


func _key_pose() -> void:
	if _move == null:
		return
	_push_undo(_move_t)
	_move.set_key(_head, _deltas_shown())
	pass  # (the tool's own copy only: never saved)
	_dirty = true


func _set_head(t: float) -> void:
	_playing = false
	if _move == null:
		return
	_head = clampf(Move.snap(t), 0.0, _move.length)
	_show_head()
	_refresh_text()


## A frame on or back (`shift`: to the next or last key).
func _step(dir: int, shift: bool) -> void:
	if _move == null:
		return
	if not shift:
		_set_head(_head + dir / Move.FPS)
		return
	var to := _head
	for k in _move.keys:
		if dir > 0 and k.t > _head + 0.001:
			to = k.t
			break
		if dir < 0 and k.t < _head - 0.001:
			to = k.t
	_set_head(to)


func _toggle_play() -> void:
	if _move == null:
		return
	_playing = not _playing
	if not _playing:
		_set_head(_head)


func _delete_key() -> void:
	if _move == null:
		return
	var i := _move.key_at(_head)
	if i < 0:
		return
	_push_undo(_move_t)
	_move.keys.remove_at(i)
	pass  # (the tool's own copy only: never saved)
	_show_head()
	_dirty = true


## Every change to this move gone: it plays as it was made (Ctrl+Z brings them back).
func _clear_move() -> void:
	if _move == null or _move.keys.is_empty():
		return
	_push_undo(_move_t)
	_move.keys.clear()
	_move.events.clear()
	pass  # (the tool's own copy only: never saved)
	_show_head()
	_note = "changes to this move undone"


## "hit": when the move lands (a blow's hit, a spell's release); T again at the same time takes it off.
func _toggle_hit() -> void:
	if _move == null:
		return
	_push_undo(_move_t)
	if _move.events.has("hit") and absf(_move.events["hit"] - _head) < 0.5 / Move.FPS:
		_move.events.erase("hit")
	else:
		_move.events["hit"] = _head
	if not _move.keys.is_empty():
		pass  # (the tool's own copy only: never saved)
	_dirty = true


func _copy_pose() -> void:
	var t := _move_t if _move != null else (_selected.x if _selected != NONE else -1)
	if t >= 0:
		_clipboard = _pose_of(_targets[t])
		_note = "pose copied"


func _paste_pose() -> void:
	if _move == null or _clipboard.is_empty():
		return
	_push_undo(_move_t)
	var target := _targets[_move_t]
	for i in PART_BONES.size():
		var b := target.bones[i]
		if b >= 0 and _clipboard.has(PART_BONES[i]):
			target.sketch[target.sk.get_bone_name(b)] = _clipboard[PART_BONES[i]]
	_changed(_move_t)


func _timeline_rect() -> Rect2:
	var size := _overlay.get_viewport_rect().size
	var px := size.y / 1080.0
	return Rect2(TIMELINE_SIDE * px, size.y - (TIMELINE_BOTTOM + TIMELINE_H) * px, _view_width() - 2.0 * TIMELINE_SIDE * px,
		TIMELINE_H * px)


func _x_at(t: float) -> float:
	var r := _timeline_rect()
	return r.position.x + r.size.x * t / maxf(_move.length if _move != null else 1.0, 0.05)


func _time_at(x: float) -> float:
	var r := _timeline_rect()
	return (x - r.position.x) / r.size.x * (_move.length if _move != null else 1.0)


## A click on the bar: a key's diamond (drag it in time), or the bar (the playhead goes there).
func _timeline_press(at: Vector2) -> void:
	if _move == null:
		return
	var px := _overlay.get_viewport_rect().size.y / 1080.0
	for k in _move.keys:
		if absf(_x_at(k.t) - at.x) < KEY_PICK_PX * px:
			_push_undo(_move_t)
			_drag_key = k
			_drag = 5
			_set_head(k.t)
			return
	_drag = 6
	_set_head(_time_at(at.x))


func _drag_key_to(x: float) -> void:
	if _move == null or _drag_key == null:
		return
	var t := clampf(Move.snap(_time_at(x)), 0.0, _move.length)
	var other := _move.key_at(t)
	if other >= 0 and _move.keys[other] != _drag_key:
		return  # (a key is there already)
	_drag_key.t = t
	_move.sort_keys()
	_head = t
	_dirty = true
	_show_head()
	_refresh_text()


func _draw_timeline() -> void:
	var r := _timeline_rect()
	var px := _overlay.get_viewport_rect().size.y / 1080.0
	var font := ThemeDB.fallback_font
	var fs := int(17.0 * px)
	_overlay.draw_rect(r.grow(6.0 * px), Color(0.0, 0.0, 0.0, 0.6))
	if _move == null:
		_overlay.draw_string(font, Vector2(r.position.x + 12.0 * px, r.position.y + r.size.y * 0.62),
			"No move yet: do a move in the game, then press C   ·   or click a body that did one",
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 1.0, 1.0, 0.8))
		return
	# ticks: every 0.1 s, longer and named every 0.5 s
	var n := 0
	while n * 0.1 <= _move.length + 0.001:
		var x := _x_at(n * 0.1)
		var major := n % 5 == 0
		_overlay.draw_line(Vector2(x, r.end.y), Vector2(x, r.end.y - (14.0 if major else 6.0) * px),
			Color(1.0, 1.0, 1.0, 0.5 if major else 0.25), 1.0)
		if major:
			_overlay.draw_string(font, Vector2(x + 3.0 * px, r.end.y - 2.0 * px), "%.1f" % (n * 0.1),
				HORIZONTAL_ALIGNMENT_LEFT, -1, int(12.0 * px), Color(1.0, 1.0, 1.0, 0.5))
		n += 1
	if _move.events.has("hit"):
		var hx := _x_at(_move.events["hit"])
		_overlay.draw_line(Vector2(hx, r.position.y), Vector2(hx, r.end.y), Color(1.0, 0.45, 0.2, 0.95), 3.0 * px)
		_overlay.draw_string(font, Vector2(hx + 4.0 * px, r.position.y + 13.0 * px), "hit", HORIZONTAL_ALIGNMENT_LEFT,
			-1, int(13.0 * px), Color(1.0, 0.55, 0.3))
	var mid := r.position.y + r.size.y * 0.45
	for k in _move.keys:
		var kx := _x_at(k.t)
		var d := 8.0 * px
		var on := absf(k.t - _head) < 0.5 / Move.FPS
		var color := Color(1.0, 0.82, 0.25) if on else Color(0.85, 0.85, 0.85)
		_overlay.draw_colored_polygon(PackedVector2Array([Vector2(kx, mid - d), Vector2(kx + d, mid), Vector2(kx, mid + d),
			Vector2(kx - d, mid)]), color)
	var x_head := _x_at(_head)
	_overlay.draw_line(Vector2(x_head, r.position.y - 4.0 * px), Vector2(x_head, r.end.y + 4.0 * px),
		Color(0.55, 0.85, 1.0), 2.0 * px)
	var changed := "%d changes" % _move.keys.size() if not _move.keys.is_empty() else "as made"
	_overlay.draw_string(font, r.position + Vector2(0.0, -12.0 * px), "%s's %s  ·  %.2f s / %.2f s  ·  %s%s" % [
		_targets[_move_t].label, _move.id.replace("_", " "), _head, _move.length, changed,
		"  ·  playing" if _playing else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 1.0, 1.0, 0.95))


## A screen point in the drawings' own terms (the screen as if 1080 high), so they keep their place if the window
## changes size.
func _to_ref(at: Vector2) -> Vector2:
	return at * (1080.0 / _overlay.get_viewport_rect().size.y)


func _draw_strokes() -> void:
	var k := _overlay.get_viewport_rect().size.y / 1080.0
	var ink := Color(1.0, 0.25, 0.2)
	var edge := Color(0.0, 0.0, 0.0, 0.7)
	for i in _strokes.size():
		var pts := PackedVector2Array()
		for p in _strokes[i]:
			pts.append(p * k)
		if pts.size() < 2:
			continue
		var lines: Array[PackedVector2Array] = [pts]
		if _arrows[i]:
			var a := pts[0]
			var b := pts[pts.size() - 1]
			lines = [PackedVector2Array([a, b])]
			var back := (a - b).normalized() * 22.0 * k
			if back != Vector2.ZERO:
				lines.append(PackedVector2Array([b + back.rotated(0.45), b, b + back.rotated(-0.45)]))
		for line in lines:
			_overlay.draw_polyline(line, edge, 8.0 * k, true)
		for line in lines:
			_overlay.draw_polyline(line, ink, 4.5 * k, true)
