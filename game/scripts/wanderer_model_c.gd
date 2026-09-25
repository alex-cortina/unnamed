extends RefCounted
## Wanderer, model C ("readability first"). Same joints, joint positions and sizes as
## WandererModel (so every animation in wizard.gd fits); a new skin, made to read from
## the far top-down game camera: a tall pointed charcoal hood, a light shoulder mantle
## around it, and a long cape that hangs lower on his left. Value, not color, separates
## the masses: dark hood and vest, light cool mantle, mid cape and cloth.
##
## Picked with the user arg `--variant=c`. He faces +Z; his left side (fire arm) is +X.
## Heights are standing heights in meters. Textures: wanderer_tex_c.gd.

const Tex := preload("res://scripts/wanderer_tex_c.gd")
const ACTOR := preload("res://shaders/wanderer_c_actor.gdshader")
const CLOTH := preload("res://shaders/wanderer_c_cloth.gdshader")
const MANTLE_SHADER := preload("res://shaders/wanderer_c_mantle.gdshader")
const HOOD_SHADER := preload("res://shaders/wanderer_c_hood.gdshader")

const WAIST_Y := WandererModel.WAIST_Y
const D := Tex.D

# Hood: a tall point leaning back, the face opening under a drooping brim, and a cowl
# that lies on the mantle. Ring 3 is the brim, rings 3..5 frame the face.
const HOOD: Array[Vector4] = [
	Vector4(1.975, 0.008, 0.008, -0.13),
	Vector4(1.925, 0.05, 0.06, -0.095),
	Vector4(1.85, 0.103, 0.122, -0.05),
	Vector4(1.77, 0.134, 0.156, -0.018),
	Vector4(1.68, 0.145, 0.167, 0.0),
	Vector4(1.6, 0.14, 0.162, 0.0),
	Vector4(1.568, 0.18, 0.18, -0.008),
	Vector4(1.53, 0.285, 0.205, -0.016),
]
const HOOD_SEG := 16
const FACE_HALF_U := 0.125

# Shoulder mantle: collar under the cowl, over the shoulders, down to the hem.
const MANTLE: Array[Vector4] = [
	Vector4(1.578, 0.115, 0.125, -0.01),
	Vector4(1.548, 0.235, 0.182, -0.012),
	Vector4(1.5, 0.35, 0.2, -0.02),
	Vector4(1.42, 0.385, 0.212, -0.036),
	Vector4(1.3, 0.4, 0.222, -0.048),
	Vector4(1.16, 0.41, 0.232, -0.056),
	Vector4(1.0, 0.415, 0.24, -0.06),
	Vector4(0.9, 0.415, 0.24, -0.06),
]
# hem keys (u from the left front edge, around the back, to the right front edge; y):
# front panels to mid-chest, long torn points over the arms, a V down the back
const MANTLE_HEM: Array[Vector2] = [
	Vector2(0.0, 1.23), Vector2(0.035, 1.13), Vector2(0.075, 1.21), Vector2(0.12, 1.1), Vector2(0.17, 1.19),
	Vector2(0.22, 1.05), Vector2(0.27, 1.16), Vector2(0.32, 1.07), Vector2(0.37, 1.15), Vector2(0.43, 1.02),
	Vector2(0.5, 0.95), Vector2(0.57, 1.03), Vector2(0.63, 1.14), Vector2(0.68, 1.06), Vector2(0.73, 1.17),
	Vector2(0.78, 1.06), Vector2(0.83, 1.18), Vector2(0.88, 1.1), Vector2(0.925, 1.2), Vector2(0.965, 1.12),
	Vector2(1.0, 1.22),
]

# Long cape: one piece from under the mantle, lowest on his left. It starts behind his
# left side (so from the front it shows only below the skirt, behind his left leg) and
# ends behind his right shoulder blade, high above the knee.
const CAPE: Array[Vector4] = [
	Vector4(1.47, 0.3, 0.182, -0.03),
	Vector4(1.3, 0.32, 0.2, -0.035),
	Vector4(1.1, 0.3, 0.225, -0.045),
	Vector4(0.85, 0.305, 0.26, -0.055),
	Vector4(0.6, 0.36, 0.28, -0.06),
	Vector4(0.35, 0.4, 0.305, -0.07),
	Vector4(0.1, 0.42, 0.32, -0.075),
]
const CAPE_PHI := Vector2(150.0, 212.0)  # at the top; the edges spread by CAPE_SPREAD toward the hem
const CAPE_SPREAD := -20.0
const CAPE_HEM: Array[Vector2] = [
	Vector2(0.0, 0.3), Vector2(0.05, 0.14), Vector2(0.11, 0.24), Vector2(0.17, 0.12), Vector2(0.24, 0.22),
	Vector2(0.31, 0.16), Vector2(0.38, 0.28), Vector2(0.45, 0.21), Vector2(0.52, 0.34), Vector2(0.59, 0.29),
	Vector2(0.66, 0.44), Vector2(0.73, 0.39), Vector2(0.8, 0.55), Vector2(0.87, 0.5), Vector2(0.93, 0.7),
	Vector2(1.0, 0.95),
]

