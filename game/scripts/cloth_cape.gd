class_name ClothCape
extends RefCounted
## Real cloth for the cape (the user's call, 2026-10-16, option A: "I can create new animations and never have to worry
## about this thing ever again ... acrobatics ... the cape will just be moving perfectly"). The cape's bone chains
## (CHAINS of the "CapeN_K" chains, cloak_rig.py) become one net of points: every chain's joints, each tied to the
## joints above and below it, beside it on the neighbouring chains, and across (so a push spreads sideways, as in
## woven cloth). Each frame the net falls and swings (Verlet, ITERATIONS passes of its ties), and then:
##  - the body pushes it off (capsules fitted to his own skin: WandererCape._limb_fit; the chest and back round the
##    spine, as wide as the cape leaves room at rest);
##  - a backstop: no point goes deeper toward his middle line than where the animation puts it, less BACKSTOP;
##  - a leash: no point strays further than LEASH a row (row 0, the top, none) from where the animation puts it, so it
##    can never wrap over him or tangle, whatever he does;
##  - tethers: no point gets further from its chain's top than the chain's own length (no stretching);
##  - it is carried along by FOLLOW of the body's own motion (moving, turning, flipping), and keeps the rest as inertia:
##    fast moves make it trail, not whip.
## The chains' bones are then turned to run through the net's points (wanderer_skinned.gd calls step after the pose).

const ON := true
const CHAINS: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]   # the back cape and its
                           # sides (cloak_rig.py's CHAINS 0-7), and the rings round his upper arms (sleeve_cloth.py:
                           # 8-13 the right, 14-19 the left, each from the outer side round by the front, the armpit
                           # and the back)
## The chains tied side by side (row to row, and across): the back cape round him, each arm's ring closed round the
## arm, and each ring's back joined to the back cape's side there. One net: the cloth round a raised arm pulls the
## cloth next to it round, and no piece stretches (the user, 2026-10-16: "All the cloth around his arms should just
## not be stretching. It should move around like cloth ... one piece").
const NEIGHBOURS: Array[Array] = [[6, 0], [0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 7],
	[8, 9], [9, 10], [10, 11], [11, 12], [12, 13], [13, 8], [11, 6],
	[14, 15], [15, 16], [16, 17], [17, 18], [18, 19], [19, 14], [17, 7]]
## The chains whose bones are children of an upper arm (sleeve_cloth.py's outer chains): their top rides the arm, and
## the rest of the chain drapes from it as at rest (its target hangs from wherever the top is now, turned only with
## his chest: a raised arm lifts the cloth's top, and the cloth falls from there over the arm, which pushes it), with
## no backstop (that held it out at the animation's distance from his spine: wrong for cloth hanging off a raised arm).
const ITERATIONS := 8
const SMOOTH := 0.08       # s: what is shown glides after the net over this long (in his chest's frame: his own
                           # moves are not delayed), hiding the twitch of its hard rules (the backstop, the leash,
                           # the body's push), which snap points each step and twitched more the higher the frame rate
const MAX_STEP := 1.0 / 30.0   # s: a longer frame is cut into steps this long at most
## (It moves every frame, by that frame's own time: in fixed 1/60 s steps it moved on some frames and stood on others
## at higher frame rates while his body moved on every one, and the cape jerked: at 144 fps, running, 25 times the
## springs' jerk; the user, 2026-10-16: "the cloak is jittering while he runs around".)
const GRAVITY := Vector3(0.0, -9.8, 0.0)
const DAMPING := 0.03      # of its speed a point loses each step
const FOLLOW := 0.45        # of the body's own motion the net is carried along by (the rest it lags: inertia)
const FOLLOW_TURN := 0.5   # ... and of his turning (spins and slashes) ...
const LIFT := 0.065        # ... and no point rises more than this (m) a row over the animation's place. (The user,
                           # 2026-10-16: "When he's doing slashes the cloak flies way too high up in the air": the
                           # cape rose 0.77 m in the sword combo, 0.84 m in the dash attack; at 0.08, 0.41 and 0.41, and
                           # the user: "just a little lower": at 0.065, 0.33 and 0.33. Its
                           # running swing kept: 0.25 m on average, 0.34 before; following his turns 0.85, it fell to
                           # 0.10, as his chest's sway while running fed it no more.)
