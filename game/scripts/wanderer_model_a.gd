extends RefCounted
## Wanderer, variant A ("shape-first"): the concept's cloth shapes modeled in geometry.
## A pointed charcoal hood, a jagged shoulder mantle held by a knotted cord, split tunic
## flaps under the belt, two layers of torn trousers ending at bare knees, and one long
## cape that hangs lower on his left. Each cloth piece is draped over the body (see
## _path) and its hem is torn into large teeth in the mesh. Textures are painted pixel
## art (wanderer_tex_a.gd). Same joints, positions and lengths as WandererModel, so
## wizard.gd animates it as is. Picked with the user arg --variant=a.

const Tex := preload("res://scripts/wanderer_tex_a.gd")
const CLOTH_SHADER := preload("res://shaders/wanderer_a_cloth.gdshader")

enum Layer { SKIRT, CAPE, MANTLE, COLLAR, HOOD }

const SHOULDER_BALL := Vector3(0.262, 1.45, 0.0)  # standing heights
const CAPE_FROM := 118.0  # degrees around the body: 0 front, 90 his left, 180 back
const CAPE_TO := 230.0
const CAPE_SPREAD := 7.0  # degrees the cape's left edge widens toward its hem
const SLIT_OPEN := 3.0  # degrees each tunic slit opens at the hem
const MANTLE_MAX_TURN := 0.6  # radians the shoulder cape follows a raised arm, at most

# Hood from the peak down to the chin ring: Vector4(height, half width, half depth, forward offset).
const HOOD_RINGS: Array[Vector4] = [
	Vector4(1.93, 0.002, 0.002, -0.088),
	Vector4(1.89, 0.054, 0.085, -0.052),
	Vector4(1.835, 0.1, 0.13, -0.022),
	Vector4(1.765, 0.128, 0.153, -0.019),
	Vector4(1.705, 0.139, 0.171, -0.009),
	Vector4(1.645, 0.143, 0.178, -0.012),
	Vector4(1.595, 0.145, 0.181, -0.019),
]
const HOOD_COLS := 24
const COWL_ROWS := 3

static var _paths: Dictionary[int, PackedVector2Array] = {}
## With a clean hood: the two lower front corners of the hood (standing heights, his
## right then his left), where its drawstrings come out (see wanderer_model_e.gd).
static var hood_corners: Array[Vector3] = []


## A grid of vertices, row-major: rows run down, columns around the body in the
## direction Geo.loft uses (back -> his right -> front -> his left), so faces point out.
class Sheet:
	var cols: int
	var rows: int
	var closed := false
	var pos := PackedVector3Array()
	var hang := PackedFloat32Array()   # 0 at the seam, 1 at the hem (sway weight)
	var weight := PackedColorArray()   # bone a, bone b, leg push (see wanderer_a_cloth.gdshader)
	var skip := Callable()             # (row, column) -> bool: quads left out
	var straight_cols := false         # UV columns stay straight down (see _part)
	var torn_row := -1                 # the row of hem teeth: laid out under the row above it

	func _init(column_count: int, row_count: int) -> void:
		cols = column_count
		rows = row_count

	func at(c: int, r: int) -> Vector3:
		return pos[r * (cols + 1) + c]


class Part:
	var data: Geo.Data
	var grid: Tex.Grid
	var weight := PackedColorArray()


## Each frame, after wizard.gd has posed the joints: lets the shoulder layers follow
## the shoulders and the tunic flaps follow the thighs, passes the cape's sway on to
## the shoulder layers, and tells the cape where the legs are so it stays outside them.
class ClothDriver extends Node:
	var rig: WandererModel.Rig
	var shoulder_mats: Array[ShaderMaterial] = []
	var cape_mesh: MeshInstance3D

	func _process(_delta: float) -> void:
		if rig == null or cape_mesh == null:
			return  # a dash afterimage's copy
		rig.tunic_mat.set_shader_parameter("bone_a", rig.hips[0].basis)
		rig.tunic_mat.set_shader_parameter("bone_b", rig.hips[1].basis)
		var sway: Variant = rig.cape_mat.get_shader_parameter("sway")
		var ripple: Variant = rig.cape_mat.get_shader_parameter("ripple")
		for m in shoulder_mats:
			m.set_shader_parameter("bone_a", _limited(rig.left_shoulder.basis))
			m.set_shader_parameter("bone_b", _limited(rig.right_shoulder.basis))
			if sway is Vector3:
				var s: Vector3 = sway
				m.set_shader_parameter("sway", s * 0.3)
			if ripple is float:
				var r: float = ripple
				m.set_shader_parameter("ripple", r * 0.4)
		var inv := cape_mesh.global_transform.affine_inverse()
		var names: Array[String] = ["leg_a", "leg_b"]
		for i in 2:
			rig.cape_mat.set_shader_parameter(names[i] + "0", inv * rig.hips[i].global_position)
			rig.cape_mat.set_shader_parameter(names[i] + "1", inv * rig.knees[i].global_position)
			rig.cape_mat.set_shader_parameter(names[i] + "2", inv * rig.ankles[i].global_position)
		rig.cape_mat.set_shader_parameter("push_legs", true)

	## A shoulder's turn, capped: cloth lying on the shoulder lifts with a raised arm only
	## so far (the arm slides out from under it), so it never turns into a stiff wing.
	static func _limited(b: Basis) -> Basis:
		var q := b.get_rotation_quaternion()
		var angle := q.get_angle()
		if angle <= MANTLE_MAX_TURN:
			return Basis(q)
		return Basis(Quaternion.IDENTITY.slerp(q, MANTLE_MAX_TURN / angle))


## What a set of capes hands back to the body: the long cape's material (wizard.gd sways
## it) and mesh (ClothDriver keeps it off the legs), and the materials of the layers on
## the shoulders (ClothDriver turns them with the shoulders).
class Capes:
	var cape_mat: ShaderMaterial
	var cape_mesh: MeshInstance3D
	var shoulder_mats: Array[ShaderMaterial] = []


