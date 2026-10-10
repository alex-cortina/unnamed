extends SceneTree
## The pose tool (key P): it freezes every enemy on screen (the Bloomrot and the Shackled), never spawns one, lets
## each be posed, and puts them back on close. Run: Godot --headless --path game --script res://tests/pose_tool_test.gd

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

	# 1. No enemy on screen: nothing spawns, the game goes on, a note says so.
	_key(KEY_P)
	await _frames(3)
	_check(_enemies().is_empty(), "no enemy: P spawns none (enemies: %d)" % _enemies().size())
	_check(not tool.active and not paused, "no enemy: the tool stays shut, the game is not paused")
	_check(tool._toast.visible and tool._toast.text.contains("no enemy"), "no enemy: the note shows")
	await create_timer(PoseTool.TOAST_TIME + 0.3).timeout
	_check(not tool._toast.visible, "no enemy: the note goes after %.1f s" % PoseTool.TOAST_TIME)

	# 2. A Bloomrot and a Shackled on screen, and one far off screen.
	main._spawn_zombie()
	main._spawn_shackled()
	var far := Zombie.new()
	far.target = main._wizard
	main._world.add_child(far)
	far.position = main._wizard.position + Vector3(300.0, 0.0, 300.0)
	await create_timer(0.6).timeout
	var count := _enemies().size()
	_key(KEY_P)
	await _frames(2)
	_check(tool.active and paused, "P with enemies: the tool opens and the game pauses")
	_check(tool._camera.is_current() and not main._camera.is_current(), "P with enemies: the tool's camera takes over")
	_check(_enemies().size() == count, "P with enemies: no new enemy (%d before, %d after)" % [count, _enemies().size()])
	var labels: Array[String] = []
	for t in tool._targets:
		labels.append(t.label)
	_check(tool._targets.size() == 2 and labels.has("Bloomrot") and labels.has("Shackled"),
		"both on-screen enemies are frozen, the far one is not: %s" % [labels])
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

	# 5. P closes: bones back to the frozen frame, the game goes on, the enemies move again.
	var first: PoseTool.Target = tool._targets[0]
	var first_bone := first.bones[PoseTool.PART_NAMES.find("right forearm")]
	var frozen := first.frozen_rot[first_bone]
	var first_sk := first.sk
	_key(KEY_P)
	_check(not tool.active and not paused, "P again: the tool shuts and the game goes on")
	_check(first_sk.get_bone_pose_rotation(first_bone).angle_to(frozen) < 0.001, "on close, the pose goes back to the frozen frame")
	_check(main._camera.is_current(), "on close, the game camera is back")
	await create_timer(0.5).timeout
	_check(first_sk.get_bone_pose_rotation(first_bone).angle_to(frozen) > 0.001, "after close, the enemy moves on")

	# 6. Mashing P: it opens and shuts cleanly every time, and never spawns.
	count = _enemies().size()
	for i in 9:
		_key(KEY_P)
		await process_frame
	_check(tool.active and paused, "after 9 presses (odd), the tool is open")
	_key(KEY_P)
	await _frames(2)
	_check(not tool.active and not paused, "after 10 presses (even), the tool is shut")
	_check(_enemies().size() == count, "mashing P spawns none")

	print("pose tool: %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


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
