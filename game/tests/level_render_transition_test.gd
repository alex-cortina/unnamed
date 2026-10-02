extends SceneTree
## Exercise actual room transitions with live elemental effects and capture early frames.
var suspect_frames := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	PrisonRun.begin()
	StageSelect.kind = StageSelect.Kind.SQUARE_PRISON
	StageSelect.chosen = true
	if change_scene_to_file("res://main.tscn") != OK:
		quit(1)
		return
	for i in 5: await process_frame
	for room in 6:
		var main := current_scene as Main
		main.ignore_focus_loss = true
		main.demo_input_only = true
		if "--debug-cycle" in OS.get_cmdline_user_args():
			main._abilities.burst(Vector3.UP, &"lightning", 64)
			var key := InputEventKey.new()
			key.keycode = KEY_L
			key.pressed = true
			key.device = DemoDriver.DEVICE
			main._unhandled_input(key)
		else:
			main._wizard.health = main._wizard.max_health
			for enemy in get_nodes_in_group(&"enemies"):
				(enemy as Zombie)._hurt(10000.0, Vector3.ZERO)
			if main._rooms.room_reward != null:  # (he stands at the crystal: each room's own spot)
				main._wizard.position = main._rooms.room_reward.crystal.global_position
			if main._rooms.room_reward == null or not main._rooms.room_reward.try_interact():
				push_error("Missing room reward during transition test")
				quit(1)
				return
			main._rooms.room_reward.choose_element(0)
			main._abilities.burst(Vector3.UP, &"lightning", 64)
			main._transition_prison(StageSelect.Kind.GATE_HALL)
		for frame in 8:
			await process_frame
			await RenderingServer.frame_post_draw
			var capture := root.get_texture().get_image()
			var purple := 0
			var samples := 0
			for y in range(0, capture.get_height(), 8):
				for x in range(0, capture.get_width(), 8):
					var color := capture.get_pixel(x,y)
					samples += 1
					if color.r > .5 and color.b > .5 and color.g < .3: purple += 1
			var fraction := float(purple) / float(samples)
			if fraction > .01:
				suspect_frames += 1
				capture.save_png("res://../art/models/element-crystals/transition-suspect-%d-%d.png" % [room, frame])
			if frame == 1 or frame == 7:
				capture.save_png("res://../art/models/element-crystals/transition-%d-%d.png" % [room, frame])
			print("TRANSITION_FRAME room=%d frame=%d purple=%.5f" % [room,frame,fraction])
	print("TRANSITION_RENDER: completed six transitions; suspect_frames=%d" % suspect_frames)
	quit(0)