## Builds the body under `facing` (the node that carries the aim yaw). `capes`, when
## given, builds other capes in place of A's own: (twist: Node3D, stand: Vector3) -> Capes,
## the cord that ties them included (see wanderer_model_d.gd and wanderer_model_e.gd).
## `clean_hood` tucks the hood's lower edge in (see _build_hood).
static func build(facing: Node3D, capes: Callable = Callable(), clean_hood: bool = false) -> WandererModel.Rig:
	var rig := WandererModel.Rig.new()
	rig.pelvis = _joint(facing, Vector3(0, WandererModel.WAIST_Y, 0), EULER_ORDER_YXZ)
	rig.twist = _joint(facing, Vector3(0, WandererModel.WAIST_Y, 0), EULER_ORDER_XYZ)
	var stand := Vector3(0, -WandererModel.WAIST_Y, 0)  # parts authored in standing heights
	var tw := rig.twist

	# ----- upper body -----
	_build_vest(tw, stand)
	_build_belt(tw, stand)
	_build_hood(tw, stand, clean_hood)
	var cloth: Capes = null
	if capes.is_valid():
		var built: Object = capes.call(tw, stand)
		if built is Capes:
			cloth = built as Capes
		else:
			push_error("wanderer_model_a.gd: the capes builder must return a Capes")
	if cloth == null:
		cloth = _build_capes(tw, stand)
	rig.cape_mat = cloth.cape_mat
	var shoulder_mats := cloth.shoulder_mats
	for m in shoulder_mats:
		m.set_shader_parameter("pivot_a", WandererModel.SHOULDER + Vector3(0, WandererModel.WAIST_Y, 0))
		m.set_shader_parameter("pivot_b", Vector3(-WandererModel.SHOULDER.x, WandererModel.SHOULDER.y + WandererModel.WAIST_Y, 0))

	# ----- tunic flaps and legs -----
	var skirt := _skirt_sheet()
	var skirt_part := _part(skirt.sheet)
	var skirt_edges := _hem_and_sides(skirt_part.grid, false)
	for i in skirt.slits.size():
		var q := skirt.slits[i]
		skirt_edges.append(skirt_part.grid.col_line(q, skirt.slit_rows[i], skirt_part.grid.rows))
		skirt_edges.append(skirt_part.grid.col_line(q + 1, skirt.slit_rows[i], skirt_part.grid.rows))
	rig.tunic_mat = _cloth_mat(Tex.cloth(skirt_part.grid, Tex.CLOTH, skirt.folds, 3.0, skirt_edges, 0.6, 1.0))
	rig.tunic_mat.set_shader_parameter("pivot_a", Vector3(WandererModel.HIP.x, WandererModel.WAIST_Y + WandererModel.HIP.y, 0))
	rig.tunic_mat.set_shader_parameter("pivot_b", Vector3(-WandererModel.HIP.x, WandererModel.WAIST_Y + WandererModel.HIP.y, 0))
	_add(rig.pelvis, skirt_part, rig.tunic_mat, stand)

	for side: float in [1.0, -1.0]:
		var hip := _joint(rig.pelvis, Vector3(WandererModel.HIP.x * side, WandererModel.HIP.y, WandererModel.HIP.z), EULER_ORDER_XYZ)
		_build_trousers(hip, side)
		var knee := _joint(hip, Vector3(0, -WandererModel.THIGH_LEN, 0), EULER_ORDER_XYZ)
		_build_shin(knee)
		var ankle := _joint(knee, Vector3(0, -WandererModel.SHIN_LEN, 0), EULER_ORDER_XYZ)
		_build_foot(ankle)
		rig.hips.append(hip)
		rig.knees.append(knee)
		rig.ankles.append(ankle)

	# ----- fire arm (his left, +X): wrapped arm and an open hand under the flame -----
	# The flame sits just above this hand, so the arm casts no shadow (it would black out the floor).
	rig.left_shoulder = _joint(tw, WandererModel.SHOULDER, EULER_ORDER_YXZ)
	_build_upper_arm(rig.left_shoulder, 1.0, WandererModel.UPPER_ARM_LEN, false)
	rig.left_elbow = _joint(rig.left_shoulder, Vector3(0, -WandererModel.UPPER_ARM_LEN, 0), EULER_ORDER_XYZ)
	_build_forearm(rig.left_elbow, WandererModel.FOREARM_LEN, false)
	rig.left_hand = _joint(rig.left_elbow, Vector3(0, -WandererModel.FOREARM_LEN, 0), EULER_ORDER_XYZ)
	_build_open_hand(rig.left_hand)

	# ----- sword arm (his right, -X), kept straight -----
	rig.right_shoulder = _joint(tw, Vector3(-WandererModel.SHOULDER.x, WandererModel.SHOULDER.y, WandererModel.SHOULDER.z), EULER_ORDER_YXZ)
	_build_upper_arm(rig.right_shoulder, -1.0, 0.3, true)
	var elbow := Node3D.new()
	elbow.position = Vector3(0, -0.3, 0)
	rig.right_shoulder.add_child(elbow)
	_build_forearm(elbow, 0.25, true)
	var right_hand := _joint(rig.right_shoulder, Vector3(0, -WandererModel.SWORD_ARM_LEN, 0), EULER_ORDER_XYZ)
	var fist := _part(_tube(_ball_rings(0.048, Vector3(1.0, 1.15, 1.2), 5), 10))
	_add(right_hand, fist, Mats.lambert(Mats.LIT_ACTOR, 0xffffff, Tex.skin(fist.grid, [])))
	rig.sword = _sword(right_hand)

	var driver := ClothDriver.new()
	driver.rig = rig
	driver.shoulder_mats = shoulder_mats
	driver.cape_mesh = cloth.cape_mesh
	facing.add_child(driver)
	return rig


# =====================================================================
# Parts
# =====================================================================

## A's own capes: the cord at the throat, the long cape, and the shoulder cape in two
## layers (the mantle and the short collar over it).
static func _build_capes(tw: Node3D, stand: Vector3) -> Capes:
	var out := Capes.new()
	_build_cord(tw, stand)

	var cape := _cape_sheet()
	var cape_part := _part(cape.sheet)
	out.cape_mat = _cloth_mat(Tex.cloth(cape_part.grid, Tex.GREEN, cape.folds, 4.0, _hem_and_sides(cape_part.grid), 2.5, 1.0))
	out.cape_mesh = _add(tw, cape_part, out.cape_mat, stand)

	var mantle := _mantle_sheet()
	var mantle_part := _part(mantle.sheet)
	var mantle_mat := _cloth_mat(Tex.cloth(mantle_part.grid, Tex.GREEN, mantle.folds, 2.5, _hem_and_sides(mantle_part.grid), 0.8, 1.0))
	_add(tw, mantle_part, mantle_mat, stand)
	var collar := _collar_sheet()
	var collar_part := _part(collar.sheet)
	var collar_mat := _cloth_mat(Tex.cloth(collar_part.grid, Tex.GREEN, collar.folds, 1.5, _hem_and_sides(collar_part.grid), 0.6, 0.0))
	_add(tw, collar_part, collar_mat, stand)
	out.shoulder_mats = [mantle_mat, collar_mat]
	return out

static func _build_vest(parent: Node3D, stand: Vector3) -> void:
	var rings := WandererModel.TORSO
	var part := _part(_tube(rings, 24))
	var g := part.grid
	var mid := g.cols >> 1
	var front_x := floori(g.at(mid, 0).x)
	var y_at := func(height: float) -> int:
		for r in rings.size() - 1:
			if height <= rings[r].x and height >= rings[r + 1].x:
				var f := (rings[r].x - height) / (rings[r].x - rings[r + 1].x)
				return floori(lerpf(g.at(mid, r).y, g.at(mid, r + 1).y, f))
		return 0
	_add(parent, part, Mats.lambert(Mats.LIT_ACTOR, 0xffffff, Tex.vest(g, front_x, y_at)), stand)


