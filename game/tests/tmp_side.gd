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
	InspectCamera.yaw = w.yaw + 1.5708
	InspectCamera.tilt = 0.12
	InspectCamera.dist = 3.0
	if f == 90:
		get_root().get_texture().get_image().save_png(out)
		return true
	return false
