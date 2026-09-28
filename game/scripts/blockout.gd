class_name Blockout
extends Stage
## Level 1's blockout (dev tool, key B): the prison yard of the target picture (art/concepts/prison-yard-target.png)
## laid out in plain coloured boxes, seen from the game camera, before any real art is made for it. Each colour is
## one kind of thing: stone walls, paving, dirt, rubble, ivy, bushes, flowers, trees. Its light is the prison yard's
## (Room's sun, haze and painted grade).
##
## Its size is the picture's: its cell doors are person sized (about 2.2 m) in walls as tall as the arch wall (3.66
## m), so the yard is about 11 m across (Stage.HALF). The layout, as measured off the picture (x east, z south; the
## camera looks from the south-east, so the west wall is the back left and the north wall the back right), as
## fractions of HALF where it scales with the yard:
## - the back walls tall: the west one with the big barred gate in the middle, the north one with three barred cell
##   doors, a squat tower in the corner between them, and a few fallen blocks piled like steps against the north wall;
## - the front walls (south and east) low as in the picture: FRONT_H, 40% of the back walls (the user's call), with
##   chunky blocks on top and taller posts at their ends, fading where they hide the player (as the room's near
##   walls), open at the south-east corner where the paths lead out;
## - paths of paving: from the gate east to a paved square round the broken column in the middle, on out to the
##   south-east opening, and one from the north wall's cells south across the yard; patches of bare dirt;
## - a broken column in the middle, a fallen one to the east, rubble round both and by the doors;
## - tufts and flowers along the walls, ivy hanging down the back walls, dark trees all round outside.
## Key M swaps the boxes inside the yard (back walls, paths, props, plants) for RUINS: Meshy's model made straight
## from the picture (untextured, turned and scaled to the yard by art/models/prison's ruins_fit.py), a truer map of
## where each block, bush and tree goes. The front walls, the ground and the trees outside stay (it has none of them).