static func _build_belt(parent: Node3D, stand: Vector3) -> void:
	var rings: Array[Vector4] = [
		_torso_ring(1.068, 0.004), _torso_ring(1.062, 0.016), _torso_ring(1.0, 0.016), _torso_ring(0.994, 0.004),
	]
	var part := _part(_tube(rings, 24))
	var front_x := floori(part.grid.at(part.grid.cols >> 1, 0).x)
	_add(parent, part, Mats.lambert(Mats.LIT_ACTOR, 0xffffff, Tex.belt(part.grid, front_x)), stand)
	# small plain iron buckle, the strap's tip through it
	var ring := _torso_ring(1.031, 0.016)
	var z := ring.w + ring.z + 0.005
	var g := Geo.Data.new()
	var bw := 0.054
	var bh := 0.05
	var bar := 0.01
	g.merge(Geo.box(bw, bar, 0.01).transformed(Transform3D(Basis.IDENTITY, Vector3(0, 1.031 + (bh - bar) / 2.0, z))))
	g.merge(Geo.box(bw, bar, 0.01).transformed(Transform3D(Basis.IDENTITY, Vector3(0, 1.031 - (bh - bar) / 2.0, z))))
	g.merge(Geo.box(bar, bh, 0.01).transformed(Transform3D(Basis.IDENTITY, Vector3((bw - bar) / 2.0, 1.031, z))))
	g.merge(Geo.box(bar, bh, 0.01).transformed(Transform3D(Basis.IDENTITY, Vector3(-(bw - bar) / 2.0, 1.031, z))))
	g.merge(Geo.box(0.006, bh - bar, 0.012).transformed(Transform3D(Basis.IDENTITY, Vector3(-0.004, 1.031, z + 0.002))))
	var buckle := Mats.mesh(g, Mats.lambert(Mats.LIT_ACTOR, 0x44413c), true)
	buckle.position = stand
	parent.add_child(buckle)
	var tip := Mats.mesh(Geo.box(0.05, 0.046, 0.008).transformed(Transform3D(Basis(Vector3.UP, -0.18), Vector3(0.05, 1.031, z - 0.006))),
		Mats.lambert(Mats.LIT_ACTOR, 0x4c3626), true)
	tip.position = stand
	parent.add_child(tip)


## `clean`: the hood's lower edge tucks down and in under the shoulder cape, instead of
## flaring out over A's own mantle (used with other capes, where the flare shows as a ring).
static func _build_hood(parent: Node3D, stand: Vector3, clean: bool = false) -> void:
	var cols := HOOD_COLS
	var last := HOOD_RINGS.size() - 1
	var last_row := PackedVector3Array()
	hood_corners.clear()
	var sh := Sheet.new(cols, last + COWL_ROWS)
	sh.closed = true
	var folds := PackedFloat32Array()
	for c in cols + 1:
		folds.append(sin((PI + TAU * c / cols) * 5.0 + 0.7))
	for k in last + COWL_ROWS + 1:
		for c in cols + 1:
			var ph := PI + TAU * c / cols
			var front := maxf(0.0, 1.0 - absf(angle_difference(ph, 0.0)) / 0.95)
			var edge := maxf(0.0, 1.0 - absf(absf(angle_difference(ph, 0.0)) - PI / 4.0) / 0.4)
			var p: Vector3
			if k <= last:
				var rg := HOOD_RINGS[k]
				var r := _hood_r(ph, k)
				p = Vector3(r * sin(ph), rg.x, r * cos(ph))
				if k == 1:
					p.z += 0.045 * front
				elif k == 2:
					p.z += 0.056 * front
				var in_open := c >= 9 and c <= 15 and k >= 3 and (k == 3 or k == last or c == 9 or c == 15)
				if in_open:
					# the face opening's edge lies on one plane, leaning back a little at the
					# top, so the hood's front reads as one smooth curve from the side; the
					# brim makes a pointed arch, the front edges meet low at the throat
					p.z = 0.168 + 0.33 * (p.y - 1.68)
					if k == 3:
						p.y += 0.024 * front - 0.018 * edge
					elif k == last:
						p.y -= 0.035 * front
				elif k >= 3 and (c == 8 or c == 16):
					p.z += 0.02
				if k == last:
					last_row.append(p)
			elif clean:
				# sides and back tuck down and in under the shoulder cape; the front hangs
				# straight down over the chest to just above the knot
				var t := float(k - last) / COWL_ROWS
				var base := last_row[c]
				var hang := maxf(0.0, 1.0 - absf(angle_difference(ph, 0.0)) / 0.9)
				var shrink := 0.08 * t * (1.0 - hang)
				p = Vector3(base.x * (1.0 - shrink), base.y - 0.06 * t - 0.02 * t * hang, base.z * (1.0 - shrink) + 0.012 * t * hang)
				if k == last + COWL_ROWS and (c == 9 or c == 15):
					hood_corners.append(p)
			else:
				var t := float(k - last) / COWL_ROWS
				var cowl := 0.035 + 0.05 * (1.0 - cos(ph)) * 0.5 + 0.01 * absf(sin(ph))
				var q := _along(_path(ph, Layer.HOOD), cowl * t)
				var r := q.x + folds[c] * 0.012 * t
				p = Vector3(r * sin(ph), q.y, r * cos(ph))
				if k == last + 1:
					p.z += 0.01 * edge
			sh.pos.append(p)
			sh.hang.append(0.0)
	# face opening: 90 degrees wide, from the brim to the chin
	sh.skip = func(k: int, c: int) -> bool: return k >= 3 and k < last and c >= 9 and c <= 14
	var part := _part(sh)
	var g := part.grid
	var rim: Array[PackedVector2Array] = [g.row_line(3, 9, 15), g.row_line(last, 9, 15), g.col_line(9, 3, last), g.col_line(15, 3, last)]
	_add(parent, part, Mats.lambert(Mats.LIT_CLOTH, 0xffffff, Tex.hood(g, folds, last, rim)), stand)
	var void_mat := ShaderMaterial.new()
	void_mat.shader = Mats.VOID
	var face := Mats.mesh(_ellipsoid(0.11, Vector3(1.0, 1.25, 0.95)), void_mat, false)
	face.position = Vector3(0, 1.675, 0.012) + stand
	parent.add_child(face)


## The rough cord knotted at the throat: it ties the mantle's two front edges together.
static func _build_cord(parent: Node3D, stand: Vector3) -> void:
	var knot_y := 1.51
	var front := _along(_path(0.0, Layer.COLLAR), _arc_to_y(_path(0.0, Layer.COLLAR), knot_y))
	var knot := Vector3(0, knot_y, front.x + 0.012)
	var cord_mat: ShaderMaterial = null
	for side: float in [1.0, -1.0]:
		# around the neck, into the hood
		var pts := PackedVector3Array([knot])
		for i in 4:
			var ph := deg_to_rad(side * (7.0 + 9.0 * i))
			var path := _path(ph, Layer.COLLAR)
			var q := _along(path, _arc_to_y(path, knot_y + 0.012 * (i + 1)))
			pts.append(Vector3((q.x + 0.008) * sin(ph), q.y, (q.x + 0.008) * cos(ph)))
		var loop := _part(_tube_path(pts, 0.0065, 5))
		# the two loose ends hanging from the knot
		var ends := _part(_tube_path(PackedVector3Array([
			knot + Vector3(side * 0.006, -0.004, 0.004),
			knot + Vector3(side * 0.014, -0.03, 0.009),
			knot + Vector3(side * 0.022, -0.062, 0.008),
			knot + Vector3(side * 0.024, -0.075, 0.005),
		]), 0.0055, 5))
		if cord_mat == null:
			cord_mat = Mats.lambert(Mats.LIT_CLOTH, 0xffffff, Tex.cord(loop.grid))
		_add(parent, loop, cord_mat, stand)
		_add(parent, ends, cord_mat, stand)
	var ball := _part(_tube(_ball_rings(0.017, Vector3(1.35, 1.0, 0.8), 5), 8))
	_add(parent, ball, cord_mat, stand + knot)


class Cloth:
	var sheet: Sheet
	var folds := PackedFloat32Array()
	var slits: Array[int] = []
	var slit_rows: Array[int] = []