const HANG := 40.0         # degrees: no piece of the cape tips further off straight down than this, more as his
                           # body itself tips over (hips to neck: so it still flips with him). (The user, 2026-10-16:
                           # "I don't like how the cloak goes perpendicular with his body. He looks like a Beyblade
                           # when he's swinging his sword". Measured in the sword combo, its pieces stood out 68
                           # degrees off down on average, 99 at the worst: the swings lean his chest, which the cape
                           # hangs from, 44 degrees, his body only 17. Now 44 on average, 64 at the worst; it rises
                           # 0.09 m in the combo, 0.33 before.)
const HANG_CALM := 60.0    # ... but this, while he turns slower than TURN_CALM (running: the user, 2026-10-16, "it
                           # looks a bit stiff now but the height is good": at 40 always, running, its foot swung 0.05 m
                           # off the pose on average, 0.25 before; now 0.14) ...
const TURN_CALM := 8.0     # rad/s (his chest's turning, smoothed: running 6 on average, 13 at the most; the sword
const TURN_FAST := 14.0    # combo 13 on average, the dash attack 15): from HANG_CALM at TURN_CALM to HANG at TURN_FAST
const HANG_REST := 15.0    # degrees: ... and never less than its own drape's tip at rest and this (the shoulder cape
                           # lies over his shoulders near flat)
const STRICT_HOLD := 0.6   # s: after a fast turn, HANG eases back to HANG_CALM over about this long (between the
                           # combo's swings, it came straight back, and the cape rose 0.23 m in the combo, 0.09 at 40)
const BODY_FREE := 45.0    # ... but only his body's tip past this counts (a flip, not a swing's lean: in the combo
                           # his body tipped 17 degrees, at the worst 52, and let the cape stand out as far again)
const LEASH := 0.18        # m a point may stray from the animation's place, per row down from the top
## (the user, 2026-10-16: "It feels stiffer now. I kind of liked how it was before". Measured, the cape's foot swung
## less than on the springs: running 0.13 m against 0.25, the combo 0.28 against 0.92, the dash attack 0.30 against
## 0.51; with FOLLOW 0.8 and a LEASH of 0.07 it was held too close. Now 0.43, 0.63, 0.51, and standing it settles
## back into its own drape, 0.02 m, as on the springs.)
const SHAPE := 0.015        # of the way back to the animation's place each point is drawn each step (its own shape:
                           # without it, standing, the cape sagged 0.2-0.3 m straight down out of its modelled drape)
const BACKSTOP := 0.01     # m a point may go deeper toward his middle line than the animation's place
const SHAPE_FADE := 2.0    # the shape's pull fades down the cape: a row's share is (1 - its depth) ^ this (the user,
                           # 2026-10-16: "the bottom of the cloak is way too stiff": its hem was held to its
                           # shape as hard as its top)
const SOFT := 0.35         # of the way back each pass the backstop, the leash and the tether move a point (snapped all the way,
                           # many times a frame as he ran and swung, they made the cape pop: measured, the worst
                           # frames at 144 fps were all theirs) ...
const GIVE := 1.05         # ... and the tether lets a chain stretch this much before it pulls
const RADIUS := 0.02       # m: the cloth's thickness round each point, for the body's capsules
const TOP_LEASH := 0.05    # m: how far the top of a chain under his arm (hanging from his chest, next to the chains
                           # that ride the arm) may be drawn from its place. (Pinned, the cloth between it and the
                           # raised arm's chains tore open at his shoulder blade: a hole; now the pull is shared.)
const BODY_LIMBS: Array[String] = ["LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg", "LeftArm", "LeftForeArm",
	"RightArm", "RightForeArm"]
const BODY_LIMB_TO: Array[String] = ["LeftLeg", "LeftFoot", "RightLeg", "RightFoot", "LeftForeArm", "LeftHand",
	"RightForeArm", "RightHand"]
const TRUNK_FROM: Array[String] = ["Hips", "Spine", "Spine1", "Spine2"]
const TRUNK_TO: Array[String] = ["Spine", "Spine1", "Spine2", "Neck"]
const TRUNK_RADIUS := 0.16
const RIDE_ARMS: Array[String] = []   # (the shoulder cape as cloth: ["LeftArm", "RightArm"])   # the upper arms the shoulder cape lies on ...
const RIDE_CARRY := 0.5   # of the way each pass a riding point goes to its place on the arm, while that is higher
                           # (the arm holds up the cloth lying on it; the cloth by it hangs from that. Carried always,
                           # it held the cape out in its modelled drape round the arms, and the shoulders stood out. Only pushed, the cloth slid off a
                           # raised arm, the arm bare: the user, "did you not do what I said to do?") ...
