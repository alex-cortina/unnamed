class_name WandererModel
extends RefCounted
## The player's body: a ragged wanderer. A man in a dark hood and a torn burlap cape,
## over a laced leather vest with a strap and belt, a short torn tunic, trousers and
## cuffed boots. Builds the low-poly meshes and the joints the animation drives
## (wizard.gd). He faces +Z; his left side (the fire arm) is +X. Heights in meters.

const WAIST_Y := 1.0                        # the upper body turns and leans about the waist
const HIP := Vector3(0.1, -0.1, 0.0)        # hip joints, from the pelvis (at waist height)
const THIGH_LEN := 0.43
const SHIN_LEN := 0.39
const SHOULDER := Vector3(0.25, 0.46, 0.0)  # shoulder joints, from the waist
const UPPER_ARM_LEN := 0.29                 # fire arm: shoulder to elbow
const FOREARM_LEN := 0.27                   # fire arm: elbow to palm
const SWORD_ARM_LEN := 0.58                 # sword arm (kept straight): shoulder to grip

# Torso (the vest), top to bottom: Vector4(height, half width, half depth, forward offset).
const TORSO: Array[Vector4] = [
	Vector4(1.62, 0.001, 0.001, 0.0),
	Vector4(1.6, 0.055, 0.055, 0.0),
	Vector4(1.53, 0.07, 0.068, 0.0),
	Vector4(1.5, 0.16, 0.1, -0.01),
	Vector4(1.45, 0.235, 0.125, -0.005),
	Vector4(1.37, 0.215, 0.135, 0.0),
	Vector4(1.26, 0.185, 0.13, 0.005),
	Vector4(1.14, 0.162, 0.115, 0.0),
	Vector4(1.03, 0.155, 0.11, 0.0),
	Vector4(0.93, 0.168, 0.12, -0.005),
	Vector4(0.9, 0.001, 0.001, 0.0),
]

# Short tunic skirt, belt to just above the knee.
const TUNIC: Array[Vector4] = [
	Vector4(1.045, 0.172, 0.13, 0.0),
	Vector4(0.96, 0.2, 0.155, 0.0),
	Vector4(0.8, 0.25, 0.2, 0.0),
	Vector4(0.64, 0.285, 0.24, 0.0),
	Vector4(0.51, 0.31, 0.265, 0.0),
]

# Hood over the head, flaring into a cowl on the shoulders; ring 2 is the brim.
const HOOD: Array[Vector4] = [
	Vector4(1.86, 0.012, 0.012, -0.08),
	Vector4(1.82, 0.088, 0.108, -0.045),
	Vector4(1.74, 0.13, 0.152, -0.01),
	Vector4(1.66, 0.138, 0.158, 0.0),
	Vector4(1.58, 0.134, 0.152, 0.0),
	Vector4(1.52, 0.19, 0.16, -0.01),
	Vector4(1.46, 0.27, 0.2, -0.02),
	Vector4(1.36, 0.34, 0.25, -0.025),
]
const HOOD_SEG := 14


class Rig:
	var pelvis: Node3D
	var twist: Node3D
	var hips: Array[Node3D] = []    # left, right
	var knees: Array[Node3D] = []
	var ankles: Array[Node3D] = []
	var left_shoulder: Node3D
	var left_elbow: Node3D
	var left_hand: Node3D
	var right_shoulder: Node3D
	var sword: Node3D
	var cape_mat: ShaderMaterial
	var tunic_mat: ShaderMaterial
	## Set instead of the joints above by a skinned model (variants G, H): an imported,
	## animated skeleton that poses itself from the player's state (only left_hand is
	## set with it). wizard.gd drives one or the other.
	var skinned: WandererSkinned


