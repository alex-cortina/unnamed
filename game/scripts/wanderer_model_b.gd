class_name WandererModelB
extends RefCounted
## Wanderer, model B ("painted first", like a late-90s character): simple low-poly
## shapes, with the detail painted into small per-part pixel textures (wanderer_tex_b.gd)
## that are UV-mapped to each part at one texel density. Ragged hems are cut out of the
## textures' alpha on plain cloth sheets.
##
## Same joints, joint positions and constants as WandererModel, so wizard.gd animates it
## unchanged. He faces +Z; his left side (the fire arm) is +X. Heights in meters.
## Picked with the user arg `--variant=b`.

const WAIST_Y := WandererModel.WAIST_Y
const HIP := WandererModel.HIP
const THIGH_LEN := WandererModel.THIGH_LEN
const SHIN_LEN := WandererModel.SHIN_LEN
const SHOULDER := WandererModel.SHOULDER
const UPPER_ARM_LEN := WandererModel.UPPER_ARM_LEN
const FOREARM_LEN := WandererModel.FOREARM_LEN
const SWORD_ARM_LEN := WandererModel.SWORD_ARM_LEN

const CUTOUT := preload("res://shaders/wanderer_b_cutout.gdshader")
const HOOD_SHADER := preload("res://shaders/wanderer_b_hood.gdshader")

const BELT_TOP := 1.065
const BELT_BOT := 0.995

# Hood: a pointed peak leaning back, the brim over the face opening (rings 2 to 4),
# and a short cowl that settles on the shoulder cape (rings 5 to 7).
const HOOD: Array[Vector4] = [
	Vector4(1.915, 0.01, 0.01, -0.1),
	Vector4(1.85, 0.07, 0.085, -0.055),
	Vector4(1.78, 0.118, 0.14, -0.032),
	Vector4(1.71, 0.138, 0.162, -0.012),
	Vector4(1.64, 0.145, 0.165, -0.005),
	Vector4(1.57, 0.14, 0.158, 0.0),
	Vector4(1.53, 0.162, 0.155, -0.01),
	Vector4(1.5, 0.195, 0.18, -0.02),
	Vector4(1.47, 0.232, 0.21, -0.03),
]
const HOOD_BRIM := 3   # the ring over the face opening
const HOOD_SEG := 16
# The face opening, cut into the hood texture's alpha: top and bottom heights, half width.
const HOOD_OPEN_TOP := 1.755
const HOOD_OPEN_BOT := 1.545
const HOOD_OPEN_HALF := 0.068

# Tunic skirt, from under the belt to mid-thigh (the hem itself is cut in the texture).
const TUNIC: Array[Vector4] = [
	Vector4(1.035, 0.158, 0.128, 0.0),
	Vector4(0.96, 0.19, 0.152, 0.0),
	Vector4(0.86, 0.228, 0.18, 0.0),
	Vector4(0.76, 0.252, 0.203, 0.0),
	Vector4(0.66, 0.268, 0.22, 0.0),
	Vector4(0.57, 0.28, 0.232, 0.0),
]
const TUNIC_HEM := 0.7
const TUNIC_SLITS: Array[float] = [0.0, 0.2, 0.36, 0.5, 0.64, 0.8]

# Shoulder cape profiles, (radius, height) from the neck seam down: over the shoulder
# at the side, down the chest in front, down the back behind.
const MANTLE_SIDE: Array[Vector2] = [Vector2(0.13, 1.535), Vector2(0.19, 1.52), Vector2(0.25, 1.505), Vector2(0.31, 1.478),
	Vector2(0.355, 1.42), Vector2(0.385, 1.32), Vector2(0.4, 1.2), Vector2(0.41, 1.06), Vector2(0.42, 0.92)]
const MANTLE_FRONT: Array[Vector2] = [Vector2(0.105, 1.53), Vector2(0.128, 1.5), Vector2(0.155, 1.44), Vector2(0.175, 1.36),
	Vector2(0.19, 1.26), Vector2(0.203, 1.14), Vector2(0.213, 1.0), Vector2(0.221, 0.9), Vector2(0.226, 0.8)]
const MANTLE_BACK: Array[Vector2] = [Vector2(0.12, 1.53), Vector2(0.165, 1.49), Vector2(0.195, 1.43), Vector2(0.215, 1.35),
	Vector2(0.228, 1.25), Vector2(0.238, 1.13), Vector2(0.246, 1.0), Vector2(0.252, 0.9), Vector2(0.256, 0.8)]