const RIDE_NEAR := 0.08    # ... (points at rest no further than this, m, past the arm's capsule): they stay on the side
                           # of the arm they lay on, turned with it, so the cloth rides up on a raised arm (pushed out
                           # of the capsule the nearest way, a rising arm came up through it: the user's boulder cast)

var rig: WandererRig
var chains: Array[PackedInt32Array] = []
var pid: Array[PackedInt32Array] = []   # per chain: its joints' points (joint k: bone k's head; the last: its tip)
var tip_len: PackedFloat32Array = []    # per chain: the last bone's length (its tip)
var row := PackedInt32Array()
var anchor := PackedInt32Array()        # each point's chain's top point
var reach := PackedFloat32Array()       # each point's length down its chain from the top
var x := PackedVector3Array()
var xp := PackedVector3Array()
var target := PackedVector3Array()
var link_a := PackedInt32Array()
var link_b := PackedInt32Array()
var link_len := PackedFloat32Array()
var caps_bone := PackedInt32Array()     # the body's capsules: bone, ends in its rest space, radius
var caps_a := PackedVector3Array()
var caps_b := PackedVector3Array()
var caps_r := PackedFloat32Array()
var _frame := Transform3D.IDENTITY      # the cape's frame (the chest bone, world) last step
var _started := false
var _last_dt := 1.0 / 60.0
static var _hang := HANG   # (tests: --cloth-hang=degrees, for HANG)
static var _off := ""   # (tests: rules switched off, from the user arg --cloth-off=a,b: caps, backstop, leash, tether, ties, shape)
var hits := Vector4i.ZERO   # (tests: this frame's corrections by the body's capsules, the backstop, the leash, the tether)
var rest_tip := PackedFloat32Array()    # each point's segment's tip off straight down at rest (radians)
var shape_row := PackedFloat32Array()   # each row's share of SHAPE
var shown := PackedVector3Array()       # what is shown: each point in the chest's frame, gliding after the net
var ride_i := PackedInt32Array()       # the riding points: the point, its arm's capsule, its side (that bone's space)
var ride_k := PackedInt32Array()
var ride_n := PackedVector3Array()
var ride_at: Array[PackedInt32Array] = []
var ride_rest := PackedVector3Array()   # each riding record: the point at rest, on the arm's skin (that bone's space)   # each point's riding records
var _hips := -1
var _neck := -1
var _parent := -1                         # the chest bone: the net's frame (and the back cape's chains' parent)
var chain_parent := PackedInt32Array()    # each chain's own parent bone
var from_top := PackedByteArray()         # each point: 1 when its chain rides an arm (its target drapes from its top)
var pinned := PackedByteArray()           # each point: 1 when it is nailed to the animation's place (the tops of the
                                          # back cape's chains and of the chains that ride an arm)
var drape := PackedVector3Array()         # each point's offset from its chain's top at rest (skeleton space)
var turn_speed := 0.0   # his chest's turn speed, smoothed over 0.15 s (rad/s)
var strict := 0.0       # 0: HANG_CALM, 1: HANG (at once on a fast turn; easing back over STRICT_HOLD)


## True when the cloth is on (ON, and not the user arg --no-cloth: the old springs, to compare).
static func enabled() -> bool:
	return ON and not OS.get_cmdline_user_args().has("--no-cloth")


