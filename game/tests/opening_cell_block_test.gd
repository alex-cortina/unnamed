extends SceneTree
## godot --path game --script res://tests/opening_cell_block_test.gd -- --cell-block
## Optional --capture-dir=C:/absolute/folder saves spawn and hall views.

const SPAWN := Vector3(-5.35, 0.0, -4.25)
const ACTIONS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right"]

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(message)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _release_movement() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func _key(down: bool, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.device = DemoDriver.DEVICE
	event.keycode = KEY_L
	event.pressed = down
	event.echo = echo
	(current_scene as Main)._unhandled_input(event)


func _action(main: Main, action: StringName) -> void:
	var event := InputEventAction.new()
	event.device = DemoDriver.DEVICE
	event.action = action
	event.pressed = true
	main._unhandled_input(event)
	event.pressed = false
	main._unhandled_input(event)


func _walk(main: Main, actions: Array[StringName], steps: int) -> void:
	# Run the actual input-driven controller at fixed steps so a hidden or slow
	# rendering window cannot change how far the player moves in this test.
	for action in actions:
		Input.action_press(action)
	for i in steps:
		main._wizard.tick(0.05, float(i) * 0.05, main._camera.aim_point)
	_release_movement()
	main._wizard.vel = Vector3.ZERO


func _clear_point(stage: Stage, point: Vector3) -> bool:
	var flat := Vector2(point.x, point.z)
	if not stage.movement_bounds().grow(-Wizard.RADIUS + 0.002).has_point(flat):
		return false
	for box in stage.obstacles:
		var nearest := Vector2(clampf(flat.x, box.position.x, box.end.x), clampf(flat.y, box.position.y, box.end.y))
		if flat.distance_to(nearest) < Wizard.RADIUS - 0.002:
			return false
	return true


func _test_sweeps(stage: Stage) -> void:
	# Exercise every reachable obstacle from both axes. The end point deliberately
	# lies beyond it: checking only final overlaps would miss this tunnelling case.
	var tested := 0
	for box in stage.obstacles:
		var middle := box.get_center()
		for axis in 2:
			for side: float in [-1.0, 1.0]:
				var direction := Vector3(side, 0, 0) if axis == 0 else Vector3(0, 0, side)
				var width := box.size.x if axis == 0 else box.size.y
				var distance := width * 0.5 + Wizard.RADIUS + 0.10
				var center := Vector3(middle.x, 0, middle.y)
				var start := center + direction * distance
				if not _clear_point(stage, start):
					continue
				var target := center - direction * distance
				var result := stage.constrain_player(start, target)
				_check((result - center).dot(direction) >= width * 0.5 + Wizard.RADIUS - 0.025, "Long movement crossed obstacle %s from %s" % [box, start])
				_check(_clear_point(stage, result), "Obstacle sweep left the player inside geometry")
				tested += 1
	_check(tested >= 8, "Not enough obstacle faces were reachable for collision checks")
	print("CELL_BLOCK_TEST: checked %d obstacle faces" % tested)
	for target: Vector3 in [Vector3(100, 0, 0), Vector3(-100, 0, 0), Vector3(0, 0, 100), Vector3(0, 0, -100)]:
		var bounded := stage.constrain_player(Vector3.ZERO, target)
		_check(_clear_point(stage, bounded), "A long movement escaped the floor or ended in a wall")
	_check(stage.contains_projectile(Vector3.ZERO, 0.1), "Hall center rejected projectiles")
	_check(not stage.contains_projectile(Vector3(30, 0, 30), 0.1), "Projectiles can escape the level bounds")


func _capture(name: String) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			await process_frame
			RenderingServer.force_draw()
			var path := arg.trim_prefix("--capture-dir=") + "/" + name + ".png"
			_check(root.get_texture().get_image().save_png(path) == OK, "Screenshot failed: " + path)


func _check_stage(main: Main, expected: InspectCamera.StageKind) -> void:
	match expected:
		InspectCamera.StageKind.PRISON:
			_check(main._stage is Blockout, "Original prison no longer loads")
		InspectCamera.StageKind.DESERT:
			_check(main._stage is Desert, "Desert no longer loads")
		InspectCamera.StageKind.CLOISTER:
			_check(main._stage is Cloister, "Cloister no longer loads")
		InspectCamera.StageKind.SQUARE_PRISON:
			_check(main._stage is LowPolyPrison, "Square prison no longer loads")
		InspectCamera.StageKind.CELL_BLOCK:
			_check(main._stage is OpeningCellBlock, "Opening cell block missing from stage cycle")
		InspectCamera.StageKind.GATE_HALL:
			_check(main._stage is LowPolyPrison and (main._stage as LowPolyPrison).gate_hall, "Gate hall missing from stage cycle")
	if main._stage is LowPolyPrison and not (main._stage as LowPolyPrison).gate_hall:
		_check(main._earth_pickup != null and not main._caster.rock_unlocked, "Square prison lost its Earth crystal reward")
	else:
		_check(main._earth_pickup == null and main._caster.rock_unlocked, "Earth crystal rules leaked into another stage")


func _run() -> void:
	_check(change_scene_to_file("res://main.tscn") == OK, "Main scene failed to load")
	await _frames(30)
	var main := current_scene as Main
	main.demo_input_only = true
	main.ignore_focus_loss = true
	if not main._stage is OpeningCellBlock:
		_check(false, "Run this test with --cell-block; opening scene was not selected")
		quit(1)
		return
	var stage := main._stage as OpeningCellBlock
	_check(main._wizard.position.is_equal_approx(SPAWN), "Player did not start inside the open cell")
	_check(_clear_point(stage, SPAWN), "Starting position intersects the room or furniture")
	_check_stage(main, InspectCamera.StageKind.CELL_BLOCK)
	var player_screen := main._camera.unproject_position(SPAWN + Vector3(0, 0.9, 0))
	_check(main._camera.get_viewport().get_visible_rect().has_point(player_screen), "Starting player is outside the game camera")
	await create_timer(0.4).timeout
	player_screen = main._camera.unproject_position(main._wizard.position + Vector3(0, 0.9, 0))
	print("CELL_BLOCK_TEST: spawn player projects to %s in viewport %s" % [player_screen, main._camera.get_viewport().get_visible_rect()])
	await _capture("opening-cell-block-spawn")
	if "--capture-only" in OS.get_cmdline_user_args():
		main._wizard.position = Vector3.ZERO
		main._wizard.vel = Vector3.ZERO
		main._camera.aim_point = Vector3(0, 0, -1)
		await _frames(18)
		stage.tick(1.0, 1.0)
		await _capture("opening-cell-block-hall")
		print("OPENING_CELL_BLOCK_CAPTURE: %s" % ("PASS" if _failures == 0 else "FAIL"))
		quit(0 if _failures == 0 else 1)
		return
	# Freeze only the main update; the test calls the real controller directly.
	main.set_process(false)
	_check(not stage._cell_fronts.is_empty(), "Cell fronts were not marked for player visibility")
	_check(stage._front_fade > 0.8, "Cell fronts hide the starting prisoner")
	_walk(main, [&"move_down", &"move_left"], 20)
	_check(main._wizard.position.z > -2.0, "Cannot walk out of the starting cell through the open gate")
	_check(absf(main._wizard.position.x - SPAWN.x) < 0.12, "Starting-cell passage pushed the player sideways")
	stage.tick(0.25, 1.0)
	_check(is_zero_approx(stage._front_fade), "Cell fronts did not become solid after entering the hall")
	_walk(main, [&"move_up", &"move_right"], 23)
	_check(main._wizard.position.z < -4.5, "Cannot return through the open gate")
	_check(_clear_point(stage, main._wizard.position), "Walking through the gate ended in collision")
	stage.tick(0.25, 1.25)
	_check(stage._front_fade > 0.8, "Returning to the cell did not reveal the player")
	main._wizard.position = Vector3(-5.15, 0, -4.6)
	main._wizard.vel = Vector3.ZERO
	_action(main, &"dash")
	_walk(main, [&"move_down", &"move_left"], 8)
	_check(main._wizard.position.z > -2.8, "Dodge could not pass through the open cell gate")
	_test_sweeps(stage)
	_check(stage._flames.size() > 0, "No animated flames were found in the imported scene")
	_check(stage._sparks.size() > 0, "No animated torch embers were created")
	if not stage._flames.is_empty():
		stage.tick(0.05, 1.0)
		var flame_before := stage._flames[0].scale
		var spark_before := stage._sparks[0].position if not stage._sparks.is_empty() else Vector3.ZERO
		stage.tick(0.05, 1.17)
		_check(not stage._flames[0].scale.is_equal_approx(flame_before), "Flames are static")
		if not stage._sparks.is_empty():
			_check(not stage._sparks[0].position.is_equal_approx(spark_before), "Embers are static")
	main._wizard.position = Vector3(0, 0, 1.0)
	main._wizard.vel = Vector3.ZERO
	main._camera.aim_point = main._wizard.position + Vector3(0, 0, -1)
	main._camera.start_at(main._wizard.position)
	main._camera.tick(0.05, 1.2, main._wizard.position)
	stage.tick(0.4, 1.2)
	await _capture("opening-cell-block-hall")
	main.set_process(true)
	var expected := InspectCamera.StageKind.CELL_BLOCK
	for _cycle in 6:
		main = current_scene as Main
		main.ignore_focus_loss = true
		main.demo_input_only = true
		var scene_id := main.get_instance_id()
		_key(false)
		_key(true, true)
		await _frames(2)
		_check(current_scene.get_instance_id() == scene_id, "L release or key repeat reloaded the scene")
		# Switch while moving and after repeated combat input, as in the dev workflow.
		Input.action_press(&"move_right")
		for _i in 3:
			_action(main, &"swing")
			_action(main, &"charge")
		_action(main, &"dash")
		expected = InspectCamera.next_stage(expected)
		_key(true)
		await _frames(18)
		_release_movement()
		main = current_scene as Main
		_check(main.get_instance_id() != scene_id, "L failed to switch levels")
		_check(InspectCamera.current_stage() == expected, "Level sequence changed unexpectedly")
		_check_stage(main, expected)
		_check(not paused, "Level switch left the game paused")
	_check(expected == InspectCamera.StageKind.CELL_BLOCK, "Six switches did not return to the opening cell block")
	print("OPENING_CELL_BLOCK: %s (%d checks: walk, return, dodge, geometry, flames, six-level cycle)" % ["PASS" if _failures == 0 else "FAIL", _checks])
	_release_movement()
	quit(0 if _failures == 0 else 1)
