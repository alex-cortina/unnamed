extends SceneTree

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


func _capture(filename: String) -> void:
	await _frames(3)
	RenderingServer.force_draw()
	_check(root.get_texture().get_image().save_png("res://../art/low-poly-prison/" + filename + ".png") == OK, "Could not save capture")


func _click(main: Main, point: Vector2, pressed: bool = true) -> void:
	var event := InputEventMouseButton.new()
	event.device = DemoDriver.DEVICE
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = pressed
	main._unhandled_input(event)


func _setup() -> Main:
	var main := current_scene as Main
	main.ignore_focus_loss = true
	main.demo_input_only = true
	return main


func _overview(main: Main, filename: String) -> void:
	main.set_process(false)
	main._camera.start_at(Vector3.ZERO)
	main._camera.aim_point = Vector3.ZERO
	main._camera.tick(0.05, 0.0, Vector3.ZERO)
	main._camera.set_orthogonal(24, CameraRig.NEAR, CameraRig.FAR)
	await _capture(filename)
	main.set_process(true)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	if "--gate-hall-blockout" in OS.get_cmdline_user_args():
		_check(change_scene_to_file("res://main.tscn") == OK, "Blockout load failed")
		await _frames(25)
		await _overview(_setup(), "gate-hall-blockout")
		quit(_failures)
		return
	PrisonRun.begin()
	InspectCamera.stage_kind = InspectCamera.StageKind.SQUARE_PRISON
	InspectCamera.stage_chosen = true
	_check(change_scene_to_file("res://main.tscn") == OK, "Level 1 load failed")
	await _frames(25)
	var main := _setup()
	var stage := main._stage as LowPolyPrison
	_check(stage != null and not stage.gate_hall, "Wrong starting room")
	_check(main._wizard.position.distance_to(Vector3(2.25, 0, 10.75)) < 0.01, "Wrong cell spawn")
	var pickup := main._earth_pickup
	_check(pickup != null and pickup.in_reach(), "Crystal should be just in front of spawn")
	_check(pickup.crystal.position.is_equal_approx(Vector3(2.25, 0, 9.05)), "Wrong crystal location")
	await _capture("level-1-start")
	_check(pickup.try_interact(), "Crystal could not be picked up")
	_check(paused, "Reward did not pause")
	main._transition_prison(InspectCamera.StageKind.GATE_HALL)
	_check(not main._transitioning, "Door activated through reward menu")
	pickup.choose_rock_throw()
	_check(not paused and main._caster.rock_unlocked, "Spell choice failed")
	main._wizard.health = 67.0
	main._wizard.position = Vector3(-5.5, 0, 0)
	main._camera.start_at(main._wizard.position)
	await _frames(12)
	var gate_point := main._camera.unproject_position(stage.to_global(Vector3(0, 1.4, -7.29)))
	_check(main._gate_target(gate_point) == InspectCamera.StageKind.GATE_HALL, "Gate click missed gate")
	_check(main._gate_target(main._camera.unproject_position(stage.to_global(Vector3(3, 1.4, -7.29)))) == -1, "Wall treated as gate")
	InspectCamera.active = true
	_check(main._gate_target(gate_point) == -1, "Gate active while inspecting")
	InspectCamera.active = false
	main._wizard.health = 0.0
	_check(main._gate_target(gate_point) == -1, "Dead player can use gate")
	main._wizard.health = 67.0
	_click(main, gate_point, false)
	_check(not main._transitioning, "Release-only click transitioned")
	Input.action_press(&"move_up")
	for _i in 8:
		_click(main, gate_point)
	_check(main._transitioning and main._wizard.vel.is_zero_approx(), "Repeated clicks did not begin one transition")
	Input.action_release(&"move_up")
	await _frames(30)
	main = _setup()
	stage = main._stage as LowPolyPrison
	_check(stage.gate_hall, "Gate did not enter Level 2")
	_check(main._caster.rock_unlocked and is_equal_approx(main._wizard.health, 67.0), "Door lost learned spell or health")
	_check(main._earth_pickup == null, "Level 2 spawned a duplicate crystal")
	_check(main._wizard.position.distance_to(Vector3(4.0, 0, 0)) < 0.01, "Level 2 entry spawn incorrect")
	await _capture("level-2-entry")
	_check(stage._flames.size() == 18 and stage._sparks.size() == 24, "Hall torches missing")
	for direction: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var limit := stage.constrain_player(Vector3.ZERO, direction * 100.0)
		_check(absf(limit.x) <= 6.91 and absf(limit.z) <= 6.91, "Long dodge crossed the hall boundary")
	_check(not stage.contains_projectile(Vector3(0, 0, 10), 0.1), "Hall retained removed exterior cell floor")
	await _overview(main, "level-2-gate-hall")
	main._camera.start_at(main._wizard.position)
	await _frames(12)
	gate_point = main._camera.unproject_position(stage.to_global(Vector3(0, 1.4, 7.29)))
	_check(main._gate_target(gate_point) == InspectCamera.StageKind.SQUARE_PRISON, "Return gate not clickable")
	_click(main, gate_point)
	await _frames(30)
	main = _setup()
	_check(not (main._stage as LowPolyPrison).gate_hall, "Return did not restore Level 1")
	_check(main._earth_pickup == null and main._caster.rock_unlocked, "Claimed crystal respawned on return")
	_check(is_equal_approx(main._wizard.health, 67.0), "Return healed player")
	_check(main._wizard.position.distance_to(Vector3(-5.5, 0, 0)) < 0.01, "Return did not spawn beside arrival gate")
	PrisonRun.begin()
	_check(reload_current_scene() == OK, "New run reload failed")
	await _frames(20)
	main = _setup()
	_check(main._earth_pickup != null and not main._caster.rock_unlocked and is_equal_approx(main._wizard.health, 100.0), "New run kept previous rewards/damage")
	main._transition_prison(InspectCamera.StageKind.GATE_HALL)
	await _frames(20)
	main = _setup()
	_check(not main._caster.rock_unlocked, "Skipping crystal granted Rock Throw")
	main._transition_prison(InspectCamera.StageKind.SQUARE_PRISON)
	await _frames(20)
	main = _setup()
	_check(main._earth_pickup != null and main._earth_pickup.crystal.visible, "Unclaimed crystal disappeared after returning")
	print("PRISON_PROGRESSION: %s (%d checks)" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(0 if _failures == 0 else 1)