## The long cape: from the neck, under the mantle, down the back. Hangs lower on his
## left (to the ankle) than on his right (to the knee), with long torn tails.
static func _cape_sheet() -> Cloth:
	var cols := 30
	var rows := 14
	var out := Cloth.new()
	var rng := SeededRng.new(52)
	var teeth := _teeth(cols, 0.17, rng, 2, 4)
	for c in cols + 1:
		var u := float(c) / cols
		teeth[c] *= 1.0 - 0.55 * u
		out.folds.append(sin(u * TAU * 4.0 + 0.6))
	# the left edge (column 0) widens toward the hem, behind his left leg; the right edge
	# stays behind his right thigh, so from the front the cape shows only on his left
	var phi_at := func(c: int, t: float) -> float:
		var u := float(c) / cols
		return deg_to_rad(lerpf(CAPE_FROM - CAPE_SPREAD * t * (1.0 - u), CAPE_TO, u))
	var hem_y := func(ph: float) -> float:
		var u := clampf((rad_to_deg(ph) - CAPE_FROM) / (CAPE_TO - CAPE_FROM), 0.0, 1.0)
		return 0.22 + 0.42 * pow(u, 1.25)
	out.sheet = _drape(Layer.CAPE, cols, rows, phi_at, hem_y, teeth, out.folds, 0.05)
	for p in out.sheet.pos:
		out.sheet.weight.append(Color(0.0, 0.0, _ramp(0.95, 0.72, p.y), 1.0))
	return out


## The shoulder mantle: tied at the throat, open down the chest, draped over the
## shoulders and upper arms and the top of the cape, torn into large points.
static func _mantle_sheet() -> Cloth:
	var cols := 56
	var rows := 7
	var out := Cloth.new()
	var rng := SeededRng.new(31)
	var teeth := _teeth(cols, 0.12, rng, 2, 4)
	for c in cols + 1:
		var ph := deg_to_rad(lerpf(6.0, 354.0, float(c) / cols))
		teeth[c] *= 1.0 + 1.1 * maxf(0.0, -cos(ph))
		out.folds.append(sin(float(c) / cols * TAU * 7.0 + 0.3))
	# the front edges spread apart toward the hem; only the columns near them turn,
	# so the folds over the shoulders and back still hang straight down
	var phi_at := func(c: int, t: float) -> float:
		var u := float(c) / cols
		var shift := 28.0 * t * (maxf(0.0, 1.0 - u / 0.22) - maxf(0.0, 1.0 - (1.0 - u) / 0.22))
		return deg_to_rad(6.0 + 348.0 * u + shift)
	# longest in front, where its points hang down beside the vest
	var hem_y := func(ph: float) -> float: return 1.19 - 0.06 * pow(maxf(cos(ph), 0.0), 0.8)
	out.sheet = _drape(Layer.MANTLE, cols, rows, phi_at, hem_y, teeth, out.folds, 0.026)
	for p in out.sheet.pos:
		var w := _ramp(0.16, 0.33, absf(p.x)) * _ramp(1.56, 1.38, p.y) * 0.75
		out.sheet.weight.append(Color(w if p.x > 0.0 else 0.0, w if p.x < 0.0 else 0.0, 0.0, 1.0))
	var hang := out.sheet.hang
	for i in hang.size():
		hang[i] *= 0.6
	out.sheet.hang = hang
	return out


## The short upper layer of the shoulder cape: tied at the throat by the cord, over the
## mantle, torn into points just below the shoulders; behind, it is only a band under
## the hood.
static func _collar_sheet() -> Cloth:
	var cols := 44
	var rows := 5
	var out := Cloth.new()
	var rng := SeededRng.new(64)
	var teeth := _teeth(cols, 0.09, rng, 2, 3)
	for c in cols + 1:
		out.folds.append(sin(float(c) / cols * TAU * 5.0 + 1.1))
		teeth[c] *= 1.0 - 0.85 * maxf(0.0, -cos(deg_to_rad(8.0 + 344.0 * c / cols)))
	var phi_at := func(c: int, t: float) -> float:
		var u := float(c) / cols
		var shift := 24.0 * t * (maxf(0.0, 1.0 - u / 0.25) - maxf(0.0, 1.0 - (1.0 - u) / 0.25))
		return deg_to_rad(8.0 + 344.0 * u + shift)
	var hem_y := func(ph: float) -> float: return 1.43 + 0.035 * maxf(cos(ph), 0.0) + 0.1 * pow(maxf(-cos(ph), 0.0), 1.5)
	out.sheet = _drape(Layer.COLLAR, cols, rows, phi_at, hem_y, teeth, out.folds, 0.012)
	for p in out.sheet.pos:
		var w := _ramp(0.16, 0.33, absf(p.x)) * _ramp(1.56, 1.4, p.y) * 0.65
		out.sheet.weight.append(Color(w if p.x > 0.0 else 0.0, w if p.x < 0.0 else 0.0, 0.0, 1.0))
	var hang := out.sheet.hang
	for i in hang.size():
		hang[i] *= 0.4
	out.sheet.hang = hang
	return out


## The tunic under the belt: four flaps split at the front, back and sides, ending at
## mid-thigh. The flaps follow the thighs in part (weights to the hip joints).
static func _skirt_sheet() -> Cloth:
	var cols := 64
	var rows := 7
	var out := Cloth.new()
	var rng := SeededRng.new(77)
	var teeth := _teeth(cols, 0.1, rng, 3, 4)
	# quads at his right side, front right, front, front left, left side, back
	out.slits = [15, 22, 31, 40, 47, 63]
	var slit_top: Array[float] = [0.83, 0.8, 0.87, 0.8, 0.83, 0.85]
	for q in out.slits:
		teeth[q] = 0.0
		teeth[q + 1] = 0.0
	teeth[cols] = teeth[0]
	for c in cols + 1:
		out.folds.append(sin((PI + TAU * (c + 0.5) / cols) * 8.0 + 0.5))
	var phi_at := func(c: int, _t: float) -> float: return PI + TAU * (c + 0.5) / cols
	var hem_y := func(ph: float) -> float:
		var d := rad_to_deg(ph)
		var y := 0.675 + 0.015 * cos(ph)
		# each flap hangs to its own length, so they read as separate pieces
		var flap_edges: Array[float] = [270.0, 310.0, 360.0, 410.0, 450.0]
		var flap_len: Array[float] = [0.0, 0.035, -0.015, 0.0, 0.04, -0.012]
		var f := flap_edges.size()
		for i in flap_edges.size():
			if d < flap_edges[i]:
				f = i
				break
		y += flap_len[0 if d > 540.0 else f]  # past the back slit: the first flap again
		for slit: float in [270.0, 310.0, 360.0, 410.0, 450.0, 540.0]:
			var near := maxf(0.0, 1.0 - absf(d - slit) / 16.0)
			y += (0.075 if slit == 360.0 else 0.045) * near * near  # the flap corners, cut back at the slit
		return y
	var sh := _drape(Layer.SKIRT, cols, rows, phi_at, hem_y, teeth, out.folds, 0.014)
	sh.closed = true
	var layered := PackedVector3Array()
	for i in sh.pos.size():
		var c := i % (cols + 1)
		var p := sh.pos[i]
		if c > 22 and c <= 40:
			var k := 1.0 + 0.06 * sh.hang[i]  # the front flaps lie over the side flaps
			p = Vector3(p.x * k, p.y, p.z * k)
		layered.append(p)
	sh.pos = layered
	for p in sh.pos:
		var w := _ramp(1.0, 0.64, p.y) * 0.85
		var left := _ramp(-0.012, 0.012, p.x)
		sh.weight.append(Color(w * left, w * (1.0 - left), 0.0, 1.0))
	var slits := out.slits
	for i in slits.size():
		var r0 := rows
		for k in rows:
			if sh.at(slits[i], k).y < slit_top[i]:
				r0 = k
				break
		out.slit_rows.append(r0)
	# the flaps part a little at each slit, more toward the hem, so each hangs on its own
	var parted := sh.pos
	for i in slits.size():
		var r0 := out.slit_rows[i]
		for k in range(r0 + 1, rows + 1):
			var a := deg_to_rad(SLIT_OPEN) * float(k - r0) / float(rows - r0)
			for side: int in [0, 1]:
				var c := (slits[i] + side) % cols
				var j := k * (cols + 1) + c
				parted[j] = Basis(Vector3.UP, -a if side == 0 else a) * parted[j]
	sh.pos = parted
	var slit_rows := out.slit_rows
	sh.skip = func(k: int, c: int) -> bool:
		var i := slits.find(c)
		return i >= 0 and k >= slit_rows[i]
	out.sheet = sh
	return out