## Builds the body under `facing` (the node that carries the aim yaw).
static func build(facing: Node3D) -> Rig:
	var cloth := ProcTextures.plain_cloth(3)
	var leather := ProcTextures.leather(23)
	var hood_mat := Mats.lambert(Mats.LIT_CLOTH, 0x211f1e, cloth)
	var void_mat := ShaderMaterial.new()
	void_mat.shader = Mats.VOID
	var vest_mat := Mats.lambert(Mats.LIT_ACTOR, 0x5a3a26, ProcTextures.vest())
	var belt_mat := Mats.lambert(Mats.LIT_ACTOR, 0x553320, leather, Vector2(4, 1))
	var strap_mat := Mats.lambert(Mats.LIT_CLOTH, 0x6a3e26, leather, Vector2(1, 3))
	var buckle_mat := Mats.lambert(Mats.LIT_ACTOR, 0x4e4a44)
	var sleeve_mat := Mats.lambert(Mats.LIT_ACTOR, 0x4a3b2c, cloth)
	var wrap_mat := Mats.lambert(Mats.LIT_ACTOR, 0xa39276, ProcTextures.wraps(), Vector2(1, 2))
	var hand_mat := Mats.lambert(Mats.LIT_ACTOR, 0x6e5646, leather)
	var pants_mat := Mats.lambert(Mats.LIT_ACTOR, 0x47302a, cloth, Vector2(2, 2))
	var boot_mat := Mats.lambert(Mats.LIT_ACTOR, 0x5e3d28, leather, Vector2(2, 2))
	var cuff_mat := Mats.lambert(Mats.LIT_ACTOR, 0xb5a676, ProcTextures.felt(), Vector2(3, 1))

	var rig := Rig.new()
	rig.cape_mat = Mats.lambert(Mats.LIT_CAPE, 0x6c6c4a, ProcTextures.burlap(41, 5, 0.3))
	rig.tunic_mat = Mats.lambert(Mats.LIT_CAPE, 0x5f4d38, ProcTextures.burlap(43, 2, 0.35), Vector2(2, 1))
	rig.pelvis = _joint(facing, Vector3(0, WAIST_Y, 0), EULER_ORDER_YXZ)
	rig.twist = _joint(facing, Vector3(0, WAIST_Y, 0), EULER_ORDER_XYZ)
	var stand := Vector3(0, -WAIST_Y, 0)  # parts authored in standing heights

	# upper body
	var tw := rig.twist
	_add(tw, Geo.loft(TORSO, 12), vest_mat, stand)
	_add(tw, Geo.loft([_torso_ring(1.055, 0.014), _torso_ring(0.995, 0.014)], 14), belt_mat, stand)
	_add(tw, _buckle(), buckle_mat, stand)
	_add(tw, _strap(), strap_mat, stand)
	_add(tw, _hood(), hood_mat, stand)
	_add(tw, _ellipsoid(0.11, Vector3(1.0, 1.25, 0.95)), void_mat, Vector3(0, 1.655, 0.03) + stand, false)
	_add(tw, _cape(), rig.cape_mat, stand)

	# tunic and legs
	_add(rig.pelvis, _tunic(), rig.tunic_mat, stand)
	for side: float in [1.0, -1.0]:
		var hip := _joint(rig.pelvis, Vector3(HIP.x * side, HIP.y, HIP.z), EULER_ORDER_XYZ)
		_add(hip, _limb([Vector4(0.05, 0.001, 0.001, 0), Vector4(0.03, 0.08, 0.085, 0), Vector4(-0.12, 0.086, 0.088, 0.005),
				Vector4(-0.3, 0.07, 0.072, 0), Vector4(-0.44, 0.058, 0.06, 0), Vector4(-0.46, 0.001, 0.001, 0)]), pants_mat)
		var knee := _joint(hip, Vector3(0, -THIGH_LEN, 0), EULER_ORDER_XYZ)
		_add(knee, _ellipsoid(0.06, Vector3.ONE), pants_mat)
		_add(knee, _limb([Vector4(0.02, 0.001, 0.001, 0), Vector4(0.0, 0.058, 0.06, 0), Vector4(-0.08, 0.056, 0.058, 0),
				Vector4(-0.12, 0.001, 0.001, 0)]), pants_mat)
		_add(knee, _limb([Vector4(-0.03, 0.001, 0.001, 0), Vector4(-0.04, 0.074, 0.078, 0), Vector4(-0.06, 0.082, 0.086, 0.003),
				Vector4(-0.16, 0.077, 0.081, 0.003), Vector4(-0.19, 0.063, 0.067, 0), Vector4(-0.2, 0.001, 0.001, 0)]), cuff_mat)
		_add(knee, _limb([Vector4(-0.17, 0.064, 0.068, 0), Vector4(-0.3, 0.059, 0.063, 0), Vector4(-0.39, 0.057, 0.061, 0),
				Vector4(-0.43, 0.001, 0.001, 0)]), boot_mat)
		var ankle := _joint(knee, Vector3(0, -SHIN_LEN, 0), EULER_ORDER_XYZ)
		_add(ankle, _foot(), boot_mat)
		rig.hips.append(hip)
		rig.knees.append(knee)
		rig.ankles.append(ankle)

	# fire arm (his left, +X): upper sleeve, elbow, wrapped forearm with a bracer, open hand.
	# The flame sits just above this hand, so the arm casts no shadow (it would black out the floor).
	rig.left_shoulder = _joint(tw, SHOULDER, EULER_ORDER_YXZ)
	_add(rig.left_shoulder, _ellipsoid(0.086, Vector3(1.0, 0.95, 1.05)), sleeve_mat, Vector3(0.012, -0.01, 0), false)
	_add(rig.left_shoulder, _sleeve(UPPER_ARM_LEN), sleeve_mat, Vector3.ZERO, false)
	rig.left_elbow = _joint(rig.left_shoulder, Vector3(0, -UPPER_ARM_LEN, 0), EULER_ORDER_XYZ)
	_add(rig.left_elbow, _ellipsoid(0.055, Vector3.ONE), sleeve_mat, Vector3.ZERO, false)
	_add(rig.left_elbow, _forearm(FOREARM_LEN), wrap_mat, Vector3.ZERO, false)
	_add(rig.left_elbow, _limb([Vector4(-0.13, 0.052, 0.052, 0), Vector4(-0.15, 0.055, 0.055, 0), Vector4(-0.21, 0.049, 0.049, 0),
			Vector4(-0.23, 0.046, 0.046, 0)]), belt_mat, Vector3.ZERO, false)
	rig.left_hand = _joint(rig.left_elbow, Vector3(0, -FOREARM_LEN, 0), EULER_ORDER_XYZ)
	_add(rig.left_hand, _limb([Vector4(0.035, 0.001, 0.001, 0), Vector4(0.025, 0.036, 0.024, 0), Vector4(-0.02, 0.047, 0.021, 0),
			Vector4(-0.065, 0.043, 0.016, 0.004), Vector4(-0.085, 0.03, 0.012, 0.006), Vector4(-0.095, 0.001, 0.001, 0.006)]), hand_mat, Vector3.ZERO, false)

	# sword arm (his right, -X), kept straight
	rig.right_shoulder = _joint(tw, Vector3(-SHOULDER.x, SHOULDER.y, SHOULDER.z), EULER_ORDER_YXZ)
	_add(rig.right_shoulder, _ellipsoid(0.086, Vector3(1.0, 0.95, 1.05)), sleeve_mat, Vector3(-0.012, -0.01, 0))
	_add(rig.right_shoulder, _sleeve(0.3), sleeve_mat)
	_add(rig.right_shoulder, _ellipsoid(0.055, Vector3.ONE), sleeve_mat, Vector3(0, -0.3, 0))
	_add(rig.right_shoulder, _forearm(0.25), wrap_mat, Vector3(0, -0.3, 0))
	var right_hand := _joint(rig.right_shoulder, Vector3(0, -SWORD_ARM_LEN, 0), EULER_ORDER_XYZ)
	_add(right_hand, _ellipsoid(0.048, Vector3(1.0, 1.15, 1.2)), hand_mat)
	rig.sword = build_sword(right_hand)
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


