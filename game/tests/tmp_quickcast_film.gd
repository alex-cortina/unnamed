extends SceneTree
## Temporary (Lightning Bolt quick cast): boots the desert stage, equips Lightning Bolt, clicks at --clicks=f1,f2,...
## (frames), optionally walking (--move=1), and prints one line per frame: time since the last click, the left fist's
## reach (from the chest, along the aim and up), its speed, the biggest left-arm bone turn this frame (a snap shows as
## a spike), and ZAP on the frame the zap leaves (with the fist's place). --out=DIR films every 2 frames.
##   godot --path game --fixed-fps 60 --resolution 1280x720 -s res://tests/tmp_quickcast_film.gd -- --clicks=60 --cam=front

var main: Node
var frame := 0
var out := ""
var cam := "game"
var move := false
var move_dir := "move_right"  # --dir=up|down|left|right: the key held with --move=1
var clicks: Array[int] = []
var swings: Array[int] = []
var dashes: Array[int] = []
var spell := &"lightning"  # --spell=cold: Cold Bolt's toss
var rock := false  # --rock=1: the boulder throw (no spell equipped) instead of Lightning Bolt
var _was_holding := false
var end := 0
var pending := ""
var _last_hand := Vector3.ZERO
var _last_rot: Array[Quaternion] = []
var _last_hand_rot := Quaternion()
var _last_bone_rot: Array[Quaternion] = []
var _last_click := -1
var _was_delay := -1.0