## Two layers of torn trousers on the thigh: a short outer layer and the leg itself,
## worn through at the front so the knee shows.
static func _build_trousers(hip: Node3D, side: float) -> void:
	var cols := 16
	var rng := SeededRng.new(90 if side > 0.0 else 91)
	var folds := PackedFloat32Array()
	for c in cols + 1:
		folds.append(sin((PI + TAU * c / cols) * 3.0 + 1.0 + side))
	var outer_teeth := _teeth(cols, 0.07, rng, 2, 3)
	outer_teeth[cols] = outer_teeth[0]
	var outer_rings: Array[Vector4] = [
		Vector4(0.07, 0.07, 0.07, 0.0), Vector4(0.0, 0.094, 0.096, 0.0), Vector4(-0.1, 0.1, 0.102, 0.0),
		Vector4(-0.2, 0.1, 0.102, 0.0), Vector4(-0.285, 0.098, 0.1, 0.0),
	]
	var outer := _part(_tube(outer_rings, cols, outer_teeth, folds, 0.06))
	var edges: Array[PackedVector2Array] = [outer.grid.row_line(outer.grid.rows, 0, cols)]
	_add(hip, outer, Mats.lambert(Mats.LIT_CLOTH, 0xffffff, Tex.cloth(outer.grid, Tex.PANTS, folds, 1.0, edges, 0.0)))
	var inner_teeth := _teeth(cols, 0.045, rng, 2, 3)
	for c in cols + 1:
		var ph := PI + TAU * c / cols
		inner_teeth[c] += 0.05 * (1.0 - cos(ph)) * 0.5  # longer behind the knee
	inner_teeth[cols] = inner_teeth[0]
	var inner_rings: Array[Vector4] = [
		Vector4(-0.17, 0.088, 0.09, 0.0), Vector4(-0.28, 0.084, 0.087, 0.0), Vector4(-0.385, 0.078, 0.082, 0.004),
	]
	var inner := _part(_tube(inner_rings, cols, inner_teeth, folds, 0.05))
	var inner_edges: Array[PackedVector2Array] = [inner.grid.row_line(inner.grid.rows, 0, cols)]
	_add(hip, inner, Mats.lambert(Mats.LIT_CLOTH, 0xffffff, Tex.cloth(inner.grid, Tex.PANTS, folds, 0.0, inner_edges, 0.9)))


static func _build_shin(knee: Node3D) -> void:
	var cap := _part(_tube(_ball_rings(0.056, Vector3(1.0, 1.1, 0.95), 5), 10))
	_add(knee, cap, Mats.lambert(Mats.LIT_ACTOR, 0xffffff, Tex.skin(cap.grid, [])), Vector3(0, 0.0, 0.012))
	var rings: Array[Vector4] = [
		Vector4(-0.012, 0.05, 0.052, 0.0), Vector4(-0.05, 0.054, 0.057, 0.0), Vector4(-0.14, 0.055, 0.058, 0.0),
		Vector4(-0.24, 0.049, 0.052, 0.0), Vector4(-0.33, 0.043, 0.045, 0.0), Vector4(-0.4, 0.041, 0.043, 0.0),
	]
	var shin := _part(_tube(rings, 12))
	_add(knee, shin, Mats.lambert(Mats.LIT_ACTOR, 0xffffff, Tex.wraps(shin.grid, false)))


## Ankle wrap and the wrapped foot (bare toes and heel), laid down toe forward.
static func _build_foot(ankle: Node3D) -> void:
	var ring: Array[Vector4] = [Vector4(0.035, 0.04, 0.042, 0.0), Vector4(-0.01, 0.045, 0.048, 0.0), Vector4(-0.045, 0.047, 0.05, -0.004)]
	var ankle_wrap := _part(_tube(ring, 12))
	_add(ankle, ankle_wrap, Mats.lambert(Mats.LIT_ACTOR, 0xffffff, Tex.wraps(ankle_wrap.grid, false)))
	# shape taken from model B's foot: slimmer and flatter, low to the ground
	var rings: Array[Vector4] = [
		Vector4(0.2, 0.001, 0.001, 0.062),
		Vector4(0.192, 0.03, 0.012, 0.062),
		Vector4(0.15, 0.046, 0.019, 0.058),
		Vector4(0.08, 0.05, 0.028, 0.05),
		Vector4(0.01, 0.046, 0.04, 0.036),
		Vector4(-0.05, 0.04, 0.04, 0.034),
		Vector4(-0.072, 0.001, 0.001, 0.034),
	]
	var sh := _tube(rings, 12)
	var down := Basis(Vector3.RIGHT, PI / 2.0)
	var laid := PackedVector3Array()
	for p in sh.pos:
		laid.append(down * p)
	sh.pos = laid
	var part := _part(sh)
	_add(ankle, part, Mats.lambert(Mats.LIT_ACTOR, 0xffffff, Tex.foot(part.grid, 2.3, 4.75)))


static func _build_upper_arm(shoulder: Node3D, side: float, length: float, shadow: bool) -> void:
	var ball := _part(_tube(_ball_rings(0.086, Vector3(1.0, 0.95, 1.05), 5), 10))
	_add(shoulder, ball, Mats.lambert(Mats.LIT_ACTOR, 0xffffff, Tex.wraps(ball.grid, false)), Vector3(0.012 * side, -0.01, 0), shadow)
	var rings: Array[Vector4] = [
		Vector4(0.05, 0.001, 0.001, 0.0), Vector4(0.03, 0.064, 0.064, 0.0), Vector4(-0.06, 0.064, 0.062, 0.0),
		Vector4(-length * 0.6, 0.057, 0.055, 0.0), Vector4(-length, 0.05, 0.05, 0.0), Vector4(-length - 0.01, 0.001, 0.001, 0.0),
	]
	var arm := _part(_tube(rings, 10))
	_add(shoulder, arm, Mats.lambert(Mats.LIT_ACTOR, 0xffffff, Tex.wraps(arm.grid, false)), Vector3.ZERO, shadow)