static func _ellipsoid(radius: float, scale: Vector3) -> Geo.Data:
	return Geo.sphere(radius, 8, 6).transformed(Transform3D(Basis.from_scale(scale), Vector3.ZERO))


static func _limb(rings: Array[Vector4]) -> Geo.Data:
	return Geo.loft(rings, 8)


static func _sleeve(length: float) -> Geo.Data:
	return _limb([Vector4(0.06, 0.001, 0.001, 0), Vector4(0.03, 0.07, 0.07, 0), Vector4(-0.06, 0.068, 0.066, 0),
		Vector4(-length * 0.6, 0.059, 0.057, 0), Vector4(-length, 0.05, 0.05, 0), Vector4(-length - 0.01, 0.001, 0.001, 0)])


static func _forearm(length: float) -> Geo.Data:
	return _limb([Vector4(0.02, 0.001, 0.001, 0), Vector4(0.0, 0.053, 0.053, 0), Vector4(-0.08, 0.055, 0.053, 0),
		Vector4(-length * 0.8, 0.044, 0.042, 0), Vector4(-length + 0.01, 0.039, 0.037, 0), Vector4(-length, 0.001, 0.001, 0)])


## Boot foot below the ankle joint, toe forward: lofted along the foot, then laid down.
static func _foot() -> Geo.Data:
	var g := Geo.loft([
		Vector4(0.2, 0.001, 0.001, 0.058),
		Vector4(0.19, 0.03, 0.022, 0.056),
		Vector4(0.14, 0.05, 0.034, 0.048),
		Vector4(0.05, 0.056, 0.046, 0.04),
		Vector4(-0.03, 0.054, 0.058, 0.03),
		Vector4(-0.075, 0.042, 0.044, 0.032),
		Vector4(-0.085, 0.001, 0.001, 0.032),
	], 8)
	return g.transformed(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))