## The cloth for `rig`'s chains in CHAINS, or null (off, or a body without them).
static func make(body_rig: WandererRig) -> ClothCape:
	if not enabled():
		return null
	var c := ClothCape.new()
	c.rig = body_rig
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cloth-off="):
			_off = a.substr(12)
		if a.begins_with("--cloth-hang="):
			_hang = a.substr(13).to_float()
	var skel := body_rig.skeleton
	var piece_of := PackedInt32Array()   # each chain's piece
	for ci in CHAINS:
		var bones := PackedInt32Array()
		var k := 0
		while true:
			var b := body_rig.find("Cape%d_%d" % [ci, k])
			if b < 0:
				break
			bones.append(b)
			k += 1
		if bones.size() > 0:
			c.chains.append(bones)
			piece_of.append(ci)
			c.chain_parent.append(skel.get_bone_parent(bones[0]))
	if c.chains.is_empty():
		return null
	c._parent = body_rig.find("Spine2")
	c._hips = body_rig.hips
	c._neck = body_rig.find("Neck")
	# the points at rest (skeleton space), chain by chain
	var rest: Array[PackedVector3Array] = []
	for bones in c.chains:
		var pts := PackedVector3Array()
		for b in bones:
			pts.append(body_rig.rest_global[b].origin)
		var last := bones[bones.size() - 1]
		var length := 0.2 if bones.size() < 2 else (body_rig.rest_global[last].origin - body_rig.rest_global[bones[bones.size() - 2]].origin).length()
		c.tip_len.append(length)
		pts.append(body_rig.rest_global[last].origin + body_rig.rest_global[last].basis.y.normalized() * length)
		rest.append(pts)
	var all_rest := PackedVector3Array()
	for ci in c.chains.size():
		var ids := PackedInt32Array()
		var length := 0.0
		for k in rest[ci].size():
			ids.append(all_rest.size())
			if k > 0:
				length += rest[ci][k].distance_to(rest[ci][k - 1])
			c.row.append(k)
			c.reach.append(length)
			all_rest.append(rest[ci][k])
		var rides := c.chain_parent[ci] != c._parent
		for k in ids.size():
			c.anchor.append(ids[0])
			c.from_top.append(1 if rides else 0)
			c.pinned.append(1 if k == 0 else 0)   # (every top: freed with TOP_LEASH, the chains under his arms sagged
			                                      # and opened small holes at rest in the cloak's front)
			c.drape.append(rest[ci][k] - rest[ci][0])
		c.pid.append(ids)
	var tie := func(i: int, j: int) -> void:
		c.link_a.append(i)
		c.link_b.append(j)
		c.link_len.append(all_rest[i].distance_to(all_rest[j]))
	for ci in c.chains.size():
		for k in c.pid[ci].size() - 1:
			tie.call(c.pid[ci][k], c.pid[ci][k + 1])
	for pair: Array in NEIGHBOURS:
		var pa: int = pair[0]
		var pb: int = pair[1]
		var a_ := piece_of.find(pa)
		var b_ := piece_of.find(pb)
		if a_ < 0 or b_ < 0:
			continue
		var l := c.pid[a_]
		var r := c.pid[b_]
		for k in mini(l.size(), r.size()):
			tie.call(l[k], r[k])
			if k + 1 < mini(l.size(), r.size()):
				tie.call(l[k], r[k + 1])
				tie.call(l[k + 1], r[k])
	var rows := 0
	for r_ in c.row:
		rows = maxi(rows, r_)
	for r_ in rows + 1:
		c.shape_row.append(pow(1.0 - float(r_) / float(maxi(rows, 1)), SHAPE_FADE))
	for i in all_rest.size():   # (its own drape's tip off straight down: over his shoulders the cape lies near flat)
		c.rest_tip.append(0.0 if c.row[i] == 0 else (all_rest[i] - all_rest[i - 1]).angle_to(Vector3.DOWN))
	c.x = all_rest.duplicate()
	c.xp = all_rest.duplicate()
	c.target = all_rest.duplicate()
	# the body's capsules: the limbs fitted to his skin; the trunk round the spine, as wide as the cape leaves room at rest
	for k in BODY_LIMBS.size():
		var a := body_rig.find(BODY_LIMBS[k])
		var b := body_rig.find(BODY_LIMB_TO[k])
		if a < 0 or b < 0:
			continue
		var fit := WandererCape._limb_fit(body_rig, a, b)
		if fit.is_empty():
			continue
		c.caps_bone.append(a)
		var fa: Vector3 = fit[0]
		var fb: Vector3 = fit[1]
		var fr: float = fit[2]
		c.caps_a.append(fa)
		c.caps_b.append(fb)
		c.caps_r.append(fr)
	for k in TRUNK_FROM.size():
		var a := body_rig.find(TRUNK_FROM[k])
		var b := body_rig.find(TRUNK_TO[k])
		if a < 0 or b < 0:
			continue
		var p0 := body_rig.rest_global[a].origin
		var p1 := body_rig.rest_global[b].origin
		var radius := TRUNK_RADIUS
		for i in all_rest.size():
			if c.row[i] > 0:
				radius = minf(radius, WandererCape._segment_distance(all_rest[i], p0, p1) - RADIUS - 0.01)
		c.caps_bone.append(a)
		c.caps_a.append(Vector3.ZERO)
		c.caps_b.append(body_rig.rest_global[a].affine_inverse() * p1)
		c.caps_r.append(maxf(radius, 0.03))
	# the points lying on an upper arm at rest: which side of it
	for k in c.caps_bone.size():
		var arm := false
		for nm in RIDE_ARMS:
			arm = arm or body_rig.find(nm) == c.caps_bone[k]
		if not arm:
			continue
		var inv_rest := body_rig.rest_global[c.caps_bone[k]].affine_inverse()
		for i in all_rest.size():
			if c.row[i] == 0:
				continue
			var lp := inv_rest * all_rest[i]
			var q := Geometry3D.get_closest_point_to_segment(lp, c.caps_a[k], c.caps_b[k])
			var off := lp - q
			var ab := c.caps_b[k] - c.caps_a[k]
			var t := (lp - c.caps_a[k]).dot(ab) / ab.length_squared()
			if t < 0.0 or t > 1.0 or off.length() - c.caps_r[k] > RIDE_NEAR or off.length() < 1e-4:
				continue
			c.ride_i.append(i)
			c.ride_k.append(k)
			c.ride_n.append(off.normalized())
			c.ride_rest.append(q + off.normalized() * maxf(off.length(), c.caps_r[k] + RADIUS))
	c.ride_at.resize(all_rest.size())
	for i in all_rest.size():
		c.ride_at[i] = PackedInt32Array()
	for n in c.ride_i.size():
		c.ride_at[c.ride_i[n]].append(n)
	return c


