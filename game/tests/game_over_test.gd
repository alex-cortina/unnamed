extends SceneTree

var _checks := 0
var _failures := 0
var _scene_changes := 0

func _initialize() -> void:
	scene_changed.connect(func() -> void: _scene_changes += 1)
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(message)

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	Input.parse_input_event(event)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	for room: int in [1, 4, 7]:
		PrisonRun.begin()
		PrisonRun.room_number = room
		PrisonRun.rock_unlocked = room > 1
		PrisonRun.combat_music_position = 15.0
		StageSelect.kind = StageSelect.Kind.SQUARE_PRISON if room == 1 else StageSelect.Kind.GATE_HALL
		StageSelect.chosen = true
		_check(change_scene_to_file("res://main.tscn") == OK, "Room load failed")
		await _frames(4)
		var main := current_scene as Main
		main.ignore_focus_loss = true
		main.demo_input_only = true
		if room > 1:
			main._wizard.health = 100000.0
			await create_timer(2.1).timeout
		main._wizard.health = 20.0
		main._wizard.take_damage(19.0)
		_check(main._game_over == null and not paused, "Nonlethal damage ended run")
		Input.action_press(&"move_up")
		Input.action_press(&"dash")
		main._wizard.request_swing()
		main._caster.charging = true
		main._wizard.vel = Vector3.ONE
		main._wizard.take_damage(33.0)
		var screen := main._game_over
		_check(screen != null and paused, "Lethal damage did not pause/show screen")
		if screen == null:
			quit(1)
			return
		_check(screen.room_number == room and not screen._restart.disabled, "Wrong room or disabled restart")
		_check(not main._rooms.encounter._music.playing and main._wizard.vel.is_zero_approx() and not main._caster.charging, "Death did not stop music/movement/cast")
		_check(not Input.is_action_pressed(&"move_up") and not Input.is_action_pressed(&"dash"), "Held inputs survived death")
		var time_before := main._time
		var enemy: Zombie = null  # (a zombie: since 2026-10-09 a room's first enemy can be a Shackled)
		for node in get_nodes_in_group(&"enemies"):
			if node is Zombie:
				enemy = node as Zombie
				break
		var enemy_at := enemy.position
		var spawn_left := enemy._spawn_left
		for _i in 8:
			main._wizard.take_damage(33.0)
			main._show_game_over()
			var key := InputEventKey.new()
			key.keycode = KEY_3
			key.pressed = true
			key.device = DemoDriver.DEVICE
			main._unhandled_input(key)
			var swing := InputEventAction.new()
			swing.action = &"swing"
			swing.pressed = true
			swing.device = DemoDriver.DEVICE
			main._unhandled_input(swing)
		await _frames(8)
		_check(main._game_over == screen and main._wizard.health == 0.0, "Repeated death/input revived or duplicated UI")
		_check(main._time == time_before and enemy.position == enemy_at and enemy._spawn_left == spawn_left, "Gameplay advanced behind Game Over")
		_check(screen._restart.get_global_rect().size.y >= 56.0, "Restart hit target too small")
		if room == 4 and "--capture" in OS.get_cmdline_user_args():
			RenderingServer.force_draw()
			_check(root.get_texture().get_image().save_png("res://../art/low-poly-prison/game-over.png") == OK, "Capture failed")
		var before_changes := _scene_changes
		var point := screen._restart.get_global_rect().get_center()
		_mouse(point, true)
		await _frames(1)
		_check(not screen._requested, "Restart fired before mouse release")
		_mouse(point, false)
		await _frames(1)
		_check(screen._requested if is_instance_valid(screen) else _scene_changes == before_changes + 1, "Mouse release did not activate Restart")
		if is_instance_valid(screen):
			for _i in 8:
				screen._request_restart()
		await _frames(5)
		var fresh := current_scene as Main
		_check(_scene_changes == before_changes + 1, "Repeated restart changed scenes more than once")
		_check(not paused and fresh != null and fresh._game_over == null, "Restart stayed paused/on overlay")
		_check(not is_instance_valid(main) and not is_instance_valid(screen), "Defeated scene survived restart")
		_check(PrisonRun.room_number == 1 and PrisonRun.combat_music_position == 0.0, "Restart did not reset run/music")
		_check(fresh._wizard.health == 100.0 and fresh._wizard.mana == 100.0, "Restart did not refill health/mana")
		_check(fresh._rooms.earth_pickup != null and not fresh._caster.rock_unlocked and fresh._rooms.encounter.remaining == 1, "Restart did not reset crystal/spell/enemies")
		_check(fresh._wizard.position.distance_to(Vector3(2.25, 0, 10.75)) < 0.01, "Restart moved player from cell spawn")
		_check(fresh._rooms.encounter._music.playing and Engine.time_scale == 1.0, "Restart music or time scale incorrect")
	var final_run := current_scene as Main
	_check(final_run._rooms.earth_pickup.try_interact(), "Could not open crystal menu")
	final_run._wizard.take_damage(100.0)
	_check(paused and final_run._game_over != null and not final_run._rooms.earth_pickup._modal.visible, "Death inside crystal menu left competing UI")
	print("GAME_OVER: %s (%d checks)" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(0 if _failures == 0 else 1)