# Tunic skirt, belt to mid-thigh, cut into flaps.
const TUNIC: Array[Vector4] = [
	Vector4(1.0, 0.166, 0.125, 0.0),
	Vector4(0.94, 0.207, 0.162, 0.0),
	Vector4(0.84, 0.247, 0.197, 0.0),
	Vector4(0.72, 0.277, 0.226, 0.0),
	Vector4(0.56, 0.3, 0.25, 0.0),
]
# u = 0 at the back, 0.5 at the front; slits sit at the hem's high points
const TUNIC_SLITS: Array[float] = [0.111, 0.278, 0.439, 0.561, 0.722, 0.889]
const TUNIC_HEM: Array[Vector2] = [
	Vector2(0.0, 0.6), Vector2(0.05, 0.635), Vector2(0.111, 0.67), Vector2(0.19, 0.6), Vector2(0.278, 0.67),
	Vector2(0.35, 0.615), Vector2(0.439, 0.67), Vector2(0.5, 0.6), Vector2(0.561, 0.67), Vector2(0.64, 0.61),
	Vector2(0.722, 0.67), Vector2(0.81, 0.6), Vector2(0.889, 0.67), Vector2(0.95, 0.63), Vector2(1.0, 0.6),
]

# The skirt's shorter top layer: its flaps sit between the long layer's flaps.
const TUNIC_TOP: Array[Vector4] = [
	Vector4(1.0, 0.171, 0.13, 0.0),
	Vector4(0.94, 0.215, 0.17, 0.0),
	Vector4(0.84, 0.256, 0.207, 0.0),
	Vector4(0.7, 0.292, 0.242, 0.0),
]
const TUNIC_TOP_SLITS: Array[float] = [0.194, 0.361, 0.639, 0.806]
const TUNIC_TOP_HEM: Array[Vector2] = [
	Vector2(0.0, 0.76), Vector2(0.1, 0.735), Vector2(0.194, 0.8), Vector2(0.28, 0.755), Vector2(0.361, 0.81),
	Vector2(0.43, 0.75), Vector2(0.5, 0.725), Vector2(0.57, 0.75), Vector2(0.639, 0.81), Vector2(0.72, 0.76),
	Vector2(0.806, 0.8), Vector2(0.9, 0.74), Vector2(1.0, 0.76),
]

# Trousers, in the hip joint's space: two torn layers, the inner one ends above the knee.
const TROUSER_OUT: Array[Vector4] = [
	Vector4(0.07, 0.088, 0.092, 0.0),
	Vector4(-0.08, 0.098, 0.1, 0.004),
	Vector4(-0.22, 0.09, 0.094, 0.006),
	Vector4(-0.38, 0.08, 0.085, 0.006),
]
const TROUSER_OUT_HEM: Array[Vector2] = [
	Vector2(0.0, -0.28), Vector2(0.14, -0.33), Vector2(0.29, -0.27), Vector2(0.43, -0.345), Vector2(0.57, -0.285),
	Vector2(0.72, -0.35), Vector2(0.87, -0.29), Vector2(1.0, -0.28),
]
const TROUSER_IN: Array[Vector4] = [
	Vector4(-0.1, 0.085, 0.089, 0.002),
	Vector4(-0.25, 0.079, 0.084, 0.005),
	Vector4(-0.44, 0.068, 0.072, 0.005),
]
const TROUSER_IN_HEM: Array[Vector2] = [
	Vector2(0.0, -0.415), Vector2(0.18, -0.385), Vector2(0.33, -0.41), Vector2(0.5, -0.365), Vector2(0.67, -0.405),
	Vector2(0.82, -0.38), Vector2(1.0, -0.415),
]