static func _build_forearm(elbow: Node3D, length: float, shadow: bool) -> void:
	var ball := _part(_tube(_ball_rings(0.052, Vector3.ONE, 5), 10))
	_add(elbow, ball, Mats.lambert(Mats.LIT_ACTOR, 0xffffff, Tex.wraps(ball.grid, false)), Vector3.ZERO, shadow)
	var rings: Array[Vector4] = [
		Vector4(0.02, 0.001, 0.001, 0.0), Vector4(0.0, 0.05, 0.05, 0.0), Vector4(-0.08, 0.052, 0.05, 0.0),
		Vector4(-length * 0.8, 0.043, 0.041, 0.0), Vector4(-length + 0.01, 0.038, 0.036, 0.0), Vector4(-length, 0.001, 0.001, 0.0),
	]
	var arm := _part(_tube(rings, 10))
	_add(elbow, arm, Mats.lambert(Mats.LIT_ACTOR, 0xffffff, Tex.wraps(arm.grid, false)), Vector3.ZERO, shadow)


## The open fire hand: palm (+Z) up under the flame, fingers together, thumb out to the side.
static func _build_open_hand(hand: Node3D) -> void:
	var rings: Array[Vector4] = [
		Vector4(0.035, 0.001, 0.001, 0.0), Vector4(0.025, 0.036, 0.024, 0.0), Vector4(-0.02, 0.047, 0.021, 0.0),
		Vector4(-0.065, 0.043, 0.016, 0.004), Vector4(-0.085, 0.03, 0.012, 0.006), Vector4(-0.095, 0.001, 0.001, 0.006),
	]
	var palm := _part(_tube(rings, 10))
	var g := palm.grid
	# finger splits on the back and the palm, over the finger rows
	var lines: Array[PackedVector2Array] = []
	for c: int in [2, 3, 7, 8]:
		lines.append(g.col_line(c, 3, 5))
	var skin_mat := Mats.lambert(Mats.LIT_ACTOR, 0xffffff, Tex.skin(g, lines))
	_add(hand, palm, skin_mat, Vector3.ZERO, false)
	var thumb_rings: Array[Vector4] = [
		Vector4(0.0, 0.001, 0.001, 0.0), Vector4(-0.008, 0.013, 0.012, 0.0), Vector4(-0.04, 0.011, 0.01, 0.0), Vector4(-0.05, 0.001, 0.001, 0.0),
	]
	var thumb := _part(_tube(thumb_rings, 6))
	var mi := _add(hand, thumb, skin_mat, Vector3(0.04, -0.005, 0.008), false)
	mi.rotation = Vector3(0.25, 0.0, 0.7)


# =====================================================================
# Draping
# =====================================================================

## A draped cloth sheet: column c hangs at angle phi_at(c, t) (t: 0 at the top, 1 at
## the hem) along its layer's drape path, long enough to reach hem_y(angle), plus its
## tooth; the last row of quads holds the torn teeth. `folds` pushes each column in or
## out, growing toward the hem.
static func _drape(layer: Layer, cols: int, rows: int, phi_at: Callable, hem_y: Callable,
		teeth: PackedFloat32Array, folds: PackedFloat32Array, fold_amp: float) -> Sheet:
	var sh := Sheet.new(cols, rows)
	var base := PackedFloat32Array()
	for c in cols + 1:
		var ph: float = phi_at.call(c, 1.0)
		var y_hem: float = hem_y.call(ph)
		base.append(_arc_to_y(_path(ph, layer), y_hem))
	for k in rows + 1:
		for c in cols + 1:
			var total := base[c] + teeth[c]
			var s := base[c] * k / (rows - 1) if k < rows else total
			var t := s / total
			var ph: float = phi_at.call(c, t)
			var q := _along(_path(ph, layer), s)
			var r := q.x + folds[c] * fold_amp * t
			sh.pos.append(Vector3(r * sin(ph), q.y, r * cos(ph)))
			sh.hang.append(t)
	sh.torn_row = rows
	sh.straight_cols = true
	return sh


## The line a cloth layer drapes along in the vertical half-plane at angle phi around
## the body, as (distance from the axis, height): from the layer's top edge over the
## body and the layers under it (their upper hull, like a string over them), then
## straight down with a little flare. Cached per quarter degree.
static func _path(phi: float, layer: Layer) -> PackedVector2Array:
	var q := roundi(fposmod(rad_to_deg(phi), 360.0) * 4.0) % 1440
	var key := int(layer) * 10000 + q
	if _paths.has(key):
		return _paths[key]
	var ph := deg_to_rad(q / 4.0)
	var top := _top(ph, layer)
	var cand: Array[Vector2] = []
	for p in _outline(ph, layer):
		if p.x > top.x + 1e-4:
			cand.append(p)
	cand.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var hull: Array[Vector2] = [top]
	for p in cand:
		while hull.size() >= 2:
			var a := hull[hull.size() - 2]
			var b := hull[hull.size() - 1]
			if (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x) >= 0.0:
				hull.pop_back()
			else:
				break
		hull.append(p)
	var path := PackedVector2Array(hull)
	var flare: float = [0.26, 0.12, 0.1, 0.08, 0.05][int(layer)]
	var last := hull[hull.size() - 1]
	var y := last.y - 0.02
	while y > -0.1:
		path.append(Vector2(last.x + (last.y - y) * flare, y))
		y -= 0.02
	_paths[key] = path
	return path


static func _top(phi: float, layer: Layer) -> Vector2:
	match layer:
		Layer.SKIRT:
			return Vector2(_torso_r(phi, 1.035) + 0.006, 1.035)
		Layer.CAPE:
			return Vector2(_torso_r(phi, 1.55) + 0.01, 1.55)
		Layer.MANTLE:
			return Vector2(_torso_r(phi, 1.565) + 0.022, 1.565)
		Layer.COLLAR:
			return Vector2(_torso_r(phi, 1.58) + 0.036, 1.58)
	var last := HOOD_RINGS.size() - 1
	return Vector2(_hood_r(phi, last), HOOD_RINGS[last].x)


## What a layer drapes over, in the half-plane at angle phi: points (distance, height).
static func _outline(phi: float, layer: Layer) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	match layer:
		Layer.SKIRT:
			_add_torso(pts, phi, 0.008, 0.9, 1.03)
			for side: float in [1.0, -1.0]:
				_add_cylinder(pts, phi, Vector2(WandererModel.HIP.x * side, 0.0), 0.105, 0.45, 0.95)
		Layer.CAPE:
			_add_torso(pts, phi, 0.016, 0.9, 1.6)
			for side: float in [1.0, -1.0]:
				_add_sphere(pts, phi, SHOULDER_BALL * Vector3(side, 1, 1), 0.104)
				_add_cylinder(pts, phi, Vector2(WandererModel.HIP.x * side, 0.0), 0.13, 0.47, 0.9)
				_add_cylinder(pts, phi, Vector2(WandererModel.HIP.x * side, 0.0), 0.09, 0.1, 0.47)
			_add_path(pts, _path(phi, Layer.SKIRT), 0.04, 0.58)
		Layer.MANTLE:
			_add_torso(pts, phi, 0.04, 1.05, 1.6)
			for side: float in [1.0, -1.0]:
				_add_sphere(pts, phi, SHOULDER_BALL * Vector3(side, 1, 1), 0.125)
				_add_cylinder(pts, phi, Vector2(WandererModel.SHOULDER.x * side, 0.0), 0.1, 1.17, 1.46)
			var deg := fposmod(rad_to_deg(phi), 360.0)
			if deg > CAPE_FROM - 3.0 and deg < CAPE_TO + 3.0:
				_add_path(pts, _path(phi, Layer.CAPE), 0.024, 1.05)
		Layer.COLLAR:
			_add_torso(pts, phi, 0.06, 1.3, 1.6)
			_add_path(pts, _path(phi, Layer.MANTLE), 0.026, 1.25)
		Layer.HOOD:
			_add_torso(pts, phi, 0.075, 1.3, 1.6)
			_add_path(pts, _path(phi, Layer.COLLAR), 0.016, 1.3)
	return pts


