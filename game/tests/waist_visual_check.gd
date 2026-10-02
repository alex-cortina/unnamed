extends SceneTree
## Reproducible waist inspection. Outputs existing model at several views, with optional --rest.

var main: Main
var frame := 0
var output := ""
var at_rest := false
var pending := ""


func _initialize() -> void:
	seed(12345)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.substr(6)
		if arg == "--rest":
			at_rest = true
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate() as Main
	get_root().add_child(main)
	RenderingServer.frame_post_draw.connect(_after_draw)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		main.demo_input_only = true
		main.ignore_focus_loss = true
		main.set("_mouse", Vector2(640, 200))
	if frame >= 3:
		_update_view()
	return false


func _update_view() -> void:
	var wizard: Wizard = main._wizard
	var body: WandererSkinned = wizard.get("_skinned")
	if at_rest:
		main.set_process(false)
		body.rig.skeleton.reset_bone_poses()
		body.rig.skeleton.force_update_all_bone_transforms()
	var angle := 0.0
	var distance := 1.3
	var height := 0.98
	var tilt := 0.10
	if frame >= 90:
		angle = -0.65
	if frame >= 120:
		angle = -1.2
	if frame >= 150:
		angle = 0.0
		distance = 3.1
		height = 0.95
	var center := wizard.position + Vector3(0, height, 0)
	var yaw := wizard.yaw + angle
	var eye := center + Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt)) * distance
	InspectCamera.active = true
	InspectCamera.yaw = yaw
	InspectCamera.tilt = tilt
	InspectCamera.dist = distance
	if at_rest:
		main._camera.close_up(eye, center, 40.0)
	if frame in [60, 90, 120, 150]:
		pending = "%s/%s_%03d.png" % [output, "rest" if at_rest else "idle", frame]


func _after_draw() -> void:
	if pending != "":
		var result := get_root().get_texture().get_image().save_png(pending)
		print("WAIST_SHOT ", pending, " ", result)
		pending = ""
	if frame >= 150:
		quit(0)