## Built at the target picture's measured size (the yard 11 m across: H is half that), then scaled up as a whole by
## Stage.WORLD_SCALE, so the yard is Stage.HALF across in the world; the numbers below are the measured ones.
const H := Stage.HALF / Stage.WORLD_SCALE
const RUINS := preload("res://assets/props/prison/ruins_blockout.glb")
## The real pieces so far, each in its place instead of its boxes: the north wall with the three cells (Meshy, from
## art/models/prison/cell-wall-v2-concept.png, fitted by fit_piece.py: 10.96 m wide, 3.66 m tall, its front at 0).
## Its doorways go right through it: a dark space (CELLS_DEPTH deep) stands behind them, the cells.
const CELL_WALL := preload("res://assets/props/prison/cell_wall_v2.glb")
const GATE_WALL := preload("res://assets/props/prison/gate_wall_astra.glb")
const FRONT_SOUTH := preload("res://assets/props/prison/front_wall_south_reused.glb")
const FRONT_EAST := preload("res://assets/props/prison/front_wall_east_reused.glb")
const FRONT_POST_W := 1.1 / Stage.WORLD_SCALE
const IVY_WIDE := preload("res://assets/textures/prison/ivy_curtain_wide.png")
const IVY_NARROW := preload("res://assets/textures/prison/ivy_curtain_narrow.png")
const IVY_TINT := Color(1.1, 1.3, 1.02)
## Final world size from the asset bible; this stage applies WORLD_SCALE to its children.
const GATE_WALL_SIZE := Vector3(17.7, 5.5, 1.1) / Stage.WORLD_SCALE
## Measured opening centre in the fitted model, before its width is matched to the bible.
const GATE_MODEL_OPENING_X := -0.285
const CELL_WALL_DEPTH := 0.8
const CELLS_DEPTH := 1.0  # (low and shallow enough to stay hidden behind the wall from the camera, but in its doorways)
const CELLS_H := 2.2
# Measured off the ruins (art/asset-bible.md has them all, at the world's scale), in the picture's metres:
const WALL_H := 3.66   # the tall walls' highest blocks (as the real cell wall's; the ruins' reach 4) ...
const BACK_TOP := 3.27  # ... and their main top line (the real cell wall's: 3.13 to 3.42 along it, 3.27 mostly)
const FRONT_H := 0.4 * WALL_H  # the front walls (the picture's are 40% of its back walls) ...
const FRONT_POST_H := 0.5 * WALL_H  # ... and the posts at their open ends (the picture's are about half)
const T := 0.6         # walls' thickness
const GATE_Z := -0.4 / Stage.WORLD_SCALE  # the west wall's gate: its middle, its opening's width, the height its sides rise to before
const GATE_W := 1.9    # its round arch starts (the arch's top GATE_SPRING + GATE_W / 2 = 2.6), its ring's width
const GATE_SPRING := 1.65
const GATE_RING := 0.35
const TOWER := Rect2(-H - 0.8, -H - 0.7, 1.2, 1.2)  # the corner tower's footprint (x, z), TOWER_H tall
const TOWER_H := 3.6   # (the picture's corner stands only a block or so over the walls)
const SLAB := 0.42     # the paving's slabs, a side
const CELL_WALL_W := 10.98  # the real cell wall's length; it lies CELL_SHIFT east of the north wall's middle, so its own
const CELL_SHIFT := H + T - CELL_WALL_W / 2.0  # end post stands in the north-east corner (plain wall at its west end)
const CELL_X: Array[float] = [-3.1 + CELL_SHIFT, -0.4 + CELL_SHIFT, 2.8 + CELL_SHIFT]  # its doorways' middles
const SOUTH_END := 0.31 * H  # the south wall runs from the west corner to here; the east wall from the north ...
const EAST_END := 0.34 * H   # ... corner to here: the south-east corner between is open (as the picture seems)
const COLUMN_AT := Vector2(0.05, -1.4)  # the broken column's middle; its radius and height
const COLUMN_R := 0.4
const COLUMN_H := 1.3
const FALLEN_AT := Vector2(3.05, -2.4)  # the fallen column's middle (lying north to south, its capital north)
const FALLEN_L := 2.2
const FALLEN_R := 0.35
const NS_X := -2.2  # paving: from the cells south across the yard (its middle, 1.6 m wide) ...
const NS_PATH := Rect2(NS_X - 0.8, -H, 1.6, 2 * H)
const EW_PATH := Rect2(NS_X, -0.1, H - NS_X, 1.4)  # ... from it east to the east wall ...
const GATE_PATH := Rect2(-H, GATE_Z - 0.85, H + NS_X, 1.7)  # ... from the gate east to it ...
const PLAZA := Rect2(COLUMN_AT.x - 1.05, COLUMN_AT.y - 1.4, 2.6, 2.7)  # ... and round the broken column

const STONE := 0xb3a78e
const STONE_DARK := 0x8f8470
const PAVE := 0xa89a82
const PAVE_DARK := 0x938670
const DIRT := 0x6e5638
const GROUND := 0x5a6636
const FOREST_FLOOR := 0x3c4726
const IRON := 0x2e2622
const HOLE := 0x1c1a18
const IVY := 0x4a5a2a
const BUSH := 0x5a6e2e
const WHITE_FLOWER := 0xe8e4d8
const PURPLE_FLOWER := 0x9a86c0
const TREE := 0x3a4828
const TRUNK := 0x4a3a2a

var _parts: Dictionary[int, Geo.Data] = {}  # colour to its merged boxes, cast shadows ...
var _flat: Dictionary[int, Geo.Data] = {}   # ... and flat ones on the ground, cast none
var _front: Node3D
var _boxes: Node3D
var _green: Node3D  # (the boxes' ivy, bushes and flowers: key V hides them)
var _ruins: Node3D
var _rng := RandomNumberGenerator.new()
var _fading: Array[GeometryInstance3D] = []  # the front walls' pieces ...
var _fade_box: Array[AABB] = []          # ... their boxes (the blockout's own metres) ...
var _fade: Array[float] = []             # ... and how far each has faded