# Wrapped shin, in the knee joint's space: tight, no bulge under the knee.
# The top stretch is the bare knee (skin in the texture), flush with the joint.
const SHIN: Array[Vector4] = [
	Vector4(0.03, 0.001, 0.001, 0.0),
	Vector4(0.025, 0.045, 0.047, 0.0),
	Vector4(-0.04, 0.051, 0.053, -0.004),
	Vector4(-0.11, 0.054, 0.057, -0.008),
	Vector4(-0.2, 0.05, 0.053, -0.005),
	Vector4(-0.29, 0.043, 0.045, -0.002),
	Vector4(-0.37, 0.038, 0.04, 0.0),
	Vector4(-0.39, 0.001, 0.001, 0.0),
]

# Foot, lofted along its length (toe first), then laid down: Vector4(along, half width,
# half height, drop below the ankle).
const FOOT: Array[Vector4] = [
	Vector4(0.19, 0.001, 0.001, 0.06),
	Vector4(0.18, 0.033, 0.02, 0.06),
	Vector4(0.13, 0.048, 0.03, 0.052),
	Vector4(0.05, 0.052, 0.042, 0.042),
	Vector4(-0.03, 0.05, 0.05, 0.032),
	Vector4(-0.07, 0.04, 0.04, 0.034),
	Vector4(-0.08, 0.001, 0.001, 0.034),
]
const KNEE_SKIN := -0.035  # knee space: bare skin above this, wraps below
const TOE_LEN := 0.065   # bare toes, from the tip
const HEEL_AT := -0.035  # bare heel behind this

const UPPER_ARM: Array[Vector4] = [
	Vector4(0.06, 0.001, 0.001, 0.0),
	Vector4(0.035, 0.063, 0.063, 0.0),
	Vector4(-0.05, 0.063, 0.061, 0.0),
	Vector4(-0.17, 0.056, 0.054, 0.0),
	Vector4(-0.29, 0.049, 0.048, 0.0),
	Vector4(-0.3, 0.001, 0.001, 0.0),
]
const FOREARM: Array[Vector4] = [
	Vector4(0.02, 0.001, 0.001, 0.0),
	Vector4(0.0, 0.05, 0.05, 0.0),
	Vector4(-0.08, 0.051, 0.049, 0.0),
	Vector4(-0.2, 0.042, 0.04, 0.0),
	Vector4(-0.25, 0.038, 0.036, 0.0),
	Vector4(-0.26, 0.001, 0.001, 0.0),
]
const HAND: Array[Vector4] = [
	Vector4(0.035, 0.001, 0.001, 0.0),
	Vector4(0.025, 0.035, 0.024, 0.0),
	Vector4(-0.02, 0.046, 0.021, 0.0),
	Vector4(-0.065, 0.043, 0.016, 0.004),
	Vector4(-0.085, 0.03, 0.012, 0.006),
	Vector4(-0.095, 0.001, 0.001, 0.006),
]


