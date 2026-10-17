extends SceneTree
## Body parity check (dev tool): plays one fixed fight (the golden recording's moves, then the fireball's charge and
## throw, then a thrown spell) at a fixed 60 fps with the random numbers seeded, with no enemies (--zombies adds two), and records the player's pose every
## frame: each bone's pose in skeleton space, the sword's blade, his place and facing. At the frames in SHOTS it also
## saves a close-up picture (through the inspect camera).
##   godot --path game --fixed-fps 60 --resolution 960x720 -s res://tests/parity_moves.gd -- --out=DIR

const FRAMES := 1082
## Inputs: [frame, action, pressed], as golden_moves.gd's (its first 900 frames), then the spells.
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
## Pictures: [frame, label].
const SHOTS: Array = [
	[15, "idle"], [50, "run"], [80, "stop_a"], [90, "stop_b"],
	[126, "swing1_strike"], [146, "swing2"], [168, "swing3"], [190, "combo_end"],
	[244, "dash_attack_a"], [254, "dash_attack_b"],
	[328, "special_dash"], [342, "special_slash"],
	[418, "boulder_hold"], [450, "boulder_walk"], [463, "boulder_throw"], [548, "dodge_mid_hold"],
	[622, "special_from_run"], [708, "mash"], [786, "dash_attack_instant"],
	[930, "fire_charge_walk"], [955, "fire_charge_full"], [964, "fire_throw"], [975, "fire_follow"],
	[1026, "cold_cast"], [1040, "cold_follow"],
]

var main: Node
var frame := 0
var lines := PackedStringArray()
var _out := ""
var _shot_at: Dictionary[int, String] = {}


func _initialize() -> void:
	seed(12345)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	for s: Array in SHOTS:
		var at: int = s[0]
		var label: String = s[1]
		_shot_at[at] = label
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)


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


func _q(q: Quaternion) -> String:
	return "%.5f %.5f %.5f %.5f" % [q.x, q.y, q.z, q.w]


func _v(v: Vector3) -> String:
	return "%.4f %.4f %.4f" % [v.x, v.y, v.z]


func _process(_delta: float) -> bool:
	frame += 1
	var wv: Variant = main.get("_wizard")
	if not wv is Wizard:
		return frame > 600
	var w: Wizard = wv
	var s: WandererSkinned = w.get("_skinned")
	var sk: Skeleton3D = s.rig.skeleton
	if frame == 1:
		w.max_health = 1.0e9   # (the zombies must not end the fight early)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--calm-arms="):   # (calm arms on the new body at this share; 1: off)
				s.calm_arms = a.substr(12).to_float()
		main.set("demo_input_only", true)   # (the real mouse over the window must not aim him: the scripted inputs only)
		main.set("ignore_focus_loss", true)   # another test window must not release this recording's held inputs
		w.health = w.max_health
		main.set("_mouse", Vector2(640, 200))
		if "--zombies" in OS.get_cmdline_user_args():   # (off by default: a hit on one body and a near miss on the
			for i in 2:                                  # other changes the hit pauses, and the runs fall out of step)
				main.call("_spawn_zombie")
		var rest := PackedStringArray()
		for b in sk.get_bone_count():
			var t := sk.get_bone_global_rest(b)
			rest.append("%s %s %s %d" % [sk.get_bone_name(b), _q(t.basis.get_rotation_quaternion()), _v(t.origin), sk.get_bone_parent(b)])
		lines.append("REST " + " | ".join(rest))
	for st: Array in SCRIPT_STEPS:
		var at: int = st[0]
		var action: String = st[1]
		var pressed: bool = st[2]
		if at == frame:
			_press(action, pressed)
	var bones := PackedStringArray()
	for b in sk.get_bone_count():
		var t := sk.get_bone_global_pose(b)
		bones.append(_q(t.basis.get_rotation_quaternion()) + " " + _v(t.origin))
	var blade := "-"
	if s.sword_out():
		var to_sk := sk.global_transform.affine_inverse()
		var pts := s.blade_points()
		blade = _v(to_sk * pts[0]) + " " + _v(to_sk * pts[1])
	lines.append("%d pos %s yaw %.4f blade %s bones %s" % [frame, _v(w.position), w.yaw, blade, " | ".join(bones)])
	# the close-up: the inspect camera, aimed at his front-right, from the frame before a shot to the frame after it
	# (the picture drawn at the shot's frame is read one frame later)
	var shooting := _out != "" and (_shot_at.has(frame + 1) or _shot_at.has(frame))
	InspectCamera.active = shooting
	if shooting:
		InspectCamera.yaw = w.yaw - 0.7
		InspectCamera.tilt = 0.3
		InspectCamera.dist = 4.3
	if _shot_at.has(frame - 1) and _out != "":
		get_root().get_texture().get_image().save_png("%s/%04d_%s.png" % [_out, frame - 1, _shot_at[frame - 1]])
	if frame >= FRAMES:
		if _out != "":
			var fh := FileAccess.open(_out + "/pose.txt", FileAccess.WRITE)
			fh.store_string("\n".join(lines) + "\n")
			fh.close()
		print("PARITY %d frames written" % lines.size())
		quit(0)
	return false