static func _add_torso(pts: Array[Vector2], phi: float, off: float, y0: float, y1: float) -> void:
	var y := y0
	while y <= y1 + 1e-4:
		var r := _torso_r(phi, y)
		if r > 0.0:
			pts.append(Vector2(r + off, y))
		y += 0.01


static func _add_sphere(pts: Array[Vector2], phi: float, center: Vector3, radius: float) -> void:
	var d := Vector2(sin(phi), cos(phi))
	var rc := center.x * d.x + center.z * d.y
	var hd := absf(center.x * d.y - center.z * d.x)
	if hd >= radius:
		return
	var rho := sqrt(radius * radius - hd * hd)
	for k in 32:
		var a := TAU * k / 32.0
		var p := Vector2(rc + rho * cos(a), center.y + rho * sin(a))
		if p.x > 0.0:
			pts.append(p)


static func _add_cylinder(pts: Array[Vector2], phi: float, axis: Vector2, radius: float, y0: float, y1: float) -> void:
	var d := Vector2(sin(phi), cos(phi))
	var rc := axis.x * d.x + axis.y * d.y
	var hd := absf(axis.x * d.y - axis.y * d.x)
	if hd >= radius:
		return
	var half := sqrt(radius * radius - hd * hd)
	if rc + half <= 0.0:
		return
	var y := y0
	while y <= y1 + 1e-4:
		pts.append(Vector2(rc + half, y))
		y += 0.02
	for k in 5:
		var p := Vector2(rc - half + half * k / 2.0, y1)
		if p.x > 0.0:
			pts.append(p)


static func _add_path(pts: Array[Vector2], path: PackedVector2Array, off: float, y_min: float) -> void:
	for p in path:
		if p.y >= y_min:
			pts.append(Vector2(p.x + off, p.y))


static func _along(path: PackedVector2Array, s: float) -> Vector2:
	var left := s
	for i in path.size() - 1:
		var seg := path[i].distance_to(path[i + 1])
		if left <= seg:
			return path[i].lerp(path[i + 1], left / maxf(seg, 1e-6))
		left -= seg
	return path[path.size() - 1]


## Arc length along a path down to the height y.
static func _arc_to_y(path: PackedVector2Array, y: float) -> float:
	var s := 0.0
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var seg := a.distance_to(b)
		if b.y <= y:
			if a.y <= y:
				return s
			return s + seg * (a.y - y) / (a.y - b.y)
		s += seg
	return s


# =====================================================================
# Body measures
# =====================================================================

static func _ellipse_r(phi: float, rx: float, rz: float) -> float:
	var s := sin(phi) / rx
	var c := cos(phi) / rz
	return 1.0 / sqrt(s * s + c * c)


## The vest ring (Vector4(height, half width, half depth, forward offset)) at a height, grown by `grow`.
static func _torso_ring(y: float, grow: float) -> Vector4:
	var rings := WandererModel.TORSO
	for i in rings.size() - 1:
		var a := rings[i]
		var b := rings[i + 1]
		if y <= a.x and y >= b.x:
			var ring := a.lerp(b, (a.x - y) / maxf(a.x - b.x, 1e-6))
			return Vector4(y, ring.y + grow, ring.z + grow, ring.w)
	return Vector4(y, grow, grow, 0.0)


## Distance from the body's axis to the vest surface at angle phi and height y (0 above or below it).
static func _torso_r(phi: float, y: float) -> float:
	var rings := WandererModel.TORSO
	if y > rings[0].x or y < rings[rings.size() - 1].x:
		return 0.0
	var ring := _torso_ring(y, 0.0)
	return _ellipse_r(phi, maxf(ring.y, 0.001), maxf(ring.z, 0.001)) + ring.w * cos(phi)


static func _hood_r(phi: float, k: int) -> float:
	var rg := HOOD_RINGS[k]
	return _ellipse_r(phi, rg.y, rg.z) + rg.w * cos(phi)


# =====================================================================
# Mesh helpers
# =====================================================================

## Torn hem teeth over n + 1 columns: sharp notches (0) at irregular spacing of min_w
## to max_w columns and one tip in between, of `depth` * (0.4 .. 1).
static func _teeth(n: int, depth: float, rng: SeededRng, min_w: int, max_w: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n + 1)
	out.fill(0.0)
	var c := 0
	while c < n:
		var width := mini(min_w + floori(rng.next() * (max_w - min_w + 1)), n - c)
		if width >= 2:
			var tip := c + 1 + floori(rng.next() * (width - 1))
			var d := depth * (0.4 + 0.6 * rng.next())
			for k in range(c + 1, c + width):
				var f := float(k - c) / (tip - c) if k <= tip else float(c + width - k) / (c + width - tip)
				out[k] = maxf(out[k], d * f)
		c += width
	return out


## A closed tube through rings (Vector4(height, half width, half depth, forward offset)),
## top first; `hem` lowers the last ring per column (torn edge), `folds` swell it.
static func _tube(rings: Array[Vector4], cols: int, hem: PackedFloat32Array = PackedFloat32Array(),
		folds: PackedFloat32Array = PackedFloat32Array(), fold_amp: float = 0.0) -> Sheet:
	var sh := Sheet.new(cols, rings.size() - 1)
	sh.closed = true
	var last := rings.size() - 1
	if not hem.is_empty():
		sh.torn_row = last
	for k in rings.size():
		var rg := rings[k]
		var t := float(k) / last
		for c in cols + 1:
			var ph := PI + TAU * c / cols
			var f := 1.0 + (folds[c] * fold_amp * t if c < folds.size() else 0.0)
			var y := rg.x - (hem[c] if k == last and c < hem.size() else 0.0)
			sh.pos.append(Vector3(rg.y * f * sin(ph), y, rg.w + rg.z * f * cos(ph)))
			sh.hang.append(t)
	return sh


static func _ball_rings(radius: float, scale: Vector3, count: int) -> Array[Vector4]:
	var rings: Array[Vector4] = []
	for k in count + 1:
		var a := PI * k / count
		var s := maxf(sin(a), 0.001)
		rings.append(Vector4(radius * cos(a) * scale.y, radius * s * scale.x, radius * s * scale.z, 0.0))
	return rings


## A thin round tube along a polyline (cords).
static func _tube_path(points: PackedVector3Array, radius: float, cols: int) -> Sheet:
	var sh := Sheet.new(cols, points.size() - 1)
	sh.closed = true
	for k in points.size():
		var tangent := (points[mini(k + 1, points.size() - 1)] - points[maxi(k - 1, 0)]).normalized()
		var side := tangent.cross(Vector3.UP)
		if side.length() < 0.1:
			side = tangent.cross(Vector3.BACK)
		side = side.normalized()
		var up := side.cross(tangent).normalized()
		for c in cols + 1:
			var a := TAU * c / cols
			sh.pos.append(points[k] + (side * cos(a) + up * sin(a)) * radius)
			sh.hang.append(0.0)
	return sh


