extends RefCounted
## Wanderer, variant E: model A with model B's two capes in shape only: the same
## profiles, folds and lengths as variant D (B's capes fitted to A's body), but made the
## way A makes cloth: the torn teeth are cut into the mesh, and A's olive cloth is
## painted over each sheet at A's texel density (wanderer_tex_a.gd: flat tones, one
## painted crease per fold, darkened torn edges), tied by A's kind of cord. Everything
## else is model A. Picked with the user arg --variant=e.

const A := preload("res://scripts/wanderer_model_a.gd")
const D := preload("res://scripts/wanderer_model_d.gd")
const Tex := preload("res://scripts/wanderer_tex_a.gd")

const HEM_DROP := 0.03  # B's torn tongues hang below its hem line; A's teeth start at it


static func build(facing: Node3D) -> WandererModel.Rig:
	return A.build(facing, _capes, true)


static func _capes(tw: Node3D, stand: Vector3) -> A.Capes:
	var fit := D.fit()
	var out := A.Capes.new()
	_build_cord(tw, stand, fit)

	var cape := _cape_cloth(fit)
	var cape_part := A._part(cape.sheet)
	out.cape_mat = A._cloth_mat(Tex.cloth(cape_part.grid, Tex.GREEN, cape.folds, 4.0, A._hem_and_sides(cape_part.grid), 2.5, 1.0))
	out.cape_mesh = A._add(tw, cape_part, out.cape_mat, stand)

	var mantle := _mantle_cloth(fit)
	var mantle_part := A._part(mantle.sheet)
	var mantle_mat := A._cloth_mat(Tex.cloth(mantle_part.grid, Tex.GREEN, mantle.folds, 2.5, A._hem_and_sides(mantle_part.grid), 0.8, 1.0))
	A._add(tw, mantle_part, mantle_mat, stand)
	out.shoulder_mats = [mantle_mat]
	return out


## B's long cape as an A sheet, torn into long teeth, longest on his left (column 0)
## where it hangs lowest.
static func _cape_cloth(fit: WandererModelB.CapeFit) -> A.Cloth:
	var cols := 40
	var rows := 14
	var out := A.Cloth.new()
	var teeth := A._teeth(cols, 0.17, SeededRng.new(52), 2, 4)
	for c in cols + 1:
		teeth[c] *= 1.0 - 0.55 * c / cols
		out.folds.append(WandererModelB.cape_fold(_u(c, cols)))
	out.sheet = _sheet(fit, true, cols, rows, teeth)
	for p in out.sheet.pos:
		out.sheet.weight.append(D.cape_weight(p))
	return out


## B's shoulder cape as an A sheet, torn into large points, longer down the back.
static func _mantle_cloth(fit: WandererModelB.CapeFit) -> A.Cloth:
	var cols := 56
	var rows := 7
	var out := A.Cloth.new()
	var teeth := A._teeth(cols, 0.12, SeededRng.new(31), 2, 4)
	for c in cols + 1:
		var u := _u(c, cols)
		var ph := deg_to_rad(lerpf(WandererModelB.MANTLE_PHI0, WandererModelB.MANTLE_PHI1, u))
		teeth[c] *= 1.0 + 1.1 * maxf(0.0, -cos(ph))
		out.folds.append(WandererModelB.mantle_fold(u))
	out.sheet = _sheet(fit, false, cols, rows, teeth)
	for p in out.sheet.pos:
		out.sheet.weight.append(D.mantle_weight(p))
	var hang := out.sheet.hang
	for i in hang.size():
		hang[i] *= 0.6
	out.sheet.hang = hang
	return out


## B's column u for sheet column c: A's sheets run round the body the other way from
## B's (so their faces point out), so column 0 is B's last.
static func _u(c: int, cols: int) -> float:
	return 1.0 - float(c) / cols


## A sheet over B's column paths: rows spaced evenly down to B's hem line (a little
## lower, see HEM_DROP), then one row of teeth below it; the long cape stops short of
## the ground.
static func _sheet(fit: WandererModelB.CapeFit, cape: bool, cols: int, rows: int, teeth: PackedFloat32Array) -> A.Sheet:
	var sh := A.Sheet.new(cols, rows)
	var paths: Array[PackedVector3Array] = []
	var hems := PackedFloat32Array()
	var ends := PackedFloat32Array()
	for c in cols + 1:
		var u := _u(c, cols)
		var path := WandererModelB.cape_path(u, fit) if cape else WandererModelB.mantle_path(u, fit)
		var hem := (WandererModelB.cape_hem(u, fit) if cape else WandererModelB.mantle_hem(u, fit)) + HEM_DROP
		var end := hem + teeth[c]
		if cape:
			var ground := WandererModelB.dist_to_y(path, 0.035)
			hem = minf(hem, ground)
			end = minf(end, ground)
		paths.append(path)
		hems.append(hem)
		ends.append(end)
	for k in rows + 1:
		for c in cols + 1:
			var s := hems[c] * k / (rows - 1) if k < rows else ends[c]
			sh.pos.append(WandererModelB.along(paths[c], s))
			sh.hang.append(s / ends[c])
	sh.torn_row = rows
	sh.straight_cols = true
	return sh


## The rough cord knotted at the throat (as A's): from the knot to each front corner of
## the shoulder cape and on round the neck under the hood, two loose ends hanging.
static func _build_cord(tw: Node3D, stand: Vector3, fit: WandererModelB.CapeFit) -> void:
	var knot := fit.knot
	var cord_mat: ShaderMaterial = null
	for side: float in [1.0, -1.0]:
		# drawstrings: from the knot up into the hood's lower front corner on this side
		var corner := A.hood_corners[1 if side > 0.0 else 0] + Vector3(0.0, 0.004, 0.004)
		var pts := PackedVector3Array([
			knot,
			knot.lerp(corner, 0.5) + Vector3(0.0, 0.0, 0.01),
			corner,
			corner + Vector3(side * 0.012, 0.012, -0.012),
		])
		var loop := A._part(A._tube_path(pts, 0.0065, 5))
		var ends := A._part(A._tube_path(PackedVector3Array([
			knot + Vector3(side * 0.006, -0.004, 0.004),
			knot + Vector3(side * 0.014, -0.03, 0.009),
			knot + Vector3(side * 0.022, -0.062, 0.008),
			knot + Vector3(side * 0.024, -0.075, 0.005),
		]), 0.0055, 5))
		if cord_mat == null:
			cord_mat = Mats.lambert(Mats.LIT_CLOTH, 0xffffff, Tex.cord(loop.grid))
		A._add(tw, loop, cord_mat, stand)
		A._add(tw, ends, cord_mat, stand)
	var ball := A._part(A._tube(A._ball_rings(0.017, Vector3(1.35, 1.0, 0.8), 5), 8))
	A._add(tw, ball, cord_mat, stand + knot)
