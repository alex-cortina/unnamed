class_name WandererRig
extends RefCounted
## The wanderer's skeleton as plain data, shared by the parts that pose it (WandererSkinned: locomotion and the
## swings; WandererSword: the sword arm): the rest pose, this frame's pose buffers, the named bones, and the
## skeleton's own axes. A Mixamo skeleton (its bone names). The pose is built in `pos` / `rot` (each bone's local
## pose), with `global` (skeleton space) refreshed by compute_globals; the `_b` and `_c` buffers are scratch space
## for blending clips.

var skeleton: Skeleton3D
var n := 0

var rest_pos: Array[Vector3] = []
var rest_rot: Array[Quaternion] = []
var rest_global: Array[Transform3D] = []
var hang: Array[Basis] = []  # each bone's rest basis turned so it points straight down (arms)
var parent := PackedInt32Array()

# pose buffers
var pos: Array[Vector3] = []
var rot: Array[Quaternion] = []
var pos_b: Array[Vector3] = []
var rot_b: Array[Quaternion] = []
var pos_c: Array[Vector3] = []
var rot_c: Array[Quaternion] = []
var global: Array[Transform3D] = []

var hips := -1
var spine: Array[int] = []
var spine2 := -1
var left: Array[int] = []   # shoulder, arm, forearm, hand
var right: Array[int] = []
var legs: Array[PackedInt32Array] = []  # left, right: thigh, shin, foot, toe
var up := Vector3.UP        # skeleton space: straight up, and ...
var to_left := Vector3.RIGHT  # ... toward his left, from the rest pose
var fwd := Vector3.BACK     # ... and forward

## Shoulder pads (a body that has them, wanderer I): a bone at each shoulder joint, lying on the upper arm at rest,
## that carries the mantle over the arm. Each frame it turns this share of the way the upper arm turns, so the mantle
## goes with the arm without tearing from the cloth that follows the back.
const PAD_FOLLOW := 0.5
var pads: Array[Vector2i] = []  # (pad bone, its upper arm)
const TWIST_SHARE := 0.5   # the forearm's share of its hand's twist (see _share_twist)

## The cloak's swing (a body with a "CapeSwing" bone, wanderer I: models/wanderer-i/scripts/cape_bone.py). The
## back of the cloak hangs from that bone. Each frame it turns back, about his left-right line, just far enough to
## stay behind the rearmost point of his legs (knees, shins, ankles, toes, each with its thickness), so a foot that
## kicks up behind him pushes the cloak back and does not go through it. A rule from the pose, not physics: it goes
## out with the leg at once and comes back at CAPE_FALL at the fastest (it stays out while he runs, and does not flap
## with every step).
const CAPE_LEAN := deg_to_rad(7.0)    # the cloth hangs this far behind the bone's own line
const CAPE_FALL := deg_to_rad(120.0)  # a second
const CAPE_MAX := deg_to_rad(80.0)
const CAPE_FOOT := 0.10   # m: a foot's thickness, with room for the cloth
const CAPE_SHIN := 0.08
const CAPE_TOE := 0.07    # m: the toes reach this far past the toe bone
var cape := -1
var _cape_angle := 0.0

## The skirt's two top front flaps (a body with "SkirtFlapL" / "SkirtFlapR" bones, wanderer I: skirt_flaps.py) hang
## from the belt. Each turns forward with its thigh (as far as the thigh has swung forward from its rest, about his
## left-right line), and at least far enough to stay in front of it (points along the thigh within FLAP_REACH of the
## hinge, each FLAP_THIGH thick), so the flap lies on the thigh as the knee comes up. A rule from the pose, not physics;
## it comes back at FLAP_FALL at the fastest (the user, 2026-10-07: the flaps should "stay on his thigh").
const FLAP_MAX := deg_to_rad(85.0)
const FLAP_FALL := deg_to_rad(300.0)  # a second
const FLAP_THIGH := 0.09   # m
const FLAP_REACH := 0.22   # m
const FLAP_SLACK := deg_to_rad(20.0)  # the thigh swings this far forward before its flap follows (standing, his thighs are about 20 degrees forward of their rest)
var flaps: Array[Vector2i] = []   # (flap bone, its leg: 0 left, 1 right)
var _flap_angle: Array[float] = []

