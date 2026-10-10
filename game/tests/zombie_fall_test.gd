extends SceneTree
## The Bloomrot's fall after his swing (zombie.gd FALL): the `fall` clip, fitted to FALL_TIME, then he eases into the
## stand-up's first pose while he lies, and stands. Checks the timing and that his pose never jumps; pictures from the
## game camera's angle. Run: Godot --path game --script res://tests/zombie_fall_test.gd -- [OUT_DIR]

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


func _pose(sk: Skeleton3D) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	for b in sk.get_bone_count():
		out.append(sk.get_bone_pose_rotation(b))
	return out


func _gap(a: Array[Quaternion], b: Array[Quaternion]) -> float:
	var sum := 0.0
	for i in a.size():
		sum += a[i].angle_to(b[i])
	return sum


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	root.size = Vector2i(1280, 720)
	_check(change_scene_to_file("res://main.tscn") == OK, "the game loads")
	for _i in 6:
		await process_frame
	var main := current_scene as Main
	main.ignore_focus_loss = true
	for n in get_nodes_in_group(&"enemies"):
		n.queue_free()
	await process_frame
	main._spawn_zombie()
	await process_frame
	var zombie: Zombie = null
	for n in get_nodes_in_group(&"enemies"):
		if n is Zombie:
			zombie = n as Zombie
	var cam: Camera3D = null
	if out != "":
		cam = Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 5.0
		cam.far = 100.0
		main._world.add_child(cam)
		cam.make_current()
		for mi in main._wizard.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).visible = false   # (the pictures: he stands in front of the zombie)
	var sk := zombie._skeleton
	var last := _pose(sk)
	var states: Array[String] = []
	var t_fall := -1.0
	var t_stand := -1.0
	var t := 0.0
	var worst: Dictionary[String, float] = {"RUN": 0.0, "ATTACK": 0.0, "FALL": 0.0, "STAND": 0.0, "into FALL": 0.0, "into STAND": 0.0}
	var prev_state := zombie.state_name()
	var shots := 0
	while t < 14.0 and is_instance_valid(zombie):
		main._wizard.health = 100000.0
		if cam != null:
			var back := Vector3(sin(CameraRig.ISO_YAW) * cos(CameraRig.ISO_PITCH), sin(CameraRig.ISO_PITCH),
				cos(CameraRig.ISO_YAW) * cos(CameraRig.ISO_PITCH))
			var c := zombie.global_position + Vector3(0.0, 0.7, 0.0)
			cam.look_at_from_position(c + back * 20.0, c, Vector3.UP)
		await process_frame
		var dt := 1.0 / 60.0   # (run with --fixed-fps 60)
		var st := zombie.state_name()
		var now := _pose(sk)
		var g := _gap(last, now)
		var key := st if st == prev_state else "into " + st
		if worst.has(key):
			worst[key] = maxf(worst[key], g)
		if st == "FALL" and prev_state != "FALL" and t_fall < 0.0:
			t_fall = t
			_check(zombie._anim.current_animation == &"fall", "after his swing he plays the fall clip (%s)" % zombie._anim.current_animation)
			_check(absf(zombie._anim.get_playing_speed() * Zombie.FALL_TIME - zombie._anim.get_animation("fall").length) < 0.01,
				"the fall clip is fitted to FALL_TIME (%.2f s)" % Zombie.FALL_TIME)
		if st == "STAND" and prev_state == "FALL" and t_stand < 0.0:
			t_stand = t
		if out != "" and t_fall >= 0.0 and t_stand < 0.0 and shots < 6 and int((t - t_fall) * 60.0) % 8 == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/fall-%d.png" % [out, shots])
			shots += 1
		if not states.has(st):
			states.append(st)
		prev_state = st
		last = now
		t += dt
		if t_stand >= 0.0 and t > t_stand + 1.0:
			break
	print("states seen: %s" % [states])
	_check(t_fall >= 0.0, "he swings and falls")
	_check(t_stand >= 0.0, "he stands up again")
	if t_fall >= 0.0 and t_stand >= 0.0:
		var down := t_stand - t_fall
		_check(absf(down - (Zombie.FALL_TIME + Zombie.FALL_LIE)) < 0.05, "he is down %.2f s (FALL_TIME + FALL_LIE = %.2f s)" % [down, Zombie.FALL_TIME + Zombie.FALL_LIE])
	print("largest pose change in one frame (summed bone turns, radians): %s" % [worst])
	_check(worst["into FALL"] < worst["RUN"] * 1.5 + 0.5, "no jump into the fall (%.2f; the run's own %.2f)" % [worst["into FALL"], worst["RUN"]])
	_check(worst["FALL"] < worst["RUN"] * 2.0 + 0.5, "no jump during the fall and the lie (%.2f)" % worst["FALL"])
	_check(worst["into STAND"] < worst["RUN"] * 1.5 + 0.5, "no jump into the stand-up (%.2f)" % worst["into STAND"])
	print("zombie fall: %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
