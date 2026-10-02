extends SceneTree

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


func _process(_d: float) -> bool:
	f += 1
	var w: Wizard = main._wizard
	if f == 2:
		main.set("demo_input_only", true)
	InspectCamera.active = true
	InspectCamera.yaw = w.yaw
	InspectCamera.tilt = 0.0
	InspectCamera.dist = 1.3
	if f >= 88:
		var c := w.position + Vector3(0, 0.95, 0)
		var fwd := Vector3(sin(w.yaw), 0, cos(w.yaw))
		main._camera.close_up(c + Basis(Vector3.UP, -0.6) * fwd * 1.0, c, 40.0)
	if f == 90:
		get_root().get_texture().get_image().save_png(out)
		return true
	return false