## The sheet's mesh, its UVs laid out at the body's one texel density (down each column
## by arc length, along each row from the middle column), and the same layout for painting.
static func _part(sh: Sheet) -> Part:
	var n := sh.cols + 1
	var count := sh.pos.size()
	var us := PackedFloat32Array()
	us.resize(count)
	us.fill(0.0)
	var vs := PackedFloat32Array()
	vs.resize(count)
	vs.fill(0.0)
	for c in n:
		var v := 0.0
		for k in sh.rows + 1:
			if k > 0:
				v += sh.at(c, k).distance_to(sh.at(c, k - 1))
			vs[k * n + c] = v * Tex.D
	var mid := sh.cols >> 1
	if sh.straight_cols:
		# hanging cloth: each column keeps one u from the sheet's middle row down its
		# whole length, so painted creases along a fold run as straight texel lines
		# (the density shifts a little from the narrow top to the wide hem)
		var km := sh.rows >> 1
		var u_mid := PackedFloat32Array()
		u_mid.resize(n)
		u_mid.fill(0.0)
		var acc := 0.0
		for c in range(mid + 1, n):
			acc += sh.at(c, km).distance_to(sh.at(c - 1, km))
			u_mid[c] = acc * Tex.D
		acc = 0.0
		for c in range(mid - 1, -1, -1):
			acc -= sh.at(c, km).distance_to(sh.at(c + 1, km))
			u_mid[c] = acc * Tex.D
		for k in sh.rows + 1:
			for c in n:
				us[k * n + c] = u_mid[c]
	for k in sh.rows + 1:
		if sh.straight_cols:
			break
		if k == sh.torn_row and k > 0:
			# the teeth hang straight down from the row above, so no texels overlap
			for c in n:
				us[k * n + c] = us[(k - 1) * n + c]
			continue
		var u := 0.0
		for c in range(mid + 1, n):
			u += sh.at(c, k).distance_to(sh.at(c - 1, k))
			us[k * n + c] = u * Tex.D
		u = 0.0
		for c in range(mid - 1, -1, -1):
			u -= sh.at(c, k).distance_to(sh.at(c + 1, k))
			us[k * n + c] = u * Tex.D
	var min_u := 0.0
	var max_u := 0.0
	var max_v := 0.0
	for i in count:
		min_u = minf(min_u, us[i])
		max_u = maxf(max_u, us[i])
		max_v = maxf(max_v, vs[i])
	var tex_w := maxi(2, ceili(max_u - min_u + 2.0))
	var tex_h := maxi(2, ceili(max_v + 2.0))
	var grid := Tex.Grid.new()
	grid.cols = sh.cols
	grid.rows = sh.rows
	grid.w = tex_w
	grid.h = tex_h
	var px := PackedVector2Array()
	var g := Geo.Data.new()
	for i in count:
		var p := Vector2(us[i] - min_u + 1.0, vs[i] + 1.0)
		px.append(p)
		g.add(sh.pos[i], Vector3.UP, Vector2(p.x / tex_w, 1.0 - p.y / tex_h))
		g.uv2.append(Vector2(sh.hang[i] if i < sh.hang.size() else 0.0, 0.0))
	grid.px = px
	for k in sh.rows:
		for c in sh.cols:
			if sh.skip.is_valid():
				var skipped: bool = sh.skip.call(k, c)
				if skipped:
					continue
			var a := k * n + c
			var b := a + n
			g.tri(a, b, a + 1)
			g.tri(b, b + 1, a + 1)
	g.compute_normals()
	if sh.closed:
		g.weld_seam(sh.rows + 1, sh.cols)
	var part := Part.new()
	part.data = g
	part.grid = grid
	part.weight = sh.weight
	return part


## The torn hem, plus both cut side edges of an open sheet (below the top rows, which
## sit under the layer above).
static func _hem_and_sides(g: Tex.Grid, sides: bool = true) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = [g.row_line(g.rows, 0, g.cols)]
	if sides:
		out.append(g.col_line(0, 2, g.rows))
		out.append(g.col_line(g.cols, 2, g.rows))
	return out


static func _to_mesh(g: Geo.Data, colors: PackedColorArray) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = g.pos
	arrays[Mesh.ARRAY_NORMAL] = g.nrm
	arrays[Mesh.ARRAY_TEX_UV] = g.uv
	if g.uv2.size() == g.pos.size():
		arrays[Mesh.ARRAY_TEX_UV2] = g.uv2
	if colors.size() == g.pos.size():
		arrays[Mesh.ARRAY_COLOR] = colors
	# Geo winds faces like Three (counter-clockwise); Godot's front faces are clockwise
	var rev := PackedInt32Array()
	rev.resize(g.idx.size())
	for t in range(0, g.idx.size(), 3):
		rev[t] = g.idx[t]
		rev[t + 1] = g.idx[t + 2]
		rev[t + 2] = g.idx[t + 1]
	arrays[Mesh.ARRAY_INDEX] = rev
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _add(parent: Node3D, part: Part, mat: Material, pos: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _to_mesh(part.data, part.weight)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 0.6  # the cloth moves in the vertex shader
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _cloth_mat(tex: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CLOTH_SHADER
	m.set_shader_parameter("use_map", true)
	m.set_shader_parameter("map", tex)
	return m


static func _joint(parent: Node3D, pos: Vector3, order: EulerOrder) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_order = order
	parent.add_child(n)
	return n


static func _ellipsoid(radius: float, scale: Vector3) -> Geo.Data:
	return Geo.sphere(radius, 8, 6).transformed(Transform3D(Basis.from_scale(scale), Vector3.ZERO))


static func _ramp(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## The sword, as in WandererModel.
static func _sword(hand: Node3D) -> Node3D:
	var steel_mat := Mats.lambert(Mats.LIT_ACTOR, 0xa8aeb6)
	steel_mat.set_shader_parameter("emissive", Mats.srgb(0x16181b))
	var dark_steel_mat := Mats.lambert(Mats.LIT_ACTOR, 0x4a4744)
	var grip_mat := Mats.lambert(Mats.LIT_ACTOR, 0x3a2616)
	# blade points down local -Y from the grip
	var sword := Node3D.new()
	sword.rotation_order = EULER_ORDER_XYZ
	hand.add_child(sword)
	_add_geo(sword, Geo.cylinder(0.02, 0.02, 0.16, 5), grip_mat)
	_add_geo(sword, Geo.sphere(0.035, 5, 4), dark_steel_mat, Vector3(0, 0.1, 0))
	_add_geo(sword, Geo.box(0.22, 0.035, 0.05), dark_steel_mat, Vector3(0, -0.08, 0))
	var blade := _add_geo(sword, Geo.cylinder(0.045, 0.006, 0.9, 4), steel_mat, Vector3(0, -0.53, 0))
	blade.scale.z = 0.25
	return sword


static func _add_geo(parent: Node3D, data: Geo.Data, mat: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := Mats.mesh(data, mat, true)
	mi.position = pos
	parent.add_child(mi)
	return mi
