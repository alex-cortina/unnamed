class_name WandererCape
extends RefCounted
## Cloth physics for the wanderer's cape (a body that has cape bone chains, wanderer I: its build adds them,
## art/models/wanderer-i/scripts/build_clean.py --cape-chains). Godot's SpringBoneSimulator3D swings each chain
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
		if f.x != current:
			chains.append(PackedInt32Array())
			current = f.x
		chains[-1].append(f.z)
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


static func _segment_distance(p: Vector3, a: Vector3, b: Vector3) -> float:
	var d := b - a
	var t := clampf((p - a).dot(d) / d.dot(d), 0.0, 1.0)
	return (p - (a + d * t)).length()
