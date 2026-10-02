extends SceneTree
## (temp) runs straight, stops, stands; per frame: how far each cape chain's tip swings from where the body would hold
## it (cm, measured after the cloth physics), and his speed and facing. Optional --stiff=X --drag=X --grav=X.

var main: Main
var frame := 0
var sim: SpringBoneSimulator3D
var skel: Skeleton3D
var tips: PackedInt32Array = []
var roots: PackedInt32Array = []   # each chain's second bone: how far the top of the chain swings
var root_worst := 0.0
var root_sum := 0.0
var worst := 0.0
var sum := 0.0
var count := 0


func _initialize() -> void:
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate() as Main
	get_root().add_child(main)


func _measure() -> void:
	var line := "F %3d" % frame
	var w: Wizard = main._wizard
	line += " speed %.1f yaw %.2f |" % [Vector2(w.vel.x, w.vel.z).length(), w.yaw]
	var frame_worst := 0.0
	for t in tips:
		# where the tip would be if the whole chain moved rigidly with what it hangs from, vs where the physics put it
		var par := _hang(t)
		var held := skel.get_bone_global_pose(par) * skel.get_bone_global_rest(par).affine_inverse() * skel.get_bone_global_rest(t)
		var d := (skel.get_bone_global_pose(t).origin - held.origin).length() * 100.0
		frame_worst = maxf(frame_worst, d)
		line += " %4.0f" % d
	var root_frame := 0.0
	for r in roots:
		var par_r := _hang(r)
		var held_r := skel.get_bone_global_pose(par_r) * skel.get_bone_global_rest(par_r).affine_inverse() * skel.get_bone_global_rest(r)
		root_frame = maxf(root_frame, (skel.get_bone_global_pose(r).origin - held_r.origin).length() * 100.0)
	root_worst = maxf(root_worst, root_frame)
	root_sum += root_frame
	worst = maxf(worst, frame_worst)
	sum += frame_worst
	count += 1
	if frame % 3 == 0:
		print(line)


## The body bone a cape bone's chain hangs from.
func _hang(b: int) -> int:
	var p := skel.get_bone_parent(b)
	while skel.get_bone_name(p).contains("Cape"):
		p = skel.get_bone_parent(p)
	return p


func _process(_d: float) -> bool:
	frame += 1
	if frame == 2:
		main.demo_input_only = true
		main.ignore_focus_loss = true
		main.set("_mouse", Vector2(640, 200))
		var w: Wizard = main._wizard
		var body: WandererSkinned = w.get("_skinned")
		skel = body.rig.skeleton
		for n in skel.find_children("*", "SpringBoneSimulator3D", false, false):
			sim = n as SpringBoneSimulator3D
		for a in OS.get_cmdline_user_args():
			for s in sim.setting_count:
				if a.begins_with("--stiff="): sim.set_stiffness(s, a.substr(8).to_float())
				if a.begins_with("--drag="): sim.set_drag(s, a.substr(7).to_float())
				if a.begins_with("--grav="): sim.set_gravity(s, a.substr(7).to_float())
				if a == "--nocol":
					sim.set_enable_all_child_collisions(s, false)
				if a.begins_with("--root="):
					var c := Curve.new()
					c.add_point(Vector2(0, 1.0))
					c.add_point(Vector2(1, a.substr(7).to_float()))
					sim.set_stiffness_damping_curve(s, c)
				if a == "--center-chest":
					sim.set_center_from(s, SpringBoneSimulator3D.CENTER_FROM_BONE)
					sim.set_center_bone(s, skel.find_bone("mixamorig_Spine2"))
				if a == "--center-hips":
					sim.set_center_from(s, SpringBoneSimulator3D.CENTER_FROM_BONE)
					sim.set_center_bone(s, skel.find_bone("mixamorig_Hips"))
		if "--noarms" in OS.get_cmdline_user_args() or "--nolegs" in OS.get_cmdline_user_args() or "--nobody" in OS.get_cmdline_user_args():
			for c in sim.get_children():
				var cap := c as SpringBoneCollisionCapsule3D
				var bn := skel.get_bone_name(cap.bone)
				var is_arm := bn.contains("Arm")
				var is_leg := bn.contains("Leg")
				var gone := ("--noarms" in OS.get_cmdline_user_args() and is_arm) or ("--nolegs" in OS.get_cmdline_user_args() and is_leg) 					or ("--nobody" in OS.get_cmdline_user_args() and not is_arm and not is_leg)
				if gone:
					sim.remove_child(cap)
					cap.free()
			for s in sim.setting_count:
				sim.set_enable_all_child_collisions(s, false)
				sim.set_enable_all_child_collisions(s, true)
		for c in sim.get_children():
			var cap := c as SpringBoneCollisionCapsule3D
			if "--bigcap" in OS.get_cmdline_user_args():
				cap.radius *= 3.0
				cap.height *= 1.5
			if frame == 2 and "--list" in OS.get_cmdline_user_args():
				print("CAPSULE %s r %.3f h %.3f" % [skel.get_bone_name(cap.bone), cap.radius, cap.height])
		for s in sim.setting_count:
			tips.append(sim.get_end_bone(s))
			roots.append(sim.get_joint_bone(s, 1) if sim.get_joint_count(s) > 1 else sim.get_end_bone(s))
		sim.modification_processed.connect(_measure)
	if frame == 60:
		Input.action_press("move_up")
	if frame == 200:
		Input.action_release("move_up")
	if frame >= 320:
		print("CAPE tips: worst %.0f cm, mean of each frame's worst %.0f cm | chain tops: worst %.0f cm, mean %.0f cm" % [worst, sum / maxf(count, 1), root_worst, root_sum / maxf(count, 1)])
		return true
	return false
