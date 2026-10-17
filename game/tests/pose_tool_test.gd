extends SceneTree
## The pose tool (key P): it freezes the wanderer and every enemy on screen (the Bloomrot and the Shackled), never
## spawns one, lets each be posed, and puts them back on close; Ctrl+S keeps the wanderer's arms measured. Run: Godot --headless --path game --script res://tests/pose_tool_test.gd

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(message)
	print("%s  %s" % ["ok  " if ok else "FAIL", message])


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _button(point: Vector2, index: MouseButton, down: bool, shift := false, ctrl := false) -> void:
	var event := InputEventMouseButton.new()
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	event.position = point
	event.global_position = point
	event.button_index = index
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _move(point: Vector2, relative: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.relative = relative
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _enemies() -> Array[Node]:
	return get_nodes_in_group(&"enemies").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())


func _run() -> void:
	Move.dry_run = true  # (its drags would key the moves for real: the animation editor saves as you pose)
	root.size = Vector2i(1920, 1080)
	_check(change_scene_to_file("res://main.tscn") == OK, "the game loads")
	await _frames(6)
	var main := current_scene as Main
	main.ignore_focus_loss = true
	main._wizard.health = 100000.0
	var tool := main._pose_tool
	for n in _enemies():
		n.queue_free()
	await _frames(3)

	# 1. No enemy on screen: nothing spawns, and the tool opens on the wanderer alone; his hands can be posed.
	_key(PoseTool.OPEN_KEY)
	await _frames(3)
	_check(_enemies().is_empty(), "no enemy: P spawns none (enemies: %d)" % _enemies().size())
	_check(tool.active and paused and tool._targets.size() == 1 and tool._targets[0].label == "Wanderer",
		"no enemy: the tool opens on the wanderer alone")
	var hands_ok := true
	for part_name: String in ["left hand", "right hand", "left forearm", "head"]:
		var i := PoseTool.PART_NAMES.find(part_name)
		hands_ok = hands_ok and tool._targets[0].bones[i] >= 0 and tool._targets[0].ends[i] >= 0
	_check(hands_ok, "the wanderer's hands, forearms and head can be picked")
	_key(PoseTool.OPEN_KEY)
	await _frames(2)
	_check(not tool.active and not paused, "P again: shut")

	# 1b. From the Tab close-up (a perspective camera a few metres off): the view starts on the wanderer, at the
	# close-up's size, its middle above the ground (it used to start 20 m past him, under the ground).
	InspectCamera.active = true
	await _frames(3)
	_check(main._camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "(Tab: the close-up camera is on)")
	_key(PoseTool.OPEN_KEY)
	await _frames(2)
	var chest := main._wizard.global_position + Vector3.UP * InspectCamera.LOOK_Y
	var on_screen := tool._camera.unproject_position(chest)
	var screen := Vector2(root.size)
	_check(tool.active and on_screen.distance_to(screen * 0.5) < screen.y * 0.1 and tool._center.y > 0.0
		and tool._camera.size < 4.0,
		"from the close-up: the view starts on him (%s px from the middle), zoomed in (%.2f m), above the ground (%.2f m)" % [
		on_screen.distance_to(screen * 0.5), tool._camera.size, tool._center.y])
	_key(PoseTool.OPEN_KEY)
	await _frames(2)
	InspectCamera.active = false
	await _frames(3)
	_check(not tool.active and main._camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "closed, and the game camera is back")

	# 2. A Bloomrot and a Shackled on screen, and one far off screen.
	main._spawn_zombie()
	main._spawn_shackled()
	var far := Zombie.new()
	far.target = main._wizard
	main._world.add_child(far)
	far.position = main._wizard.position + Vector3(300.0, 0.0, 300.0)
	await create_timer(0.6).timeout
	var count := _enemies().size()
	_key(PoseTool.OPEN_KEY)
	await _frames(2)
	_check(tool.active and paused, "P with enemies: the tool opens and the game pauses")
	_check(tool._camera.is_current() and not main._camera.is_current(), "P with enemies: the tool's camera takes over")
	_check(_enemies().size() == count, "P with enemies: no new enemy (%d before, %d after)" % [count, _enemies().size()])
	var labels: Array[String] = []
	for t in tool._targets:
		labels.append(t.label)
	_check(tool._targets.size() == 3 and labels.has("Wanderer") and labels.has("Bloomrot") and labels.has("Shackled"),
		"the wanderer and both on-screen enemies are frozen, the far one is not: %s" % [labels])
	_check(tool._camera.size == main._camera.size
		and tool._camera.global_position.distance_to(main._camera.global_position) < 0.01,
		"the view starts as the game's (size %.2f vs %.2f)" % [tool._camera.size, main._camera.size])

	# 3. Pose each: drag its right forearm; it holds while paused.
	var posed: Dictionary[int, Quaternion] = {}
	for t in tool._targets.size():
		var target: PoseTool.Target = tool._targets[t]
		var part := PoseTool.PART_NAMES.find("right forearm")
		var line := tool._ends_of(Vector2i(t, part))
		var a := tool._camera.unproject_position(line[0])
		var c := tool._camera.unproject_position(line[1])
		var grab := a.lerp(c, 0.6)
		var bone := target.bones[part]
		var before := target.sk.get_bone_pose_rotation(bone)
		_button(grab, MOUSE_BUTTON_LEFT, true)
		for step in 10:
			_move(grab + Vector2(0.0, -8.0 * (step + 1)), Vector2(0.0, -8.0))
		_button(grab + Vector2(0.0, -80.0), MOUSE_BUTTON_LEFT, false)
		var after := target.sk.get_bone_pose_rotation(bone)
		_check(tool._selected == Vector2i(t, part), "%s: a click on the forearm picks it" % target.label)
		_check(before.angle_to(after) > deg_to_rad(5.0),
			"%s: dragging turns the forearm (%.1f°)" % [target.label, rad_to_deg(before.angle_to(after))])
		posed[t] = after
	await _frames(10)
	for t in posed:
		var target: PoseTool.Target = tool._targets[t]
		var bone := target.bones[PoseTool.PART_NAMES.find("right forearm")]
		_check(target.sk.get_bone_pose_rotation(bone).angle_to(posed[t]) < 0.001,
			"%s: the pose holds over 10 frames" % target.label)

	# 4. Undo the last one; zoom keeps the point under the mouse.
	var last: PoseTool.Target = tool._targets[tool._targets.size() - 1]
	var last_bone := last.bones[PoseTool.PART_NAMES.find("right forearm")]
	_key_ctrl(KEY_Z)
	_check(last.sk.get_bone_pose_rotation(last_bone).angle_to(last.frozen_rot[last_bone]) < 0.001,
		"Ctrl+Z puts the last pose back")
	var mouse := Vector2(1400.0, 300.0)
	var plane := Plane(tool._camera.global_basis.z, tool._center)
	var under: Vector3 = plane.intersects_ray(tool._camera.project_ray_origin(mouse), tool._camera.project_ray_normal(mouse))
	var size := tool._camera.size
	for _i in 5:
		_button(mouse, MOUSE_BUTTON_WHEEL_UP, true)
	var under2: Vector3 = Plane(tool._camera.global_basis.z, tool._center).intersects_ray(
		tool._camera.project_ray_origin(mouse), tool._camera.project_ray_normal(mouse))
	_check(tool._camera.size < size * 0.7, "the wheel zooms in (%.2f to %.2f)" % [size, tool._camera.size])
	_check(under.distance_to(under2) < 0.01, "zoom keeps the point under the mouse (%.3f m off)" % under.distance_to(under2))

	# 4b. Shift + left-drag moves the view: the scene follows the mouse, and the selection stays.
	var keep := tool._selected
	var spot := tool._center
	var spot_px := tool._camera.unproject_position(spot)
	var on_arm := tool._ends_of(Vector2i(tool._targets.size() - 1, PoseTool.PART_NAMES.find("right forearm")))
	var start := tool._camera.unproject_position(on_arm[0]).lerp(tool._camera.unproject_position(on_arm[1]), 0.6)
	_check(tool._pick(start) != PoseTool.NONE, "(the Shift-drag starts on a body part)")
	_button(start, MOUSE_BUTTON_LEFT, true, true)
	for step in 10:
		_move(start + Vector2(12.0, 7.0) * (step + 1), Vector2(12.0, 7.0))
	_button(start + Vector2(120.0, 70.0), MOUSE_BUTTON_LEFT, false, true)
	var moved := tool._camera.unproject_position(spot) - spot_px
	_check(moved.distance_to(Vector2(120.0, 70.0)) < 1.0,
		"Shift + left-drag moves the view with the mouse (a point moved %s px for a 120,70 px drag)" % moved)
	_check(tool._selected == keep, "Shift + left-drag keeps the selection")
	_check(last.sk.get_bone_pose_rotation(last_bone).angle_to(last.frozen_rot[last_bone]) < 0.001,
		"Shift + left-drag on a body part does not pose it")

	# 4b2. W held: the view slides away over the ground (flat, as the camera faces); D: to the right; Ctrl+S: still.
	var c0 := tool._center
	var away := Vector3.UP.cross(Vector3(tool._camera.global_basis.x.x, 0.0, tool._camera.global_basis.x.z).normalized())
	_hold(KEY_W, true)
	await _frames(20)
	_hold(KEY_W, false)
	var moved_w := tool._center - c0
	_check(moved_w.length() > 0.5 and absf(moved_w.y) < 1e-4 and moved_w.normalized().dot(away) > 0.999,
		"W slides the view away over the ground (%.2f m)" % moved_w.length())
	var c1 := tool._center
	_hold(KEY_D, true)
	await _frames(20)
	_hold(KEY_D, false)
	var moved_d := tool._center - c1
	_check(moved_d.length() > 0.5 and moved_d.normalized().dot(tool._camera.global_basis.x) > 0.99,
		"D slides it to the right (%.2f m)" % moved_d.length())
	var c2 := tool._center
	var held_ctrl := InputEventKey.new()
	held_ctrl.keycode = KEY_CTRL
	held_ctrl.physical_keycode = KEY_CTRL
	held_ctrl.pressed = true
	Input.parse_input_event(held_ctrl)
	Input.flush_buffered_events()
	_hold(KEY_S, true)  # (S with Ctrl held, but not as Ctrl+S: that would save over the user's sketch)
	await _frames(10)
	_hold(KEY_S, false)
	held_ctrl.pressed = false
	Input.parse_input_event(held_ctrl)
	Input.flush_buffered_events()
	_check(tool._center.distance_to(c2) < 1e-4, "S with Ctrl held does not move the view")

	# 4c. Ctrl + left-drag twists a part: it turns about itself, its far end stays.
	var tw := PoseTool.PART_NAMES.find("left forearm")
	var tline := tool._ends_of(Vector2i(0, tw))
	var tgrab := tool._camera.unproject_position(tline[0]).lerp(tool._camera.unproject_position(tline[1]), 0.6)
	var tbone := first_bone_of(tool, 0, tw)
	var trot := tool._targets[0].sk.get_bone_pose_rotation(tbone)
	_button(tgrab, MOUSE_BUTTON_LEFT, true, false, true)
	for step in 10:
		_move(tgrab + Vector2(6.0 * (step + 1), 0.0), Vector2(6.0, 0.0))
	_button(tgrab + Vector2(60.0, 0.0), MOUSE_BUTTON_LEFT, false, false, true)
	var tline2 := tool._ends_of(Vector2i(0, tw))
	_check(tool._targets[0].sk.get_bone_pose_rotation(tbone).angle_to(trot) > deg_to_rad(10.0),
		"Ctrl + left-drag twists the part (%.0f°)" % rad_to_deg(tool._targets[0].sk.get_bone_pose_rotation(tbone).angle_to(trot)))
	_check(tline2[1].distance_to(tline[1]) < 0.01, "... and its far end stays put (%.3f m)" % tline2[1].distance_to(tline[1]))

	# 4d. Ctrl+S keeps the wanderer's arms, measured in his own terms.
	var w_target: PoseTool.Target = tool._targets[0]
	var m := tool.measure(w_target)
	var lw: Vector3 = m["left wrist"]
	var rw: Vector3 = m["right wrist"]
	_check(m.size() == 10 and lw.z > rw.z and lw.x < 0.0,
		"the wanderer's arms are measured (left wrist %s, right %s: left of the right, below the shoulders)" % [lw, rw])
	var kept: Dictionary[String, PackedByteArray] = {}  # (the user's own sketch, put back after)
	for path: String in [PoseTool.SKETCH_CFG, PoseTool.SKETCH_PNG]:
		if FileAccess.file_exists(path):
			kept[path] = FileAccess.get_file_as_bytes(path)
	_key_ctrl(KEY_S)
	await _frames(3)
	var cfg := ConfigFile.new()
	_check(cfg.load(PoseTool.SKETCH_CFG) == OK and cfg.has_section("wanderer measures")
		and cfg.has_section_key("wanderer", "clip"), "Ctrl+S keeps the wanderer's pose and measures")
	for path: String in [PoseTool.SKETCH_CFG, PoseTool.SKETCH_PNG]:
		if kept.has(path):
			FileAccess.open(path, FileAccess.WRITE).store_buffer(kept[path])
		elif FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# 5. P closes: bones back to the frozen frame, the game goes on, the enemies move again.
	var first: PoseTool.Target = tool._targets[1]
	var first_bone := first.bones[PoseTool.PART_NAMES.find("right forearm")]
	var frozen := first.frozen_rot[first_bone]
	var first_sk := first.sk
	_key(PoseTool.OPEN_KEY)
	_check(not tool.active and not paused, "P again: the tool shuts and the game goes on")
	_check(first_sk.get_bone_pose_rotation(first_bone).angle_to(frozen) < 0.001, "on close, the pose goes back to the frozen frame")
	_check(main._camera.is_current(), "on close, the game camera is back")
	await create_timer(0.5).timeout
	_check(first_sk.get_bone_pose_rotation(first_bone).angle_to(frozen) > 0.001, "after close, the enemy moves on")

	# 6. Mashing P: it opens and shuts cleanly every time, and never spawns.
	count = _enemies().size()
	for i in 9:
		_key(PoseTool.OPEN_KEY)
		await process_frame
	_check(tool.active and paused, "after 9 presses (odd), the tool is open")
	_key(PoseTool.OPEN_KEY)
	await _frames(2)
	_check(not tool.active and not paused, "after 10 presses (even), the tool is shut")
	_check(_enemies().size() == count, "mashing P spawns none")

	print("pose tool: %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _hold(code: Key, down: bool, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.ctrl_pressed = ctrl
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _key_ctrl(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.ctrl_pressed = true
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func first_bone_of(tool: PoseTool, t: int, part: int) -> int:
	return tool._targets[t].bones[part]