## Builds the body under `facing` (the node that carries the aim yaw).
static func build(facing: Node3D) -> WandererModel.Rig:
	var rig := WandererModel.Rig.new()
	rig.pelvis = _joint(facing, Vector3(0, WAIST_Y, 0), EULER_ORDER_YXZ)
	rig.twist = _joint(facing, Vector3(0, WAIST_Y, 0), EULER_ORDER_XYZ)
	var stand := Vector3(0, -WAIST_Y, 0)  # parts authored in standing heights
	var tw := rig.twist

	# --- upper body ---
	var vest := _loft(WandererModel.TORSO, 16)
	_add(tw, vest.data, _mat(ACTOR, Tex.vest(vest.w, vest.h, vest.rows)), stand)
	var belt := _loft([_torso_ring(1.066, 0.021), _torso_ring(0.992, 0.021)], 16)
	_add(tw, belt.data, _mat(ACTOR, Tex.belt(belt.w, belt.h)), stand)
	_add(tw, _buckle(), Mats.lambert(ACTOR, 0x5a5751), stand)

	var hood := _hood()
	var face := Vector2i(Tex.row_at(hood.rows, HOOD[3].x), Tex.row_at(hood.rows, HOOD[5].x))
	_add(tw, hood.data, _mat(HOOD_SHADER, Tex.hood(hood.w, hood.h, hood.rows, face, FACE_HALF_U)), stand)
	var void_mat := ShaderMaterial.new()
	void_mat.shader = Mats.VOID
	_add(tw, _ellipsoid(0.108, Vector3(1.0, 1.3, 0.95)), void_mat, Vector3(0, 1.682, 0.036) + stand, false)

	var cord_mat := Mats.lambert(ACTOR, 0x302a22)
	_add(tw, _knot(), cord_mat, stand, false)

	var mantle := _drape(MANTLE, 60, 10, deg_to_rad(14.0), deg_to_rad(346.0), MANTLE_HEM, deg_to_rad(10.0), Vector3(7.0, 0.035, 0.6), 0.5, 0.8)
	var mantle_mat := _mat(MANTLE_SHADER, Tex.mantle(mantle.w, mantle.h, mantle.edge, mantle.x_at))
	var mantle_mi := _add(tw, mantle.data, mantle_mat, stand)

	var cape := _drape(CAPE, 48, 12, deg_to_rad(CAPE_PHI.x), deg_to_rad(CAPE_PHI.y), CAPE_HEM, deg_to_rad(CAPE_SPREAD), Vector3(3.5, 0.09, 0.4), 0.85)
	rig.cape_mat = _mat(CLOTH, Tex.cape(cape.w, cape.h, cape.edge, cape.x_at))
	_add(tw, cape.data, rig.cape_mat, stand)

	# --- tunic and legs ---
	var tunic := _drape(TUNIC, 64, 6, PI, PI * 3.0, TUNIC_HEM, 0.0, Vector3(9.0, 0.03, 0.3), 1.6)
	_weld(tunic.data, 64, 6)
	var slit_top := int((TUNIC[0].x - 0.84) * D)
	rig.tunic_mat = _mat(CLOTH, Tex.tunic(tunic.w, tunic.h, tunic.edge, tunic.x_at, PackedFloat32Array(TUNIC_SLITS), slit_top, Tex.TUNIC, 57))
	_add(rig.pelvis, tunic.data, rig.tunic_mat, stand)
	var top := _drape(TUNIC_TOP, 64, 5, PI, PI * 3.0, TUNIC_TOP_HEM, 0.0, Vector3(8.0, 0.03, 1.0), 1.6)
	_weld(top.data, 64, 5)
	var top_slit := int((TUNIC_TOP[0].x - 0.9) * D)
	var top_mat := _mat(CLOTH, Tex.tunic(top.w, top.h, top.edge, top.x_at, PackedFloat32Array(TUNIC_TOP_SLITS), top_slit, Tex.TUNIC_TOP, 59))
	_add(rig.pelvis, top.data, top_mat, stand)

	var skin_mat := Mats.lambert(ACTOR, 0x765a4a)
	var out := _drape(TROUSER_OUT, 20, 5, PI, PI * 3.0, TROUSER_OUT_HEM, 0.0, Vector3(3.0, 0.05, 0.2), 0.0)
	_weld(out.data, 20, 5)
	var inner := _drape(TROUSER_IN, 20, 4, PI, PI * 3.0, TROUSER_IN_HEM, 0.0, Vector3(4.0, 0.04, 1.1), 0.0)
	_weld(inner.data, 20, 4)
	var out_mat := _mat(CLOTH, Tex.trousers(out.w, out.h, out.edge, out.x_at, Tex.TROUSER_OUT, 61))
	var in_mat := _mat(CLOTH, Tex.trousers(inner.w, inner.h, inner.edge, inner.x_at, Tex.TROUSER_IN, 63))
	var shin := _loft(SHIN, 12)
	var shin_mat := _mat(ACTOR, Tex.shin(shin.w, shin.h, Tex.row_at(shin.rows, KNEE_SKIN)))
	var foot := _loft(FOOT, 10)
	var toe_row := int(roundf(TOE_LEN * D))
	var heel_row := Tex.row_at(foot.rows, HEEL_AT)
	var foot_mat := _mat(ACTOR, Tex.foot(foot.w, foot.h, toe_row, heel_row))
	var foot_data := foot.data.transformed(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))
	for side: float in [1.0, -1.0]:
		var hip := _joint(rig.pelvis, Vector3(WandererModel.HIP.x * side, WandererModel.HIP.y, WandererModel.HIP.z), EULER_ORDER_XYZ)
		_add(hip, inner.data, in_mat)
		_add(hip, out.data, out_mat)
		var knee := _joint(hip, Vector3(0, -WandererModel.THIGH_LEN, 0), EULER_ORDER_XYZ)
		_add(knee, _ellipsoid(0.043, Vector3(1.0, 1.0, 1.05)), skin_mat)  # fills the bend; inside the shin when straight
		_add(knee, shin.data, shin_mat)
		var ankle := _joint(knee, Vector3(0, -WandererModel.SHIN_LEN, 0), EULER_ORDER_XYZ)
		_add(ankle, foot_data, foot_mat)
		rig.hips.append(hip)
		rig.knees.append(knee)
		rig.ankles.append(ankle)

	# --- fire arm (his left, +X): wrapped to the wrist, open bare hand ---
	# The flame sits just above this hand, so the arm casts no shadow (it would black out the floor).
	var upper := _loft(UPPER_ARM, 10)
	var upper_mat := _mat(ACTOR, Tex.wraps(upper.w, upper.h, 41))
	var fore := _loft(FOREARM, 10)
	var fore_mat := _mat(ACTOR, Tex.wraps(fore.w, fore.h, 43))
	var hand := _loft(HAND, 10)
	var hand_mat := _mat(ACTOR, Tex.hand(hand.w, hand.h))
	var wrap_plain := Mats.lambert(ACTOR, 0x4a3f33)
	rig.left_shoulder = _joint(tw, WandererModel.SHOULDER, EULER_ORDER_YXZ)
	_add(rig.left_shoulder, _ellipsoid(0.08, Vector3(1.0, 0.95, 1.05)), wrap_plain, Vector3(0.01, -0.01, 0), false)
	_add(rig.left_shoulder, upper.data, upper_mat, Vector3.ZERO, false)
	rig.left_elbow = _joint(rig.left_shoulder, Vector3(0, -WandererModel.UPPER_ARM_LEN, 0), EULER_ORDER_XYZ)
	_add(rig.left_elbow, _ellipsoid(0.052, Vector3.ONE), wrap_plain, Vector3.ZERO, false)
	_add(rig.left_elbow, fore.data, fore_mat, Vector3.ZERO, false)
	rig.left_hand = _joint(rig.left_elbow, Vector3(0, -WandererModel.FOREARM_LEN, 0), EULER_ORDER_XYZ)
	_add(rig.left_hand, hand.data, hand_mat, Vector3.ZERO, false)
	_add(rig.left_hand, _ellipsoid(0.016, Vector3(1.0, 2.2, 1.0)), skin_mat, Vector3(0.042, -0.012, 0.012), false)

	# --- sword arm (his right, -X), kept straight ---
	rig.right_shoulder = _joint(tw, Vector3(-WandererModel.SHOULDER.x, WandererModel.SHOULDER.y, WandererModel.SHOULDER.z), EULER_ORDER_YXZ)
	_add(rig.right_shoulder, _ellipsoid(0.08, Vector3(1.0, 0.95, 1.05)), wrap_plain, Vector3(-0.01, -0.01, 0))
	_add(rig.right_shoulder, upper.data, upper_mat)
	_add(rig.right_shoulder, _ellipsoid(0.052, Vector3.ONE), wrap_plain, Vector3(0, -0.3, 0))
	_add(rig.right_shoulder, fore.data.transformed(Transform3D(Basis.from_scale(Vector3(1.0, 0.96, 1.0)), Vector3.ZERO)), fore_mat, Vector3(0, -0.3, 0))
	var right_hand := _joint(rig.right_shoulder, Vector3(0, -WandererModel.SWORD_ARM_LEN, 0), EULER_ORDER_XYZ)
	_add(right_hand, _ellipsoid(0.046, Vector3(1.0, 1.15, 1.2)), skin_mat)
	rig.sword = _sword(right_hand)

	# the mantle lies over both arms: keep it off them as they move, and let it sway
	var follow := MantleFollow.new()
	follow.mantle = mantle_mi
	follow.cape_mat = rig.cape_mat
	follow.tunic_mat = rig.tunic_mat
	follow.tunic_top = top_mat
	follow.arms = [rig.left_shoulder, rig.left_elbow, rig.right_shoulder, rig.right_shoulder]
	follow.arm_ends = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0, -0.3, 0)]
	tw.add_child(follow)
	return rig


