extends SceneTree
## Bloomrot check (dev tool): one zombie (the Bloomrot) crawls at the standing player, stands, runs and attacks; the
## player swings at him now and then. Saves a picture every STEP frames from the game camera.
##   godot --path game --fixed-fps 60 --resolution 1280x720 -s res://tests/bloomrot_check.gd -- --out=DIR

const STEP := 10
const FRAMES := 720
const SWINGS := [420, 480, 540, 600]

var main: Node
var frame := 0
var out := ""
var pending := ""


func _initialize() -> void:
	seed(12345)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)
	RenderingServer.frame_post_draw.connect(_after_draw)


func _process(_delta: float) -> bool:
	frame += 1
	var wv: Variant = main.get("_wizard")
	if not wv is Wizard:
		return frame > 600
	var w: Wizard = wv
	if frame == 2:
		w.max_health = 1.0e9
		w.health = w.max_health
		main.set("demo_input_only", true)
		main.set("ignore_focus_loss", true)
		main.set("_mouse", Vector2(640, 200))
	if frame == 30:
		main.call("_spawn_zombie")
	if frame in SWINGS:
		var e := InputEventAction.new()
		e.action = &"swing"
		e.pressed = true
		e.device = DemoDriver.DEVICE
		Input.parse_input_event(e)
		var up := InputEventAction.new()
		up.action = &"swing"
		up.device = DemoDriver.DEVICE
		Input.parse_input_event(up)
	if frame % STEP == 0 and out != "":
		pending = "%s/%04d.jpg" % [out, frame]
	return false


func _after_draw() -> void:
	if pending != "":
		get_root().get_texture().get_image().save_jpg(pending, 0.9)
		pending = ""
	if frame >= FRAMES:
		quit(0)