func _ready() -> void:
	Stage.set_atmosphere(Room.HAZE_HEX, Room.HAZE_DENSITY, Room.SKY_HEX, Room.HEMI_SKY_HEX, Room.HEMI_GROUND_HEX, Room.HEMI_INTENSITY)
	RenderingServer.global_shader_parameter_set(&"grade_amount", 1.0)
	_rng.seed = 5
	scale = Vector3.ONE * Stage.WORLD_SCALE
	_ground()
	_trees()
	_flat_box(Vector3(0, -0.09, 0), Vector3(2 * H + 1.2, 0.1, 2 * H + 1.2), GROUND)  # (just under the ruins' stones)
	_build(self)
	_boxes = Node3D.new()
	add_child(_boxes)
	_back_walls()
	_paths()
	_props()
	_build(_boxes)
	_green = Node3D.new()
	_boxes.add_child(_green)
	_plants()
	_build(_green)
	_ruins = RUINS.instantiate()
	var stone := Mats.lambert(Mats.LIT_ROOM, STONE)
	for n in _ruins.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.material_override = stone
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_ruins)
	_ruins.visible = false
	var wall: Node3D = CELL_WALL.instantiate()
	for n in wall.find_children("*", "MeshInstance3D", true, false):
		WandererSkinned.setup_mesh(n as MeshInstance3D)  # (its glTF material as the lit shader's, as the room's walls)
		Mats.use_shader(n as MeshInstance3D, Mats.LIT_PROP)
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	wall.position = Vector3(CELL_SHIFT, 0, -H)
	_boxes.add_child(wall)
	_add_gate_wall()
	_front = Node3D.new()
	add_child(_front)
	_front_walls()
	_ivy_cards()
	_add_sun()
	obstacles.append(Rect2(COLUMN_AT.x - 0.5, COLUMN_AT.y - 0.5, 1.0, 1.0))
	obstacles.append(Rect2(FALLEN_AT.x - FALLEN_R, FALLEN_AT.y - FALLEN_L / 2 - 0.2, 2 * FALLEN_R, FALLEN_L + 0.2))
	obstacles.append(Rect2(-H + 0.7, -H, 1.1, 1.0))
	for i in obstacles.size():  # (into the world's metres)
		obstacles[i] = Rect2(obstacles[i].position * Stage.WORLD_SCALE, obstacles[i].size * Stage.WORLD_SCALE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_M:
			_ruins.visible = not _ruins.visible
			_boxes.visible = not _ruins.visible
		if key.pressed and not key.echo and key.keycode == KEY_V:
			_green.visible = not _green.visible


## The front walls fade where they hide the player, as the room's near walls do (Room._tick_fade).
func tick(dt: float, _time: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if focus == null or cam == null:
		return
	for i in _fading.size():
		var hides := false
		for hgt in Room.FADE_AT:
			var at := focus.global_position + Vector3.UP * hgt
			var to_cam := cam.global_basis.z if cam.projection == Camera3D.PROJECTION_ORTHOGONAL \
				else (cam.global_position - at).normalized()
			if (global_transform * _fade_box[i]).grow(Room.FADE_MARGIN).intersects_ray(at, to_cam) != null:
				hides = true
				break
		_fade[i] = move_toward(_fade[i], Room.FADE_MAX if hides else 0.0, dt * Room.FADE_MAX / Room.FADE_TIME)
		_fading[i].set_instance_shader_parameter(&"fade", _fade[i])


# ----- the layout

func _ground() -> void:
	_flat_box(Vector3(0, -0.05, 0), Vector3(90, 0.1, 90), FOREST_FLOOR)


func _add_gate_wall() -> void:
	var wall: Node3D = GATE_WALL.instantiate()
	wall.name = "GateWall"
	_boxes.add_child(wall)
	var bounds := AABB()
	var first := true
	for child in wall.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		var local_bounds := (wall.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		bounds = local_bounds if first else bounds.merge(local_bounds)
		first = false
		WandererSkinned.setup_mesh(mi)
		Mats.use_shader(mi, Mats.LIT_PROP)
	wall.scale = GATE_WALL_SIZE / bounds.size
	wall.rotation.y = PI / 2.0  # the stone face looks east, into the yard
	var anchor := Vector3(GATE_MODEL_OPENING_X, bounds.position.y, bounds.end.z)
	wall.position = Vector3(-H, 0, GATE_Z) - wall.basis * anchor


func _back_walls() -> void:
	var e := H + T  # (the walls run on over the corners, to the outer faces of the ones across them)
	# Preserve the old top stones' random draws, so this replacement does not reshuffle the yard's plants/props.
	var saved_parts := _parts
	_parts = {}
	_tops(Vector3(-H - T / 2.0, BACK_TOP - 0.1, -e), Vector3(0, 0, 1), 2 * e, true)
	_parts = saved_parts
	# The real gate wall is added in _ready; keep the separate iron bars in its opening.
	_bars(Vector3(-H - GATE_WALL_SIZE.z / 2.0, 0, GATE_Z), GATE_W, GATE_SPRING + GATE_W / 2, true)
	# the north wall: the real one (added in _ready), the dark cells behind its doorways
	_box(Vector3(-0.3 + CELL_SHIFT, CELLS_H / 2, -H - CELL_WALL_DEPTH - CELLS_DEPTH / 2), Vector3(CELL_WALL_W - 1.4, CELLS_H, CELLS_DEPTH), HOLE)
	# plain wall from the north-west corner to the cell wall's west end (behind the tower, mostly); none at its east
	# end, where its own end post stands in the corner
	var fill := e - CELL_WALL_W / 2 + 0.1 + CELL_SHIFT
	var saved := _parts
	for sx: float in [-1.0, 1.0]:
		if sx > 0.0:
			_parts = {}   # (the east one drawn and thrown away: the same random numbers used, the plants unmoved)
		_box(Vector3(sx * (e - fill / 2), BACK_TOP / 2 - 0.05, -H - T / 2.0), Vector3(fill, BACK_TOP - 0.1, T), STONE)
		_tops(Vector3(sx * (e - fill / 2) - fill / 2, BACK_TOP - 0.1, -H - T / 2.0), Vector3(1, 0, 0), fill, true)
	_parts = saved
	# the squat tower in the corner between them, a pilaster down its front
	var tc := TOWER.get_center()
	_box(Vector3(tc.x, TOWER_H / 2, tc.y), Vector3(TOWER.size.x, TOWER_H, TOWER.size.y), STONE_DARK)
	_box(Vector3(tc.x + 0.35, TOWER_H / 2, TOWER.end.y + 0.08), Vector3(0.5, TOWER_H, 0.16), STONE)
	# fallen blocks piled like steps against the north wall, by the tower
	_box(Vector3(-H + 1.2, 0.22, -H + 0.35), Vector3(0.8, 0.44, 0.7), STONE, 0.1)
	_box(Vector3(-H + 1.15, 0.62, -H + 0.3), Vector3(0.6, 0.36, 0.55), STONE, -0.15)
	_box(Vector3(-H + 1.05, 0.2, -H + 1.0), Vector3(0.55, 0.4, 0.5), STONE, 0.4)


## Two different low walls assembled from the approved cell wall's masonry and textures. The models are authored
## at this stage's pre-WORLD_SCALE size, with their foot at zero, depth centred, and open-end post at positive X.
## The south faces the camera; the east shows the source's opposite face. Their separate meshes fade independently.
func _front_walls() -> void:
	var corner := -H - T
	var south_tip := SOUTH_END + FRONT_POST_W / 2.0
	var east_tip := EAST_END + FRONT_POST_W / 2.0
	_add_front_wall(FRONT_SOUTH, &"SouthWall", Vector3((corner + south_tip) / 2.0, 0.0, H + T / 2.0), 0.0)
	_add_front_wall(FRONT_EAST, &"EastWall", Vector3(H + T / 2.0, 0.0, (corner + east_tip) / 2.0), -PI / 2.0)


func _add_front_wall(scene: PackedScene, wall_name: StringName, at: Vector3, yaw: float) -> void:
	var wall := scene.instantiate() as Node3D
	wall.name = wall_name
	_front.add_child(wall)
	wall.position = at
	wall.rotation.y = yaw
	for child in wall.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		WandererSkinned.setup_mesh(mi)
		Mats.use_shader(mi, Mats.LIT_WALL_FADE)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_fading.append(mi)
		# Include every parent transform: imported glTF mesh nodes may be nested below an extra root.
		_fade_box.append((global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb())
		_fade.append(0.0)


## The paving as the picture has it: separate slabs, not a sheet. Along each path the slabs lie whole in the middle,
## thinning out toward its edges and ends (some missing, some lone ones out in the grass), each a little shifted,
## turned and of its own shade; grass between them. The path from the cells fades out before the front wall, as in
## the picture (the grass and dirt there are bare). Its own random numbers: the plants and props stay where they are.
func _paths() -> void:
	var rects: Array[Rect2] = [Rect2(NS_PATH.position, Vector2(NS_PATH.size.x, 2 * H - 2.4)), EW_PATH, GATE_PATH, PLAZA]
	for cx in CELL_X:  # (a step of paving before each cell door)
		rects.append(Rect2(cx - 0.7, -H, 1.4, 0.8))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var x := -H
	while x < H:
		var z := -H
		while z < H:
			var c := Vector2(x + SLAB / 2, z + SLAB / 2)
			var inside := -INF   # how far inside the paving this slab lies (negative: outside it)
			for r in rects:
				inside = maxf(inside, minf(minf(c.x - r.position.x, r.end.x - c.x), minf(c.y - r.position.y, r.end.y - c.y)))
			var keep := clampf(0.55 + inside / 0.7, 0.0, 0.93)
			if rng.randf() < keep:
				var s := SLAB * rng.randf_range(0.82, 0.94)
				var at := Vector3(c.x + rng.randf_range(-0.03, 0.03), 0.008 + rng.randf_range(0.0, 0.012), c.y + rng.randf_range(-0.03, 0.03))
				_add(Geo.box(s, 0.016, s * rng.randf_range(0.85, 1.0)), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.07, 0.07)), at),
					PAVE if rng.randf() < 0.65 else PAVE_DARK, false)
			z += SLAB
		x += SLAB
	# bare dirt: at the bottom middle, by the east cell, by the south-west, by the fallen column's foot
	for d: Vector4 in [Vector4(0.5, 4.0, 2.0, 1.4), Vector4(3.8, -4.2, 1.4, 1.2), Vector4(-4.4, 2.3, 1.6, 1.2),
			Vector4(1.8, 2.5, 1.2, 1.0), Vector4(4.4, -1.0, 1.0, 1.4)]:
		var at := Vector2(d.x, d.y)
		_flat_box(Vector3(at.x, 0.004, at.y), Vector3(d.z, 0.01, d.w), DIRT)


func _props() -> void:
	# the broken column: a plinth, a stump, its broken top
	var c := Vector3(COLUMN_AT.x, 0, COLUMN_AT.y)
	_box(c + Vector3(0, 0.12, 0), Vector3(1.05, 0.24, 1.05), STONE_DARK)
	_add(Geo.cylinder(COLUMN_R, COLUMN_R + 0.04, COLUMN_H, 12),
		Transform3D(Basis.IDENTITY, c + Vector3(0, 0.24 + COLUMN_H / 2, 0)), STONE, true)
	_box(c + Vector3(0.1, 0.24 + COLUMN_H + 0.1, 0.05), Vector3(0.4, 0.3, 0.3), STONE, 0.5)
	# the fallen column, north to south, its capital at the north end
	var f := Vector3(FALLEN_AT.x, FALLEN_R, FALLEN_AT.y)
	var lying := Basis(Vector3.RIGHT, PI / 2.0)
	_add(Geo.cylinder(FALLEN_R, FALLEN_R, FALLEN_L, 12), Transform3D(lying, f), STONE, true)
	_add(Geo.cylinder(FALLEN_R + 0.1, FALLEN_R + 0.1, 0.28, 12),
		Transform3D(lying, f + Vector3(0, 0.1, -FALLEN_L / 2 - 0.12)), STONE_DARK, true)
	# rubble, block by block where the ruins have it (x, z, size)
	var i := 0
	for b: Vector3 in [Vector3(-0.3, -2.0, 0.4), Vector3(0.4, -2.1, 0.35), Vector3(1.2, -1.2, 0.35),
			Vector3(-0.6, -0.7, 0.3), Vector3(0.8, -0.6, 0.3), Vector3(2.3, -1.2, 0.25), Vector3(2.9, -0.9, 0.2),
			Vector3(3.7, -1.0, 0.3), Vector3(3.9, -2.1, 0.55), Vector3(2.6, -3.7, 0.25), Vector3(-1.1, -4.0, 0.3),
			Vector3(1.0, -5.0, 0.45), Vector3(0.6, -4.3, 0.2), Vector3(4.8, -5.0, 0.55), Vector3(4.4, -5.3, 0.45),
			Vector3(-5.2, -3.4, 0.4), Vector3(-5.2, -1.6, 0.35), Vector3(-5.2, 1.5, 0.4), Vector3(-5.2, 3.6, 0.35),
			Vector3(-4.0, 4.3, 0.6), Vector3(2.5, 3.3, 0.55), Vector3(4.1, 3.2, 0.6), Vector3(-0.8, 3.8, 0.35),
			Vector3(3.0, 4.0, 0.2)]:
		var at := Vector2(b.x, b.y)
		_box(Vector3(at.x, b.z * 0.35, at.y), Vector3(b.z, b.z * 0.7, b.z * 0.85), STONE if i % 3 != 0 else STONE_DARK,
			b.x * 1.7 + b.y, 0.08)
		i += 1


func _plants() -> void:
	# bushes and tufts where the ruins have them (x, z, size): thick along the west wall's foot, in the north-east
	# and south-east corners, along the south edge, round both columns, a few loose tufts
	var spots: Array[Vector3] = [Vector3(-3.4, -3.0, 0.3), Vector3(-4.2, -2.0, 0.25), Vector3(-3.5, 1.6, 0.3),
		Vector3(-3.7, 3.0, 0.4), Vector3(-2.2, 4.2, 0.35), Vector3(0.9, 3.0, 0.3), Vector3(1.1, 2.3, 0.3),
		Vector3(2.4, 2.0, 0.35), Vector3(4.1, -0.3, 0.25), Vector3(-0.7, -4.7, 0.3), Vector3(1.4, -4.9, 0.35),
		Vector3(0.7, -1.6, 0.35), Vector3(-0.6, -1.5, 0.3), Vector3(3.6, -2.8, 0.35), Vector3(2.5, -2.0, 0.3)]
	for i in 12:
		spots.append(Vector3(-H + 0.4 + _rng.randf() * 0.7, _rng.randf_range(-H + 0.7, H - 0.7), _rng.randf_range(0.3, 0.5)))
	for i in 6:
		spots.append(Vector3(_rng.randf_range(H - 1.5, H - 0.3), _rng.randf_range(-H + 0.5, -H + 2.5), _rng.randf_range(0.3, 0.5)))
		spots.append(Vector3(_rng.randf_range(H - 2.5, H - 0.5), _rng.randf_range(0.4 * H, H - 0.9), _rng.randf_range(0.3, 0.5)))
		spots.append(Vector3(_rng.randf_range(-H + 0.5, 0.1 * H), _rng.randf_range(H - 1.1, H - 0.3), _rng.randf_range(0.25, 0.4)))
	for b in spots:
		var p := Vector3(b.x, 0, b.y)
		_add(Geo.sphere(1.0, 8, 5), Transform3D(Basis.from_scale(Vector3(b.z * 1.3, b.z * 0.8, b.z * 1.3)), p), BUSH, true)
		if _rng.randf() < 0.45:
			for k in 3:
				var q := p + Vector3(_rng.randf_range(-0.35, 0.35), b.z * 0.7, _rng.randf_range(-0.35, 0.35))
				_add(Geo.sphere(0.06, 6, 4), Transform3D(Basis.IDENTITY, q), WHITE_FLOWER if _rng.randf() < 0.5 else PURPLE_FLOWER)
	# (the ivy: painted curtains, _ivy_cards)


## The ivy: painted curtains (ChatGPT, one step from the target picture: art/textures/prison/ivy-curtain-*.png, cut
## out by cut_ivy.py), each a flat card hung against a back wall from its top, where the picture has its curtains.
## Two curtains, a wide and a narrow, each hung sized, flipped and turned a little differently: no two alike.
## (along the wall, which curtain: 0 wide 1 narrow, height of the wall's top line it hangs, flipped)
func _ivy_cards() -> void:
	var tex: Array[Texture2D] = [IVY_WIDE, IVY_NARROW]
	var mats: Array[ShaderMaterial] = []
	for t in tex:
		var m := Mats.lambert(Mats.IVY, 0xffffff, t)
		m.set_shader_parameter("albedo", IVY_TINT)   # (a test: brighter and greener, as the picture's ivy)
		mats.append(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	# the west wall (the gate's): its face at x = -H, looking east
	for c: Vector4 in [Vector4(-4.9, 1, 0.75, 0), Vector4(-4.2, 0, 0.6, 1), Vector4(-3.1, 1, 0.5, 0), Vector4(-2.3, 0, 0.85, 0),
			Vector4(-1.6, 1, 0.7, 1), Vector4(0.95, 1, 0.3, 0), Vector4(1.55, 0, 0.95, 1), Vector4(2.3, 1, 0.9, 0),
			Vector4(3.2, 0, 0.7, 1), Vector4(3.8, 1, 0.8, 0), Vector4(4.8, 0, 0.65, 1)]:
		_ivy_card(mats[int(c.y)], tex[int(c.y)], Vector3(-H + 0.1, 0, c.x), Vector3(0, 0, -1), Vector3(1, 0, 0), c.z, c.w > 0.5, rng)
	# the north wall (the cells'): its face at z = -H, looking south
	for c: Vector4 in [Vector4(-5.0, 0, 0.95, 1), Vector4(-4.3, 1, 0.85, 0), Vector4(-1.5, 0, 0.8, 1), Vector4(-0.8, 1, 0.65, 0),
			Vector4(1.1, 1, 0.85, 1), Vector4(1.7, 0, 0.75, 0), Vector4(4.75, 0, 0.9, 0), Vector4(5.3, 1, 0.8, 1),
			Vector4(-3.3, 1, 0.25, 0), Vector4(3.0, 0, 0.2, 1)]:
		_ivy_card(mats[int(c.y)], tex[int(c.y)], Vector3(c.x, 0, -H + 0.1), Vector3(1, 0, 0), Vector3(0, 0, 1), c.z, c.w > 0.5, rng)


## One curtain card: its top middle at `at` (along the wall; at the top line), `right` along the wall, `out` its face;
## `frac` of the wall's height long.
func _ivy_card(mat: ShaderMaterial, tex: Texture2D, at: Vector3, right: Vector3, out: Vector3, frac: float, flip: bool,
		rng: RandomNumberGenerator) -> void:
	var h := BACK_TOP * frac * rng.randf_range(0.92, 1.08)
	var w := maxf(h, 1.2) * tex.get_width() / tex.get_height() * rng.randf_range(1.15, 1.4)   # (short ones as wide as long ones)
	var g := Geo.Data.new()   # (its v up: the texture's top at the card's top)
	g.add(Vector3(-0.5, -1, 0), Vector3.BACK, Vector2(0, 0))
	g.add(Vector3(0.5, -1, 0), Vector3.BACK, Vector2(1, 0))
	g.add(Vector3(0.5, 0, 0), Vector3.BACK, Vector2(1, 1))
	g.add(Vector3(-0.5, 0, 0), Vector3.BACK, Vector2(0, 1))
	g.tri(0, 1, 2)
	g.tri(0, 2, 3)
	var r := right * (w * (-1.0 if flip else 1.0))
	var top := Vector3(at.x, BACK_TOP + 0.12, at.z)
	var mi := Mats.mesh(g, mat, true)
	mi.transform = Transform3D(Basis(r, Vector3.UP * h, out).rotated(out, rng.randf_range(-0.04, 0.04)), top)
	_boxes.add_child(mi)


func _trees() -> void:
	# dark trees all round outside: tall behind the back walls; in front, further out and lower, their crowns just
	# over the low walls, as in the picture
	var spots: Array[Vector2] = []
	var n := ceili((2 * H + 6.0) / 3.0)
	for i in n:
		var along := -H - 2.0 + i * 3.0 + _rng.randf_range(-0.8, 0.8)
		spots.append(Vector2(-H - 3.5 - _rng.randf() * 2.5, along))
		spots.append(Vector2(along, -H - 3.5 - _rng.randf() * 2.5))
	var front := spots.size()
	for i in n - 1:
		var along := -H - 1.0 + i * 3.0 + _rng.randf_range(-0.8, 0.8)
		spots.append(Vector2(along, H + 4.8 + _rng.randf() * 1.5))
		spots.append(Vector2(H + 4.8 + _rng.randf() * 1.5, along))
	for j in spots.size():
		var p := spots[j]
		var h := _rng.randf_range(4.0, 6.0) if j < front else _rng.randf_range(1.2, 2.0)
		var cr := _rng.randf_range(2.3, 3.2)
		_add(Geo.cylinder(0.25, 0.35, h, 6), Transform3D(Basis.IDENTITY, Vector3(p.x, h / 2, p.y)), TRUNK, true)
		_add(Geo.sphere(1.0, 10, 7), Transform3D(Basis.from_scale(Vector3(cr, cr * 0.8, cr)), Vector3(p.x, h, p.y)), TREE, true)
	# bushes along the walls' outer feet
	for i in 32:
		var along := _rng.randf_range(-H - 1.0, H + 1.0)
		var p := Vector3(-H - 1.2 - _rng.randf(), 0, along) if i % 4 == 0 else Vector3(along, 0, -H - 1.2 - _rng.randf()) if i % 4 == 1 \
			else Vector3(along, 0, H + 1.4 + _rng.randf()) if i % 4 == 2 else Vector3(H + 1.4 + _rng.randf(), 0, along)
		var s := _rng.randf_range(0.7, 1.3)
		_add(Geo.sphere(1.0, 8, 5), Transform3D(Basis.from_scale(Vector3(s * 1.2, s * 0.9, s * 1.2)), p), TREE, true)


# ----- pieces

## Big blocks along a wall's top, from `start` along `dir` for `length` m, some missing, some higher.
func _tops(start: Vector3, dir: Vector3, length: float, tall: bool) -> void:
	var along := 0.0
	while along < length:
		var w := minf(_rng.randf_range(0.5, 0.9), length - along)
		if _rng.randf() < 0.75:
			var hh := _rng.randf_range(0.05, 0.22) if tall else _rng.randf_range(0.3, 0.55)
			var size := Vector3(w, hh, T + 0.1) if dir.x != 0.0 else Vector3(T + 0.1, hh, w)
			_box(start + dir * (along + w / 2) + Vector3(0, hh / 2, 0), size, STONE if _rng.randf() < 0.6 else STONE_DARK, _rng.randf_range(-0.08, 0.08))
		along += w + _rng.randf_range(0.0, 0.25)


## Bars in an opening `w` wide, `h` high, its foot's middle at `at`; `across_z`: the opening runs along z.
func _bars(at: Vector3, w: float, h: float, across_z: bool) -> void:
	var n := roundi(w / 0.22)
	for i in n + 1:
		var o := -w / 2 + w * i / n
		var p := at + (Vector3(0, h / 2, o) if across_z else Vector3(o, h / 2, 0))
		_box(p, Vector3(0.06, h, 0.06), IRON)
	for y: float in [0.35, h * 0.55]:
		_box(at + Vector3(0, y, 0), Vector3(0.08, 0.08, w) if across_z else Vector3(w, 0.08, 0.08), IRON)


func _pave(x0: float, z0: float, x1: float, z1: float) -> void:
	_flat_box(Vector3((x0 + x1) / 2, 0.008, (z0 + z1) / 2), Vector3(x1 - x0, 0.016, z1 - z0), PAVE)


func _box(at: Vector3, size: Vector3, hex: int, yaw: float = 0.0, tilt: float = 0.0, roll: float = 0.0) -> void:
	_add(Geo.box(size.x, size.y, size.z), Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt) *
		Basis(Vector3.RIGHT, roll), at), hex, true)


