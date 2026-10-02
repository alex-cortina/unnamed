extends SceneTree
## (temp) close-up from the front through a walk and a stop: --out=PREFIX

var main: Main
var f := 0
var out := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)


func _act(action: String) -> void:
	for p: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = StringName(action)
		e.pressed = p
		e.device = DemoDriver.DEVICE
		Input.parse_input_event(e)


func _process(_d: float) -> bool:
	f += 1
	var w: Wizard = main._wizard
	if f == 2:
		main.set("demo_input_only", true)
		main.set("_mouse", Vector2(640, 200))
	if f == 100:
		Input.action_press("move_down")
	if f == 160:
		Input.action_release("move_down")
	if false:
		Input.action_press("move_right")
		_act("dash")
	if false:
		_act("swing")
	if false:
		Input.action_release("move_right")
	InspectCamera.active = true
	InspectCamera.yaw = w.yaw
	InspectCamera.tilt = 0.0
	InspectCamera.dist = 2.2
	if f >= 88:
		var c := w.position + Vector3(0, 0.9, 0)
		var fwd := Vector3(sin(w.yaw), 0, cos(w.yaw))
		main._camera.close_up(c + fwd * 2.4, c, 45.0)
	if f in [150, 165, 172, 180, 190, 200, 215, 240]:
		get_root().get_texture().get_image().save_png("%s_%d.png" % [out, f])
	return f >= 240