## The torso ring at a height, grown outward by `grow` (for things worn over the vest).
static func _torso_ring(y: float, grow: float) -> Vector4:
	for i in TORSO.size() - 1:
		var a := TORSO[i]
		var b := TORSO[i + 1]
		if y <= a.x and y >= b.x:
			var ring := a.lerp(b, (a.x - y) / (a.x - b.x))
			return Vector4(y, ring.y + grow, ring.z + grow, ring.w)
	return Vector4(y, grow, grow, 0.0)


static func _torso_point(y: float, phi: float, grow: float) -> Vector3:
	var ring := _torso_ring(y, grow)
	return Vector3(ring.y * sin(phi), y, ring.w + ring.z * cos(phi))


## Belt buckle: a square frame on the front of the belt.
static func _buckle() -> Geo.Data:
	var z := _torso_point(1.025, 0.0, 0.028).z
	var g := Geo.Data.new()
	var w := 0.078
	var h := 0.066
	var bar := 0.015
	g.merge(Geo.box(w, bar, 0.012).transformed(Transform3D(Basis.IDENTITY, Vector3(0, 1.025 + (h - bar) / 2.0, z))))
	g.merge(Geo.box(w, bar, 0.012).transformed(Transform3D(Basis.IDENTITY, Vector3(0, 1.025 - (h - bar) / 2.0, z))))
	g.merge(Geo.box(bar, h, 0.012).transformed(Transform3D(Basis.IDENTITY, Vector3((w - bar) / 2.0, 1.025, z))))
	g.merge(Geo.box(bar, h, 0.012).transformed(Transform3D(Basis.IDENTITY, Vector3(-(w - bar) / 2.0, 1.025, z))))
	return g


## Leather strap from the left shoulder, diagonally across the chest to the right hip.
static func _strap() -> Geo.Data:
	var g := Geo.Data.new()
	var n := 12
	var half_w := 0.028
	for i in n + 1:
		var t := float(i) / n
		var y := lerpf(1.5, 1.04, t)
		var phi := lerpf(0.95, -1.05, t)
		var p := _torso_point(y, phi, 0.012)
		var next := _torso_point(lerpf(1.5, 1.04, t + 0.01), lerpf(0.95, -1.05, t + 0.01), 0.012)
		var ring := _torso_ring(y, 0.012)
		var out := Vector3(sin(phi) / ring.y, 0.0, cos(phi) / ring.z).normalized()
		var side := out.cross(next - p).normalized() * half_w
		g.add(p - side, out, Vector2(0, t))
		g.add(p + side, out, Vector2(1, t))
	for i in n:
		var a := i * 2
		# seen from outside, walking down the strap: a = left, a + 1 = right
		g.tri(a, a + 2, a + 3)
		g.tri(a, a + 3, a + 1)
	return g


## Hood with the face opening cut out and a low brim, flaring into a ragged cowl.
static func _hood() -> Geo.Data:
	var seg := HOOD_SEG
	var open_face := func(ring: int, x: int) -> bool:
		var u := (x + 0.5) / seg
		return (ring == 2 or ring == 3) and absf(u - 0.5) < 0.13
	var g := Geo.loft(HOOD, seg, open_face)
	var r := SeededRng.new(13)
	var cut := PackedFloat64Array()
	for _i in seg:
		cut.append(r.next())
	for ring in HOOD.size():
		for x in seg + 1:
			var i := ring * (seg + 1) + x
			var front := maxf(0.0, 1.0 - absf(float(x) / seg - 0.5) / 0.22)
			var p := g.pos[i]
			if ring == 2:
				p += Vector3(0, -0.02, 0.045) * front  # the brim droops forward over the face
			elif ring == 3:
				p.z += 0.02 * front
			elif ring >= HOOD.size() - 2:
				p.y += 0.05 * front * (ring - HOOD.size() + 3)  # the cowl sits higher on the chest
				if ring == HOOD.size() - 1:
					var k := x % seg
					p.y += (cut[k] - 0.3) * 0.05 + (0.025 if k % 2 == 1 else 0.0)  # torn cowl edge
			g.pos[i] = p
	g.compute_normals()
	g.weld_seam(HOOD.size(), seg)
	return g


