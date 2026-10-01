class_name Forest
extends Node3D
## The forest round level 1's yard: oaks (art/models/forest: a Meshy oak, made by tree.py into a "trunk" and a
## "crown"), their crowns covered in painted leaf cards (art/models/forest: ChatGPT's leaf-sprites-chatgpt.png, cut by
## cut_sprites.py), so they read as soft painted leaves, like the grass, not as the model's hard facets.
##
## Each crown's card spots are worked out once from the oak's crown (see _card_spots): spread over its outside,
## each with the crown's smooth normal there. Every tree takes them, turned and scaled as it is. A card faces the
## Hades camera, leaning out along its normal, and is lit by that normal (CARD_NORMAL in lit.gdshaderinc), so the
## crown still reads as round: sunny on one side, shadowed under. The crown itself stays inside, darkened into the
## cards' shadowy core, so the gaps between cards never show the sky. The cards sway in the wind.
##
## Loose leaf cards can be added too (add_card): the undergrowth outside the near walls (room.gd), over a dark core
## of its own (add_core).
##
## Nothing of the forest cuts through the yard's walls (keep_out, keep_out_top: set before add_tree): the trees are
## cut away inside it (KEEP_OUT in lit.gdshaderinc), a leaf card that would reach into it is dropped, and one just
## outside it pushed out of it.
##
## Use: set keep_out and keep_out_top, add_tree() for each tree, add_card() and add_core() for the undergrowth, then
## build().

# (this stage's art is loaded when the stage is made, not when the game starts: as const preloads, every stage's art
# loaded at start, whichever level was played)
var OAK: PackedScene = load("res://assets/props/forest/oak.glb") as PackedScene
var LEAVES: Array[Texture2D] = [
	load("res://assets/props/forest/leaves_0.png") as Texture2D, load("res://assets/props/forest/leaves_1.png") as Texture2D,
	load("res://assets/props/forest/leaves_2.png") as Texture2D, load("res://assets/props/forest/leaves_3.png") as Texture2D,
	load("res://assets/props/forest/leaves_4.png") as Texture2D, load("res://assets/props/forest/leaves_5.png") as Texture2D]
const LEAF_ASPECT: Array[float] = [1.163, 1.088, 1.143, 1.087, 1.074, 1.111]  # width over height (cut_sprites.py)

const CORE_HEX := 0x80885c   # the crown's colour, multiplied: its core, in shade
const UNDER_HEX := 0x7a8058  # the undergrowth's core: a leaf sprite, tiled every UNDER_TILE m, darkened
const UNDER_TILE := 1.3
# the leaf cards' colour, multiplied: a little greener and cooler than the grass's (their sprites are recoloured to
# the grass sprites' palette by cut_sprites.py --match), so the sunlit canopy reads less yellow
const LEAF_HEX := 0x9fbcb4  # (darker and less yellow than the grass: the forest frames the yard, in shade)
const CARD_SIZE := Vector2(1.5, 2.1)  # metres high, a range (at the tree's own scale)
const CARD_GAP := 0.75       # metres between card spots on the crown, at least
const CARD_OUT := 0.2        # metres out from the crown along its normal
const CARD_LEAN := 0.55      # how far a card turns from the camera toward its normal
const CARD_ROLL := 0.45      # radians a card turns about its face, at most either way

const _CELL := 0.5           # the crown's occupancy grid (metres), for its outside and normals
const _SAMPLES := 6000       # points tried on the crown for card spots

## One leaf sprite's cards: their transforms, tints and crown normals (as 0..1).
class Cards:
	var xf: Array[Transform3D] = []
	var tint: Array[Color] = []
	var norm: Array[Color] = []


## Where no leaf may be: inside this rectangle (xz) below keep_out_top (metres up); none if it has no area.
var keep_out := Rect2()
var keep_out_top := 0.0
const CARD_REACH := 0.55  # of a card's size: how far round its middle it reaches (for keep_out)

var _trees: Array[Transform3D] = []
var _loose: Array[Vector4] = []   # loose cards: where (xyz) and their size in metres (w) ...
var _loose_n: Array[Vector3] = []  # ... the normal they are lit by ...
var _loose_shade: Array[float] = []  # ... and their shade
static var _spots: Array[Vector3] = []   # card spots on the crown (the oak's own space) ...
static var _normals: Array[Vector3] = []  # ... and the crown's smooth normal at each