func _initialize() -> void:
	seed(12345)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--cam="):
			cam = a.substr(6)
		if a.begins_with("--spell="):
			spell = StringName(a.substr(8))
		if a.begins_with("--rock="):
			rock = a.substr(7) == "1"
		if a.begins_with("--dir="):
			move_dir = "move_" + a.substr(6)
		if a.begins_with("--move="):
			move = a.substr(7) == "1"
		if a.begins_with("--swing="):
			for c in a.substr(8).split(","):
				swings.append(c.to_int())
		if a.begins_with("--dash="):
			for c in a.substr(7).split(","):
				dashes.append(c.to_int())
		if a.begins_with("--clicks="):
			for c in a.substr(9).split(","):
				clicks.append(c.to_int())
	end = clicks.max() + 60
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
		w.max_mana = 1.0e6
		main.set("demo_input_only", true)
		main.set("ignore_focus_loss", true)
		if not rock:
			ab.equip(spell, &"spell")
		else:
			var c0: Caster = main.get("_caster")
			c0.rock_unlocked = true
	if frame >= 2:
		w.mana = w.max_mana
		var sp := camera.unproject_position(w.position + Vector3.UP * 1.0)
		main.set("_mouse", sp + Vector2(0, 260))
	if move and frame >= 20:
		Input.action_press(move_dir)
	for pair: Array in [[swings, &"swing"], [dashes, &"dash"]]:
		var at: Array[int] = pair[0]
		for down: bool in [true, false]:
			if frame - (0 if down else 2) in at:
				var ev := InputEventAction.new()
				ev.action = pair[1]
				ev.pressed = down
				ev.device = DemoDriver.DEVICE
				main.call("_unhandled_input", ev)
	if frame in clicks:
		if rock:
			var c1: Caster = main.get("_caster")
			c1.throw_rock()
		else:
			ab.press_cast()
		_last_click = frame
	if cam == "front" and frame >= 3:
		var yaw := w.yaw + 0.6
		var center := w.position + Vector3(0, 0.95, 0)
		var eye := center + Vector3(sin(yaw) * cos(0.18), sin(0.18), cos(yaw) * cos(0.18)) * 3.2
		InspectCamera.active = true
		InspectCamera.yaw = yaw
		InspectCamera.tilt = 0.18
		InspectCamera.dist = 3.2
		camera.close_up(eye, center, 40.0)
	var s: WandererSkinned = w.get("_skinned")
	var xf := s.rig.skeleton.global_transform
	var hand := s.left_hand.global_position
	var hv := (hand - _last_hand) * 60.0
	_last_hand = hand
	var bones: Array[int] = [s.rig.left[0], s.rig.left[1], s.rig.left[2], s.rig.left[3]]
	var turn := 0.0
	if _last_rot.size() == bones.size():
		for k in bones.size():
			turn = maxf(turn, rad_to_deg(_last_rot[k].angle_to(s.rig.rot[bones[k]])))
	var bt := ""
	for bi in 4:
		var bq := s.rig.global[s.rig.left[bi]].basis.get_rotation_quaternion()
		if _last_bone_rot.size() == 4:
			bt += "%.0f," % rad_to_deg(_last_bone_rot[bi].angle_to(bq))
		if _last_bone_rot.size() < 4:
			_last_bone_rot.append(bq)
		else:
			_last_bone_rot[bi] = bq
	var hand_turn := 0.0
	if _last_hand_rot != Quaternion():
		hand_turn = rad_to_deg(_last_hand_rot.angle_to(s.rig.global[s.rig.left[3]].basis.get_rotation_quaternion()))
	_last_hand_rot = s.rig.global[s.rig.left[3]].basis.get_rotation_quaternion()
	_last_rot.clear()
	for b in bones:
		_last_rot.append(s.rig.rot[b])
	var delay: float = ab.get("_bolt_delay")
	var zap := _was_delay >= 0.0 and delay < 0.0
	_was_delay = delay
	if frame >= 60 and frame <= end:
		var chest := xf * s.rig.global[s.rig.spine[2]].origin
		var f3 := Vector3(sin(w.yaw), 0, cos(w.yaw))
		var rel := hand - chest
		var line := "bone_turns=%s " % bt + "hand_turn=%.0f " % hand_turn + "swinging=%s " % w.sword_busy() + "f=%d t=%.3f casting=%s reach_fwd=%.2f up=%.2f side=%.2f hand_spd=%.2f arm_turn=%.1fdeg" % [
			frame, (frame - _last_click) / 60.0, s.casting(), rel.dot(f3), rel.y, rel.dot(Vector3.UP.cross(f3)), hv.length(), turn]
		var sh := xf * s.rig.global[s.rig.left[1]].origin
		var rs := hand - sh
		var hz := Vector2(rs.dot(f3), rs.dot(Vector3.UP.cross(f3)))
		line += " from_shoulder fwd=%.2f up=%.2f left=%.2f yaw_off=%.0fdeg pitch=%.0fdeg" % [hz.x, rs.y, hz.y, rad_to_deg(atan2(hz.y, hz.x)), rad_to_deg(atan2(rs.y, hz.length()))]
		var cl := xf.basis * (s.rig.chest_frame() * s.rig.to_left)
		var wl := Vector3.UP.cross(f3)
		line += " chest_off=%.0fdeg aimyaw=%.2f vel=(%.1f,%.1f)" % [rad_to_deg(atan2(cl.dot(f3), cl.dot(wl))), w.yaw, w.vel.x, w.vel.z]
		var fa := xf * s.rig.global[s.rig.left[2]].origin
		var wr := xf * s.rig.global[s.rig.left[3]].origin
		var mid := xf * s.rig.global[s.rig.find("LeftHandIndex1")].origin
		line += " wrist_bend=%.0fdeg hand_down=%.2f" % [rad_to_deg((wr - fa).angle_to(mid - wr)), (mid - wr).normalized().y]
		var tip := xf * s.rig.global[s.rig.find("LeftHandIndex4")].origin
		line += " curl=%.0fdeg" % rad_to_deg((mid - wr).angle_to(tip - mid))
		var th := xf * s.rig.global[s.rig.find("LeftHandThumb1")].origin
		var pn := (mid - wr).cross(th - wr).normalized()
		var sh2 := xf * s.rig.global[s.rig.left[1]].origin
		line += " palm_fwd=%.2f palm_up=%.2f elbow=%.0fdeg" % [pn.dot(f3), pn.y, rad_to_deg((fa - sh2).angle_to(wr - fa))]
		var ch_l := xf.basis * (s.rig.chest_frame() * s.rig.to_left)
		line += " chest_twist=%.0fdeg" % rad_to_deg(atan2(ch_l.dot(f3), ch_l.dot(Vector3.UP.cross(f3))))
		if zap or (frame - _last_click) == 17:
			var sky: SkyStrike = ab.get("_sky")
			for st: SkyStrike.Strike in sky._strikes:
				if st.age >= 0.0:
					line += " GLOW_AABB=%s CORE_AABB=%s" % [st.glow.get_aabb(), st.core.get_aabb()]
		# the hand's twist about the forearm's line, against its rest twist (swing-twist of its local turn from rest)
		var hb := s.rig.left[3]
		var dq := s.rig.rest_rot[hb].inverse() * s.rig.rot[hb]
		var axis := s.rig.rest_pos[s.rig.find("LeftHandIndex1")].normalized()
		var proj := Vector3(dq.x, dq.y, dq.z).dot(axis)
		var tw := Quaternion(axis.x * proj, axis.y * proj, axis.z * proj, dq.w).normalized()
		var fb := s.rig.left[2]
		var dqf := s.rig.rest_rot[fb].inverse() * s.rig.rot[fb]
		var axf := s.rig.rest_pos[hb].normalized()
		var pf := Vector3(dqf.x, dqf.y, dqf.z).dot(axf)
		var twf := Quaternion(axf.x * pf, axf.y * pf, axf.z * pf, dqf.w).normalized()
		var aim_left := Vector3.UP.cross(f3).normalized()
		var wr_rel := wr - (xf * s.rig.global[s.rig.left[1]].origin)
		line += " hand_out_left=%.2f hand_up=%.2f hand_ahead=%.2f" % [wr_rel.dot(aim_left), wr_rel.y, wr_rel.dot(f3)]
		line += " wrist_twist=%.0fdeg fore_twist=%.0fdeg" % [rad_to_deg(tw.get_angle()) * signf(proj), rad_to_deg(twf.get_angle()) * signf(pf)]
		var hp := xf * s.rig.global[s.rig.hips].origin
		var lf := xf * s.rig.global[s.rig.legs[0][2]].origin
		var rf := xf * s.rig.global[s.rig.legs[1][2]].origin
		var rh := xf * s.rig.global[s.rig.right[3]].origin
		var grip := (xf * s.rig.global[s.rig.left[2]].origin).lerp(wr, 0.15) - Vector3.UP * 0.04
		var rsh := xf * s.rig.global[s.rig.right[1]].origin
		var rel2 := xf * s.rig.global[s.rig.right[2]].origin
		line += " rarm_len=%.2f rsh_grip=%.2f rpalm_grip=%.2f" % [rsh.distance_to(rel2) + rel2.distance_to(rh), rsh.distance_to(grip), (xf * s.rig.global[s.rig.find("RightHandIndex1")].origin).lerp(rh, 0.5).distance_to(grip)]
		var hd := xf * s.rig.global[s.rig.bone("Head")].origin
		var tip2 := xf * s.rig.global[s.rig.find("LeftHandIndex4")].origin
		line += " head_y=%.2f wrist_y=%.2f tip_y=%.2f elbow2=%.0fdeg" % [hd.y, wr.y, tip2.y, rad_to_deg((fa - (xf * s.rig.global[s.rig.left[1]].origin)).angle_to(wr - fa))]
		line += " hips_y=%.3f lfoot=(%.3f,%.3f,%.3f) rfoot=(%.3f,%.3f,%.3f) rhand_grip=%.2f" % [hp.y, lf.x, lf.y, lf.z, rf.x, rf.y, rf.z, rh.distance_to(grip)]
		if rock:
			var c: Caster = main.get("_caster")
			var rocks: Rocks = main.get("_rocks")
			if c.rock_holding:
				var rp := rocks.held_position()
				var to_rock := (rp - hand).normalized()
				var shr := rp - sh
				line += " hand_rock=%.2f palm_at_rock=%.2f rock_down=%.0fdeg hand_down_from_sh=%.0fdeg" % [hand.distance_to(rp), absf(pn.dot(to_rock)), rad_to_deg(atan2(-shr.y, Vector2(shr.x, shr.z).length())), rad_to_deg(atan2(-rs.y, Vector2(rs.x, rs.z).length()))]
			if _was_holding and not c.rock_holding:
				line += " LAUNCH"
			_was_holding = c.rock_holding
		if zap:
			line += " ZAP hand_y=%.2f shoulder_y=%.2f" % [hand.y, sh.y]
		print(line)
		if out != "" and frame % 2 == 0:
			pending = "%s/%04d.jpg" % [out, frame]
	return frame > end


func _after_draw() -> void:
	if pending != "":
		get_root().get_texture().get_image().save_jpg(pending, 0.85)
		pending = ""
