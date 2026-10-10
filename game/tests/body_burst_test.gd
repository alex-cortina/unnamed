extends SceneTree
## The Bloomrot's death (BoneBurst.from_body): his body's own parts fly apart. Checks, and pictures from the game
## camera. Run: Godot --path game --script res://tests/body_burst_test.gd -- OUT_DIR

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


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	root.size = Vector2i(1280, 720)
	_check(change_scene_to_file("res://main.tscn") == OK, "the game loads")
	for _i in 6:
		await process_frame
	var main := current_scene as Main
	main.ignore_focus_loss = true
	main._wizard.health = 100000.0
	for n in get_nodes_in_group(&"enemies"):
		n.queue_free()
	await process_frame
	main._spawn_zombie()
	await process_frame
	var zombie: Zombie = null
	for n in get_nodes_in_group(&"enemies"):
		if n is Zombie:
			zombie = n as Zombie
	_check(zombie != null, "a Bloomrot is in the room")
	_check(zombie._meshes.size() == 11, "his body is 11 parts (%d)" % zombie._meshes.size())
	await create_timer(3.0).timeout   # (crawls, stands, runs)
	main._wizard.health = 100000.0
	if out != "":   # (a close look from the game camera's angle: the room's own camera may still be in its intro)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 6.0
		cam.far = 100.0
		main._world.add_child(cam)
		var back := Vector3(sin(CameraRig.ISO_YAW) * cos(CameraRig.ISO_PITCH), sin(CameraRig.ISO_PITCH),
			cos(CameraRig.ISO_YAW) * cos(CameraRig.ISO_PITCH))
		var c := zombie.global_position + Vector3(1.0, 0.8, 0.0)
		cam.look_at_from_position(c + back * 20.0, c, Vector3.UP)
		cam.make_current()
		await process_frame
	if out != "":
		await _shot(out + "/death-0-before.png")
	var before: Dictionary[String, Vector3] = {}   # (just before he dies: no frame between)
	for mi in zombie._meshes:
		before[String(mi.name)] = _middle(mi)
	var parent := zombie.get_parent()
	var t0 := Time.get_ticks_usec()
	zombie._die(Vector3(1.0, 0.0, 0.0))
	var took := (Time.get_ticks_usec() - t0) / 1000.0
	_check(took < 4.0, "his death sets up in %.2f ms (under 4 ms: no stutter at 60 fps)" % took)
	var burst: BoneBurst = null
	for n in parent.get_children():
		if n is BoneBurst:
			burst = n as BoneBurst
	_check(burst != null, "he bursts")
	_check(burst._pieces.size() == 11, "into 11 parts (%d)" % burst._pieces.size())
	var worst := 0.0
	for p in burst._pieces:
		var mi := p.node.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		worst = maxf(worst, _middle(mi).distance_to(before[String(mi.name)]))
	_check(worst < 0.02, "each part starts where it was on him (worst %.3f m off)" % worst)
	await process_frame
	if out != "":
		await _shot(out + "/death-1-now.png")
	await create_timer(0.25).timeout
	if out != "":
		await _shot(out + "/death-2-0.25s.png")
	await create_timer(0.5).timeout
	if out != "":
		await _shot(out + "/death-3-0.75s.png")
	await create_timer(1.5).timeout
	_check(is_instance_valid(burst), "after 2.25 s the parts are still there")
	if not is_instance_valid(burst):
		quit(1)
		return
	var spread := 0.0
	var lowest := INF
	for p in burst._pieces:
		spread = maxf(spread, Vector2(p.node.position.x, p.node.position.z).distance_to(Vector2(burst._pieces[0].node.position.x, burst._pieces[0].node.position.z)))
		lowest = minf(lowest, p.node.position.y - p.low)
	_check(spread > 0.5, "after 2.25 s they lie apart (%.2f m)" % spread)
	_check(lowest > -0.05, "no part has fallen through the floor (lowest %.3f m)" % lowest)
	if out != "":
		await _shot(out + "/death-4-2.25s.png")
	await create_timer(BoneBurst.LIE + BoneBurst.SINK_TIME).timeout
	_check(not is_instance_valid(burst), "after they sink, they are gone")
	print("body burst: %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


## The middle of a skinned part's mesh, in the world, as it is drawn now (from its rest box and its main bone).
func _middle(mi: MeshInstance3D) -> Vector3:
	var sk := mi.get_node(mi.skeleton) as Skeleton3D
	var part := String(mi.name).trim_prefix("bloomrot_part_")
	var follows: String = BoneBurst.PART_BONE.get(part, "Hips")
	var b := BoneBurst._find(sk, follows)
	var moved := sk.get_bone_global_pose(b) * sk.get_bone_global_rest(b).affine_inverse()
	return sk.global_transform * moved * (mi.transform * mi.get_aabb().get_center())