## A tree: its trunk at `at` (on the ground), scaled by `size`, turned `turn` about the vertical.
func add_tree(at: Vector3, size: float, turn: float) -> void:
	var tree := OAK.instantiate() as Node3D
	tree.position = at
	tree.rotation.y = turn
	tree.scale = Vector3.ONE * size
	for n in tree.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		WandererSkinned.setup_mesh(mi)
		Mats.use_shader(mi, Mats.LIT_TREE)  # (in the shade of its own crown and its neighbours'; cut out of keep_out)
		for k in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(k) as ShaderMaterial
			m.set_shader_parameter("keep_out", Vector4(keep_out.position.x, keep_out.position.y, keep_out.end.x, keep_out.end.y))
			m.set_shader_parameter("keep_out_top", keep_out_top if keep_out.has_area() else -1000.0)
		if mi.name == "crown":
			var core := mi.get_surface_override_material(0) as ShaderMaterial
			core.set_shader_parameter("albedo", Mats.srgb(CORE_HEX))
			if _spots.is_empty():
				_card_spots(mi.mesh)
	add_child(tree)
	_trees.append(tree.transform)


## A loose leaf card at `at` (its middle), `size` m high, lit as a surface facing `normal`, its colour times `shade`.
func add_card(at: Vector3, normal: Vector3, size: float, shade: float) -> void:
	_loose.append(Vector4(at.x, at.y, at.z, size))
	_loose_n.append(normal)
	_loose_shade.append(shade)


## The undergrowth's core, under its cards (its UVs in metres; leafy and dark: the gaps between them read as shade).
func add_core(core: Geo.Data) -> void:
	var mi := Mats.mesh(core, Mats.lambert(Mats.LIT_ROOM_SMOOTH, UNDER_HEX, LEAVES[0], Vector2.ONE / UNDER_TILE), true)
	add_child(mi)


