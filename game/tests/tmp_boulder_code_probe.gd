extends SceneTree
## Temporary probe (boulder code map): boots the desert stage like review_capture.gd, clicks the boulder standing
## (and later walking), and prints one line per frame: the move's timers, the cast pose, the arm weight, the rock,
## the left hand, the head and the left fingers' curl.
##   godot --headless --path game --fixed-fps 60 -s res://tests/tmp_boulder_code_probe.gd

var main: Node
var frame := 0
const CLICK_STAND := 120
const CLICK_WALK := 300
const WALK_FROM := 270


func _initialize() -> void:
	seed(12345)
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)


func _deg(q: Quaternion) -> float:
	return rad_to_deg(q.normalized().get_angle())


func _process(_delta: float) -> bool:
	frame += 1
	var wv: Variant = main.get("_wizard")
	if not wv is Wizard:
		return frame > 600
	var w: Wizard = wv
	var c: Caster = main.get("_caster")
	if frame == 2:
		w.max_health = 1.0e9
		w.health = w.max_health
		main.set("demo_input_only", true)
		main.set("ignore_focus_loss", true)
		main.set("_mouse", Vector2(640, 200))
	if frame == CLICK_STAND or frame == CLICK_WALK:
		c.rock_unlocked = true
		w.mana = w.max_mana
		c.throw_rock()
		print("CLICK at frame ", frame)
	if frame == WALK_FROM:
		Input.action_press("move_up")
	if frame == CLICK_WALK + 110:
		Input.action_release("move_up")
	var s: WandererSkinned = w.get("_skinned")
	var rig := s.rig
	var since: float = c.get("_rock_since")
	var log_on := (frame >= CLICK_STAND - 2 and frame <= CLICK_STAND + 80) or (frame >= CLICK_WALK - 2 and frame <= CLICK_WALK + 80)
	if log_on:
		var rocks: Rocks = main.get("_rocks")
		var rp := rocks.held_position()
		var hand := s.left_hand.global_position
		var head_i := rig.bone("Head")
		var head := rig.skeleton.global_transform * rig.global[head_i].origin
		var rhand := rig.skeleton.global_transform * rig.global[rig.right[3]].origin
		var idx := rig.find("LeftHandIndex1")
		var thumb := rig.find("LeftHandThumb1")
		var curl_i := _deg(rig.rest_rot[idx].inverse() * rig.rot[idx]) if idx >= 0 else -1.0
		var curl_t := _deg(rig.rest_rot[thumb].inverse() * rig.rot[thumb]) if thumb >= 0 else -1.0
		var cp := w.cast_pose
		var armw: float = s.get("_arm_w")
		var mv: float = s.get("_move")
		var ra: float = s.get("_run_amount")
		print("f=%d since=%.3f hold=%s pend=%s throw_t=%.3f armw=%.3f pose=[%s] spd=%.2f move=%.2f run=%.2f rock=(%.2f,%.2f,%.2f) hand=(%.2f,%.2f,%.2f) rhand_y=%.2f head=(%.2f,%.2f,%.2f) hand-rock=%.2f head-rock=%.2f idx1=%.1f thumb1=%.1f yaw=%.2f" % [
			frame, since, c.rock_holding, c.get("_rock_pending"), c.throw_t, armw,
			", ".join(Array(cp).map(func(v: float) -> String: return "%.2f" % v)),
			Vector2(w.vel.x, w.vel.z).length(), mv, ra,
			rp.x, rp.y, rp.z, hand.x, hand.y, hand.z, rhand.y, head.x, head.y, head.z,
			hand.distance_to(rp) if rp != Vector3.ZERO else -1.0, head.distance_to(rp) if rp != Vector3.ZERO else -1.0,
			curl_i, curl_t, w.yaw])
	return frame > CLICK_WALK + 90
