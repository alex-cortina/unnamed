extends SceneTree
## A golden recording of the player's moves, to prove a code change keeps the feel exactly: a fixed run of inputs
## (running, stopping, the combo, the dash attack, the special, the boulder throw, dodges, a dodge mid-hold) in the
## desert with two zombies, at a fixed 60 fps, with the random numbers seeded. Every frame it writes his place,
## facing, speed, his pose (a sum over his bones' turns), what his sword and spells are doing, the sounds that start,
## the mana and the zombies' health, to OUT (a file path). Run it before and after a change and compare the files:
## they must be the same, line for line.
##   godot --path game --headless --fixed-fps 60 -s res://tests/golden_moves.gd -- --out=C:/path/golden.txt

const FRAMES := 900
## Inputs: [frame, action, pressed]. Actions: move_* and the game's own (swing, dash), "Q" the special, "R" a right
## click (the spell: the boulder throw).
const SCRIPT_STEPS: Array = [
	[20, "move_up", true], [70, "move_up", false],                     # a run, and its stop
	[110, "swing", true], [130, "swing", true], [150, "swing", true],    # the combo
	[230, "move_right", true], [232, "dash", true], [238, "swing", true], [260, "move_right", false],   # dash attack
	[320, "Q", true],                                                     # the special
	[400, "R", true],                                                     # the boulder
	[430, "move_left", true], [470, "move_left", false],                 # walking while holding it
	[520, "R", true], [545, "dash", true],                               # a dodge mid-hold: it crumbles
	[600, "move_down", true], [612, "Q", true], [640, "move_down", false],   # the special from a run
	[700, "swing", true], [705, "swing", true], [710, "swing", true],    # mashed clicks
	[780, "dash", true], [781, "swing", true],                           # dash attack at once
]

var main: Node
var frame := 0
var lines := PackedStringArray()
var _out := ""
var steps := 0


func _initialize() -> void:
	seed(12345)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)


func _press(action: String, pressed: bool) -> void:
	if action == "Q":
		var k := InputEventKey.new()
		k.keycode = KEY_Q
		k.pressed = pressed
		Input.parse_input_event(k)
		return
	if action == "R":
		var c: Caster = main.get("_caster")
		c.rock_unlocked = true
		c.throw_rock()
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
	Input.parse_input_event(e)
	var up := InputEventAction.new()
	up.action = StringName(action)
	Input.parse_input_event(up)


func _f(v: float) -> String:
	return "%.3f" % v


func _process(_delta: float) -> bool:
	frame += 1
	var wv: Variant = main.get("_wizard")
	if not wv is Wizard:
		return frame > 600
	var w: Wizard = wv
	if frame == 1:
		main.set("_mouse", Vector2(640, 200))
		var first: WandererSkinned = w.get("_skinned")
		first.stepped.connect(func() -> void: steps += 1)
		for i in 2:
			main.call("_spawn_zombie")
	for st: Array in SCRIPT_STEPS:
		var at: int = st[0]
		var action: String = st[1]
		var pressed: bool = st[2]
		if at == frame:
			_press(action, pressed)
	var sv: Variant = w.get("_skinned")
	var s: WandererSkinned = sv
	var skv: Variant = s.get("_skeleton")
	var sk: Skeleton3D = skv
	var pose := 0.0
	for b in sk.get_bone_count():
		var q := sk.get_bone_pose_rotation(b)
		pose += absf(q.x) + absf(q.y) * 2.0 + absf(q.z) * 3.0
	var c: Caster = main.get("_caster")
	var zs := PackedStringArray()
	for n in get_root().get_tree().get_nodes_in_group(&"enemies"):
		zs.append("%.0f" % (n as Zombie).health)
	# the sounds: each player's pitch and loudness as last set (they are set as a sound starts; the audio thread's own
	# timing is not steady enough to record), and the footsteps so far
	var sounds := PackedStringArray()
	for p in main.find_children("*", "AudioStreamPlayer", true, false):
		var ap := p as AudioStreamPlayer
		sounds.append(_f(ap.pitch_scale) + "/" + "%.1f" % ap.volume_db)
	sounds.append("steps %d" % steps)
	lines.append("%d pos %s,%s yaw %s vel %s pose %s cut %s swing %d special %s rock %s mana %s zombies %s sounds %s" % [
		frame, _f(w.position.x), _f(w.position.z), _f(w.yaw), _f(Vector2(w.vel.x, w.vel.z).length()), "%.2f" % pose,
		s.cutting(), s.swing_index(), s.special_swing(), c.rock_holding, _f(w.mana), ",".join(zs), ",".join(sounds)])
	if frame >= FRAMES:
		if _out != "":
			var fh := FileAccess.open(_out, FileAccess.WRITE)
			fh.store_string("\n".join(lines) + "\n")
			fh.close()
		print("GOLDEN %d frames written" % lines.size())
		quit(0)
	return false
