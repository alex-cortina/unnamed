extends SceneTree
## (temp) sharp waist close-ups from five angles, standing (idle) or in the rest pose (--rest): --out=DIR --tag=NAME

const VIEWS: Array = [[0.0, "front"], [-0.5, "front_r"], [0.5, "front_l"], [-1.25, "side_r"], [1.25, "side_l"], [3.14159, "back"]]
const FIRST := 60
const EVERY := 12

var main: Main
var frame := 0
var output := ""
var tag := "x"
var at_rest := false
var pending := ""


func _initialize() -> void:
	seed(12345)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.substr(6)
		if arg.begins_with("--tag="):
			tag = arg.substr(6)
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
	if frame < 3:
		return false
	var wizard: Wizard = main._wizard
	var body: WandererSkinned = wizard.get("_skinned")
	if at_rest:
		main.set_process(false)
		body.rig.skeleton.reset_bone_poses()
		body.rig.skeleton.force_update_all_bone_transforms()
	var k := clampi(floori(float(frame - FIRST + EVERY) / EVERY), 0, VIEWS.size() - 1)
	var view: Array = VIEWS[k]
	var angle: float = view[0]
	var center := wizard.position + Vector3(0, 0.92, 0)
	var yaw := wizard.yaw + angle
	var eye := center + Vector3(sin(yaw), 0.08, cos(yaw)) * 1.05
	InspectCamera.active = true
	InspectCamera.yaw = yaw
	InspectCamera.tilt = 0.08
	InspectCamera.dist = 1.05
	main._camera.close_up(eye, center, 38.0)
	if frame >= FIRST and (frame - FIRST) % EVERY == 0 and k < VIEWS.size():
		pending = "%s/%s_%s_%s.png" % [output, tag, "rest" if at_rest else "idle", view[1]]
	return false


func _after_draw() -> void:
	if pending != "":
		get_root().get_texture().get_image().save_png(pending)
		print("ZOOM_SHOT ", pending)
		pending = ""
	if frame >= FIRST + EVERY * (VIEWS.size() - 1) + 2:
		quit(0)