## Keeps the shoulder mantle lying over the upper arms (it is pushed out of a capsule
## around each upper arm, see wanderer_c_mantle.gdshader) and copies the cape's sway to it.
class MantleFollow:
	extends Node

	var mantle: MeshInstance3D
	var cape_mat: ShaderMaterial
	var tunic_mat: ShaderMaterial
	var tunic_top: ShaderMaterial  # the skirt's top layer sways with the long layer
	var arms: Array[Node3D] = []       # start joint, end joint, for each arm
	var arm_ends: Array[Vector3] = []  # offsets in the end joint's space

	func _process(_delta: float) -> void:
		if mantle == null or cape_mat == null or arms.size() < 4:
			return
		var mat := mantle.material_override as ShaderMaterial
		if mat == null:
			return
		var inv := mantle.global_transform.affine_inverse()
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for i in 2:
			a.append(inv * arms[i * 2].global_position)
			b.append(inv * (arms[i * 2 + 1].global_transform * arm_ends[i * 2 + 1]))
		mat.set_shader_parameter("arm_a", a)
		mat.set_shader_parameter("arm_b", b)
		var sway: Variant = cape_mat.get_shader_parameter("sway")
		var ripple: Variant = cape_mat.get_shader_parameter("ripple")
		if sway is Vector3 and ripple is float:
			mat.set_shader_parameter("sway", sway)
			mat.set_shader_parameter("ripple", ripple)
		if tunic_mat != null and tunic_top != null:
			tunic_top.set_shader_parameter("sway", tunic_mat.get_shader_parameter("sway"))
			tunic_top.set_shader_parameter("ripple", tunic_mat.get_shader_parameter("ripple"))


