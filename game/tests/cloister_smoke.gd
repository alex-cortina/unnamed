extends SceneTree
## Run: godot --path game --script res://tests/cloister_smoke.gd -- --cloister
## Optional: --capture=C:/absolute/path.png (requires a real renderer).

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _key(pressed: bool, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.device = DemoDriver.DEVICE
	event.keycode = KEY_L
	event.pressed = pressed
	event.echo = echo
	(current_scene as Main)._unhandled_input(event)


func _action(action: StringName) -> void:
	var event := InputEventAction.new()
	event.device = DemoDriver.DEVICE
	event.action = action
	event.pressed = true
	(current_scene as Main)._unhandled_input(event)
	event.pressed = false
	(current_scene as Main)._unhandled_input(event)


func _run() -> void:
	var expected := InspectCamera.current_stage()
	_check(change_scene_to_file("res://main.tscn") == OK, "Main scene failed to load")
	await _frames(30)
	var main := current_scene as Main
	main.ignore_focus_loss = true
	main.demo_input_only = true
	_check(main._stage is Cloister if expected == InspectCamera.StageKind.CLOISTER else not main._stage is Cloister, "Launch stage mismatch")
	if main._stage is Cloister:
		var stage := main._stage as Cloister
		_check(stage._flames.size() == 15, "Expected 15 animated flames")
		_check(stage._sparks.size() == 24, "Expected 24 animated embers")
		_check(stage.obstacles.size() == 17, "Expected props and room boundaries")
		var rotation_before := stage._flames[0].rotation.y
		await _frames(6)
		_check(stage._flames[0].rotation.y != rotation_before, "Flames did not animate")
		for direction: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var point := Vector3.ZERO
			for _step in 80:
				point = main._wizard._resolve_collisions(point + direction * 0.3)
			_check(point.x >= -6.901 and point.x <= 7.351 and point.z >= -5.451 and point.z <= 6.101, "Movement escaped the room boundary")

	if main._stage is LowPolyPrison:
		var prison := main._stage as LowPolyPrison
		_check(prison._flames.size() == 15, "Expected five torches with fifteen flame meshes")
		_check(prison._sparks.size() == 20, "Expected twenty embers")
		_check(main._wizard.position.is_equal_approx(Vector3(2.25, 0, 10.75)), "Player did not start in the exterior cell")
		_check(not main._camera.limit_to_yard, "Camera is still confined to the courtyard")
		var scale_before := prison._flames[0].scale.y
		await _frames(6)
		_check(prison._flames[0].scale.y != scale_before, "Prison flames did not animate")
		var blocked := prison.constrain_player(Vector3(0, 0, 6.9), Vector3(0, 0, 8.3))
		_check(blocked.z <= 6.901, "Dodge crossed the courtyard wall beside the gate")
		blocked = prison.constrain_player(Vector3(2.25, 0, 11.85), Vector3(2.25, 0, 14))
		_check(blocked.z <= 11.851, "Player escaped the cell's back wall")
		_check(prison.obstacles[0].is_equal_approx(Rect2(3.70, 5.05, 1.35, 1.50)), "Prison prop rotation changed")
		main._rocks.throw(Vector3(2.25, 1.0, 10.75), Vector3.FORWARD)
		main._rocks.tick(0.04)
		_check(main._rocks._rocks[0].active, "Rock incorrectly burst outside old courtyard bounds")
		Input.action_press(&"move_up")
		Input.action_press(&"move_right")
		await create_timer(1.25).timeout
		Input.action_release(&"move_up")
		Input.action_release(&"move_right")
		_check(main._wizard.position.z < 6.4, "Cannot walk from exterior cell through the selected gate")
		Input.action_press(&"move_down")
		Input.action_press(&"move_left")
		await create_timer(1.0).timeout
		Input.action_release(&"move_down")
		Input.action_release(&"move_left")
		_check(main._wizard.position.z > 8.7, "Cannot return through the gate into the cell")
		main._wizard.position = Vector3(2.25, 0, 8.8)
		main._wizard.vel = Vector3.ZERO
		Input.action_press(&"move_up")
		Input.action_press(&"move_right")
		await _frames(4)
		_action(&"dash")
		await create_timer(0.4).timeout
		Input.action_release(&"move_up")
		Input.action_release(&"move_right")
		_check(main._wizard.position.z < 6.5, "Dodge cannot pass through the gate")
		main._wizard.position = main._stage.player_spawn()
		main._wizard.vel = Vector3.ZERO
		main._camera.start_at(main._wizard.position)
		await _frames(8)

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			await RenderingServer.frame_post_draw
			var target := arg.trim_prefix("--capture=")
			_check(root.get_texture().get_image().save_png(target) == OK, "Screenshot failed")
	if "--capture-only" in OS.get_cmdline_user_args():
		print("CLOISTER_CAPTURE: %s" % ("PASS" if _failures == 0 else "FAIL"))
		quit(_failures)
		return
	for _cycle in 8:
		main = current_scene as Main
		main.ignore_focus_loss = true
		main.demo_input_only = true
		var scene_id := main.get_instance_id()
		_key(false)
		_key(true, true)
		await _frames(2)
		_check(current_scene.get_instance_id() == scene_id, "Release or key repeat reloaded scene")
		Input.action_press(&"move_right")
		var before := main._wizard.position
		await _frames(12)
		_check(main._wizard.position.distance_to(before) > 0.01, "Movement failed")
		_action(&"swing")
		_action(&"charge")
		_action(&"dash")
		await _frames(3)
		expected = InspectCamera.next_stage(expected)
		_key(true)
		await _frames(12)
		main = current_scene as Main
		_check(main.get_instance_id() != scene_id, "L did not load another scene")
		_check(InspectCamera.current_stage() == expected, "Stage cycle mismatch")
		match expected:
			InspectCamera.StageKind.SQUARE_PRISON:
				_check(main._stage is LowPolyPrison, "Square prison missing from cycle")
			InspectCamera.StageKind.CLOISTER:
				_check(main._stage is Cloister, "Cloister missing from cycle")
			InspectCamera.StageKind.DESERT:
				_check(main._stage is Desert, "Desert missing from cycle")
			InspectCamera.StageKind.PRISON:
				_check(main._stage is Blockout, "Prison blockout selection lost")
		Input.action_release(&"move_right")
		_key(false)
		await _frames(5)
	print("CLOISTER_SMOKE: %s (eight switches, release/repeat, movement, combat, animation)" % ("PASS" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)
