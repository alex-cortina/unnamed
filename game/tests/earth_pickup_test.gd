extends SceneTree
## godot --path game --script res://tests/earth_pickup_test.gd -- --prison-square
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _key(main: Main, down: bool, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = RoomFlow.INTERACT_KEY
	event.pressed = down
	event.echo = echo
	event.device = DemoDriver.DEVICE
	main._unhandled_input(event)


func _right_click(main: Main) -> void:
	var event := InputEventAction.new()
	event.action = &"charge"
	event.pressed = true
	event.device = DemoDriver.DEVICE
	main._unhandled_input(event)


func _capture(suffix: String) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			await process_frame
			RenderingServer.force_draw()
			_check(root.get_texture().get_image().save_png(arg.trim_prefix("--capture-dir=") + "/" + suffix + ".png") == OK, "Capture failed")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_check(change_scene_to_file("res://main.tscn") == OK, "Scene load failed")
	await _frames(25)
	var main := current_scene as Main
	main.demo_input_only = true
	main.ignore_focus_loss = true
	var reward := main._rooms.earth_pickup
	_check(reward != null, "Earth reward missing")
	_check(not main._caster.rock_unlocked, "Rock Throw unlocked before pickup")
	main._wizard.position = Vector3.ZERO
	_key(main, true)
	_check(not paused, "Distant interaction opened menu")
	for _i in 8:
		_right_click(main)
	_check(main._caster.throw_t < 0.0 and main._caster._rock_buffer <= 0.0, "Locked spell buffered a throw")
	main._wizard.position = reward.crystal.global_position + Vector3(0, 0, 1.25)
	main._wizard.vel = Vector3.ZERO
	main._camera.start_at(main._wizard.position)
	await _frames(10)
	_check(reward._prompt.visible, "Nearby pickup prompt missing")
	print("EARTH_TEST: nearby prompt")
	await _capture("earth-crystal")
	_key(main, false)
	_key(main, true, true)
	_check(not paused, "Release or auto-repeat opened menu")
	InspectCamera.active = true
	_key(main, true)
	_check(not paused, "Pickup stole E from inspect camera")
	InspectCamera.active = false
	Input.action_press(&"move_up")
	_key(main, true)
	_check(paused and reward.state == EarthSpellPickup.State.CHOOSING, "Nearby E did not open menu")
	print("EARTH_TEST: menu opened")
	var position_before := main._wizard.position
	var time_before := main._time
	for _i in 6:
		_key(main, true)
		_right_click(main)
	await _frames(10)
	_check(main._wizard.position.is_equal_approx(position_before) and main._time == time_before, "Game continued while choosing spell")
	_check(not main._caster.rock_unlocked, "Opening menu unlocked the spell")
	Input.action_release(&"move_up")
	await _capture("earth-spell-menu")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	reward._input(escape)
	_check(not paused and reward.crystal.visible and reward.state == EarthSpellPickup.State.AVAILABLE, "Cancel consumed crystal or left game paused")
	_key(main, true)
	await _frames(3)
	# Real UI click: press alone must not equip; release on the card selects it.
	var click := InputEventMouseButton.new()
	click.device = DemoDriver.DEVICE
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = reward._choice.get_global_rect().get_center()
	click.global_position = click.position
	click.pressed = true
	Input.parse_input_event(click)
	await _frames(2)
	_check(not main._caster.rock_unlocked, "Mouse down selected too early")
	click.pressed = false
	Input.parse_input_event(click)
	await _frames(3)
	_check(main._caster.rock_unlocked and not paused, "Choice button did not equip Rock Throw")
	_check(not reward.crystal.visible and reward.state == EarthSpellPickup.State.CLAIMED, "Crystal not consumed")
	_check(main._caster.throw_t < 0.0, "Menu click cast a spell")
	for _i in 8:
		_key(main, true)
		reward.choose_rock_throw()
	_check(not paused and reward.state == EarthSpellPickup.State.CLAIMED, "Claimed reward reopened")
	# The reward now sits in a cell: test projectile flight in the open yard,
	# rather than counting a rock after it has already struck a nearby wall.
	main._wizard.position = Vector3.ZERO
	main._wizard.vel = Vector3.ZERO
	main._camera.start_at(Vector3.ZERO)
	await _frames(5)
	main._mouse = main._camera.unproject_position(Vector3(0, 0, -4))
	await _frames(3)
	_right_click(main)
	_check(main._caster._rock_pending or main._caster.throw_t >= 0.0, "Right-click did not start Rock Throw's windup")
	await create_timer(0.20).timeout
	var active_rocks := 0
	for rock in main._rocks._rocks:
		if rock.active:
			active_rocks += 1
	_check(active_rocks > 0, "Equipped spell produced no projectile")
	_check(reload_current_scene() == OK, "Reload failed")
	await _frames(20)
	main = current_scene as Main
	_check(not main._caster.rock_unlocked and main._rooms.earth_pickup.crystal.visible and not paused, "Fresh prison run did not reset reward")
	print("EARTH_PICKUP: %s (range, echo/release, inspect key, pause, cancel, real UI click, one-time claim, cast, reset)" % ("PASS" if _failures == 0 else "FAIL"))
	paused = false
	quit(0 if _failures == 0 else 1)