# =====================================================================
# Geometry
# =====================================================================

## A mesh plus the size of its texture (texels) at one density, and for lofts the
## texel row of each ring as (y, row) pairs.
class Part:
	var data: Geo.Data
	var w: int
	var h: int
	var rows := PackedVector2Array()
	var edge := PackedFloat32Array()  # drapes: the hem per texture column, in texel rows
	# drapes: the texel position of every vertex (column-major, rows + 1 per column)
	var cols := 0
	var rws := 0
	var tx := PackedFloat32Array()
	var ty := PackedFloat32Array()

	## Drapes: the texel column where cloth column `u` (0..1) crosses texel row `y`,
	## so painted lines can follow the cloth as it falls and spreads.
	func x_at(u: float, y: float) -> int:
		var cf := clampf(u, 0.0, 1.0) * cols
		var c0 := mini(floori(cf), cols - 1)
		return int(floorf(lerpf(_col_x(c0, y), _col_x(c0 + 1, y), cf - c0)))

	func _col_x(c: int, y: float) -> float:
		var base := c * (rws + 1)
		for k in rws:
			var a := ty[base + k]
			var b := ty[base + k + 1]
			if y <= b or k == rws - 1:
				return lerpf(tx[base + k], tx[base + k + 1], clampf((y - a) / maxf(b - a, 1e-4), 0.0, 1.0))
		return tx[base + rws]


static func _mat(shader: Shader, tex: Texture2D) -> ShaderMaterial:
	return Mats.lambert(shader, 0xffffff, tex)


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


static func _ellipsoid(radius: float, scale: Vector3) -> Geo.Data:
	return Geo.sphere(radius, 10, 7).transformed(Transform3D(Basis.from_scale(scale), Vector3.ZERO))


static func _perimeter(rx: float, rz: float) -> float:
	var hh := pow(rx - rz, 2.0) / maxf(pow(rx + rz, 2.0), 1e-9)
	return PI * (rx + rz) * (1.0 + 3.0 * hh / (10.0 + sqrt(4.0 - 3.0 * hh)))


## Geo.loft, with v re-spaced by the profile's arc length (so texels stay square where
## the surface runs sideways) and a texture size at the body's texel density.
static func _loft(rings: Array[Vector4], seg: int, skip: Callable = Callable()) -> Part:
	var part := Part.new()
	part.data = Geo.loft(rings, seg, skip)
	var arcs := PackedFloat32Array([0.0])
	var total := 0.0
	var around := 0.0
	var counted := 0
	var widest := 0.0
	for rg in rings:
		widest = maxf(widest, rg.y + rg.z)
	for i in rings.size():
		if i > 0:
			var a := rings[i - 1]
			var b := rings[i]
			total += Vector2((a.y + a.z) * 0.5 - (b.y + b.z) * 0.5, a.x - b.x).length()
			arcs.append(total)
		if rings[i].y + rings[i].z > widest * 0.6:  # size the texels for the big, visible rings
			around += _perimeter(rings[i].y, rings[i].z)
			counted += 1
	part.w = maxi(4, int(roundf(around / maxi(counted, 1) * D)))
	part.h = maxi(4, int(ceilf(total * D)))
	for i in rings.size():
		part.rows.append(Vector2(rings[i].x, arcs[i] * D))
		for x in seg + 1:
			var k := i * (seg + 1) + x
			part.data.uv[k] = Vector2(part.data.uv[k].x, 1.0 - arcs[i] / total)
	return part


