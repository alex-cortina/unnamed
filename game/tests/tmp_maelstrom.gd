extends SceneTree
## Temporary (Maelstrom): boots the desert stage, gives him water's special spell, stands three zombies (still: their
## AI off) round the spot under the mouse, presses E at --press=F (frames) and prints one line per frame: mana, how
## far he moved (he should stand still while casting), whether the whirlpool is open, each zombie's distance from the
## spot and health, and wet. --dash=F dodges then (a dodge cuts the cast short); --move=1 holds a move key;
## --out=DIR films every 2 frames.
##   godot --path game --fixed-fps 60 --resolution 1280x720 -s res://tests/tmp_maelstrom.gd -- --press=60

var main: Node
var frame := 0
var presses: Array[int] = []
var dashes: Array[int] = []
var move := false
var out := ""
var pending := ""
var zombies: Array[Zombie] = []
var spot := Vector3.ZERO
var last_pos := Vector3.ZERO


func _initialize() -> void:
	seed(7)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--press="):
			for c in a.substr(8).split(","):
				presses.append(c.to_int())
		if a.begins_with("--dash="):
			for c in a.substr(7).split(","):
				dashes.append(c.to_int())
		if a.begins_with("--move="):
			move = a.substr(7) == "1"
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
	var camera: CameraRig = main.get("_camera")
	var ab: ElementalAbilities = main.get("_abilities")
	if frame == 2:
		w.max_health = 1.0e9
		w.health = w.max_health
		main.set("demo_input_only", true)
		main.set("ignore_focus_loss", true)
		ab.equip(&"water", &"special_spell")
	if frame >= 2:
		var sp := camera.unproject_position(w.position + Vector3.UP * 1.0)
		main.set("_mouse", sp + Vector2(0, 260))
	if frame == 20:
		spot = camera.aim_point
		spot.y = 0.0
		for off: Vector3 in [Vector3(1.6, 0, 0), Vector3(-1.2, 0, 0.9), Vector3(0.3, 0, -2.6)]:
			var z := Zombie.new()
			z.target = w
			var world: Node = main.get("_world")
			world.add_child(z)
			z.position = spot + off
			z.health = 10000.0
			z.set_process(false)
			zombies.append(z)
		w.mana = w.max_mana
		last_pos = w.position
	if move and frame >= 20:
		Input.action_press("move_right")
	for f in dashes:
		if frame == f:
			var ev := InputEventAction.new()
			ev.action = &"dash"
			ev.pressed = true
			ev.device = DemoDriver.DEVICE
			main.call("_unhandled_input", ev)
		if frame == f + 2:
			var ev2 := InputEventAction.new()
			ev2.action = &"dash"
			ev2.pressed = false
			ev2.device = DemoDriver.DEVICE
			main.call("_unhandled_input", ev2)
	if frame in presses:
		var key := InputEventKey.new()
		key.keycode = KEY_E
		key.physical_keycode = KEY_E
		key.pressed = true
		key.device = DemoDriver.DEVICE
		main.call("_unhandled_input", key)
	if frame >= 20 and frame <= (presses.max() if not presses.is_empty() else 60) + 300:
		var mael: Maelstrom = ab.get("_maelstrom")
		var pools: Array = mael.get("_pools")
		var line := "f=%d mana=%.0f casting=%s pools=%d moved=%.3f" % [frame, w.mana, mael.casting(), pools.size(), w.position.distance_to(last_pos) * 60.0]
		last_pos = w.position
		for z in zombies:
			var d := Vector2(z.position.x - spot.x, z.position.z - spot.z).length()
			line += " z(d=%.2f hp=%.0f wet=%.1f)" % [d, z.health, z.wet_left]
		print(line)
		if out != "" and frame % 2 == 0:
			pending = "%s/%04d.jpg" % [out, frame]
	return frame > (presses.max() if not presses.is_empty() else 60) + 300


func _after_draw() -> void:
	if pending != "":
		get_root().get_texture().get_image().save_jpg(pending, 0.85)
		pending = ""