var _source := ""  # the model's file, for error messages


func _init(skel: Skeleton3D, source: String) -> void:
	skeleton = skel
	_source = source
	n = skeleton.get_bone_count()
	for i in n:
		var rest := skeleton.get_bone_rest(i)
		rest_pos.append(rest.origin)
		rest_rot.append(rest.basis.get_rotation_quaternion())
		rest_global.append(skeleton.get_bone_global_rest(i))
		var g := rest_global[i].basis.orthonormalized()
		hang.append(Basis(Quaternion(g.y.normalized(), Vector3.DOWN)) * g)
		parent.append(skeleton.get_bone_parent(i))
	pos = rest_pos.duplicate()
	rot = rest_rot.duplicate()
	pos_b = rest_pos.duplicate()
	rot_b = rest_rot.duplicate()
	pos_c = rest_pos.duplicate()
	rot_c = rest_rot.duplicate()
	global = rest_global.duplicate()

	hips = bone("Hips")
	spine = [bone("Spine"), bone("Spine1"), bone("Spine2")]
	spine2 = spine[2]
	left = [bone("LeftShoulder"), bone("LeftArm"), bone("LeftForeArm"), bone("LeftHand")]
	right = [bone("RightShoulder"), bone("RightArm"), bone("RightForeArm"), bone("RightHand")]
	for side: String in ["Left", "Right"]:
		legs.append(PackedInt32Array([bone(side + "UpLeg"), bone(side + "Leg"), bone(side + "Foot"), bone(side + "ToeBase")]))
		var pad := find(side + "ShoulderPad")
		if pad >= 0:
			pads.append(Vector2i(pad, bone(side + "Arm")))
	cape = find("CapeSwing")
	for k in 2:
		var flap := find("SkirtFlapL" if k == 0 else "SkirtFlapR")
		if flap >= 0:
			flaps.append(Vector2i(flap, k))
			_flap_angle.append(0.0)
	up = (rest_global[bone("Head")].origin - rest_global[hips].origin).normalized()
	var across := rest_global[legs[0][0]].origin - rest_global[legs[1][0]].origin
	to_left = (across - up * across.dot(up)).normalized()
	fwd = to_left.cross(up).normalized()


## Mixamo bone names; the glTF importer turns "mixamorig:Hips" into "mixamorig_Hips".
func bone(short: String) -> int:
	for prefix: String in ["mixamorig_", "mixamorig:", ""]:
		var i := skeleton.find_bone(prefix + short)
		if i >= 0:
			return i
	push_error("%s: no bone named %s" % [_source, short])
	return 0


## Like bone, but -1 (and no error) when the skeleton has no such bone (a rig without finger bones).
func find(short: String) -> int:
	for prefix: String in ["mixamorig_", "mixamorig:", ""]:
		var i := skeleton.find_bone(prefix + short)
		if i >= 0:
			return i
	return -1


## Every bone back to its rest pose, in the given buffers.
func to_rest(p: Array[Vector3], r: Array[Quaternion]) -> void:
	for i in n:
		p[i] = rest_pos[i]
		r[i] = rest_rot[i]


## Local poses -> skeleton-space transforms (parents come before children).
func compute_globals() -> void:
	for i in n:
		var local := Transform3D(Basis(rot[i]), pos[i])
		var p := parent[i]
		global[i] = local if p < 0 else global[p] * local