## Hood with the face opening cut out and a brim drooping over it.
static func _hood() -> Part:
	var seg := HOOD_SEG
	var open_face := func(ring: int, x: int) -> bool:
		var u := (x + 0.5) / seg
		return (ring == 3 or ring == 4) and absf(u - 0.5) < FACE_HALF_U
	var part := _loft(HOOD, seg, open_face)
	var g := part.data
	var mid := seg >> 1
	for ring in HOOD.size():
		for x in seg + 1:
			var i := ring * (seg + 1) + x
			var front := maxf(0.0, 1.0 - absf(float(x) / seg - 0.5) / 0.2)
			var dx := absi(x - mid)  # 0 at the middle of the face, 2 at the opening's sides
			var p := g.pos[i]
			if ring == 3:
				p += Vector3(0, -0.018, 0.05) * front  # the brim droops forward over the face
				p.y += [0.032, 0.014, -0.022, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0][dx]  # a pointed arch
			elif ring == 4:
				p.z += 0.022 * front
				if dx == 2:
					p.x *= 1.05
			elif ring == 5:
				p.y += [-0.012, 0.0, 0.022, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0][dx]  # rounded under the chin
			elif ring == HOOD.size() - 1:
				p.y += 0.035 * front  # the cowl rides up a little under the chin
			g.pos[i] = p
	g.compute_normals()
	g.weld_seam(HOOD.size(), seg)
	return part


static func _keys(keys: Array[Vector2], u: float) -> float:
	for i in keys.size() - 1:
		if u <= keys[i + 1].x:
			return lerpf(keys[i].y, keys[i + 1].y, (u - keys[i].x) / maxf(keys[i + 1].x - keys[i].x, 1e-6))
	return keys[keys.size() - 1].y


static func _ring_at(rings: Array[Vector4], p: float) -> Vector4:
	var i := clampi(floori(p), 0, rings.size() - 2)
	return rings[i].lerp(rings[i + 1], clampf(p - i, 0.0, 1.0))


## The fractional ring index where the profile reaches height y.
static func _p_for_y(rings: Array[Vector4], y: float) -> float:
	for i in rings.size() - 1:
		if y <= rings[i].x and y >= rings[i + 1].x:
			return i + (rings[i].x - y) / maxf(rings[i].x - rings[i + 1].x, 1e-6)
	return 0.0 if y > rings[0].x else float(rings.size() - 1)


## Hanging cloth: columns run around the body from angle phi0 to phi1 (0 = front,
## +90 degrees = his left), rows run down the profile `rings` to each column's hem
## height (piecewise-linear keys over u). `open` pulls both side edges apart toward the
## bottom of the profile (a front opening). `folds` = (count, depth, phase): a radial
## ripple that grows toward the hem. UVs keep the body's texel density: u across the
## texture, v by arc length down each column. UV2.x = hang weight: arc length * `hang`.
static func _drape(rings: Array[Vector4], cols: int, rows: int, phi0: float, phi1: float, hem: Array[Vector2],
		open: float, folds: Vector3, hang: float, front_depth: float = 1.0) -> Part:
	var part := Part.new()
	var g := Geo.Data.new()
	var last := float(rings.size() - 1)
	var arcs := PackedFloat32Array()
	var totals := PackedFloat32Array()
	for c in cols + 1:
		var u := float(c) / cols
		var p_hem := _p_for_y(rings, _keys(hem, u))
		var prev := Vector3.ZERO
		var arc := 0.0
		for k in rows + 1:
			var p := p_hem * float(k) / rows
			var ring := _ring_at(rings, p)
			var ts := p / last
			var phi := lerpf(phi0 + open * ts, phi1 - open * ts, u)
			var f := 1.0 + folds.y * sin(u * folds.x * TAU + folds.z) * minf(1.0, ts * 1.5)
			var co := cos(phi)
			var pos := Vector3(ring.y * f * sin(phi), ring.x, ring.w + ring.z * f * co * lerpf(1.0, front_depth, maxf(co, 0.0)))
			if k > 0:
				arc += pos.distance_to(prev)
			prev = pos
			g.add(pos, Vector3.UP, Vector2.ZERO)
			arcs.append(arc)
		totals.append(arc)
	# Texel layout, so a texel is the same size everywhere on the cloth (the cloth
	# spreads toward the hem): down = arc length along each column, across = the
	# distance around the body along each row, measured out from the middle column.
	var n := (cols + 1) * (rows + 1)
	var rel := PackedFloat32Array()
	rel.resize(n)
	var half := 0.0
	var mid_c := cols >> 1
	for k in rows + 1:
		var acc := PackedFloat32Array([0.0])
		for c in range(1, cols + 1):
			var a := g.pos[(c - 1) * (rows + 1) + k]
			var b := g.pos[c * (rows + 1) + k]
			acc.append(acc[c - 1] + Vector2(b.x - a.x, b.z - a.z).length())
		for c in cols + 1:
			var r := acc[c] - acc[mid_c]
			rel[c * (rows + 1) + k] = r
			half = maxf(half, absf(r))
	var longest := 0.0
	for t in totals:
		longest = maxf(longest, t)
	part.w = 2 * int(ceilf(half * D)) + 2
	part.h = int(ceilf(longest * D)) + 2
	part.cols = cols
	part.rws = rows
	part.tx.resize(n)
	part.ty.resize(n)
	for c in cols + 1:
		for k in rows + 1:
			var i := c * (rows + 1) + k
			part.tx[i] = part.w * 0.5 + rel[i] * D
			part.ty[i] = arcs[i] * D
			g.uv[i] = Vector2(part.tx[i] / part.w, 1.0 - part.ty[i] / part.h)
			g.uv2.append(Vector2(arcs[i] * hang, 0.0))
	for c in cols:
		for k in rows:
			var a := c * (rows + 1) + k
			var b := a + 1
			var a1 := a + rows + 1
			g.tri(a, b, a1)
			g.tri(b, a1 + 1, a1)
	g.compute_normals()
	# the hem per texel column, from the bottom row of vertices
	for x in part.w:
		var xc := x + 0.5
		# outside the bottom row (a row above can be wider): the nearest side edge's hem
		var e := (totals[0] if xc < part.w * 0.5 else totals[cols]) * D
		for c in cols:
			var x0 := part.tx[c * (rows + 1) + rows]
			var x1 := part.tx[(c + 1) * (rows + 1) + rows]
			if xc >= minf(x0, x1) and xc <= maxf(x0, x1):
				e = lerpf(totals[c], totals[c + 1], (xc - x0) / (x1 - x0) if absf(x1 - x0) > 1e-4 else 0.0) * D
				break
		part.edge.append(e)
	part.data = g
	return part