const MANTLE_PHI0 := -34.0   # degrees; columns run from his right front, around the back, to his left front
const MANTLE_PHI1 := -326.0

# Long cape: (height, half width, half depth) of the ellipse it hangs on.
const CAPE_R: Array[Vector3] = [
	Vector3(1.47, 0.27, 0.158),
	Vector3(1.4, 0.3, 0.18),
	Vector3(1.25, 0.31, 0.205),
	Vector3(1.05, 0.3, 0.235),
	Vector3(0.85, 0.31, 0.27),
	Vector3(0.6, 0.33, 0.3),
	Vector3(0.35, 0.35, 0.32),
	Vector3(0.04, 0.37, 0.34),
]
const CAPE_PHI0 := -142.0    # his right back (kept behind him, unseen from the front) ...
const CAPE_PHI1 := -252.0    # ... around to his left side
const CAPE_HEM_R := 0.7      # hem height at the right edge; it hangs lower on his left
const CAPE_HEM_L := 0.2
const CAPE_TEX_H := 1.52     # meters of cloth the shared cape texture covers, top to bottom

# Legs (hip / knee space).
const TROUSER_IN: Array[Vector4] = [
	Vector4(0.06, 0.001, 0.001, 0.0), Vector4(0.04, 0.08, 0.084, 0.0), Vector4(-0.1, 0.09, 0.092, 0.005),
	Vector4(-0.26, 0.082, 0.084, 0.006), Vector4(-0.36, 0.076, 0.078, 0.008), Vector4(-0.45, 0.072, 0.074, 0.008),
]
const TROUSER_IN_HEM := -0.375
const TROUSER_OUT: Array[Vector4] = [
	Vector4(-0.08, 0.096, 0.098, 0.003), Vector4(-0.18, 0.102, 0.104, 0.004), Vector4(-0.27, 0.1, 0.102, 0.007),
	Vector4(-0.36, 0.098, 0.1, 0.008),
]
const TROUSER_OUT_HEM := -0.27
const SHIN: Array[Vector4] = [
	Vector4(-0.05, 0.001, 0.001, 0.004), Vector4(-0.065, 0.052, 0.055, 0.004), Vector4(-0.14, 0.056, 0.059, 0.0),
	Vector4(-0.24, 0.05, 0.053, -0.002), Vector4(-0.34, 0.042, 0.045, 0.0), Vector4(-0.4, 0.043, 0.048, 0.003),
	Vector4(-0.43, 0.001, 0.001, 0.003),
]
# Foot, lofted from heel ring to toe tip along +Z (then laid down); w lowers it to the ground.
const FOOT: Array[Vector4] = [
	Vector4(0.2, 0.001, 0.001, 0.062),
	Vector4(0.192, 0.03, 0.012, 0.062),
	Vector4(0.15, 0.046, 0.019, 0.058),
	Vector4(0.08, 0.05, 0.028, 0.05),
	Vector4(0.01, 0.046, 0.04, 0.036),
	Vector4(-0.05, 0.04, 0.04, 0.034),
	Vector4(-0.072, 0.001, 0.001, 0.034),
]

# Arms (shoulder / elbow / hand space).
const HAND: Array[Vector4] = [
	Vector4(0.035, 0.001, 0.001, 0.0), Vector4(0.025, 0.036, 0.024, 0.0), Vector4(-0.02, 0.047, 0.021, 0.0),
	Vector4(-0.065, 0.043, 0.016, 0.004), Vector4(-0.085, 0.03, 0.012, 0.006), Vector4(-0.095, 0.001, 0.001, 0.006),
]


## A lofted part and what its texture needs: the profile distance of each ring (texture
## rows run down the profile) and the perimeter the texture's width spans.
class Loft:
	var data: Geo.Data
	var ys := PackedFloat32Array()
	var ss := PackedFloat32Array()
	var total := 1.0
	var perimeter := 1.0

	func tex_w() -> int:
		return WandererTexB.px(perimeter)

	func tex_h() -> int:
		return WandererTexB.px(total)

	## Texture row at a height of the part.
	func row_at(y: float) -> float:
		for i in ys.size() - 1:
			if y <= ys[i] and y >= ys[i + 1]:
				var f := (ys[i] - y) / maxf(1e-6, ys[i] - ys[i + 1])
				return lerpf(ss[i], ss[i + 1], f) / total * tex_h()
		return 0.0 if y > ys[0] else float(tex_h())