## The animation's place for every point (world), from the pose just written to the skeleton.
func _targets(skel_xf: Transform3D) -> void:
	var skel := rig.skeleton
	var chest := skel.get_bone_global_pose(_parent)
	var turned := (chest.basis * rig.rest_global[_parent].basis.inverse()).orthonormalized()   # his chest's turn since rest
	for ci in chains.size():
		var g := skel.get_bone_global_pose(chain_parent[ci])
		var bones := chains[ci]
		for k in bones.size():
			g = g * skel.get_bone_rest(bones[k])
			target[pid[ci][k]] = skel_xf * g.origin
		target[pid[ci][bones.size()]] = skel_xf * (g * Vector3(0.0, tip_len[ci], 0.0))
		if from_top[pid[ci][0]] == 1:   # (rides an arm: the rest of the chain drapes from the top, as at rest)
			var top := target[pid[ci][0]]
			for k in range(1, pid[ci].size()):
				target[pid[ci][k]] = top + skel_xf.basis * (turned * drape[pid[ci][k]])


func step(dt: float) -> void:
	var skel := rig.skeleton
	var skel_xf := skel.global_transform
	_targets(skel_xf)
	var frame := skel_xf * skel.get_bone_global_pose(_parent)
	if not _started:
		_started = true
		x = target.duplicate()
		xp = target.duplicate()
		_frame = frame
		shown.resize(x.size())
		for i in x.size():
			shown[i] = frame.affine_inverse() * x[i]
	else:
		# carried along by FOLLOW of the body's own moving and FOLLOW_TURN of its turning since the last step
		var q_turn := (frame.basis.orthonormalized() * _frame.basis.orthonormalized().inverse()).get_rotation_quaternion()
		turn_speed = lerpf(turn_speed, q_turn.get_angle() / maxf(dt, 1e-5), 1.0 - exp(-dt / 0.15))
		var now := smoothstep(TURN_CALM, TURN_FAST, turn_speed)
		strict = now if now > strict else lerpf(strict, now, 1.0 - exp(-dt / STRICT_HOLD))
		var turn := Basis(Quaternion.IDENTITY.slerp(q_turn, FOLLOW_TURN))
		var shift := (frame.origin - _frame.origin) * FOLLOW
		for i in x.size():
			x[i] = _frame.origin + shift + turn * (x[i] - _frame.origin)
			xp[i] = _frame.origin + shift + turn * (xp[i] - _frame.origin)
		_frame = frame
		var left := minf(dt, MAX_STEP * 4.0)
		var steps := maxi(1, ceili(left / MAX_STEP))
		hits = Vector4i.ZERO
		for _s in steps:
			_simulate(skel_xf, left / steps)
		var glide := 1.0 - exp(-dt / SMOOTH)
		var inv_frame := frame.affine_inverse()
		for i in x.size():
			shown[i] = inv_frame * target[i] if pinned[i] == 1 else shown[i].lerp(inv_frame * x[i], glide)
	_write(skel_xf, frame)