## The cloak swings back behind his legs (see CAPE_LEAN). Needs fresh globals; call it before apply.
func swing_cape(dt: float) -> void:
	if cape < 0:
		return
	var hips_g := global[hips]
	var base := hips_g * (rest_global[hips].affine_inverse() * rest_global[cape])   # the bone with no swing
	var at := base.origin
	var turn := hips_g.basis.orthonormalized() * rest_global[hips].basis.orthonormalized().inverse()
	var back := turn * -fwd
	back = (back - up * back.dot(up)).normalized()
	var across := up.cross(back).normalized()
	var along := (base.basis.orthonormalized() * Vector3.UP).normalized()   # (a bone's long axis is its Y)
	var cloth := atan2(along.dot(back), -along.dot(up)) + CAPE_LEAN
	var need := 0.0
	for leg in legs:
		var knee := global[leg[1]].origin
		var ankle := global[leg[2]].origin
		var toe := global[leg[3]].origin
		var tip := toe + (toe - ankle).normalized() * CAPE_TOE
		var points: Array[Vector3] = [knee, (knee + ankle) * 0.5, ankle, toe, tip]
		for k in points.size():
			var rel := points[k] - at
			var b := rel.dot(back)
			var down := -rel.dot(up)
			var reach := Vector2(b, down).length()
			if reach < 0.15:
				continue
			var thick := CAPE_SHIN if k < 2 else CAPE_FOOT
			need = maxf(need, atan2(b, down) + asin(minf(1.0, thick / reach)) - cloth)
	need = clampf(need, 0.0, CAPE_MAX)
	_cape_angle = maxf(need, _cape_angle - CAPE_FALL * dt)
	var swung := Basis(Quaternion(across, -_cape_angle)) * base.basis.orthonormalized()
	rot[cape] = (hips_g.basis.orthonormalized().inverse() * swung).get_rotation_quaternion().normalized()


## The skirt's top flaps go with the thighs (see FLAP_MAX). Needs fresh globals; call it before apply.
func swing_flaps(dt: float) -> void:
	if flaps.is_empty():
		return
	var hips_g := global[hips]
	var turn := hips_g.basis.orthonormalized() * rest_global[hips].basis.orthonormalized().inverse()
	var ahead := turn * fwd
	ahead = (ahead - up * ahead.dot(up)).normalized()
	var across := up.cross(ahead).normalized()
	for k in flaps.size():
		var flap := flaps[k].x
		var leg := legs[flaps[k].y]
		var base := hips_g * (rest_global[hips].affine_inverse() * rest_global[flap])   # the bone with no swing
		var at := base.origin
		var along := (base.basis.orthonormalized() * Vector3.UP).normalized()   # (a bone's long axis is its Y)
		var cloth := atan2(along.dot(ahead), -along.dot(up))
		var hip := global[leg[0]].origin
		var knee := global[leg[1]].origin
		var thigh := (knee - hip).normalized()
		var thigh_rest := (turn * (rest_global[leg[1]].origin - rest_global[leg[0]].origin)).normalized()
		var follow := maxf(0.0, atan2(thigh.dot(ahead), -thigh.dot(up)) - atan2(thigh_rest.dot(ahead), -thigh_rest.dot(up)) - FLAP_SLACK)
		var need := 0.0
		for t: float in [0.2, 0.35, 0.5, 0.65, 0.8, 1.0]:
			var rel := hip.lerp(knee, t) - at
			var b := rel.dot(ahead)
			var down := -rel.dot(up)
			var reach := Vector2(b, down).length()
			if reach < 0.05 or reach > FLAP_REACH:
				continue
			need = maxf(need, atan2(b, down) + asin(minf(1.0, FLAP_THIGH / reach)) - cloth)
		var want := clampf(maxf(need, follow), 0.0, FLAP_MAX)
		_flap_angle[k] = maxf(want, _flap_angle[k] - FLAP_FALL * dt)
		var swung := Basis(Quaternion(across, -_flap_angle[k])) * base.basis.orthonormalized()
		rot[flap] = (hips_g.basis.orthonormalized().inverse() * swung).get_rotation_quaternion().normalized()


## Writes this frame's pose to the skeleton (the shoulder pads first follow their arms, PAD_FOLLOW of the way; the
## forearms then take their share of the hands' twist).
func apply() -> void:
	for pad in pads:
		pos[pad.x] = pos[pad.y]
		rot[pad.x] = rest_rot[pad.x].slerp(rot[pad.y], PAD_FOLLOW).normalized()
	for i in n:
		skeleton.set_bone_pose_position(i, pos[i])
		skeleton.set_bone_pose_rotation(i, rot[i])
	_share_twist(left[2], left[3])
	_share_twist(right[2], right[3])