## Where the two capes sit on the body: the profiles the shoulder cape drapes along
## (see MANTLE_SIDE), extra length down every shoulder-cape column, the ellipses the long
## cape hangs on (see CAPE_R) and the neck cord's knot. B's own body uses the defaults;
## model A's body passes its own (wanderer_model_d.gd), so the same capes fit it.
class CapeFit:
	var mantle_side: Array[Vector2] = MANTLE_SIDE
	var mantle_front: Array[Vector2] = MANTLE_FRONT
	var mantle_back: Array[Vector2] = MANTLE_BACK
	var mantle_len := 0.0
	var cape_r: Array[Vector3] = CAPE_R
	var knot := Vector3(0.0, 1.462, 0.128)


## Both capes for one fit: the long cape's and the shoulder cape's meshes (UV2.x is the
## hang weight for the sway) and the painted texture they share.
class CapeMeshes:
	var cape: Geo.Data
	var mantle: Geo.Data
	var map: ImageTexture


## Builds the body under `facing` (the node that carries the aim yaw).
static func build(facing: Node3D) -> WandererModel.Rig:
	var rig := WandererModel.Rig.new()
	rig.pelvis = _joint(facing, Vector3(0, WAIST_Y, 0), EULER_ORDER_YXZ)
	rig.twist = _joint(facing, Vector3(0, WAIST_Y, 0), EULER_ORDER_XYZ)
	var stand := Vector3(0, -WAIST_Y, 0)  # parts authored in standing heights
	var tw := rig.twist

	# ----- upper body -----
	var vest := _loft(WandererModel.TORSO, 14, 5)
	var vest_tex := WandererTexB.vest(vest.tex_w(), vest.tex_h(), roundi(vest.row_at(1.5)), roundi(vest.row_at(1.37)),
		roundi(vest.row_at(BELT_TOP)), roundi(vest.row_at(BELT_BOT)))
	_add(tw, vest.data, _mat(Mats.LIT_ACTOR, vest_tex), stand)

	var belt := _loft([_torso_ring(BELT_TOP, 0.016), _torso_ring(BELT_BOT, 0.016)], 16, 0)
	_add(tw, belt.data, _mat(Mats.LIT_ACTOR, WandererTexB.belt(belt.tex_w(), belt.tex_h())), stand)

	var hood := _hood()
	var hood_tex := WandererTexB.hood(hood.tex_w(), hood.tex_h(), roundi(hood.row_at(HOOD_OPEN_TOP)),
		roundi(hood.row_at(HOOD_OPEN_BOT)), WandererTexB.px(HOOD_OPEN_HALF))
	_add(tw, hood.data, _mat(HOOD_SHADER, hood_tex), stand)
	var void_mat := ShaderMaterial.new()
	void_mat.shader = Mats.VOID
	_add(tw, _ellipsoid(0.11, Vector3(1.0, 1.25, 0.95)), void_mat, Vector3(0, 1.655, 0.03) + stand, false)

	var fit := CapeFit.new()
	var capes := cape_meshes(fit)
	rig.cape_mat = _mat(Mats.LIT_CAPE, null)
	rig.cape_mat.set_shader_parameter("use_map", true)
	rig.cape_mat.set_shader_parameter("map", capes.map)
	_add(tw, capes.cape.merge(capes.mantle), rig.cape_mat, stand)
	_add(tw, neck_cord(fit), _mat(Mats.LIT_ACTOR, WandererTexB.neck_cord()), stand)

	# ----- tunic and legs -----
	var tunic := _loft(TUNIC, 20, 3)
	for p in tunic.data.pos:
		tunic.data.uv2.append(Vector2(clampf((TUNIC[0].x - p.y) / (TUNIC[0].x - TUNIC_HEM + 0.06), 0.0, 1.0), 0.0))
	rig.tunic_mat = _mat(Mats.LIT_CAPE, WandererTexB.tunic(tunic.tex_w(), tunic.tex_h(), tunic.row_at(TUNIC_HEM),
		TUNIC_SLITS, tunic.row_at(0.85)))
	_add(rig.pelvis, tunic.data, rig.tunic_mat, stand)

	var cutout := CUTOUT
	var trouser_in := _loft(TROUSER_IN, 10, 3)
	var trouser_out := _loft(TROUSER_OUT, 10, 1)
	var shin := _loft(SHIN, 10, 2)
	var foot := _loft(FOOT, 10, 3)
	var in_mat := _mat(cutout, WandererTexB.trouser(trouser_in.tex_w(), trouser_in.tex_h(), trouser_in.row_at(TROUSER_IN_HEM), 61, 2.0))
	var out_mat := _mat(cutout, WandererTexB.trouser(trouser_out.tex_w(), trouser_out.tex_h(), trouser_out.row_at(TROUSER_OUT_HEM), 67, 2.5))
	var shin_mat := _mat(Mats.LIT_ACTOR, WandererTexB.wrapped(shin.tex_w(), shin.tex_h(), 5, 7))
	var foot_mat := _mat(Mats.LIT_ACTOR, WandererTexB.foot(foot.tex_w(), foot.tex_h(), roundi(foot.row_at(0.13)), roundi(foot.row_at(-0.035))))
	var knee_mat := _ball_mat(0.05, WandererTexB.SKIN, 1.7, 1)
	var foot_data := foot.data.transformed(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))
	for side: float in [1.0, -1.0]:
		var hip := _joint(rig.pelvis, Vector3(HIP.x * side, HIP.y, HIP.z), EULER_ORDER_XYZ)
		_add(hip, trouser_in.data, in_mat)
		_add(hip, trouser_out.data, out_mat)
		var knee := _joint(hip, Vector3(0, -THIGH_LEN, 0), EULER_ORDER_XYZ)
		_add(knee, _ellipsoid(0.05, Vector3(1.1, 1.45, 1.12)), knee_mat, Vector3(0, -0.018, 0.006))
		_add(knee, shin.data, shin_mat)
		var ankle := _joint(knee, Vector3(0, -SHIN_LEN, 0), EULER_ORDER_XYZ)
		_add(ankle, foot_data, foot_mat)
		rig.hips.append(hip)
		rig.knees.append(knee)
		rig.ankles.append(ankle)

	# ----- arms: wound strips from shoulder to wrist, bare hands -----
	var upper := _loft(_arm_rings(UPPER_ARM_LEN, 0.062, 0.049), 10, 2)
	var fore := _loft(_arm_rings(FOREARM_LEN, 0.051, 0.038), 10, 2)
	var upper_r := _loft(_arm_rings(0.3, 0.062, 0.049), 10, 2)
	var fore_r := _loft(_arm_rings(0.25, 0.051, 0.039), 10, 2)
	var hand := _loft(HAND, 10, 2)
	var upper_mat := _mat(Mats.LIT_ACTOR, WandererTexB.wrapped(upper.tex_w(), upper.tex_h(), 5, 0))
	var fore_mat := _mat(Mats.LIT_ACTOR, WandererTexB.wrapped(fore.tex_w(), fore.tex_h(), 4, 7))
	var upper_r_mat := _mat(Mats.LIT_ACTOR, WandererTexB.wrapped(upper_r.tex_w(), upper_r.tex_h(), 5, 0))
	var fore_r_mat := _mat(Mats.LIT_ACTOR, WandererTexB.wrapped(fore_r.tex_w(), fore_r.tex_h(), 4, 7))
	var hand_mat := _mat(Mats.LIT_ACTOR, WandererTexB.open_hand(hand.tex_w(), hand.tex_h(), roundi(hand.row_at(-0.05))))
	var shoulder_mat := _ball_mat(0.062, WandererTexB.CLOTH, 2.0, 0)
	var elbow_mat := _ball_mat(0.05, WandererTexB.WRAP, 2.2, 3)
	var fist_mat := _ball_mat(0.052, WandererTexB.SKIN, 2.4, 2)

	# fire arm (his left, +X). The flame sits just above this hand, so the arm casts no
	# shadow (it would black out the floor).
	rig.left_shoulder = _joint(tw, SHOULDER, EULER_ORDER_YXZ)
	_add(rig.left_shoulder, _ellipsoid(0.062, Vector3(1.0, 0.95, 1.05)), shoulder_mat, Vector3(0.006, -0.03, 0), false)
	_add(rig.left_shoulder, upper.data, upper_mat, Vector3.ZERO, false)
	rig.left_elbow = _joint(rig.left_shoulder, Vector3(0, -UPPER_ARM_LEN, 0), EULER_ORDER_XYZ)
	_add(rig.left_elbow, _ellipsoid(0.05, Vector3.ONE), elbow_mat, Vector3.ZERO, false)
	_add(rig.left_elbow, fore.data, fore_mat, Vector3.ZERO, false)
	rig.left_hand = _joint(rig.left_elbow, Vector3(0, -FOREARM_LEN, 0), EULER_ORDER_XYZ)
	_add(rig.left_hand, hand.data, hand_mat, Vector3.ZERO, false)

	# sword arm (his right, -X), kept straight
	rig.right_shoulder = _joint(tw, Vector3(-SHOULDER.x, SHOULDER.y, SHOULDER.z), EULER_ORDER_YXZ)
	_add(rig.right_shoulder, _ellipsoid(0.062, Vector3(1.0, 0.95, 1.05)), shoulder_mat, Vector3(-0.006, -0.03, 0))
	_add(rig.right_shoulder, upper_r.data, upper_r_mat)
	_add(rig.right_shoulder, _ellipsoid(0.05, Vector3.ONE), elbow_mat, Vector3(0, -0.3, 0))
	_add(rig.right_shoulder, fore_r.data, fore_r_mat, Vector3(0, -0.3, 0))
	var right_hand := _joint(rig.right_shoulder, Vector3(0, -SWORD_ARM_LEN, 0), EULER_ORDER_XYZ)
	_add(right_hand, _ellipsoid(0.048, Vector3(1.0, 1.15, 1.2)), fist_mat)
	rig.sword = _sword(right_hand)
	return rig


