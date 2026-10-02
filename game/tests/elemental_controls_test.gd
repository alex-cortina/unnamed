extends SceneTree

var _main: Main
var _enemy: Zombie
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(message)

func _input_action(action: StringName, down: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	event.device = DemoDriver.DEVICE
	_main._unhandled_input(event)

func _step(count: int) -> void:
	for _i in count:
		_main._mouse = _main._camera.unproject_position(_enemy.position)
		_main._process(1.0 / 60.0)
		_enemy._check_sword()
		await process_frame

func _capture(filename: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	RenderingServer.force_draw()
	_check(root.get_texture().get_image().save_png("res://../art/low-poly-prison/" + filename + ".png") == OK, "Capture failed")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	PrisonRun.begin()
	PrisonRun.room_number = 2
	PrisonRun.rock_unlocked = true
	StageSelect.kind = StageSelect.Kind.GATE_HALL
	StageSelect.chosen = true
	_check(change_scene_to_file("res://main.tscn") == OK, "Scene failed")
	for _i in 4: await process_frame
	_main = current_scene as Main
	_main.ignore_focus_loss = true
	_main.demo_input_only = true
	_main.set_process(false)
	_main._rooms.encounter.set_process(false)
	for node in get_nodes_in_group(&"enemies"): node.free()
	_enemy = Zombie.new()
	_enemy.target = _main._wizard
	_enemy.arena = _main._stage as LowPolyPrison
	_enemy.position = Vector3(0, 0, -3)
	_enemy.health = 10000.0
	_main._world.add_child(_enemy)
	_enemy._state = Zombie.State.RUN
	_enemy._play("run")
	_enemy._anim.advance(0.0)
	_enemy.set_process(false)
	var wizard := _main._wizard
	wizard.position = Vector3.ZERO
	wizard.yaw = PI
	wizard.max_mana = 1000.0
	wizard.mana = 1000.0
	_main._camera.start_at(Vector3.ZERO)
	_main._abilities.equip(&"fire", &"spell")
	_input_action(&"charge", true)
	await _step(100)
	_check(_main._caster.charging and _main._caster.charge > 0.99 and wizard.mana < 990.0, "Real hold did not charge/use mana")
	_capture("element-fireball-charge")
	var hp := _enemy.health
	_input_action(&"charge", false)
	await _step(90)
	_check(_enemy.health < hp and _enemy.burn_left > 0.0, "Released fireball did not damage target")
	_check(not _main._caster.charging and not _main._caster._pending, "Released fireball stayed in hand")
	_input_action(&"charge", true)
	_input_action(&"charge", false)
	for _i in 10: _input_action(&"charge", true)
	_check(not _main._caster.charging and _main._caster._pending, "Mashing bypassed pending throw")
	await _step(90)
	_input_action(&"charge", true)
	_main._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	# Test uses ignored focus loss for automation: exercise the actual cancellation explicitly.
	_main._caster.cancel_charge()
	_check(not _main._caster.charging, "Charge cancellation failed")
	_main._abilities.equip(&"fire", &"weapon")
	wizard.position = Vector3.ZERO
	wizard.yaw = PI
	_enemy.position = Vector3(0, 0, -1.7)
	_enemy.burn_left = 0.0
	hp = _enemy.health
	_input_action(&"swing", true)
	await _step(28)
	_capture("element-flame-blade")
	await _step(72)
	_check(_enemy.health < hp and _enemy.burn_left > 0.0, "Actual sword strike did not apply enchant")
	_main._abilities.equip(&"fire", &"dash")
	wizard.position = Vector3.ZERO
	wizard.yaw = PI
	_enemy.position = Vector3(0, 0, -1.7)
	hp = _enemy.health
	var mana := wizard.mana
	_input_action(&"dash", true)
	await _step(6)
	_capture("element-flame-dash")
	await _step(14)
	_check((_enemy.burn_left > 0.0 or _enemy.health < hp) and wizard.mana >= mana,
		"Actual dash input did not set on fire, or cost mana (dashes are free)")
	_check(not _main._abilities._dash_active, "Dash effect did not stop")
	# A single target may only take one dash contact hit.
	_check(hp - _enemy.health < 50.0, "Dash hit the same target every frame")
	for node in get_nodes_in_group(&"enemies"): node.free()
	wizard.position = Vector3(0, 0, 2.5)
	for i in ElementCatalog.ELEMENTS.size():
		var gem := EarthCrystal.new()
		gem.element = ElementCatalog.ELEMENTS[i]
		gem.position = Vector3((float(i) - 2.5) * 1.3, 0, 0)
		_main._world.add_child(gem)
	_main._camera.start_at(Vector3.ZERO)
	_main._camera.tick(0.01, 0.0, Vector3.ZERO)
	_main._camera.set_orthogonal(14.0, CameraRig.NEAR, CameraRig.FAR)
	for _i in 3: await process_frame
	_capture("element-crystal-family")
	print("ELEMENTAL_CONTROLS: %s (%d checks)" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(0 if _failures == 0 else 1)