func _simulate(skel_xf: Transform3D, h: float) -> void:
	var skel := rig.skeleton
	# (DAMPING and SHAPE are per 1/60 s: scaled to this step; the speed kept from the last step, to this one's length)
	var keep := pow(1.0 - DAMPING, h * 60.0) * h / maxf(_last_dt, 1e-5)
	var shape := 1.0 - pow(1.0 - SHAPE, h * 60.0)   # (at the top: fading out down the cape, SHAPE_FADE)
	_last_dt = h
	for i in x.size():
		if pinned[i] == 1:
			x[i] = target[i]
			xp[i] = target[i]
			continue
		var v := (x[i] - xp[i]) * keep
		xp[i] = x[i]
		x[i] += v + GRAVITY * h * h
		if not _off.contains("shape"):
			x[i] = x[i].lerp(target[i], shape * shape_row[row[i]])
	# the body's capsules and middle line, in the world, this step
	var ca := PackedVector3Array()
	var cb := PackedVector3Array()
	for k in caps_bone.size():
		var pose := skel_xf * skel.get_bone_global_pose(caps_bone[k])
		ca.append(pose * caps_a[k])
		cb.append(pose * caps_b[k])
	var ride_basis: Array[Basis] = []
	var ride_xf: Array[Transform3D] = []
	for k in caps_bone.size():
		ride_xf.append(skel_xf * skel.get_bone_global_pose(caps_bone[k]))
		ride_basis.append(ride_xf[k].basis)
	var mid_a := skel_xf * skel.get_bone_global_pose(_hips).origin
	var mid_b := skel_xf * skel.get_bone_global_pose(_neck).origin
	var hang := deg_to_rad(lerpf(HANG_CALM, _hang, strict)) + maxf(0.0, (mid_b - mid_a).angle_to(Vector3.UP) - deg_to_rad(BODY_FREE))
	for _it in ITERATIONS:
		for l in (0 if _off.contains("ties") else link_a.size()):
			var i := link_a[l]
			var j := link_b[l]
			var d := x[j] - x[i]
			var dist := d.length()
			if dist < 1e-6:
				continue
			var wi := 0.0 if pinned[i] == 1 else 1.0
			var wj := 0.0 if pinned[j] == 1 else 1.0
			if wi + wj <= 0.0:
				continue
			var corr := d * ((dist - link_len[l]) / dist / (wi + wj))
			x[i] += corr * wi
			x[j] -= corr * wj
		for i in x.size():
			if pinned[i] == 1:
				continue
			var p := x[i]
			# the backstop: not deeper toward his middle line than the animation's place, less BACKSTOP
			var t := target[i]
			var on_line := Geometry3D.get_closest_point_to_segment(t, mid_a, mid_b)
			var out := t - on_line
			var depth := out.length()
			if depth > 1e-4 and not _off.contains("backstop") and from_top[i] == 0:
				var n := out / depth
				var need := depth - BACKSTOP
				var have := (p - on_line).dot(n)
				if have < need:
					hits.y += 1
					p += n * (need - have) * SOFT
			# the leash: not further than LEASH a row from the animation's place
			var rides := not _off.contains("ride") and ride_at[i].size() > 0   # (held by the arm: not leashed, lifted or hung)
			var lim := LEASH * row[i] if row[i] > 0 else TOP_LEASH
			var away := p - t
			if away.length() > lim and not _off.contains("leash") and not rides:
				hits.z += 1
				p = p.lerp(t + away.normalized() * lim, SOFT)
			# the lift: not more than LIFT a row over the animation's place
			var over := p.y - (t.y + LIFT * row[i])
			if over > 0.0 and not _off.contains("lift") and not rides:
				p.y -= over * SOFT
			# the hang: no piece tips further off straight down than `hang`
			var seg := p - x[i - 1] if row[i] > 0 else Vector3.DOWN
			var tip := seg.angle_to(Vector3.DOWN)
			var most := maxf(hang, rest_tip[i] + deg_to_rad(HANG_REST))
			if tip > most and not _off.contains("hang") and not rides and row[i] > 0:
				var axis := seg.cross(Vector3.DOWN)
				if axis.length() > 1e-6:
					p = p.lerp(x[i - 1] + seg.rotated(axis.normalized(), tip - most), SOFT)
			# the tether: not further from its chain's top than the chain's own length
			var top := x[anchor[i]]
			var span := p - top
			if span.length() > reach[i] * GIVE and not _off.contains("tether"):
				hits.w += 1
				p = p.lerp(top + span.normalized() * reach[i] * GIVE, SOFT)
			# riding the upper arms: on the side of the arm it lay on at rest (turned with the arm)
			for n in (0 if _off.contains("ride") else ride_at[i].size()):
				var r_ := ride_at[i][n]
				var k_ := ride_k[r_]
				var side := (ride_basis[k_] * ride_n[r_]).normalized()
				var held := ride_xf[k_] * ride_rest[r_]
				if held.y > p.y:   # (the arm holds the cloth up, never down or aside: hanging, it falls free)
					p = p.lerp(held, RIDE_CARRY)
				var q_ := Geometry3D.get_closest_point_to_segment(p, ca[k_], cb[k_])
				var have := (p - q_).dot(side)
				if have < caps_r[k_] + RADIUS:
					p += side * (caps_r[k_] + RADIUS - have)
			# the body's capsules push it off (last: no rule may leave it in him)
			for k in (0 if _off.contains("caps") else ca.size()):
				var q := Geometry3D.get_closest_point_to_segment(p, ca[k], cb[k])
				var off := p - q
				var r := caps_r[k] + RADIUS
				var dl := off.length()
				if dl < r:
					hits.x += 1
					p = q + (off / dl if dl > 1e-6 else Vector3.UP) * r
			x[i] = p