# =====================================================================
# Helpers
# =====================================================================

static func _joint(parent: Node3D, pos: Vector3, order: EulerOrder) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_order = order
	parent.add_child(n)
	return n


static func _add(parent: Node3D, data: Geo.Data, mat: Material, pos: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi := Mats.mesh(data, mat, shadow)
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _mat(shader: Shader, tex: Texture2D) -> ShaderMaterial:
	return Mats.lambert(shader, 0xffffff, tex)


## Material for a small sphere part, its texture sized to the sphere (u around, v pole to pole).
static func _ball_mat(radius: float, ramp: Array[int], base: float, feature: int) -> ShaderMaterial:
	return _mat(Mats.LIT_ACTOR, WandererTexB.ball(WandererTexB.px(TAU * radius), WandererTexB.px(PI * radius), ramp, base, feature))


static func _ellipsoid(radius: float, scale: Vector3) -> Geo.Data:
	return Geo.sphere(radius, 8, 6).transformed(Transform3D(Basis.from_scale(scale), Vector3.ZERO))


static func _arm_rings(length: float, r_top: float, r_bot: float) -> Array[Vector4]:
	return [Vector4(0.025, 0.001, 0.001, 0), Vector4(0.005, r_top, r_top, 0), Vector4(-length * 0.25, r_top * 1.02, r_top * 0.98, 0),
		Vector4(-length * 0.7, lerpf(r_top, r_bot, 0.65), lerpf(r_top, r_bot, 0.7), 0), Vector4(-length + 0.005, r_bot, r_bot * 0.96, 0),
		Vector4(-length - 0.005, 0.001, 0.001, 0)]


## Loft through elliptical rings (like Geo.loft: Vector4(y, radius_x, radius_z, z_offset),
## u from the back, front at u = 0.5), but with texture-friendly UVs: u is the fraction of
## the ring's arc length, v runs down the profile by distance, so texels stay square.
static func _loft(rings: Array[Vector4], seg: int, ref: int, skip: Callable = Callable()) -> Loft:
	var lf := Loft.new()
	var s := 0.0
	for i in rings.size():
		var rg := rings[i]
		if i > 0:
			var pr := rings[i - 1]
			s += Vector3(rg.x - pr.x, (rg.y + rg.z - pr.y - pr.z) * 0.5, rg.w - pr.w).length()
		lf.ys.append(rg.x)
		lf.ss.append(s)
	lf.total = maxf(s, 1e-4)
	lf.perimeter = _ellipse_len(rings[ref].y, rings[ref].z)
	var g := Geo.Data.new()
	for i in rings.size():
		var rg := rings[i]
		for x in seg + 1:
			var theta := float(x) / seg * TAU + PI
			var uv := Vector2(_arc_frac(rg.y, rg.z, float(x) / seg), 1.0 - lf.ss[i] / lf.total)
			g.add(Vector3(rg.y * sin(theta), rg.x, rg.w + rg.z * cos(theta)), Vector3.UP, uv)
	for r in rings.size() - 1:
		for x in seg:
			if skip.is_valid():
				var skipped: bool = skip.call(r, x)
				if skipped:
					continue
			var a := r * (seg + 1) + x
			var b := a + seg + 1
			g.tri(a, b, a + 1)
			g.tri(b, b + 1, a + 1)
	g.compute_normals()
	g.weld_seam(rings.size(), seg)
	lf.data = g
	return lf


static func _ellipse_len(a: float, b: float) -> float:
	return PI * (3.0 * (a + b) - sqrt((3.0 * a + b) * (a + 3.0 * b)))


## Fraction of an ellipse's arc length covered from the back (u = 0) to u.
static func _arc_frac(rx: float, rz: float, t: float) -> float:
	if t <= 0.0 or t >= 1.0 or rx < 0.004 or rz < 0.004:
		return t
	var n := 96
	var tot := 0.0
	var part := 0.0
	var prev := Vector2(0.0, -rz)
	for k in range(1, n + 1):
		var th := PI + TAU * k / n
		var p := Vector2(rx * sin(th), rz * cos(th))
		var dl := p.distance_to(prev)
		tot += dl
		var a := float(k - 1) / n
		var b := float(k) / n
		if b <= t:
			part += dl
		elif a < t:
			part += dl * (t - a) / (b - a)
		prev = p
	return part / tot


## The torso ring at a height, grown outward by `grow` (for things worn over the vest).
static func _torso_ring(y: float, grow: float) -> Vector4:
	var torso := WandererModel.TORSO
	for i in torso.size() - 1:
		var a := torso[i]
		var b := torso[i + 1]
		if y <= a.x and y >= b.x:
			var ring := a.lerp(b, (a.x - y) / (a.x - b.x))
			return Vector4(y, ring.y + grow, ring.z + grow, ring.w)
	return Vector4(y, grow, grow, 0.0)


## Hood: a closed shell (the face opening is cut in its texture) whose front reaches
## forward past the face, the brim most, so it overhangs the dark hollow; the cowl's
## edge rides higher at the sides and front (on the shoulder cape), lower down the back.
static func _hood() -> Loft:
	var seg := HOOD_SEG
	var lf := _loft(HOOD, seg, 3)
	var g := lf.data
	for ring in HOOD.size():
		for x in seg + 1:
			var i := ring * (seg + 1) + x
			var theta := float(x) / seg * TAU + PI
			var front := pow(maxf(0.0, cos(theta)), 1.5)
			var back := maxf(0.0, -cos(theta))
			var side := absf(sin(theta))
			var p := g.pos[i]
			if ring == HOOD_BRIM - 1:
				p.z += 0.05 * front
			elif ring == HOOD_BRIM:
				p += Vector3(0, -0.018, 0.085) * front  # the brim droops forward over the face
			elif ring == HOOD_BRIM + 1:
				p.z += 0.06 * front
			elif ring == HOOD_BRIM + 2:
				p.z += 0.04 * front
			elif ring == HOOD.size() - 2:
				p.y += 0.015 * side - 0.03 * back * back + 0.01 * front
			elif ring == HOOD.size() - 1:
				p.y += 0.025 * side - 0.075 * back * back * back + 0.015 * front  # the cowl droops to a point down the back
			g.pos[i] = p
	g.compute_normals()
	g.weld_seam(HOOD.size(), seg)
	return lf


## The rough cord knotted at the throat, holding the shoulder cape's front corners.
static func neck_cord(fit: CapeFit) -> Geo.Data:
	var g := Geo.Data.new()
	var knot := fit.knot
	var corner_r := mantle_point(0.0, 0.035, fit) + Vector3(0.004, 0.0, 0.004)
	var corner_l := mantle_point(1.0, 0.035, fit) + Vector3(-0.004, 0.0, 0.004)
	g.merge(_rod(corner_r, knot, 0.006))
	g.merge(_rod(corner_l, knot, 0.006))
	g.merge(_rod(knot, knot + Vector3(-0.014, -0.06, 0.012), 0.005))
	g.merge(_rod(knot, knot + Vector3(0.01, -0.075, 0.01), 0.005))
	g.merge(_ellipsoid(0.014, Vector3(1.25, 0.95, 0.9)).transformed(Transform3D(Basis.IDENTITY, knot + Vector3(0, 0, 0.004))))
	return g


static func _rod(a: Vector3, b: Vector3, radius: float) -> Geo.Data:
	var d := b - a
	var basis := Basis(Quaternion(Vector3.UP, d.normalized()))
	return Geo.cylinder(radius, radius, d.length(), 4).transformed(Transform3D(basis, (a + b) * 0.5))


# =====================================================================
# Capes: the long cape and the shoulder cape, one swaying material, one texture.
# Public so another model can wear them (wanderer_model_d.gd, wanderer_model_e.gd):
# every shape comes from a CapeFit.
# =====================================================================

## Shoulder cape column path (seam first) for u in 0..1 (his right front, around the
## back, to his left front), folds included.
static func mantle_path(u: float, fit: CapeFit) -> PackedVector3Array:
	var phi := deg_to_rad(lerpf(MANTLE_PHI0, MANTLE_PHI1, u))
	var s := sin(phi)
	var c := cos(phi)
	var fb: Array[Vector2] = fit.mantle_front if c > 0.0 else fit.mantle_back
	var ws := s * s
	var fold := mantle_fold(u)
	var out := PackedVector3Array()
	var depth := 0.0
	for i in fit.mantle_side.size():
		var a := fit.mantle_side[i]
		var b := fb[i]
		var y := a.y * ws + b.y * (1.0 - ws)
		if i > 0:
			depth += absf(out[i - 1].y - y) + 0.03
		var grow := fold * 0.016 * clampf(depth / 0.2, 0.0, 1.0) + 0.012 * clampf(depth / 0.3, 0.0, 1.0)
		out.append(Vector3((a.x + grow) * s, y, (b.x + grow) * c))
	return out


static func mantle_fold(u: float) -> float:
	return 0.7 * sin(u * TAU * 8.0 + 0.3) + 0.3 * sin(u * TAU * 3.0 + 2.0)


## Hem distance down each shoulder-cape column: short at the front corners (the vest
## shows between them), long over the arms and down the back.
static func mantle_hem(u: float, fit: CapeFit) -> float:
	var phi := deg_to_rad(lerpf(MANTLE_PHI0, MANTLE_PHI1, u))
	var front := maxf(0.0, cos(phi))
	var back := maxf(0.0, -cos(phi))
	return 0.4 + 0.03 * back - 0.17 * front * front + 0.015 * sin(u * TAU * 3.0 + 0.5) + fit.mantle_len


static func mantle_point(u: float, dist: float, fit: CapeFit) -> Vector3:
	return along(mantle_path(u, fit), dist)


## Long cape column path (from the shoulders down) for u in 0..1 (his right back, around
## to his left side), folds included.
static func cape_path(u: float, fit: CapeFit) -> PackedVector3Array:
	var phi := deg_to_rad(lerpf(CAPE_PHI0, CAPE_PHI1, u))
	var s := sin(phi)
	var c := cos(phi)
	var fold := cape_fold(u)
	var out := PackedVector3Array()
	for rr in fit.cape_r:
		var hang := clampf((fit.cape_r[0].x - rr.x) / 0.6, 0.0, 1.0)
		var grow := fold * 0.028 * hang
		out.append(Vector3((rr.y + grow) * s, rr.x, (rr.z + grow) * c))
	return out


static func cape_fold(u: float) -> float:
	return 0.65 * sin(u * TAU * 4.5 + 0.8) + 0.35 * sin(u * TAU * 8.0 + 2.1)


static func _cape_hem_y(u: float) -> float:
	return lerpf(CAPE_HEM_R, CAPE_HEM_L, pow(u, 0.85))


## Hem distance down each long-cape column.
static func cape_hem(u: float, fit: CapeFit) -> float:
	return dist_to_y(cape_path(u, fit), _cape_hem_y(u))


## Point at a distance along a polyline (straight on past its end).
static func along(path: PackedVector3Array, dist: float) -> Vector3:
	var left := dist
	for i in path.size() - 1:
		var seg := path[i + 1] - path[i]
		var l := seg.length()
		if left <= l or i == path.size() - 2:
			return path[i] + seg / maxf(l, 1e-6) * left
		left -= l
	return path[path.size() - 1]


## Distance along a downward polyline to a height.
static func dist_to_y(path: PackedVector3Array, y: float) -> float:
	var d := 0.0
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		if y >= b.y:
			return d + (a - b).length() * clampf((a.y - y) / maxf(a.y - b.y, 1e-6), 0.0, 1.0)
		d += (a - b).length()
	return d


static func _path_fn(sheet: int, u: float, fit: CapeFit) -> PackedVector3Array:
	return cape_path(u, fit) if sheet == 0 else mantle_path(u, fit)


static func _hem_fn(sheet: int, u: float, fit: CapeFit) -> float:
	return cape_hem(u, fit) if sheet == 0 else mantle_hem(u, fit)


static func _fold_fn(sheet: int, u: float) -> float:
	return cape_fold(u) if sheet == 0 else mantle_fold(u)


## Width in texels of a sheet, measured across its columns at a distance down them.
static func _sheet_w(sheet: int, dist: float, fit: CapeFit) -> int:
	var l := 0.0
	var prev := along(_path_fn(sheet, 0.0, fit), dist)
	for k in range(1, 33):
		var p := along(_path_fn(sheet, k / 32.0, fit), dist)
		l += p.distance_to(prev)
		prev = p
	return WandererTexB.px(l)


## Both capes, each its own mesh, with their shared painted texture. Columns are
## extended below the hem so the torn tongues (cut in the alpha) have cloth to live on.
## UV2.x is the hang weight for the sway.
static func cape_meshes(fit: CapeFit) -> CapeMeshes:
	var widths: Array[int] = [_sheet_w(0, 0.7, fit), _sheet_w(1, 0.25, fit)]
	var total_w := widths[0] + widths[1]
	var tex_h := WandererTexB.px(CAPE_TEX_H)
	var hems: Array[PackedFloat32Array] = []
	var folds: Array[PackedFloat32Array] = []
	for sheet in 2:
		var hem := PackedFloat32Array()
		var fold := PackedFloat32Array()
		for x in widths[sheet]:
			var u := (x + 0.5) / widths[sheet]
			hem.append(_hem_fn(sheet, u, fit) * WandererTexB.TEXELS_PER_M)
			fold.append(_fold_fn(sheet, u))
		hems.append(hem)
		folds.append(fold)
	var out := CapeMeshes.new()
	out.map = WandererTexB.cape_atlas(tex_h, hems[0], folds[0], hems[1], folds[1])
	var tex_h_m := float(tex_h) / WandererTexB.TEXELS_PER_M
	var x0 := 0.0
	var specs: Array[Vector4] = [Vector4(26, 16, 0.2, 1.0), Vector4(40, 8, 0.15, 0.45)]  # cols, rows, tongue margin (m), sway weight
	for sheet in 2:
		var g := Geo.Data.new()
		var cols := int(specs[sheet].x)
		var rows := int(specs[sheet].y)
		for c in cols + 1:
			var u := float(c) / cols
			var path := _path_fn(sheet, u, fit)
			var length := _hem_fn(sheet, u, fit) + specs[sheet].z
			if sheet == 0:
				length = minf(length, dist_to_y(path, 0.035))
			for k in rows + 1:
				var d := length * k / rows
				var tu := (x0 + u * widths[sheet]) / total_w
				g.add(along(path, d), Vector3.UP, Vector2(tu, 1.0 - d / tex_h_m))
				g.uv2.append(Vector2(minf(1.0, d / 1.2) * specs[sheet].w, 0.0))
		for c in cols:
			for k in rows:
				var a := c * (rows + 1) + k  # column c, row k
				var b := a + rows + 1        # column c + 1 (to the left, seen from outside)
				g.tri(b, b + 1, a + 1)
				g.tri(b, a + 1, a)
		g.compute_normals()
		if sheet == 0:
			out.cape = g
		else:
			out.mantle = g
		x0 += widths[sheet]
	return out


static func _sword(hand: Node3D) -> Node3D:
	var steel_mat := Mats.lambert(Mats.LIT_ACTOR, 0xa8aeb6)
	steel_mat.set_shader_parameter("emissive", Mats.srgb(0x16181b))
	var dark_steel_mat := Mats.lambert(Mats.LIT_ACTOR, 0x4a4744)
	var grip_mat := Mats.lambert(Mats.LIT_ACTOR, 0x3a2616)
	# blade points down local -Y from the grip
	var sword := Node3D.new()
	sword.rotation_order = EULER_ORDER_XYZ
	hand.add_child(sword)
	_add(sword, Geo.cylinder(0.02, 0.02, 0.16, 5), grip_mat)
	_add(sword, Geo.sphere(0.035, 5, 4), dark_steel_mat, Vector3(0, 0.1, 0))
	_add(sword, Geo.box(0.22, 0.035, 0.05), dark_steel_mat, Vector3(0, -0.08, 0))
	var blade := _add(sword, Geo.cylinder(0.045, 0.006, 0.9, 4), steel_mat, Vector3(0, -0.53, 0))
	blade.scale.z = 0.25
	return sword
