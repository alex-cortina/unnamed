extends SceneTree
## (temp) runs, lets go, stands 4 s; prints the stop clip's state and the arms every 4 frames

var main: Main
var f := 0


func _initialize() -> void:
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)


func _ang(a: Vector3, b: Vector3, c: Vector3) -> float:
	return rad_to_deg((a - b).angle_to(c - b))


func _process(_d: float) -> bool:
	f += 1
	var w: Wizard = main._wizard
	if f == 2:
		main.set("demo_input_only", true)
	if f == 60:
		Input.action_press("move_down")
	if f == 150:
		Input.action_release("move_down")
	if f >= 140 and f % 4 == 0:
		var s: WandererSkinned = w.get("_skinned")
		var sk: Skeleton3D = s.rig.skeleton
		var p := func(n: String) -> Vector3: return sk.get_bone_global_pose(sk.find_bone("mixamorig_" + n)).origin
		var la: Vector3 = p.call("LeftArm")
		var lf: Vector3 = p.call("LeftForeArm")
		var lh: Vector3 = p.call("LeftHand")
		var ra: Vector3 = p.call("RightArm")
		var rf: Vector3 = p.call("RightForeArm")
		var rh: Vector3 = p.call("RightHand")
		var nk: Vector3 = p.call("Neck")
		var st: float = s.get("_stop_t")
		var sw: float = s.get("_stop_w")
		var mv: float = s.get("_move")
		var sp := sk.get_bone_global_pose(sk.find_bone("mixamorig_Spine2"))
		var spr := sk.get_bone_global_rest(sk.find_bone("mixamorig_Spine2"))
		var lsh: Vector3 = p.call("LeftShoulder")
		var lsr := sk.get_bone_global_rest(sk.find_bone("mixamorig_LeftShoulder")).origin
		var lar := sk.get_bone_global_rest(sk.find_bone("mixamorig_LeftArm")).origin
		var up_now := rad_to_deg(asin(clampf((sp.basis.inverse() * (la - lsh)).normalized().y, -1, 1)))
		var up_rest := rad_to_deg(asin(clampf((spr.basis.inverse() * (lar - lsr)).normalized().y, -1, 1)))
		var lift := (sp.affine_inverse() * la).y - (spr.affine_inverse() * lar).y
		if f == 140 or f % 20 == 0:
			print("  collarbone up (in the chest's frame) %.1f deg, at rest %.1f deg; shoulder joint lifted over rest %.1f cm" % [up_now, up_rest, lift * 100])
		print("F %3d stop %s t %.2f w %.2f move %.2f | elbow L %3.0f R %3.0f | shoulder over neck L %4.1f R %4.1f cm" % [
			f, str(s.get("_stop")), st, sw, mv,
			_ang(la, lf, lh), _ang(ra, rf, rh), (la.y - nk.y) * 100, (ra.y - nk.y) * 100])
	return f >= 400