## The chains' bones turned to run through the net's points, top to bottom (each from where its parent now puts it).
func _write(skel_xf: Transform3D, frame: Transform3D) -> void:
	var skel := rig.skeleton
	var inv := skel_xf.affine_inverse()
	for ci in chains.size():
		var parent := skel.get_bone_global_pose(chain_parent[ci])
		var bones := chains[ci]
		for k in bones.size():
			var b := bones[k]
			var g := parent * skel.get_bone_rest(b)
			if k == 0 and pinned[pid[ci][0]] == 0:   # (a free top: the top bone moves to it)
				var off := (inv * (frame * shown[pid[ci][0]])) - g.origin
				skel.set_bone_pose_position(b, skel.get_bone_rest(b).origin + parent.basis.inverse() * off)
				g.origin += off
			var want := (inv * (frame * shown[pid[ci][k + 1]])) - g.origin
			var have := g.basis.y.normalized()
			var basis := g.basis
			if want.length() > 1e-5:
				var w := want.normalized()
				if have.dot(w) < 0.99999:
					basis = Basis(Quaternion(have, w)) * g.basis
			skel.set_bone_pose_rotation(b, (parent.basis.orthonormalized().inverse() * basis.orthonormalized()).get_rotation_quaternion())
			parent = Transform3D(basis, g.origin)


## Debug: how deep any point sits in a body capsule now (m, 0 when none), and the largest leash use (share of the leash).
func measure() -> Vector2:
	var skel := rig.skeleton
	var skel_xf := skel.global_transform
	var deepest := 0.0
	for k in caps_bone.size():
		var pose := skel_xf * skel.get_bone_global_pose(caps_bone[k])
		var a := pose * caps_a[k]
		var b := pose * caps_b[k]
		for i in x.size():
			if row[i] == 0:
				continue
			var d := caps_r[k] - (x[i] - Geometry3D.get_closest_point_to_segment(x[i], a, b)).length()
			deepest = maxf(deepest, d)
	var leash := 0.0
	for i in x.size():
		if row[i] > 0:
			leash = maxf(leash, (x[i] - target[i]).length() / (LEASH * row[i]))
	return Vector2(deepest, leash)