## Lays every tree's leaf cards, and the loose ones: one MultiMesh per leaf sprite, for the whole forest.
func build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var to_cam := Vector3(sin(CameraRig.ISO_YAW) * cos(CameraRig.ISO_PITCH), sin(CameraRig.ISO_PITCH),
		cos(CameraRig.ISO_YAW) * cos(CameraRig.ISO_PITCH))
	var kinds: Array[Cards] = []
	for k in LEAVES.size():
		kinds.append(Cards.new())
	for tree in _trees:
		var size := tree.basis.get_scale().x
		for i in _spots.size():
			var n := (tree.basis * _normals[i]).normalized()
			var face := (to_cam + n * CARD_LEAN).normalized()
			var right := Vector3.UP.cross(face).normalized()
			var up := face.cross(right)
			var roll := rng.randf_range(-CARD_ROLL, CARD_ROLL)
			var s := rng.randf_range(CARD_SIZE.x, CARD_SIZE.y) * size
			var turn := Basis(right, up, face) * Basis(Vector3.BACK, roll)
			var at := _clear(tree * (_spots[i] + _normals[i] * CARD_OUT), s)
			var kind := rng.randi_range(0, LEAVES.size() - 1)
			var shade := rng.randf_range(0.85, 1.1)
			if at.is_finite():
				_lay(kinds[kind], Transform3D(turn.scaled_local(Vector3.ONE * s), at), n, shade)
	for i in _loose.size():
		var n := _loose_n[i]
		var face := (to_cam + n * CARD_LEAN).normalized()
		var right := Vector3.UP.cross(face).normalized()
		var up := face.cross(right)
		var turn := Basis(right, up, face) * Basis(Vector3.BACK, rng.randf_range(-CARD_ROLL, CARD_ROLL))
		var at := _clear(Vector3(_loose[i].x, _loose[i].y, _loose[i].z), _loose[i].w)
		var kind := rng.randi_range(0, LEAVES.size() - 1)
		if at.is_finite():
			_lay(kinds[kind], Transform3D(turn.scaled_local(Vector3.ONE * _loose[i].w), at), n, _loose_shade[i])
	for k in LEAVES.size():
		var mat := Mats.lambert(Mats.LEAVES, LEAF_HEX, LEAVES[k])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _card(LEAF_ASPECT[k]).to_mesh()
		mm.instance_count = kinds[k].xf.size()
		for i in kinds[k].xf.size():
			mm.set_instance_transform(i, kinds[k].xf[i])
			mm.set_instance_color(i, kinds[k].tint[i])
			mm.set_instance_custom_data(i, kinds[k].norm[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


## Where a leaf card `size` high, meant to be at `at`, may go (see keep_out): there, if it keeps clear; pushed out
## of keep_out, if it is just outside it; nowhere (INF) if it is over it.
func _clear(at: Vector3, size: float) -> Vector3:
	if not keep_out.has_area():
		return at
	var r := CARD_REACH * size
	if at.y - r >= keep_out_top:
		return at
	var p := Vector2(at.x, at.z)
	if keep_out.has_point(p):
		return Vector3.INF
	var near := p.clamp(keep_out.position, keep_out.end)
	var d := p.distance_to(near)
	if d >= r:
		return at
	var out := (p - near) / maxf(d, 1e-4) * (r - d)
	return at + Vector3(out.x, 0.0, out.y)


static func _lay(cards: Cards, xf: Transform3D, n: Vector3, shade: float) -> void:
	cards.xf.append(xf)
	cards.tint.append(Color(shade, shade, shade))
	cards.norm.append(Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))


## How many leaf cards each tree has.
static func cards_per_tree() -> int:
	return _spots.size()


## One card: a square `aspect` m wide and 1 m high, facing +Z, centred (UV.y 0 at its bottom).
static func _card(aspect: float) -> Geo.Data:
	var g := Geo.Data.new()
	var w := aspect / 2.0
	g.add(Vector3(-w, -0.5, 0.0), Vector3.BACK, Vector2(0, 0))
	g.add(Vector3(w, -0.5, 0.0), Vector3.BACK, Vector2(1, 0))
	g.add(Vector3(-w, 0.5, 0.0), Vector3.BACK, Vector2(0, 1))
	g.add(Vector3(w, 0.5, 0.0), Vector3.BACK, Vector2(1, 1))
	g.tri(0, 1, 2)
	g.tri(2, 1, 3)
	return g


## Works out the card spots on the crown: an occupancy grid of its triangles (_CELL m), and in each cell their
## area-weighted normal; random points on the crown (by area) are kept where they are on its outside (the cell a
## little way out along the smooth normal there is empty) and at least CARD_GAP from every spot kept before.
static func _card_spots(mesh: Mesh) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var vnorm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if index.is_empty():
		index.resize(verts.size())
		for i in verts.size():
			index[i] = i
	var cells: Dictionary[Vector3i, Vector3] = {}  # the area-weighted normal of each cell's triangles
	var areas := PackedFloat32Array()
	var total := 0.0
	for t in range(0, index.size(), 3):
		var a := verts[index[t]]
		var b := verts[index[t + 1]]
		var c := verts[index[t + 2]]
		var area := (b - a).cross(c - a).length() / 2.0  # (the facing from its normals: the importer turns windings)
		var facing := (vnorm[index[t]] + vnorm[index[t + 1]] + vnorm[index[t + 2]]).normalized()
		total += area
		areas.append(total)
		var key := Vector3i(((a + b + c) / 3.0 / _CELL).floor())
		cells[key] = (cells[key] if cells.has(key) else Vector3.ZERO) + facing * area
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var grid: Dictionary[Vector3i, PackedInt32Array] = {}  # spot indices, for the gap test (cells of CARD_GAP)
	for s in _SAMPLES:
		var t := areas.bsearch(rng.randf() * total) * 3
		t = mini(t, index.size() - 3)
		var r1 := sqrt(rng.randf())
		var r2 := rng.randf()
		var p := verts[index[t]] * (1.0 - r1) + verts[index[t + 1]] * (r1 * (1.0 - r2)) + verts[index[t + 2]] * (r1 * r2)
		var n := _smooth_normal(cells, p)
		if n == Vector3.ZERO or cells.has(Vector3i(((p + n * 0.8) / _CELL).floor())):
			continue
		var g := Vector3i((p / CARD_GAP).floor())
		var near := false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					var cell := g + Vector3i(dx, dy, dz)
					if grid.has(cell):
						for j in grid[cell]:
							if _spots[j].distance_to(p) < CARD_GAP:
								near = true
		if near:
			continue
		if not grid.has(g):
			grid[g] = PackedInt32Array()
		grid[g].append(_spots.size())
		_spots.append(p)
		_normals.append(n)


## The crown's smooth normal at `p`: the area-weighted normal of its triangles in the cells round it.
static func _smooth_normal(cells: Dictionary[Vector3i, Vector3], p: Vector3) -> Vector3:
	var c := Vector3i((p / _CELL).floor())
	var sum := Vector3.ZERO
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			for dz in range(-2, 3):
				var cell := c + Vector3i(dx, dy, dz)
				if cells.has(cell):
					sum += cells[cell]
	return sum.normalized() if sum.length() > 1e-6 else Vector3.ZERO
