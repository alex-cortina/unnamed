extends SceneTree
## Review capture (dev tool): plays one fixed sequence of every move at a fixed 60 fps (seeded, no enemies) and saves a
## picture every STEP frames from one camera, for the model review. Moves: a long stand (idle), a run and a stop, a
## stand, the three-swing combo, the dash attack, the sword special, the boulder lift / walk / throw, a dodge, the special
## from a run, mashed swings, an instant dash attack, the fireball's charge (walking) and throw, a cold cast, a stand.
##   godot --path game --fixed-fps 60 --resolution 720x720 -s res://tests/review_capture.gd -- --out=DIR --cam=front|back|side|threeq|game
## MOVES (below) names each move's frame window; the review sheets are built from it.

const STEP := 3
const OFFSET := 120   # (a long stand first: the idle's breathing)
const FRAMES := 1082 + OFFSET + 60
## Inputs: [frame, action, pressed] (after OFFSET).
const SCRIPT_STEPS: Array = [
	[20, "move_up", true], [70, "move_up", false],
	[110, "swing", true], [130, "swing", true], [150, "swing", true],
	[230, "move_right", true], [232, "dash", true], [238, "swing", true], [260, "move_right", false],
	[320, "Q", true],
	[400, "R", true],
	[430, "move_left", true], [470, "move_left", false],
	[520, "R", true], [545, "dash", true],
	[600, "move_down", true], [612, "Q", true], [640, "move_down", false],
	[700, "swing", true], [705, "swing", true], [710, "swing", true],
	[780, "dash", true], [781, "swing", true],
	[880, "FIRE", true], [900, "charge", true], [910, "move_right", true], [950, "move_right", false], [960, "charge", false],
	[1000, "COLD", true], [1020, "charge", true], [1021, "charge", false],
]
## [name, first frame, last frame] (absolute frames, OFFSET included).
const MOVES: Array = [
	["idle", 10, 130], ["run", 140, 190], ["run_stop", 190, 232], ["combo", 230, 352], ["dash_attack", 350, 420],
	["special", 440, 500], ["boulder_lift", 520, 550], ["boulder_walk", 550, 600], ["boulder_throw", 640, 690],
	["dodge", 664, 700], ["special_from_run", 720, 790], ["mash", 820, 880], ["dash_attack_instant", 900, 960],
	["fire_charge_walk", 1020, 1080], ["fire_throw", 1080, 1110], ["cold_cast", 1140, 1180], ["idle_end", 1200, 1260],
]

var main: Node
var frame := 0
var out := ""
var cam := "front"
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
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)
	RenderingServer.frame_post_draw.connect(_after_draw)


func _press(action: String, pressed: bool) -> void:
	var c: Caster = main.get("_caster")
	var ab: ElementalAbilities = main.get("_abilities")
	match action:
		"Q":
			var k := InputEventKey.new()
			k.keycode = Main.SPECIAL_KEY
			k.pressed = pressed
			k.device = DemoDriver.DEVICE
			Input.parse_input_event(k)
			return
		"R":
			c.rock_unlocked = true
			c.throw_rock()
			return
		"FIRE":
			ab.equip(&"fire", &"spell")
			return
		"COLD":
			ab.equip(&"cold", &"spell")
			return
	if action.begins_with("move_"):
		if pressed:
			Input.action_press(action)
		else:
			Input.action_release(action)
		return
	var e := InputEventAction.new()
	e.action = StringName(action)
	e.pressed = pressed
	e.device = DemoDriver.DEVICE
	Input.parse_input_event(e)
	if action != "charge":
		var up := InputEventAction.new()
		up.action = StringName(action)
		up.device = DemoDriver.DEVICE
		Input.parse_input_event(up)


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
	for st: Array in SCRIPT_STEPS:
		var at: int = st[0]
		var action: String = st[1]
		var pressed: bool = st[2]
		if at + OFFSET == frame:
			_press(action, pressed)
	if cam != "game" and frame >= 3:
		var turn := 0.0
		match cam:
			"back": turn = PI
			"side": turn = PI * 0.5
			"threeq": turn = -0.7
		var yaw := w.yaw + turn
		var center := w.position + Vector3(0, 0.95, 0)
		var eye := center + Vector3(sin(yaw) * cos(0.18), sin(0.18), cos(yaw) * cos(0.18)) * 3.0
		InspectCamera.active = true
		InspectCamera.yaw = yaw
		InspectCamera.tilt = 0.18
		InspectCamera.dist = 3.0
		var rig_cam: CameraRig = main.get("_camera")
		rig_cam.close_up(eye, center, 40.0)
	if frame % STEP == 0 and out != "":
		pending = "%s/%04d.jpg" % [out, frame]
	return false


func _after_draw() -> void:
	if pending != "":
		get_root().get_texture().get_image().save_jpg(pending, 0.9)
		pending = ""
	if frame >= FRAMES:
		quit(0)