func _flat_box(at: Vector3, size: Vector3, hex: int) -> void:
	var g := Geo.box(size.x, size.y, size.z).transformed(Transform3D(Basis.IDENTITY, at))
	if _flat.has(hex):
		_flat[hex].merge(g)
	else:
		_flat[hex] = g


func _add(g: Geo.Data, xf: Transform3D, hex: int, shadow: bool = true) -> void:
	var t := g.transformed(xf)
	var into := _parts if shadow else _flat
	if into.has(hex):
		into[hex].merge(t)
	else:
		into[hex] = t


## Turns the boxes gathered so far into one mesh per colour, under `parent`.
func _build(parent: Node3D) -> void:
	for hex in _parts:
		parent.add_child(Mats.mesh(_parts[hex], Mats.lambert(Mats.LIT_ROOM, hex), true))
	for hex in _flat:
		parent.add_child(Mats.mesh(_flat[hex], Mats.lambert(Mats.LIT_ROOM, hex), false))
	_parts.clear()
	_flat.clear()


func _add_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Mats.srgb(Room.SUN_HEX)
	sun.light_energy = Lights.energy(Room.SUN_INTENSITY)
	sun.light_specular = 0.0
	var toward := Vector3(sin(Room.SUN_AZIMUTH) * cos(Room.SUN_ELEVATION), sin(Room.SUN_ELEVATION),
		cos(Room.SUN_AZIMUTH) * cos(Room.SUN_ELEVATION))
	sun.basis = Basis.looking_at(-toward, Vector3.UP)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 45.0
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.6
	add_child(sun)
