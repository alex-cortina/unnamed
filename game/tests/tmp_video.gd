extends SceneTree
## (temp) Records a fixed move sequence frame by frame for a side-by-side video: stands, runs, stops, dash attack.
##   --out=DIR  --cam=game (the normal game camera) | close (behind him, close)

const RUN_ON := 60
const RUN_OFF := 200
const DASH := 280
const SWING := 286
const DASH_OFF := 310
const END := 420

var main: Main
var frame := 0
var out := ""
var cam := "game"
var pending := ""


func _initialize() -> void:
	seed(12345)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--cam="):
			cam = a.substr(6)
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate() as Main
	get_root().add_child(main)
	RenderingServer.frame_post_draw.connect(_after_draw)


func _act(action: String) -> void:
	for p: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = StringName(action)
		e.pressed = p
		e.device = DemoDriver.DEVICE
		Input.parse_input_event(e)


func _process(_d: float) -> bool:
	frame += 1
	if frame == 2:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--calm-arms="):
				var body: WandererSkinned = (main._wizard as Wizard).get("_skinned")
				body.calm_arms = a.substr(12).to_float()
			if a == "--no-fist":
				var nb: WandererSkinned = (main._wizard as Wizard).get("_skinned")
				nb.run_fist = 0.0
		main.demo_input_only = true
		main.ignore_focus_loss = true
		main.set("_mouse", Vector2(640, 200))
	if frame == RUN_ON:
		Input.action_press("move_up")
	if frame == RUN_OFF:
		Input.action_release("move_up")
	if frame == DASH:
		Input.action_press("move_right")
		_act("dash")
	if frame == SWING:
		_act("swing")
	if frame == DASH_OFF:
		Input.action_release("move_right")
	if frame >= 3 and (cam == "close" or cam == "side"):
		var w: Wizard = main._wizard
		var yaw := w.yaw + (PI if cam == "close" else PI * 0.5)
		var center := w.position + Vector3(0, 1.0, 0)
		var eye := center + Vector3(sin(yaw) * cos(0.3), sin(0.3), cos(yaw) * cos(0.3)) * 2.8
		InspectCamera.active = true
		InspectCamera.yaw = yaw
		InspectCamera.tilt = 0.3
		InspectCamera.dist = 2.8
		main._camera.close_up(eye, center, 45.0)
	if frame >= 3:
		pending = "%s/%04d.jpg" % [out, frame]
	return false


func _after_draw() -> void:
	if pending != "":
		get_root().get_texture().get_image().save_jpg(pending, 0.92)
		pending = ""
	if frame >= END:
		quit(0)
