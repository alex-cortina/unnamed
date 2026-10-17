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

func _click(main: Main, point: Vector2, pressed: bool = true) -> void:
	var event := InputEventMouseButton.new()
	event.device = DemoDriver.DEVICE
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = pressed
	main._unhandled_input(event)

func _enemies() -> Array[Zombie]:
	var result: Array[Zombie] = []
	for node in get_nodes_in_group(&"enemies"):
		if node is Zombie:
			result.append(node as Zombie)
	return result

func _shackled() -> Array[Shackled]:
	var result: Array[Shackled] = []
	for node in get_nodes_in_group(&"enemies"):
		if node is Shackled:
			result.append(node as Shackled)
	return result

func _capture(main: Main, filename: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		return
	main._camera.start_at(Vector3.ZERO)
	main._camera.tick(0.0, 0.0, Vector3.ZERO)
	main._camera.set_orthogonal(24.0, CameraRig.NEAR, CameraRig.FAR)
	await _frames(3)
	RenderingServer.force_draw()
	_check(root.get_texture().get_image().save_png("res://../art/low-poly-prison/" + filename + ".png") == OK, "Capture failed")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	PrisonRun.begin()
	StageSelect.kind = StageSelect.Kind.SQUARE_PRISON
	StageSelect.chosen = true
	_check(change_scene_to_file("res://main.tscn") == OK, "Initial scene failed")
	await _frames(3)
	for room in range(1, 8):
		var main := current_scene as Main
		_check(main != null, "Room missing")
		if main == null:
			break
		main.ignore_focus_loss = true
		main.demo_input_only = true
		main.set_process(false)
		var encounter := main._rooms.encounter
		encounter.set_process(false)
		var stage := main._stage as LowPolyPrison
		var enemies := _enemies()
		for zombie in enemies:
			zombie.set_process(false)
		var shackled := _shackled()
		for s in shackled:
			s.set_process(false)
		_check(PrisonRun.room_number == room, "Wrong room number")
		_check(stage.gate_hall == (room > 1), "Wrong room geometry")
		_check(enemies.size() == PrisonRun.ENEMY_COUNTS[room - 1], "Wrong zombie count")
		_check(shackled.size() == PrisonRun.SHACKLED_COUNTS[room - 1], "Wrong Shackled count")
		_check(encounter.remaining == enemies.size() + shackled.size(), "Wrong remaining count")
		for s in shackled:
			_check(s.position.distance_to(main._wizard.position) >= 3.0, "Shackled spawned on player")
			_check(stage.constrain_enemy(s.position, s.position).distance_to(s.position) < 0.01, "Shackled spawn intersects obstacle")
			for zombie in enemies:
				_check(s.position.distance_to(zombie.position) > 0.5, "Shackled spawned on a zombie")
		_check(encounter._music.playing and (encounter._music.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "Combat music must play from room 1 onwards")
		# the ambient (between fights only): carried through the door from the last room, fading out as the fight comes
		if room >= 2:
			_check(encounter._ambient.playing and encounter._ambient_rate < 0.0, "Ambient did not carry into the next room, fading out")
		else:
			_check(not encounter._ambient.playing, "Ambient played at the run's first fight")
		if room >= 2:
			_check(absf(encounter._music.get_playback_position() - PrisonRun.combat_music_position) < 1.0 and PrisonRun.combat_music_position > 1.0, "Next room did not resume saved music position")
		_check(not encounter.can_exit(), "Exit unlocked before fighting")
		_check(main._wizard.position.distance_to(stage.player_spawn()) < 0.05, "Not at bottom entrance")
		for zombie in enemies:
			_check(zombie.position.distance_to(main._wizard.position) >= 3.0, "Zombie spawned on player")
			_check(stage.constrain_enemy(zombie.position, zombie.position).distance_to(zombie.position) < 0.01, "Spawn intersects obstacle")
		var gate_point := main._camera.unproject_position(stage.exit_point())
		_check(main._gate_target(gate_point) == -1, "Spawning gate unlocked")
		for _i in 8:
			_click(main, gate_point)
		_check(not main._transitioning, "Mashing locked gate escaped")
		var first := enemies[0]
		# Restart a deterministic two-second spawn and probe early, halfway, and late.
		first.begin_spawn(2.0)
		encounter._elapsed = 0.0
		encounter._process(0.0)
		_check(encounter._music.volume_linear < 0.0001, "Music should start silent")
		_check(not first.blocks_lunge() and not first.rock_hit(Vector3.ZERO, Vector3.ONE, 100.0), "Spawning zombie can be attacked")
		first._process(0.99)
		encounter._process(1.0)
		_check(first.state_name() == "SPAWN", "Spawn ended early")
		_check(encounter._music.volume_linear > 0.01 and encounter._music.volume_db < PrisonEncounter.MUSIC_VOLUME, "Music does not ramp")
		if room == 1:
			_check(main._rooms.earth_pickup != null and main._rooms.earth_pickup.in_reach(), "Crystal not in front of player")
			_check(main._rooms.earth_pickup.try_interact() and paused, "Reward did not pause")
			first.set_process(true)
			encounter.set_process(true)
			var before := first._spawn_left
			var fade_before := encounter._elapsed
			await _frames(5)
			_check(is_equal_approx(first._spawn_left, before) and is_equal_approx(encounter._elapsed, fade_before), "Spawn/fade advanced through menu")
			main._transition_prison(StageSelect.Kind.GATE_HALL)
			_check(not main._transitioning, "Paused gate used")
			first.set_process(false)
			encounter.set_process(false)
			main._rooms.earth_pickup.choose_rock_throw()
			_check(not paused and main._caster.rock_unlocked, "Reward failed")
		else:
			_check(main._rooms.earth_pickup == null and main._caster.rock_unlocked, "Spell lost or crystal duplicated")
			_check(is_equal_approx(main._wizard.health, 67.0), "Health reset through door")
		first._process(1.0)
		_check(first.state_name() == "SPAWN", "Spawn ended before 2 seconds")
		first._process(0.011)
		_check(first.state_name() != "SPAWN", "Spawn not completed after 2 seconds")
		first._skeleton.force_update_all_bone_transforms()
		var chest := first.chest_point()
		first.health = Enemy.ROCK_DAMAGE + 1.0   # (one boulder kills a zombie: keep this one standing for the rest)
		_check(first.rock_hit(chest - Vector3.RIGHT * 2.0, chest + Vector3.RIGHT * 2.0, 0.2), "Standing zombie did not take a rock hit")
		_check(is_equal_approx(first.health, 1.0), "Rock damage changed")
		await _frames(4)
		encounter._process(1.0)
		_check(is_equal_approx(encounter._music.volume_db, PrisonEncounter.MUSIC_VOLUME), "Music not at combat volume after spawn")
		encounter._process(1.1)
		_check(not encounter._ambient.playing, "Ambient still playing in the fight")
		for zombie in enemies:
			if zombie != first:
				zombie._process(2.01)
		# Exercise actual swarm movement and wall constraints; both standing and moving target.
		main._wizard.health = 100000.0
		for step in 120:
			if step >= 60:
				main._wizard.position = Vector3(3.0, 0.0, sin(float(step) * 0.06) * 3.0)
			for zombie in enemies:
				zombie._process(1.0 / 60.0)
		for zombie in enemies:
			_check(zombie.position.is_equal_approx(stage._clip_to_floor(zombie.position)), "Zombie escaped floor")
		if room == 7:
			await _capture(main, "seven-room-wave-30")
		main._wizard.health = 67.0
		main._wizard.mana = 42.0
		encounter._music.seek(float(room) * 7.0)
		await create_timer(0.10).timeout
		var cutoff := encounter._music.get_playback_position()
		# The Shackled die first; the gate must stay locked for the zombies.
		for s in shackled:
			s._die(Vector3.RIGHT)
			_check(not encounter.can_exit() and encounter._music.playing, "Wave cleared with zombies left")
		# Damage through the real death path; the gate must wait for the final kill.
		for i in enemies.size():
			var zombie := enemies[i]
			if i == enemies.size() - 1:
				cutoff = encounter._music.get_playback_position()
			zombie._hurt(1000.0, Vector3.RIGHT)
			var remaining := encounter.remaining
			zombie._hurt(1000.0, Vector3.RIGHT)
			_check(encounter.remaining == remaining, "Duplicate death counted twice")
			if i < enemies.size() - 1:
				_check(not encounter.can_exit() and encounter._music.playing, "Wave cleared before last death")
		_check(encounter.cleared and not encounter.can_exit() and not encounter._music.playing, "Last death did not offer reward/cut music")
		var reward := main._rooms.room_reward
		var expect: Array[StringName] = []
		for slot in ElementCatalog.slots_of(reward.element):
			var owner := main._abilities.held(slot)
			if owner == &"" or owner == reward.element:
				expect.append(slot)
		_check(reward._options.size() == mini(expect.size(), ElementCatalog.OFFER), "Room offered a locked slot, or too few")
		for slot in reward.offered:
			var owner := main._abilities.held(slot)
			_check(owner == &"" or owner == reward.element, "A slot held by another element was offered")
		main._wizard.position = main._rooms.room_reward.crystal.global_position
		_check(main._rooms.room_reward.try_interact(), "Could not collect room reward")
		if reward.offered.is_empty():
			reward.take_nothing()
		else:
			reward.choose_element(reward.offered.size() - 1)
		_check(encounter.can_exit() and not paused, "Reward choice did not unlock exit")
		_check(absf(PrisonRun.combat_music_position - cutoff) < 0.15 and PrisonRun.combat_music_position > 1.0, "Cutoff position was not saved")
		_check(encounter._ambient.playing and encounter._ambient_rate > 0.0, "Ambient did not start when the room was cleared")
		encounter._process(PrisonEncounter.AMBIENT_IN + 0.1)
		_check(absf(encounter._ambient.volume_db - PrisonEncounter.AMBIENT_VOLUME) < 0.1, "Ambient did not fade in to its volume")
		var saved := PrisonRun.combat_music_position
		await create_timer(0.10).timeout
		_check(PrisonRun.combat_music_position == saved and not encounter._music.playing, "Music advanced in cleared room")
		if room == 2:
			main._spawn_zombie()
			_check(not encounter.can_exit() and encounter.remaining == 1 and encounter._music.playing, "Debug enemy did not relock gate/restart music")
			await create_timer(0.05).timeout
			_check(absf(encounter._music.get_playback_position() - PrisonRun.combat_music_position) < 0.3, "Debug wave restarted music from the beginning")
			var extra := _enemies()[0]
			extra._hurt(1000.0, Vector3.RIGHT)
			_check(encounter.can_exit() and not encounter._music.playing, "Extra enemy did not clear correctly")
		gate_point = main._camera.unproject_position(stage.exit_point())
		_check(main._gate_target(gate_point) == StageSelect.Kind.GATE_HALL, "Top gate not unlocked")
		InspectCamera.active = true
		_check(main._gate_target(gate_point) == -1, "Inspection allowed door")
		InspectCamera.active = false
		main._wizard.health = 0.0
		_check(main._gate_target(gate_point) == -1, "Dead player could leave")
		main._wizard.health = 67.0
		_click(main, gate_point, false)
		_check(not main._transitioning, "Release-only click left room")
		if room > 1:
			var bottom := main._camera.unproject_position(stage.entry_point())
			_check(main._gate_target(bottom) == -1, "Bottom door goes backwards")
		Input.action_press(&"move_up")
		for _i in 8:
			_click(main, gate_point)
		Input.action_release(&"move_up")
		_check(main._transitioning and main._wizard.vel.is_zero_approx(), "Door did not transition once")
		var old_music := encounter._music
		await _frames(4)
		_check(not is_instance_valid(old_music), "Old combat music leaked into next room")
		if room < 7:
			_check(PrisonRun.room_number == room + 1 and PrisonRun.mana == 42.0, "Door skipped room or reset mana")
	_check(current_scene is SpellswornStartMenu and not PrisonRun.active, "Final gate did not return to title")
	var menu := current_scene as SpellswornStartMenu
	if menu != null:
		_check(menu._music.playing, "Title music did not resume")
		menu._start_button.pressed.emit()
		await create_timer(0.8).timeout
		await _frames(4)
		var fresh := current_scene as Main
		_check(fresh != null and PrisonRun.room_number == 1 and fresh._rooms.encounter.remaining == 1, "New run did not reset wave")
		_check(PrisonRun.combat_music_position == 0.0, "New run kept the old music position")
		_check(fresh._rooms.earth_pickup != null and not fresh._caster.rock_unlocked and fresh._wizard.health == 100.0, "New run kept rewards or damage")
		fresh._wizard.health = 0.0
		fresh._rooms.encounter._process(0.01)
		_check(not fresh._rooms.encounter._music.playing and not fresh._rooms.encounter.can_exit(), "Death did not stop music/lock exit")
	print("PRISON_PROGRESSION: %s (%d checks)" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(0 if _failures == 0 else 1)