## Short tunic skirt: loose folds and a torn hem (plus the texture's torn strips).
## UV2.x is the hang weight for the sway.
static func _tunic() -> Geo.Data:
	var seg := 16
	var g := Geo.loft(TUNIC, seg)
	var r := SeededRng.new(19)
	var fold := PackedFloat64Array()
	var cut := PackedFloat64Array()
	for _i in seg:
		fold.append(r.next())
		cut.append(r.next())
	var top := TUNIC[0].x
	var span := TUNIC[0].x - TUNIC[TUNIC.size() - 1].x
	var last := TUNIC.size() - 1
	for ring in TUNIC.size():
		for x in seg + 1:
			var i := ring * (seg + 1) + x
			var k := x % seg
			var p := g.pos[i]
			var t := (top - p.y) / span
			var f := 1.0 + (fold[k] - 0.5) * 0.2 * t
			p.x *= f
			p.z *= f
			if ring == last:
				p.y += (cut[k] - 0.4) * 0.07 + (0.03 if k % 2 == 1 else 0.0)
			g.pos[i] = p
			g.uv2.append(Vector2(t, 0.0))
	g.compute_normals()
	g.weld_seam(TUNIC.size(), seg)
	return g


## The torn cape: hangs from the shoulders, over the right shoulder onto the chest,
## down the back to the calves, and ends behind the left (fire) shoulder. Columns run
## around the body, rows down; UV2.x is the hang weight for the sway.
static func _cape() -> Geo.Data:
	var cols := 22
	var rows := 10
	var r := SeededRng.new(41)
	var g := Geo.Data.new()
	var phi0 := deg_to_rad(-35.0)
	var phi1 := deg_to_rad(-262.0)
	for c in cols + 1:
		var u := float(c) / cols
		var phi := lerpf(phi0, phi1, u)
		var s := sin(phi)
		var co := cos(phi)
		var back := clampf(-co, 0.0, 1.0)
		var front := clampf(co, 0.0, 1.0)
		var side := absf(s)
		# seam on the shoulders around the neck; it rounds over the shoulders, hangs
		# straight down the back, and the flap over the right shoulder hugs the chest
		var top := Vector3(s * 0.2, 1.54 + 0.02 * side, co * 0.15 - 0.01)
		var hem := lerpf(0.74, 0.34, back) + front * 0.26 - 0.1 * u + (r.next() - 0.5) * 0.14
		if r.next() < 0.45:
			hem += 0.07  # a strip torn shorter
		if c == 0 or c == cols:
			hem += 0.08  # torn edges ride up
		var bulge := 0.04 + 0.13 * back + 0.15 * side * (1.0 - front)
		var wave := r.next() - 0.5
		for k in rows + 1:
			var t := pow(float(k) / rows, 1.3)
			var out := bulge * lerpf(pow(t, 0.8), sqrt(minf(1.0, t / 0.16)), side) + t * 0.05 * wave
			out += sin(u * TAU * 5.5 + 0.5) * 0.045 * t + t * t * 0.06  # vertical folds, flaring hem
			var p := Vector3(top.x + s * out, lerpf(top.y, hem, t), top.z + co * out)
			g.add(p, Vector3.UP, Vector2(u, 1.0 - t))
			g.uv2.append(Vector2(t, 0.0))
	for c in cols:
		for k in rows:
			var a := c * (rows + 1) + k  # column c, row k
			var b := a + rows + 1        # column c + 1 (to the left, seen from outside)
			g.tri(b, b + 1, a + 1)
			g.tri(b, a + 1, a)
	g.compute_normals()
	return g


## The placeholder sword under `hand`: grip at the origin, the blade down local -Y (tip at -0.98),
## the guard and the blade's edges along local X. Also held by the skinned model H (WandererSkinned.add_sword).
static func build_sword(hand: Node3D) -> Node3D:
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
