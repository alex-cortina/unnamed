extends SceneTree
## Native renderer timing: final kill plus the first presented reward frames.
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	for trial in 3:
		seed(1024 + trial)
		PrisonRun.begin()
		PrisonRun.room_number = 7 if trial == 2 else 1
		InspectCamera.stage_kind = InspectCamera.StageKind.GATE_HALL if trial == 2 else InspectCamera.StageKind.SQUARE_PRISON
		InspectCamera.stage_chosen = true
		if change_scene_to_file("res://main.tscn") != OK:
			quit(1)
			return
		for i in 8: await process_frame
		var main := current_scene as Main
		main.ignore_focus_loss = true
		main.demo_input_only = true
		main.set_process(false)
		main._encounter.set_process(false)
		var prepared := main._prepared_room_reward
		if prepared == null:
			push_error("Reward was not prepared during room setup")
			quit(1)
			return
		var crystal_id := prepared.crystal.get_instance_id()
		main._wizard.position = Vector3.ZERO
		if main._room_reward != null or prepared.visible or prepared.crystal.visible or prepared.try_interact():
			push_error("Prepared reward was available before clearing the room")
			failures += 1
		var enemies := get_nodes_in_group(&"enemies")
		for node in enemies:
			var enemy := node as Zombie
			if trial > 0:
				enemy._process(2.1)
				enemy._process(0.1)
				enemy.set_process(false)
		var started := Time.get_ticks_usec()
		for node in enemies:
			(node as Zombie)._hurt(1000.0, Vector3(1, 0, -1) if trial > 0 else Vector3.ZERO)
		var kill_ms := float(Time.get_ticks_usec() - started) / 1000.0
		if main._room_reward != prepared or main._room_reward.crystal.get_instance_id() != crystal_id:
			push_error("Last kill constructed a new reward instead of revealing the prepared one")
			failures += 1
		main._spawn_room_reward()
		if main._room_reward != prepared or main._prepared_room_reward != null:
			push_error("Duplicate clear changed the reward")
			failures += 1
		var longest_frame := 0.0
		var previous := Time.get_ticks_usec()
		for i in 4:
			await process_frame
			RenderingServer.force_draw()
			var now := Time.get_ticks_usec()
			longest_frame = maxf(longest_frame, float(now - previous) / 1000.0)
			previous = now
		if main._room_reward == null or not main._room_reward.crystal.visible:
			failures += 1
		else:
			print("CRYSTAL_TIMING: %s enemies=%d kill_ms=%.2f first_frames_max_ms=%.2f" % [main._room_reward.element, enemies.size(), kill_ms, longest_frame])
	print("CRYSTAL_TIMING: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(failures)
