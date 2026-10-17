extends SceneTree
## Room 1 capture (dev tool, for the blockout): opens the first prison room with no enemies, prints the room model's
## size, and saves one picture from the game camera.
##   godot --path game --resolution 1920x1080 -s res://tests/room1_capture.gd -- --out=PATH.png
##   [--from=X,Y,Z --look=X,Y,Z]: a close-up instead, from a perspective camera at `from` looking at `look`.
##   [--room=N]: prison room N (2 to 7: their layouts) instead of room 1; the player stands on its crystal's spot.

var _out := ""
var _from := Vector3.INF
var _look := Vector3.ZERO
var _room := 1


func _vec(text: String) -> Vector3:
	var p := text.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		if a.begins_with("--from="):
			_from = _vec(a.substr(7))
		if a.begins_with("--look="):
			_look = _vec(a.substr(7))
		if a.begins_with("--room="):
			_room = int(a.substr(7))
	_run.call_deferred()


func _run() -> void:
	PrisonRun.begin()
	PrisonRun.room_number = _room
	StageSelect.kind = StageSelect.Kind.SQUARE_PRISON if _room == 1 else StageSelect.Kind.GATE_HALL
	StageSelect.chosen = true
	change_scene_to_file("res://main.tscn")
	for i in 3:
		await process_frame
	var main := current_scene as Main
	main.ignore_focus_loss = true
	for n in get_nodes_in_group(&"enemies"):
		(n as Node).queue_free()
	var stage := main._stage as LowPolyPrison
	var box := AABB()
	var first := true
	for n in stage.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		var b := m.global_transform * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	print("ROOM1 meshes AABB: position %s size %s end %s" % [box.position, box.size, box.end])
	for n in stage.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		var b := m.global_transform * m.get_aabb()
		print("ROOM1 part %s: from %s to %s" % [m.name, b.position.snapped(Vector3.ONE * 0.01), b.end.snapped(Vector3.ONE * 0.01)])
	main._wizard.position = Vector3(1.0, 0.0, 0.5) if _room == 1 else stage.reward_spawn()  # (the room's middle)
	main._camera.start_at(main._wizard.position)
	print("ROOM1 player at %s, camera at %s" % [main._wizard.position, main._camera.global_position])
	for i in 90:
		await process_frame
	if _from.is_finite():
		main.set_process(false)  # (the game holds still, and its camera is ours: the world draws in its own view)
		var close: Camera3D = main._camera
		close.set_process(false)
		close.projection = Camera3D.PROJECTION_PERSPECTIVE
		close.fov = 40.0
		close.near = 0.05
		close.look_at_from_position(_from, _look)
		for i in 3:
			await process_frame
	if _out != "":
		await RenderingServer.frame_post_draw
		main.set_process(false)  # (the camera holds still: the spots below are this picture's)
		var image := root.get_texture().get_image()
		var err := image.save_png(_out)
		# exact screen spots of known points (for lining the target picture up with the game camera)
		var cam: Camera3D = main._camera
		var named := {"torch gate left": Vector3(-6.75, 2.77, 2.25), "torch gate right": Vector3(-6.75, 2.77, -2.25),
			"torch cell": Vector3(0.5, 2.62, 10.6), "floor corner back": Vector3(-6.9, 0, -6.9),
			"floor corner left": Vector3(-6.9, 0, 6.9), "floor corner right": Vector3(6.9, 0, -6.9),
			"floor corner front": Vector3(6.9, 0, 6.9), "floor centre": Vector3.ZERO, "player": main._wizard.position}
		for k: String in named:
			var w: Vector3 = named[k]
			var at := cam.unproject_position(w).round()
			print("ROOM1 screen %s %s -> %s" % [k, w, at])
			image.fill_rect(Rect2i(Vector2i(at) - Vector2i(5, 5), Vector2i(11, 11)), Color.MAGENTA)
		print("ROOM1 camera size %.3f, viewport %s, basis %s" % [cam.size, root.get_visible_rect().size, cam.global_basis])
		image.save_png(_out.replace(".png", "-spots.png"))
		print("ROOM1 saved %s: %s" % [_out, err == OK])
	quit()
