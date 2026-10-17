extends SceneTree
## Wall experiment capture (dev tool): opens the wall test stage (WallTest), stands the player in the middle, and saves
## one picture from the game camera, or a close-up (--from=X,Y,Z --look=X,Y,Z).
##   godot --path game --resolution 1920x1080 -s res://tests/wall_test_capture.gd -- --out=PATH.png

var _out := ""
var _from := Vector3.INF
var _look := Vector3.ZERO
var _at := Vector3(-1.0, 0.0, -1.0)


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
		if a.begins_with("--at="):
			_at = _vec(a.substr(5))
	_run.call_deferred()


func _run() -> void:
	PrisonRun.clear()
	StageSelect.kind = StageSelect.Kind.WALL_TEST
	StageSelect.chosen = true
	change_scene_to_file("res://main.tscn")
	for i in 3:
		await process_frame
	var main := current_scene as Main
	main.ignore_focus_loss = true
	main._wizard.position = _at
	main._camera.start_at(_at)
	for i in 60:
		await process_frame
	if _from.is_finite():
		main.set_process(false)
		var cam: Camera3D = main._camera
		cam.set_process(false)
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = 40.0
		cam.near = 0.05
		cam.look_at_from_position(_from, _look)
		for i in 3:
			await process_frame
	await RenderingServer.frame_post_draw
	print("WALLTEST saved %s: %s" % [_out, root.get_texture().get_image().save_png(_out) == OK])
	quit()
