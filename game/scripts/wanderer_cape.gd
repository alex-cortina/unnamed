class_name WandererCape
extends RefCounted
## Cloth physics for the wanderer's cape (a body that has cape bone chains, wanderer I: its build adds them,
## models/wanderer-i/scripts/build_clean.py --cape-chains). Godot's SpringBoneSimulator3D swings each chain
## ("CapeN_K": chain N, bone K from the top) after the pose is set each frame, and capsules on the body (hips, back,
## legs, arms) push the chains aside, so the arms and legs move the cape instead of going through it. Each capsule is
## made thin enough that it does not touch the cape in the rest pose: only a limb moving into the cape pushes it.

const STIFFNESS := 6.0     # how hard each bone springs back to the pose the body gives it
const DRAG := 0.7          # how fast swinging dies down
# (measured 2026-10-02 over a run and a stop, swing against what the cape hangs from: stiffness 1 / drag 0.4 swung the
# cape's top 12 cm on average and tore it from the cloth tied to the body; 6 / 0.7 with the chest as the centre, 4 cm)
const GRAVITY := 0.4       # pull down
const JOINT_RADIUS := 0.02  # m: the cape's thickness round each chain joint, for the collisions
const MARGIN := 0.01       # m: room left between a capsule and the cape at rest
const MIN_RADIUS := 0.02   # m
## The body's capsules: each runs from a bone to the next one named, with a radius in m (made smaller where the cape
## lies closer at rest).
const BODY_FROM: Array[String] = ["Hips", "Spine", "Spine1", "Spine2", "LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg",
	"LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]
const BODY_TO: Array[String] = ["Spine", "Spine1", "Spine2", "Neck", "LeftLeg", "LeftFoot", "RightLeg", "RightFoot",
	"LeftForeArm", "LeftHand", "RightForeArm", "RightHand"]
const BODY_RADIUS: Array[float] = [0.16, 0.15, 0.15, 0.15, 0.09, 0.06, 0.09, 0.06, 0.06, 0.05, 0.06, 0.05]
## The upper arms' capsules fit the arm itself (FIT_BONES: its skin's points on that bone over FIT_WEIGHT, their middle
## line, and their median distance from it times FIT_SHARE), not the bone's line: the shoulders' joints were raised
## 11 cm (raise_shoulders.py) and near the shoulder the bone runs up to 5 cm above the arm, so a capsule on it poked
## through the shoulder cape at rest and shoved it about as he breathed (measured 2026-10-16: the cloth over his right
## arm wandered 2 cm in the idle, the user's "right arm drifting").
const FIT_BONES: Array[String] = ["LeftArm", "RightArm"]
const FIT_WEIGHT := 0.5
const FIT_SHARE := 0.65  # (0.9, 0.8: the idle's small sway of the right arm still nudged the cloth behind it, 2 cm; the cloth
                         # lies on the arm, and each chain joint keeps JOINT_RADIUS round it)


## Adds the cape physics under `rig`'s skeleton; null when the body has no cape chains.
static func add(rig: WandererRig) -> SpringBoneSimulator3D:
	var skel := rig.skeleton
	var re := RegEx.create_from_string("Cape(\\d+)_(\\d+)$")
	var found: Array[Vector3i] = []   # (chain, bone's place in the chain, bone)
	for b in skel.get_bone_count():
		var m := re.search(skel.get_bone_name(b))
		if m != null:
			found.append(Vector3i(m.get_string(1).to_int(), m.get_string(2).to_int(), b))
	if found.is_empty():
		return null
	found.sort()   # (by chain, then by place: top first)
	var chains: Array[PackedInt32Array] = []
	var current := -1
	for f in found:
		if ClothCape.enabled() and f.x in ClothCape.CHAINS:
			continue   # (real cloth: ClothCape)
		if f.x != current:
			chains.append(PackedInt32Array())
			current = f.x
		chains[-1].append(f.z)
	if chains.is_empty():
		return null
	var sim := SpringBoneSimulator3D.new()
	sim.name = "CapePhysics"
	skel.add_child(sim)
	sim.setting_count = chains.size()
	var joints: Array[Vector3] = []   # every chain joint at rest (skeleton space), for the capsule sizes
	for s in chains.size():
		var bones := chains[s]
		var last := bones[bones.size() - 1]
		sim.set_root_bone(s, bones[0])
		sim.set_end_bone(s, last)
		sim.set_extend_end_bone(s, true)
		sim.set_end_bone_direction(s, SkeletonModifier3D.BONE_DIRECTION_PLUS_Y)
		var length := 0.2
		if bones.size() > 1:   # (the build makes a chain's bones about equal)
			length = (rig.rest_global[last].origin - rig.rest_global[bones[bones.size() - 2]].origin).length()
		sim.set_end_bone_length(s, length)
		sim.set_stiffness(s, STIFFNESS)
		sim.set_drag(s, DRAG)
		sim.set_gravity(s, GRAVITY)
		sim.set_radius(s, JOINT_RADIUS)
		# (swinging measured against the skeleton, not the world: against the world, running at 5.2 m/s flung the cape
		# out flat behind him, its tips 1.1 m off. Not against a bone: in Godot 4.7.2 that puts the body's capsules
		# 0.65-2.1 m away from the cape while he runs (the engine's collider frame only matches a world or a
		# skeleton centre; read in its source and measured, 2026-10-02))
		sim.set_center_from(s, SpringBoneSimulator3D.CENTER_FROM_NODE)
		sim.set_center_node(s, sim.get_path_to(skel))
		for b in bones.slice(1):   # (not the top joint: the chain hangs from it, it never moves into a limb)
			joints.append(rig.rest_global[b].origin)
		var tip := rig.rest_global[last]
		joints.append(tip.origin + tip.basis.y.normalized() * length)
	for k in BODY_FROM.size():
		var a := rig.find(BODY_FROM[k])
		var b := rig.find(BODY_TO[k])
		if a < 0 or b < 0:
			continue
		if BODY_FROM[k] in FIT_BONES:
			var fit := _fit_capsule(rig, a, b)
			if fit != null:
				sim.add_child(fit)
				continue
		var p0 := rig.rest_global[a].origin
		var p1 := rig.rest_global[b].origin
		var radius := BODY_RADIUS[k]
		for j in joints:
			radius = minf(radius, _segment_distance(j, p0, p1) - JOINT_RADIUS - MARGIN)
		radius = maxf(radius, MIN_RADIUS)
		var cap := SpringBoneCollisionCapsule3D.new()
		cap.bone = a
		cap.position_offset = Vector3(0, (p1 - p0).length() * 0.5, 0)   # (a bone's local Y runs along it)
		cap.radius = radius
		cap.height = (p1 - p0).length() + 2.0 * radius
		sim.add_child(cap)
	for s in chains.size():   # (after the capsules are its children: enabling first left the cape with none)
		sim.set_enable_all_child_collisions(s, true)
	return sim


## A capsule on bone `a` (toward `b`) round the arm's own skin: its points on `a` (weight over FIT_WEIGHT, between
## a tenth and nine tenths of the way to `b`), their middle line (the middles of the first and last thirds) and radius
## (their median distance from it, times FIT_SHARE). Null when the body's mesh has too few such points.
static func _fit_capsule(rig: WandererRig, a: int, b: int) -> SpringBoneCollisionCapsule3D:
	var skel := rig.skeleton
	var p0 := rig.rest_global[a].origin
	var p1 := rig.rest_global[b].origin
	var axis := (p1 - p0).normalized()
	var length := (p1 - p0).length()
	var pts: Array[Vector3] = []
	var ts: Array[float] = []
	for mi_node in skel.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_node as MeshInstance3D
		if mi.skin == null or mi.name.begins_with("cloak"):
			continue
		var bind_of := PackedInt32Array()   # (the skin's bind index -> the skeleton's bone)
		for i in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(i)
			if bone < 0:
				bone = skel.find_bone(mi.skin.get_bind_name(i))
			bind_of.append(bone)
		var to_skel := skel.global_transform.affine_inverse() * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per := 0
			per = int(float(bones.size()) / float(maxi(verts.size(), 1)))
			for v in verts.size():
				var w := 0.0
				for k in per:
					var bi := bones[v * per + k]
					if bi < bind_of.size() and bind_of[bi] == a:
						w += weights[v * per + k]
				if w <= FIT_WEIGHT:
					continue
				var q := to_skel * verts[v]
				var t := (q - p0).dot(axis)
				if t > length * 0.1 and t < length * 0.9:
					pts.append(q)
					ts.append(t)
	if pts.size() < 30:
		return null
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	var n_lo := 0
	var n_hi := 0
	for i in pts.size():
		if ts[i] < length * 0.37:
			lo += pts[i]; n_lo += 1
		elif ts[i] > length * 0.63:
			hi += pts[i]; n_hi += 1
	if n_lo == 0 or n_hi == 0:
		return null
	lo /= n_lo
	hi /= n_hi
	var dists: Array[float] = []
	for q in pts:
		dists.append(_segment_distance(q, lo, hi))
	dists.sort()
	var radius := dists[dists.size() >> 1] * FIT_SHARE
	var dir := (hi - lo).normalized()
	var mid := (lo + hi) * 0.5
	var local := rig.rest_global[a].orthonormalized().affine_inverse() * Transform3D(Basis(Quaternion(Vector3.UP, dir)), mid)
	var cap := SpringBoneCollisionCapsule3D.new()
	cap.bone = a
	cap.position_offset = local.origin
	cap.rotation_offset = local.basis.get_rotation_quaternion()
	cap.radius = radius
	cap.height = (hi - lo).length() + 2.0 * radius
	return cap


static func _segment_distance(p: Vector3, a: Vector3, b: Vector3) -> float:
	var d := b - a
	var t := clampf((p - a).dot(d) / d.dot(d), 0.0, 1.0)
	return (p - (a + d * t)).length()


# =====================================================================
# The cloak kept off his limbs as it is drawn
# =====================================================================

## The limbs the cloak is kept off (the user's ask, 2026-10-16: "make sure the arms collide with the cape so the cape is
## following across his arms"; measured: the cloak beside his upper arms follows only the chains, chest and neck, and
## the chains' joints felt the arms only through capsules 0.65 of their width, so the arms' skin came through the cloth
## first). Each is fitted to his own skin (the bone's points over FIT_WEIGHT, their middle line, LIMB_QUANTILE of their
## distances from it) plus CLOTH, and the cloak's shader pushes every point of it out of them (LIMB_PUSH).
## (Not the arms since the cloak on the upper arms follows them, cloak_arm_follow.py: pushed off them too, the cloth
## resting on the arm was pressed into round patches with a dark spot, seen running; the forearms' rounded ends reached
## over the elbow into it the same way, and the cloak hardly covers the forearms.)
const LIMB_FROM: Array[String] = ["LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg"]
const LIMB_TO: Array[String] = ["LeftLeg", "LeftFoot", "RightLeg", "RightFoot"]
## (0.8, with 2.2 cm over it: the capsules stood out 2 to 4 cm past his arms' skin, and the cloak, which lies on his
## upper arms from shoulder to elbow, 0 to 6 cm from the bone, was pushed into a round shell while he stood: measured
## 287 to 1184 of its points inside them at rest. The middle of the skin's distances is the skin.)
const LIMB_QUANTILE := 0.5
const CLOTH := 0.012  # m over the skin: the shader's band (LIMB_BAND): there the pushed points keep their order, so the
                      # cloak's two layers stay apart


## Fits the limbs once and, each frame his pose is final (the skeleton's skeleton_updated: after the springs and the
## editor's changes), gives the cloak's materials their capsules (in the cloak mesh's own space).
static func add_limb_push(rig: WandererRig) -> void:
	var skel := rig.skeleton
	var cloaks: Array[MeshInstance3D] = []
	for n in skel.find_children("*", "MeshInstance3D", true, false):
		if (n as Node).name.begins_with("cloak"):
			cloaks.append(n as MeshInstance3D)
	if cloaks.is_empty():
		return
	var bones := PackedInt32Array()
	var ends_a := PackedVector3Array()   # (each limb's ends, in its bone's own rest space, and its radius)
	var ends_b := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in LIMB_FROM.size():
		var a := rig.find(LIMB_FROM[k])
		var b := rig.find(LIMB_TO[k])
		if a < 0 or b < 0:
			continue
		var fit := _limb_fit(rig, a, b)
		if fit.is_empty():
			continue
		var end_a: Vector3 = fit[0]
		var end_b: Vector3 = fit[1]
		var radius: float = fit[2]
		bones.append(a)
		ends_a.append(end_a)
		ends_b.append(end_b)
		radii.append(radius + CLOTH)
	skel.skeleton_updated.connect(func() -> void:
		for mi in cloaks:
			if not is_instance_valid(mi):
				continue
			var to_mesh := mi.global_transform.affine_inverse() * skel.global_transform
			var la := PackedVector4Array()
			var lb := PackedVector4Array()
			for i in bones.size():
				var pose := to_mesh * skel.get_bone_global_pose(bones[i])
				var pa := pose * ends_a[i]
				var pb := pose * ends_b[i]
				la.append(Vector4(pa.x, pa.y, pa.z, radii[i]))
				lb.append(Vector4(pb.x, pb.y, pb.z, 0.0))
			for s in mi.get_surface_override_material_count():
				var m := mi.get_surface_override_material(s) as ShaderMaterial
				if m != null:
					m.set_shader_parameter("limb_a", la)
					m.set_shader_parameter("limb_b", lb)
					m.set_shader_parameter("limb_count", la.size()))


## Limb `a` (toward `b`) fitted to his skin: [one end, the other (both in a's rest space), radius], or [] with too few
## points. Its middle line runs through the middles of the first and last thirds of its points, on to 5% and 95% of the
## way to `b`; its radius is LIMB_QUANTILE of their distances from that line.
static func _limb_fit(rig: WandererRig, a: int, b: int) -> Array:
	var skel := rig.skeleton
	var p0 := rig.rest_global[a].origin
	var p1 := rig.rest_global[b].origin
	var axis := (p1 - p0).normalized()
	var length := (p1 - p0).length()
	var pts: Array[Vector3] = []
	var ts: Array[float] = []
	for mi_node in skel.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_node as MeshInstance3D
		if mi.skin == null or mi.name.begins_with("cloak"):
			continue
		var bind_of := PackedInt32Array()
		for i in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(i)
			if bone < 0:
				bone = skel.find_bone(mi.skin.get_bind_name(i))
			bind_of.append(bone)
		var to_skel := skel.global_transform.affine_inverse() * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var vb: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var vw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per := int(float(vb.size()) / float(maxi(verts.size(), 1)))
			for v in verts.size():
				var w := 0.0
				for k in per:
					var bi := vb[v * per + k]
					if bi < bind_of.size() and bind_of[bi] == a:
						w += vw[v * per + k]
				if w <= FIT_WEIGHT:
					continue
				var q := to_skel * verts[v]
				var t := (q - p0).dot(axis)
				if t > length * 0.05 and t < length * 0.95:
					pts.append(q)
					ts.append(t)
	if pts.size() < 30:
		return []
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	var t_lo := 0.0
	var t_hi := 0.0
	var n_lo := 0
	var n_hi := 0
	for i in pts.size():
		if ts[i] < length * 0.37:
			lo += pts[i]
			t_lo += ts[i]
			n_lo += 1
		elif ts[i] > length * 0.63:
			hi += pts[i]
			t_hi += ts[i]
			n_hi += 1
	if n_lo == 0 or n_hi == 0:
		return []
	lo /= n_lo
	hi /= n_hi
	t_lo /= n_lo
	t_hi /= n_hi
	var dir := (hi - lo) / maxf(t_hi - t_lo, 1e-4)   # (per metre along the bone)
	var e0 := lo + dir * (length * 0.05 - t_lo)
	var e1 := lo + dir * (length * 0.95 - t_lo)
	var dists: Array[float] = []
	for q in pts:
		dists.append(_segment_distance(q, e0, e1))
	dists.sort()
	var radius := dists[int(dists.size() * LIMB_QUANTILE)]
	var to_bone := rig.rest_global[a].affine_inverse()
	return [to_bone * e0, to_bone * e1, radius]
