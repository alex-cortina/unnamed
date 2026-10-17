extends SceneTree
## Cold Bolt's push capture (dev tool): equips Cold Bolt and plays a fixed run at a fixed 60 fps (seeded, no enemies):
## a push standing, a swing then a push (the sword goes), a push running, then held clicks (the push's pace). Saves a
## picture every STEP frames from one camera (top: the game's angle, closer), and prints the arms' numbers each frame of the first push.
##   godot --path game --fixed-fps 60 --resolution 720x720 -s res://tests/frost_push_capture.gd -- --out=DIR --cam=front|back|side|threeq|top|game [--nofx] [--dist=M] [--height=M]

const STEP := 2
const FRAMES := 560
## Inputs: [frame, action, pressed].
const SCRIPT_STEPS: Array = [
	[10, "COLD", true],
	[40, "charge", true],                                    # standing
	[130, "swing", true], [214, "charge", true],             # a swing, then a push while the sword is still out
	[250, "move_up", true], [275, "charge", true], [330, "move_up", false],  # running
	[390, "charge", true], [405, "charge", true], [420, "charge", true], [435, "charge", true], [450, "charge", true],
]

var main: Node
var frame := 0
var out := ""
var cam := "front"
var pending := ""
var nofx := false  # (--nofx: no motes and no gathering glow, to see the hands)
var dist := 3.0
var height := 0.95
var mouse := Vector2(640, 200)  # (--mouse=X,Y: where he aims, on the 720 screen)


func _initialize() -> void:
	seed(12345)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--cam="):
			cam = a.substr(6)
		if a == "--nofx":
			nofx = true
		if a.begins_with("--dist="):
			dist = a.substr(7).to_float()
		if a.begins_with("--mouse="):
			var xy := a.substr(8).split(",")
			mouse = Vector2(xy[0].to_float(), xy[1].to_float())
		if a.begins_with("--height="):
			height = a.substr(9).to_float()
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)
	RenderingServer.frame_post_draw.connect(_after_draw)


func _press(action: String, pressed: bool) -> void:
	var ab: ElementalAbilities = main.get("_abilities")
	if action == "COLD":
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
	if frame >= 2:
		main.set("_mouse", mouse)
	w.mana = 100.0
	if nofx:
		var ab: ElementalAbilities = main.get("_abilities")
		ab._motes.clear()
		if ab._gather_orb != null:
			ab._gather_orb.layers = 0
	for st: Array in SCRIPT_STEPS:
		var at: int = st[0]
		var action: String = st[1]
		var pressed: bool = st[2]
		if at == frame:
			_press(action, pressed)
	if (frame >= 40 and frame <= 90) or (frame >= 210 and frame <= 520):
		_log(w)
	if frame == 64 or frame == 300:
		var sk := w._skinned
		var fr := sk._push_frame()
		var ahead_w: Vector3 = sk.rig.skeleton.global_basis * fr[2]
		var caster: Caster = main.get("_caster")
		var aim: Vector3 = caster.camera_rig.aim_point - w.position
		print("DIR F%d yaw %.1f push %.1f aim %.1f body_yaw %.1f" % [frame, rad_to_deg(w.yaw),
			rad_to_deg(atan2(ahead_w.x, ahead_w.z)), rad_to_deg(atan2(aim.x, aim.z)), rad_to_deg(sk._body_yaw())])
	if frame >= 30:
		var hs := w._skinned._push_hands
		print("H%d %.4f %.4f %.4f %.4f %.4f %.4f %.3f" % [frame, hs[0].x, hs[0].y, hs[0].z, hs[1].x, hs[1].y, hs[1].z,
			w._skinned._cast_t])
	if frame >= 210 and frame <= 240 and frame % 2 == 0:
		print("F%d busy %s swinging %s cast_t %.3f sword %s" % [frame, w.sword_busy(), w._skinned.swinging(),
			w._skinned._cast_t, w._skinned.sword_out()])
	if cam != "game" and frame >= 3:
		var turn := 0.0
		match cam:
			"back": turn = PI
			"side": turn = PI * 0.5
			"threeq": turn = -0.7
		var yaw := w.yaw + turn
		var tilt := 0.18
		if cam == "top":  # (the game's view, closer: turned 45 deg, looking down 38 deg; fixed, not turning with him)
			yaw = PI * 0.25
			tilt = deg_to_rad(38.0)
		var center := w.position + Vector3(0, height, 0)
		var eye := center + Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt)) * dist
		InspectCamera.active = true
		InspectCamera.yaw = yaw
		InspectCamera.tilt = tilt
		InspectCamera.dist = dist
		var rig_cam: CameraRig = main.get("_camera")
		rig_cam.close_up(eye, center, 40.0)
	if frame % STEP == 0 and out != "":
		pending = "%s/%04d.jpg" % [out, frame]
	return false


## The arms' numbers: each elbow's bend (deg), each wrist from the middle of the shoulders (m: up, ahead, out to his
## left), the gap between the wrists, the sword shown.
func _log(w: Wizard) -> void:
	var sk: WandererSkinned = w._skinned
	var rig := sk.rig
	var line := "F%d t=%.3f" % [frame, sk._cast_t]
	var hands := sk._push_hands
	for side in 2:
		var arm := rig.left if side == 0 else rig.right
		var a := rig.global[arm[1]].origin
		var b := rig.global[arm[2]].origin
		var c := rig.global[arm[3]].origin
		var bend := rad_to_deg((b - a).angle_to(c - b))
		var hv := hands[side]
		line += "  %s elbow %5.1f wrist (%.2f %.2f %.2f) reach %.3f/%.3f" % ["L" if side == 0 else "R", bend, hv.x, hv.y,
			hv.z, a.distance_to(c), a.distance_to(b) + b.distance_to(c)]
	var fr := sk._push_frame()
	for side in 2:
		var rel: Vector3 = rig.global[(rig.left if side == 0 else rig.right)[1]].origin - fr[0]
		line += "  sh%d (%.2f %.2f %.2f)" % [side, rel.dot(fr[1]), rel.dot(fr[2]), rel.dot(fr[3])]
	# how far each hand (wrist, knuckle) is from his body's middle line (hips to chest), across: under about 0.2 m it
	# is inside his belly
	var hips := rig.global[rig.hips].origin
	var chest := rig.global[rig.spine2].origin
	for side in 2:
		var arm := rig.left if side == 0 else rig.right
		var near := 9.0
		for b: int in [arm[3], rig.find(("Left" if side == 0 else "Right") + "HandIndex1")]:
			var p: Vector3 = rig.global[b].origin
			var q := Geometry3D.get_closest_point_to_segment(p, hips, chest)
			near = minf(near, (p - q).length())
		line += "  body%d %.3f" % [side, near]
	line += "  gap %.3f sword %s" % [hands[0].distance_to(hands[1]), sk.sword_out()]
	print(line)


func _after_draw() -> void:
	if pending != "":
		get_root().get_texture().get_image().save_jpg(pending, 0.9)
		pending = ""
	if frame >= FRAMES:
		quit(0)