## A drape that goes all the way around repeats its first column at the end: share
## the normals there so the seam shows no crease.
static func _weld(g: Geo.Data, cols: int, rows: int) -> void:
	for k in rows + 1:
		var a := k
		var b := cols * (rows + 1) + k
		var n := (g.nrm[a] + g.nrm[b]).normalized()
		g.nrm[a] = n
		g.nrm[b] = n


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


## Small plain buckle: a square frame on the front of the belt.
static func _buckle() -> Geo.Data:
	var y := 1.029
	var ring := _torso_ring(y, 0.029)
	var z := ring.w + ring.z
	var g := Geo.Data.new()
	var w := 0.056
	var h := 0.05
	var bar := 0.011
	g.merge(Geo.box(w, bar, 0.01).transformed(Transform3D(Basis.IDENTITY, Vector3(0, y + (h - bar) / 2.0, z))))
	g.merge(Geo.box(w, bar, 0.01).transformed(Transform3D(Basis.IDENTITY, Vector3(0, y - (h - bar) / 2.0, z))))
	g.merge(Geo.box(bar, h, 0.01).transformed(Transform3D(Basis.IDENTITY, Vector3((w - bar) / 2.0, y, z))))
	g.merge(Geo.box(bar, h, 0.01).transformed(Transform3D(Basis.IDENTITY, Vector3(-(w - bar) / 2.0, y, z))))
	g.merge(Geo.box(0.006, h * 0.8, 0.012).transformed(Transform3D(Basis.IDENTITY, Vector3(0.004, y, z + 0.002))))  # the tongue
	return g


## The neck cord: tied in a knot where the mantle's front edges meet under the chin,
## its two ends hanging down.
static func _knot() -> Geo.Data:
	var at := Vector3(0, 1.535, 0.2)
	var g := Geo.sphere(0.017, 6, 5).transformed(Transform3D(Basis.from_scale(Vector3(1.3, 0.9, 0.8)), at))
	for side: float in [1.0, -1.0]:
		var end := at + Vector3(0.014 * side, -0.06, 0.012)
		var dir := (end - at).normalized()
		var basis := Basis(dir.cross(Vector3.FORWARD).normalized(), dir, Vector3.FORWARD.cross(dir.cross(Vector3.FORWARD)).normalized())
		g.merge(Geo.cylinder(0.0042, 0.0036, at.distance_to(end), 4).transformed(Transform3D(basis.orthonormalized(), (at + end) * 0.5)))
		g.merge(Geo.sphere(0.0065, 5, 4).transformed(Transform3D(Basis.IDENTITY, end)))
	return g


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