## A hand's twist about its forearm's long axis all lands on the few points of the wrist and pinches it thin (the dash
## attack turns the sword hand 91 degrees, the heavy swing 117). TWIST_SHARE of it goes to the forearm, as in a real
## arm; the hand ends where it was. Written to the skeleton only: the pose buffers keep the clip's own pose.
func _share_twist(forearm: int, hand: int) -> void:
	var twist := hand_twist(hand)
	skeleton.set_bone_pose_rotation(forearm, (rot[forearm] * twist).normalized())
	skeleton.set_bone_pose_rotation(hand, (twist.inverse() * rot[hand]).normalized())


## The share of `hand`'s twist its forearm takes on the skeleton (_share_twist), from the hand as it is posed now.
## (A pose read off the skeleton, the pose tool's, is this times the posed hand's: twist * it gives the hand back.)
func hand_twist(hand: int) -> Quaternion:
	var turn := rot[hand] * rest_rot[hand].inverse()   # the hand's turn from rest, in the forearm's frame
	if turn.w < 0.0:
		turn = -turn
	return Quaternion(Vector3.UP, 2.0 * atan2(turn.y, turn.w) * TWIST_SHARE)   # (a bone's long axis is its Y)


## Where a leg's toe bone is (skeleton space) in a pose (`leg`: thigh, shin, foot, toe; the thigh a
## child of the hips, the root bone).
func toe_origin(leg: PackedInt32Array, p: Array[Vector3], r: Array[Quaternion]) -> Vector3:
	var t := Transform3D(Basis(r[hips]), p[hips])
	for b in leg:
		t = t * Transform3D(Basis(r[b]), p[b])
	return t.origin


## The upper body's turn from its rest pose to now (clip, legs and twist included).
func chest_frame() -> Basis:
	return global[spine2].basis.orthonormalized() * rest_global[spine2].basis.orthonormalized().inverse()


## Turns bone `b` (by `weight` of the way) so the line from it to its child bone `end` points along `dir`
## (skeleton space). Needs fresh globals.
func aim_bone(b: int, end: int, dir: Vector3, weight: float) -> void:
	var cur := (global[end].origin - global[b].origin).normalized()
	var q := Quaternion.IDENTITY.slerp(Quaternion(cur, dir), weight)
	turn_bone(b, q)


## Bends a two-bone limb (bones `a`, `b`, `c`: thigh, shin, foot or upper arm, forearm, hand) so `c` reaches `target`
## (skeleton space; as far as the limb reaches), its middle joint bending toward `pole`; `weight` of the way. Needs
## fresh globals; leaves them fresh.
func two_bone(a: int, b: int, c: int, target: Vector3, pole: Vector3, weight: float) -> void:
	var pa := global[a].origin
	var l1 := global[b].origin.distance_to(pa)
	var l2 := global[c].origin.distance_to(global[b].origin)
	var to := target - pa
	var d := clampf(to.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var dir := to.normalized()
	var side := (pole - pa) - dir * (pole - pa).dot(dir)
	side = side.normalized() if side.length() > 1e-4 else dir.cross(up).normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var knee := pa + dir * l1 * cos_a + side * l1 * sqrt(1.0 - cos_a * cos_a)
	aim_bone(a, b, (knee - pa).normalized(), weight)
	compute_globals()
	aim_bone(b, c, (pa + dir * d - global[b].origin).normalized(), weight)
	compute_globals()


## Turns bone `b` by `q` in skeleton space (about its own origin). Needs fresh globals.
func turn_bone(b: int, q: Quaternion) -> void:
	var parent_g := global[skeleton.get_bone_parent(b)].basis.orthonormalized()
	rot[b] = (parent_g.inverse() * (Basis(q) * global[b].basis.orthonormalized())).get_rotation_quaternion().normalized()


## Blends an arm (upper arm, forearm, hand) toward target skeleton-space bases.
## chain[0] is the shoulder (collarbone), which keeps the clip's pose.
func override_chain(chain: Array[int], targets: Array[Basis], weight: float) -> void:
	var parent_basis := global[chain[0]].basis
	for k in 3:
		var b := chain[k + 1]
		var target := targets[k].orthonormalized()
		var local_target := (parent_basis.orthonormalized().inverse() * target).get_rotation_quaternion()
		rot[b] = rot[b].slerp(local_target, weight).normalized()
		parent_basis = target
