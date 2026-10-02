extends SceneTree
## (temp) runs straight ahead; pictures from behind and above over one running cycle: --out=DIR --tag=NAME

const SHOTS: Array[int] = [130, 137, 144, 151, 158, 165, 172, 179]

var main: Main
var frame := 0
var output := ""
var tag := "x"
var pending := ""


func _initialize() -> void:
	seed(12345)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.substr(6)
		if arg.begins_with("--tag="):
			tag = arg.substr(6)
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
	if frame == 60:
		Input.action_press("move_up")
	if frame < 3:
		return false
	var wizard: Wizard = main._wizard
	var yaw := wizard.yaw + PI
	var center := wizard.position + Vector3(0, 1.2, 0)
	var eye := center + Vector3(sin(yaw) * cos(0.35), sin(0.35), cos(yaw) * cos(0.35)) * 2.3
	InspectCamera.active = true
	InspectCamera.yaw = yaw
	InspectCamera.tilt = 0.35
	InspectCamera.dist = 2.3
	main._camera.close_up(eye, center, 42.0)
	if frame in SHOTS:
		pending = "%s/%s_run_%03d.png" % [output, tag, frame]
	return false


func _after_draw() -> void:
	if pending != "":
		get_root().get_texture().get_image().save_png(pending)
		pending = ""
	if frame >= SHOTS[-1] + 2:
		quit(0)
