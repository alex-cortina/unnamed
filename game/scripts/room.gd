class_name Room
extends Stage
## Level 1: the overgrown prison yard. An 18 x 18 courtyard of pale sandstone in the evening sun,
## taken over by grass: a barred arch in the north wall, a barred gate in the west wall, sandstone
## paths breaking up into the grass, a broken column and its fallen drums. Its walls, paving,
## grass, pillar and forest are painted art (ChatGPT, Meshy); rocks and rubble are to come. A
## dense forest of oaks stands all round, as close as it can without hiding the yard from the
## camera.
##
## The Hades camera (CameraRig) looks in from the south-east, so the south and east walls
## face it. The south wall is always low; with that camera the east wall is cut down to
## the same low ledge. The old camera (key C) sees the east wall at full height.

const WALL_H := 4.2
const LOW_H := 0.7  # the low near walls; their caps sit on top, 0.9 high

# the north wall: one arch-wall module in its middle (art/models/prison: a Meshy wall section with an arched
# doorway, made by wall_module.py --scale 5.2), plain wall cut from the same module on either side
const ARCH_WALL := preload("res://assets/props/prison/arch_wall.glb")
const ARCH_WALL_W := 9.885      # its width, height at its ends, thickness (wall_module.py SIZE; its broken top
const ARCH_WALL_TOP := 3.65     # is 3.3 to 4.0 m high)
const ARCH_WALL_D := 0.649
const ARCH_X := -0.003          # its doorway (wall_module.py OPENING): the middle, off the module's ...
const ARCH_SPRING := 1.55       # ... the height its straight sides go up to, and its top
const ARCH_TOP := 2.09
# ... the plain wall: pieces of the arch-wall module (wall_module.py --pieces long:1.1:6,short:-6:-2.7,mid:2.139:6
# and their mirror images), each with an end pillar at one end and a cut end, closed flat, at the other: "long" the
# part east of the doorway (cut to the west, 3.35 m high there), "mid" the east part of that (cut to the west, 3.59 m
# high), "short" the west end (cut to the east, 3.65 m high); "long_m", "mid_m" and "short_m" the same, mirrored east
# to west. Each cut end is hidden this far into the next piece's end pillar (3.64 to 3.66 m high).
const PLAIN_WALL := preload("res://assets/props/prison/plain_wall.glb")
const LONG_W := 3.843
const MID_W := 2.804
const SHORT_W := 2.243
const CUT_IN := 0.2
# ... and "post": an end pillar joined to its mirror image, finished at both ends (a gate post)
const POST_W := 0.725
const PLAIN_T := 0.59  # their thickness at their pillars (their plain wall 0.45)
# the low near walls (south, and east with the Hades camera): the same four pieces' broken tops (wall_module.py
# --above 2.75: all of them above 2.75 m, moved down to the ground), 0.56 to 1.16 m high, LOW_T thick, their open
# feet just under the ground; "long" 0.60 m high at its cut end, "short" 0.90 m (its pillars 0.89 to 0.91 m)
const LOW_PIECES := preload("res://assets/props/prison/low_pieces.glb")
const LOW_T := 0.59
const LOW_SINK := 0.04
# each piece's width, and whether its cut end is its west (-x) end (else its east end)
const PIECE_W: Dictionary[String, float] = {"long": LONG_W, "long_m": LONG_W, "mid": MID_W, "mid_m": MID_W,
	"short": SHORT_W, "short_m": SHORT_W}
const CUT_WEST: Dictionary[String, bool] = {"long": true, "mid": true, "short_m": true, "long_m": false, "mid_m": false,
	"short": false}
# the rows of pieces (in order along their own east; each fits its wall exactly): the north wall's either side of the
# arch wall, from its end pillar out to the north-east corner, and from the north-west corner in to it
const NORTH_EAST_ROW: Array[String] = ["mid", "short_m"]
const NORTH_WEST_ROW: Array[String] = ["short", "mid_m"]
# ... the south wall's (low) from its west end, hidden in the west wall, to its end pillar at the south-east corner;
# the east wall's (low) from its south end, hidden in that corner, north to its north end, hidden in the north wall
const SOUTH_ROW: Array[String] = ["long", "short_m", "long", "long", "short_m", "long"]
const EAST_ROW: Array[String] = ["long", "long", "long", "long_m", "long_m"]
# ... and the west wall's, south to north: from its end pillar at the south-west corner to a post at the gate's south
# side, and from a post at its north side to its end pillar against the north wall
const WEST_SOUTH_ROW: Array[String] = ["long_m", "long_m"]
const WEST_NORTH_ROW: Array[String] = ["long", "long"]
# the pillar (art/models/prison: a Meshy pillar, textured from the arch wall's picture, made by pillar.py): the whole
# one ("pillar", 3.7 m, as tall as the walls), stumps of it ("stump_1" to "stump_5": its base and 1 to 5 drums) and a
# drum ("drum", centred on its middle); its base's width, a drum's height and radius (pillar.py SIZE, JOINTS)
const PILLAR := preload("res://assets/props/prison/pillar.glb")
const PILLAR_W := 0.876
const DRUM_H := 0.49
const DRUM_R := 0.334
const COLUMN_AT := Vector2(-4.6, 3.6)  # the broken column
const DRUMS_AT := Vector3(4.1, 0.0, 2.2)  # the first of its fallen drums; the rest follow it along DRUMS_YAW
const DRUMS_YAW := 0.35
# the arch wall's barred doorway, and the gate in the west wall (its z: where the west wall's two rows and its
# posts fit, each row's cut end CUT_IN into a post)
const CELL_GATE := Vector2(1.1, 2.09)  # width, height
const WEST_GATE_Z := 0.28
const WEST_GATE := Vector2(2.6, 3.0)

# the ground: a painted, seamless texture (art/textures/prison: ChatGPT's, made seamless by make_tile.py), this many
# metres per tile
const GROUND_TEX := preload("res://assets/textures/prison/ground_grass.png")
const GROUND_TILE := 6.0

# the paths: paving from the south wall to the cell, and from the west gate to it
const PATH_W := 2.6  # (the west gate's width)
const PLAZA := 4.4  # a square of paving where they cross
# ... paved with a painted, seamless texture of rows of sandstone slabs (art/textures/prison: ChatGPT's, made in the
# walls' fork, made seamless by make_tile.py --crop-y 17:1170), laid in world space so the slabs run on where the
# paths meet: this many metres per tile across x (its rows of slabs 0.6 m deep, like the walls' blocks), and its
# height over its width (make_tile.py ASPECT)
const PAVING_TEX := preload("res://assets/textures/prison/sandstone_paving.png")
const PAVING_TILE := 4.4
const PAVING_ASPECT := 0.9561
const PAVING_REPEAT := Vector2(1.0 / PAVING_TILE, 1.0 / (PAVING_TILE * PAVING_ASPECT))
# ... its slab map (art/textures/prison/slab_map.py: which slab each pixel is on), so whole slabs are kept or dropped:
# the share kept rises from PAVING_EDGE_KEEP on the paths' edges by 1 every PAVING_BREAKUP metres inwards, up to 96%
# (see PAVING in lit.gdshaderinc; _paving_at repeats it)
const PAVING_SLABS := preload("res://assets/textures/prison/sandstone_paving_slabs.png")
const PAVING_BREAKUP := 0.9
const PAVING_EDGE_KEEP := 0.62

# the sun: early evening, low in the west-south-west, golden (art/concepts/prison-yard-target.png);
# THREE-style intensity (see Lights). The west wall shades the yard's west half; light comes in
# through the west gate
const SUN_HEX := 0xffb46e
const SUN_INTENSITY := 5.2
const SUN_ELEVATION := deg_to_rad(33.0)
const SUN_AZIMUTH := deg_to_rad(-72.0)  # 0 = from the south (+Z), negative = from the west
# the atmosphere (see Stage.set_atmosphere): a golden evening haze, cool blue-violet sky light in the shade
const HAZE_HEX := 0xd2ae86
const HAZE_DENSITY := 0.016
const SKY_HEX := 0x8492bc
const HEMI_SKY_HEX := 0xa8b4dc   # cool light from the evening sky ...
const HEMI_GROUND_HEX := 0x6e6c44  # ... and olive light bounced off the grass
const HEMI_INTENSITY := 2.9

# the grass: candidates on a jittered grid, kept by density (see _grass_at)
const GRASS_STEP := 0.5
const GRASS_REACH := 21.0  # metres from the middle the grass grows out to
const FLOWER_SHARE := Vector2(0.04, 0.025)  # of the clumps: with white flowers, with purple ones
# ... each clump one of six painted sprites (art/textures/prison: ChatGPT's grass-sprites-chatgpt.png, cut by
# cut_sprites.py): short, medium, tall, with white flowers, with purple flowers, broad-leaved weeds; for each, its width
# over its height, its plant's height against the medium one's, and its clear border (of its height; cut_sprites.py
# SPRITE)
const GRASS_TEX: Array[Texture2D] = [
	preload("res://assets/textures/prison/grass_0.png"), preload("res://assets/textures/prison/grass_1.png"),
	preload("res://assets/textures/prison/grass_2.png"), preload("res://assets/textures/prison/grass_3.png"),
	preload("res://assets/textures/prison/grass_4.png"), preload("res://assets/textures/prison/grass_5.png")]
const GRASS_ASPECT: Array[float] = [1.922, 1.354, 1.144, 1.463, 1.417, 1.907]
const GRASS_HEIGHT: Array[float] = [0.725, 1.0, 1.336, 1.007, 1.010, 0.780]
const GRASS_PAD: Array[float] = [0.0348, 0.0257, 0.0195, 0.0256, 0.0255, 0.0325]
const WHITE_FLOWERS := 3
const PURPLE_FLOWERS := 4
# ... and how often each plain one (short, medium, tall, weeds) grows, in low spots and in tall ones (by the walls)
const PLAIN_KINDS: Array[int] = [0, 1, 2, 5]
const PLAIN_LOW: Array[float] = [0.35, 0.35, 0.1, 0.2]
const PLAIN_TALL: Array[float] = [0.2, 0.35, 0.3, 0.15]
# ... their colour multiplied by this, from the sprites' yellow olive (on average 114, 109, 42) to a greener olive, a
# step brighter than the ground texture's grass (74, 76, 39), so the clumps still stand out: about 95, 97, 42
const GRASS_HEX := 0xd4e3ff

# the forest (forest.gd): oaks OAK_H m tall and their crowns reaching OAK_REACH from the trunk (tree.py SIZE, CROWN;
# its crown starts OAK_CROWN of the way up), each scaled by OAK_SCALE's range, on a jittered grid FOREST_STEP apart
# out to FOREST_REACH from the middle, kept where (see _tree_fits): its trunk at least TRUNK_OFF behind a wall; its
# crown hiding none of the yard from the Hades camera, but for a strip FAR_STRIP wide along the far (north and west)
# walls, where crowns lean over them; no crown shading the west gate (the sun comes in through it); and some of it
# on screen with the Hades camera somewhere it can go (_tree_seen: none are made that never show)
const OAK_H := 8.0
const OAK_REACH := 4.92
const OAK_CROWN := 0.35
const OAK_SCALE := Vector2(0.75, 1.25)
const TRUNK_OFF := 1.2
const FAR_STRIP := 0.8
const FOREST_STEP := 4.2
const FOREST_REACH := 34.0
# ... and first, a close row along the far walls (the part of the forest the camera sees most): trunks WALL_ROW
# metres behind them (a range), about ROW_STEP apart; no two trunks closer than TRUNK_GAP
const WALL_ROW := Vector2(1.5, 3.0)
const ROW_STEP := 3.6
const TRUNK_GAP := 2.4
# ... the widest screen it is made for (width over height), and a margin round the screen, in metres
const VIEW_ASPECT := 2.0
const VIEW_MARGIN := 1.0

## Which camera a piece belongs to (see set_cutaway).
enum Part { ALWAYS, OLD_CAMERA, CUTAWAY }


## Grass clumps of one kind: their transforms and tints.
class Clumps:
	var xf: Array[Transform3D] = []
	var tint: Array[Color] = []


var _wall_mat: ShaderMaterial
var _cap_mat: ShaderMaterial
var _iron_mat: ShaderMaterial
var _grass_mats: Array[ShaderMaterial] = []
var _old_nodes: Array[Node3D] = []
var _cut_nodes: Array[Node3D] = []
var _solid: Array[Rect2] = []
var _old_solid: Array[Rect2] = []
var _cut_solid: Array[Rect2] = []
var _noise := FastNoiseLite.new()
var _slabs: Image  # (PAVING_SLABS, read by _paving_at)
var _trunks: Array[Vector3] = []  # the forest's trees: x, z, and their trunk's radius (no grass on it)


func _ready() -> void:
	Stage.set_atmosphere(HAZE_HEX, HAZE_DENSITY, SKY_HEX, HEMI_SKY_HEX, HEMI_GROUND_HEX, HEMI_INTENSITY)
	var wall_tex := ProcTextures.prison_wall()
	_wall_mat = Mats.lambert(Mats.LIT_ROOM, 0xffffff, wall_tex)
	_cap_mat = Mats.lambert(Mats.LIT_ROOM, 0xc8c0b0, wall_tex)
	_iron_mat = Mats.lambert(Mats.LIT_ACTOR, 0x3a3632)
	_noise.seed = 7
	_noise.frequency = 0.12
	_build()
	set_cutaway(not CameraRig.old_camera)


func set_cutaway(on: bool) -> void:
	for n in _old_nodes:
		n.visible = not on
	for n in _cut_nodes:
		n.visible = on
	# in place: the wizard holds this same array
	obstacles.clear()
	obstacles.append_array(_solid)
	obstacles.append_array(_cut_solid if on else _old_solid)


func tick(_dt: float, _time: float) -> void:
	# the grass bends away from the player and the zombies (the nearest to the player, up to 8 in all)
	var feet: Array[Vector3] = []
	for e in get_tree().get_nodes_in_group(&"enemies"):
		feet.append((e as Node3D).global_position)
	if focus != null:
		var at := focus.global_position
		feet.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
		feet.push_front(at)
	var pushers: Array[Vector4] = []
	for i in mini(feet.size(), 8):
		pushers.append(Vector4(feet[i].x, feet[i].y, feet[i].z, 0.0))
	for m in _grass_mats:
		m.set_shader_parameter("pushers", pushers)
		m.set_shader_parameter("pusher_count", pushers.size())


## Files a piece (and its collision box, if it has one) under the camera it belongs to.
func _register(node: Node3D, part: Part, solid: Rect2 = Rect2()) -> void:
	var has_solid := solid.has_area()
	match part:
		Part.ALWAYS:
			if has_solid:
				_solid.append(solid)
		Part.OLD_CAMERA:
			_old_nodes.append(node)
			if has_solid:
				_old_solid.append(solid)
		Part.CUTAWAY:
			_cut_nodes.append(node)
			if has_solid:
				_cut_solid.append(solid)


# Box whose UVs follow world space, so stone blocks line up across pieces.
func _world_box(w: float, h: float, d: float, center: Vector3, tile: float) -> Geo.Data:
	var g := Geo.box(w, h, d)
	for i in g.pos.size():
		var p := g.pos[i] + center
		var n := g.nrm[i]
		if absf(n.x) > 0.5:
			g.uv[i] = Vector2(p.z / tile, p.y / tile)
		elif absf(n.y) > 0.5:
			g.uv[i] = Vector2(p.x / tile, p.z / tile)
		else:
			g.uv[i] = Vector2(p.x / tile, p.y / tile)
	return g


func _block(w: float, h: float, d: float, x: float, y: float, z: float, mat: ShaderMaterial = null, collide: bool = false, cast: bool = true, part: Part = Part.ALWAYS) -> void:
	var center := Vector3(x, y, z)
	var mi := Mats.mesh(_world_box(w, h, d, center, 2.0), mat if mat != null else _wall_mat, cast)
	mi.position = center
	add_child(mi)
	_register(mi, part, Rect2(x - w / 2.0, z - d / 2.0, w, d) if collide else Rect2())


func _build() -> void:
	var ground_mat := Mats.lambert(Mats.LIT_ROOM_SMOOTH, 0xffffff, GROUND_TEX, Vector2.ONE * (90.0 / GROUND_TILE))
	add_child(Mats.mesh(Geo.floor_plane(90, 90), ground_mat))
	_add_paths()
	_add_walls()
	_add_props()
	_add_forest()
	_add_grass()
	_add_sun()
	_add_shafts()


# ----- walls, gates, cells -----

func _add_walls() -> void:
	var h := HALF
	# the north wall: the arch-wall module, its front on the yard's edge, bars in its doorway; a row of plain pieces
	# either side, out to the corners (their outer ends end pillars, their inner ends cut, in its end pillars)
	var zc := -h - ARCH_WALL_D / 2.0
	var corner := h + PLAIN_T
	_place(ARCH_WALL, Vector3(0.0, 0.0, zc), 0.0)
	_arch_bars(Vector3(ARCH_X, 0.0, zc))
	_lay_row(PLAIN_WALL, NORTH_EAST_ROW, Vector3(ARCH_WALL_W / 2.0 - CUT_IN, 0.0, zc), 0.0, Part.ALWAYS)
	_lay_row(PLAIN_WALL, NORTH_WEST_ROW, Vector3(-corner, 0.0, zc), 0.0, Part.ALWAYS)
	# the west wall: two rows of plain pieces, their fronts to the yard, a gate post either side of the gate (each row's
	# cut end in a post), iron bars between the posts
	var xc := -h - PLAIN_T / 2.0
	var g0 := WEST_GATE_Z - WEST_GATE.x / 2.0
	var g1 := WEST_GATE_Z + WEST_GATE.x / 2.0
	_lay_row(PLAIN_WALL, WEST_SOUTH_ROW, Vector3(xc, 0.0, corner), PI / 2.0, Part.ALWAYS)
	var north_end := -h - 0.03  # (against the north wall's end pillar)
	_lay_row(PLAIN_WALL, WEST_NORTH_ROW, Vector3(xc, 0.0, north_end + _row_length(WEST_NORTH_ROW)), PI / 2.0, Part.ALWAYS)
	_place_piece(PLAIN_WALL, "post", Vector3(xc, 0.0, g1 + POST_W / 2.0), PI / 2.0)
	_place_piece(PLAIN_WALL, "post", Vector3(xc, 0.0, g0 - POST_W / 2.0), PI / 2.0)
	_gate_bars(Vector3(xc, 0, WEST_GATE_Z), Vector3.BACK, WEST_GATE)
	# the near walls (low, so the camera sees in; the east one full height for the old camera)
	_block(1, WALL_H, 2 * h, h + 0.5, WALL_H / 2, 0, null, false, true, Part.OLD_CAMERA)
	# ... the low ones: rows of low pieces, their fronts to the camera (the east one only with the Hades camera)
	var south_from := corner - _row_length(SOUTH_ROW)
	_lay_row(LOW_PIECES, SOUTH_ROW, Vector3(south_from, -LOW_SINK, h + LOW_T / 2.0), 0.0, Part.ALWAYS)
	var east_from := -h - CUT_IN + _row_length(EAST_ROW)
	_lay_row(LOW_PIECES, EAST_ROW, Vector3(h + LOW_T / 2.0, -LOW_SINK, east_from), PI / 2.0, Part.CUTAWAY)
	# ... its cap
	_block(1.3, 0.25, 2 * h, h + 0.5, WALL_H + 0.125, 0, _cap_mat, false, true, Part.OLD_CAMERA)


## A Meshy wall module (its foot's middle at `at`, turned `yaw` about the vertical), lit as the room is.
func _place(scene: PackedScene, at: Vector3, yaw: float, part: Part = Part.ALWAYS) -> void:
	var node := scene.instantiate() as Node3D
	node.position = at
	node.rotation.y = yaw
	for n in node.find_children("*", "MeshInstance3D", true, false):
		WandererSkinned.setup_mesh(n as MeshInstance3D)
	add_child(node)
	_register(node, part)


## One piece (the mesh named `piece`) of a file of Meshy pieces, its foot's middle at `at`, turned `yaw` about the
## vertical.
func _place_piece(scene: PackedScene, piece: String, at: Vector3, yaw: float = 0.0, part: Part = Part.ALWAYS) -> Node3D:
	var node := scene.instantiate() as Node3D
	for n in node.find_children("*", "MeshInstance3D", true, false):
		if n.name != piece:
			n.free()
		else:
			WandererSkinned.setup_mesh(n as MeshInstance3D)
	node.position = at
	node.rotation.y = yaw
	add_child(node)
	_register(node, part)
	return node


## A row of wall pieces (`names`, in order along the pieces' own east), the first one's west end at `start`, turned
## `yaw` about the vertical. Where a cut end meets an end pillar it goes CUT_IN into it; two pillars just touch.
func _lay_row(scene: PackedScene, names: Array[String], start: Vector3, yaw: float, part: Part) -> void:
	var east := Vector3(cos(yaw), 0.0, -sin(yaw))
	var along := 0.0
	for i in names.size():
		var piece := names[i]
		if i > 0:
			assert(not (CUT_WEST[piece] and not CUT_WEST[names[i - 1]]), "two cut ends meet in a row of wall pieces")
			if CUT_WEST[piece] or not CUT_WEST[names[i - 1]]:
				along -= CUT_IN
		_place_piece(scene, piece, start + east * (along + PIECE_W[piece] / 2.0), yaw, part)
		along += PIECE_W[piece]


## How long a row of wall pieces is, laid by _lay_row.
func _row_length(names: Array[String]) -> float:
	var length := 0.0
	for i in names.size():
		if i > 0 and (CUT_WEST[names[i]] or not CUT_WEST[names[i - 1]]):
			length -= CUT_IN
		length += PIECE_W[names[i]]
	return length


## Iron bars in a cell-wall module's arched doorway (`at`: its foot, in the wall's middle), each up to the arch
## (ARCH_SPRING, rounding up to ARCH_TOP), with crossbars below the arch (a few bars missing, one bent).
func _arch_bars(at: Vector3) -> void:
	var half := CELL_GATE.x / 2.0
	var count := 8
	for i in count:
		if i == 2 or i == 5:
			continue  # missing
		var off := -half + (i + 0.5) * CELL_GATE.x / count
		var u := off / half
		var top := ARCH_SPRING + (ARCH_TOP - ARCH_SPRING) * sqrt(maxf(0.0, 1.0 - u * u)) - 0.04
		var bar := Mats.mesh(Geo.cylinder(0.03, 0.03, top, 6), _iron_mat, true)
		bar.position = at + Vector3(off, top / 2.0, 0.0)
		if i == count >> 1:
			bar.rotation = Vector3.RIGHT * 0.3  # bent (toward the yard)
		add_child(bar)
	for y: float in [0.35, 1.2, ARCH_SPRING - 0.1]:
		var band := Mats.mesh(Geo.box(CELL_GATE.x, 0.07, 0.05), _iron_mat, true)
		band.position = at + Vector3.UP * y
		add_child(band)


## Iron bars across a gateway (`at`: its foot, in the wall's middle; `across`: along the wall), `size` wide and
## high, with crossbars (a few bars missing, one bent).
func _gate_bars(at: Vector3, across: Vector3, size: Vector2) -> void:
	var along_x := absf(across.x) > 0.5
	# the bars
	var count := int(roundf(size.x / 0.2))
	for i in count:
		if i == 2 or i == count - 3:
			continue  # missing
		var off := -size.x / 2.0 + (i + 0.5) * size.x / count
		var bar := Mats.mesh(Geo.cylinder(0.03, 0.03, size.y, 6), _iron_mat, true)
		bar.position = at + across * off + Vector3.UP * (size.y / 2.0)
		if i == count >> 1:
			bar.rotation = across * 0.3  # bent (toward the yard)
		add_child(bar)
	for y: float in [0.35, size.y * 0.5, size.y - 0.3]:
		var band := Mats.mesh(Geo.box(size.x, 0.07, 0.05) if along_x else Geo.box(0.05, 0.07, size.x), _iron_mat, true)
		band.position = at + Vector3.UP * y
		add_child(band)


# ----- the yard -----

func _add_paths() -> void:
	var h := HALF
	var mat := Mats.lambert(Mats.PAVING, 0xffffff, PAVING_TEX, PAVING_REPEAT)
	var rects := _paving_rects()
	mat.set_shader_parameter("rects", rects)
	mat.set_shader_parameter("rect_count", rects.size())
	mat.set_shader_parameter("slab_map", PAVING_SLABS)
	mat.set_shader_parameter("breakup", PAVING_BREAKUP)
	mat.set_shader_parameter("edge_keep", PAVING_EDGE_KEEP)
	_slabs = PAVING_SLABS.get_image()
	var paving := Mats.mesh(Geo.floor_plane(2 * h + 2.0, 2 * h + 2.0), mat)
	paving.position = Vector3(0, 0.012, 0)
	add_child(paving)


## The paths, as rectangles (xz: min x, min z, max x, max z).
func _paving_rects() -> Array[Vector4]:
	var h := HALF
	return [
		Vector4(-PATH_W / 2.0, -h, PATH_W / 2.0, h + 0.3),               # the south wall to the cell
		Vector4(-h - 1.0, WEST_GATE_Z - PATH_W / 2.0, 0.0, WEST_GATE_Z + PATH_W / 2.0),  # the west gate to it
		Vector4(-PLAZA / 2.0, WEST_GATE_Z - PLAZA / 2.0, PLAZA / 2.0, WEST_GATE_Z + PLAZA / 2.0),  # where they cross
	]


## How far inside the paths a point is (metres; negative outside), as the paving shader has it.
func _paving_inside(p: Vector2) -> float:
	var best := -1e3
	for r in _paving_rects():
		best = maxf(best, minf(minf(p.x - r.x, r.z - p.x), minf(p.y - r.y, r.w - p.y)))
	return best


## Whether a slab of the paving lies at (x, z), as the paving shader draws it: -1 where none does, else how far in from
## the slab's edge the spot is (0 in the middle of a joint to 1 well inside it).
func _paving_at(x: float, z: float) -> float:
	var tp := Vector2(x, z) * PAVING_REPEAT
	var w := _slabs.get_width()
	var ht := _slabs.get_height()
	var u := tp.x - floorf(tp.x)
	var v := (1.0 - tp.y) - floorf(1.0 - tp.y)
	var slab := _slabs.get_pixel(mini(int(u * w), w - 1), mini(int(v * ht), ht - 1))
	var tile := Vector2(floorf(tp.x), floorf(tp.y))
	var centre := (tile + Vector2(slab.r, slab.g) * (255.0 / 170.0) - Vector2(0.25, 0.25)) / PAVING_REPEAT
	var r := fposmod(slab.b + fposmod(tile.x * 0.6180339 + tile.y * 0.4142136, 1.0), 1.0)
	var vary := 0.2 * sin(centre.x * 1.1 + 0.5) * sin(centre.y * 0.8 + 1.9) + 0.1 * sin(centre.x * 2.7 + centre.y * 1.9)
	var keep := clampf(PAVING_EDGE_KEEP + (_paving_inside(centre) + vary) / PAVING_BREAKUP, 0.0, 0.96)
	if not keep > r:
		return -1.0
	return clampf((slab.a * 255.0 - 16.0) / 239.0, 0.0, 1.0)


## A broken column, and drums fallen off it.
func _add_props() -> void:
	# the column: a stump of the pillar (its base and two drums), solid at its base
	_place_piece(PILLAR, "stump_2", Vector3(COLUMN_AT.x, 0.0, COLUMN_AT.y))
	_solid.append(Rect2(COLUMN_AT - Vector2.ONE * PILLAR_W / 2.0, Vector2.ONE * PILLAR_W))
	# ... and three of its drums, fallen in a row, each on its side, turned a little its own way
	var along := Vector3(cos(DRUMS_YAW), 0.0, -sin(DRUMS_YAW))
	var spin: Array[float] = [0.4, 2.1, 4.0]
	var skew: Array[float] = [0.08, -0.12, 0.2]
	var gap: Array[float] = [0.0, 0.1, 0.22]
	for i in 3:
		var at := DRUMS_AT + along * (i * DRUM_H + gap[i]) + Vector3.UP * (DRUM_R - 0.03)
		var drum := _place_piece(PILLAR, "drum", at)
		drum.basis = Basis(Vector3.UP, DRUMS_YAW + skew[i]) * Basis(Vector3.BACK, PI / 2.0) * Basis(Vector3.UP, spin[i])
	var last := DRUMS_AT + along * (3.0 * DRUM_H + gap[2])  # (their far end)
	_solid.append(Rect2(DRUMS_AT.x, minf(DRUMS_AT.z, last.z), last.x - DRUMS_AT.x, absf(last.z - DRUMS_AT.z)).grow(DRUM_R))


# ----- outside -----

func _add_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var spots: Array[Vector2] = []
	# the close row: behind the north wall (west to east), then the west wall (north to south)
	var back := HALF + PLAIN_T
	var t := -FOREST_REACH
	while t <= FOREST_REACH:
		spots.append(Vector2(t, -back - rng.randf_range(WALL_ROW.x, WALL_ROW.y)))
		t += ROW_STEP * rng.randf_range(0.8, 1.2)
	t = -FOREST_REACH
	while t <= FOREST_REACH:
		spots.append(Vector2(-back - rng.randf_range(WALL_ROW.x, WALL_ROW.y), t))
		t += ROW_STEP * rng.randf_range(0.8, 1.2)
	# the rest, on a jittered grid
	var x := -FOREST_REACH
	while x <= FOREST_REACH:
		var z := -FOREST_REACH
		while z <= FOREST_REACH:
			spots.append(Vector2(x + rng.randf_range(-0.4, 0.4) * FOREST_STEP, z + rng.randf_range(-0.4, 0.4) * FOREST_STEP))
			z += FOREST_STEP
		x += FOREST_STEP
	var forest := Forest.new()
	add_child(forest)
	for at in spots:
		var size := rng.randf_range(OAK_SCALE.x, OAK_SCALE.y)
		var turn := rng.randf() * TAU
		if at.length() > FOREST_REACH or not _tree_fits(at, size) or not _tree_seen(at, size):
			continue
		var crowded := false
		for other in _trunks:
			if Vector2(other.x, other.y).distance_to(at) < TRUNK_GAP:
				crowded = true
				break
		if crowded:
			continue
		forest.add_tree(Vector3(at.x, -0.05, at.y), size, turn)
		_trunks.append(Vector3(at.x, at.y, 0.9 * size))
	forest.build()


## True when some of a tree of `size`, its trunk at `at`, is on screen with the Hades camera somewhere it can go:
## the camera's target moves within CameraRig.ISO_REACH_RIGHT and ISO_REACH_UP of the middle (along the screen), so
## the screen sweeps a rectangle; the tree (its crown taken as a ball OAK_REACH across, from OAK_CROWN of the way up
## to its top, and its trunk) is seen when that rectangle comes within its reach.
func _tree_seen(at: Vector2, size: float) -> bool:
	var back := Vector3(sin(CameraRig.ISO_YAW), 0.0, cos(CameraRig.ISO_YAW))
	var fwd := -(back * cos(CameraRig.ISO_PITCH) + Vector3.UP * sin(CameraRig.ISO_PITCH))
	var right := Vector3(back.z, 0.0, -back.x)
	var up := right.cross(fwd)
	var target := Vector3(0.0, 0.6, 0.0)
	var half := Vector2(CameraRig.ISO_SIZE * VIEW_ASPECT / 2.0 + CameraRig.ISO_REACH_RIGHT,
		CameraRig.ISO_SIZE / 2.0 + CameraRig.ISO_REACH_UP * absf(back.dot(up))) + Vector2.ONE * VIEW_MARGIN
	var sweep := Rect2(Vector2(-half.x, target.dot(up) - half.y), half * 2.0)
	var top := OAK_H * size
	var reach := OAK_REACH * size
	for h: float in [0.0, OAK_CROWN * top + reach, top - reach]:
		var p := Vector3(at.x, maxf(h, 0.0), at.y)
		if _rect_distance(sweep, Vector2(p.dot(right), p.dot(up))) < (reach if h > 0.0 else 0.5):
			return true
	return false


## True where a tree of `size` (OAK_SCALE) may stand, its trunk at `at` (see the forest's rules above OAK).
func _tree_fits(at: Vector2, size: float) -> bool:
	var reach := OAK_REACH * size
	var walls := Rect2(-HALF - PLAIN_T, -HALF - PLAIN_T, 2.0 * (HALF + PLAIN_T), 2.0 * (HALF + PLAIN_T))
	if walls.grow(TRUNK_OFF).has_point(at):
		return false
	# its crown hides no ground in the yard (but the far strips): seen from the camera, a point h up covers the
	# ground h / tan(pitch) further along the view, so the crown (OAK_CROWN of the way up to its top) sweeps over
	# this band
	var yard := Rect2(-HALF + FAR_STRIP, -HALF + FAR_STRIP, 2.0 * HALF - FAR_STRIP, 2.0 * HALF - FAR_STRIP)
	var look := -Vector2(sin(CameraRig.ISO_YAW), cos(CameraRig.ISO_YAW))
	var top := OAK_H * size
	var from := at + look * (OAK_CROWN * top / tan(CameraRig.ISO_PITCH))
	var to := at + look * (top / tan(CameraRig.ISO_PITCH))
	for i in 11:
		if _rect_distance(yard, from.lerp(to, i / 10.0)) < reach:
			return false
	# no shade on the west gate: the sun's shadow of its crown (up to its top / tan(elevation) long; its leafy edge
	# let through: the crown taken as 0.6 of its reach) misses it
	var sun := Vector2(sin(SUN_AZIMUTH), cos(SUN_AZIMUTH)).normalized()
	var gate := Vector2(-HALF - PLAIN_T / 2.0, WEST_GATE_Z)
	var along := (at - gate).dot(sun)
	var off := absf((at - gate).cross(sun))
	if along > 0.0 and along < top / tan(SUN_ELEVATION) + reach and off < 0.6 * reach + WEST_GATE.x / 2.0:
		return false
	return true


## How far a point is from a rectangle (0 inside it).
static func _rect_distance(r: Rect2, p: Vector2) -> float:
	var d := Vector2(maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x), maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y))
	return d.length()


func _add_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Mats.srgb(SUN_HEX)
	sun.light_energy = Lights.energy(SUN_INTENSITY)
	sun.light_specular = 0.0
	sun.basis = Basis.looking_at(-_toward_sun(), Vector3.UP)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 45.0
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.6
	add_child(sun)


func _toward_sun() -> Vector3:
	return Vector3(sin(SUN_AZIMUTH) * cos(SUN_ELEVATION), sin(SUN_ELEVATION), cos(SUN_AZIMUTH) * cos(SUN_ELEVATION))


## Soft shafts of sunlight slanting down into the yard, turned to face the Hades camera.
func _add_shafts() -> void:
	var up := _toward_sun()
	var to_cam := Vector3(sin(CameraRig.ISO_YAW) * cos(CameraRig.ISO_PITCH), sin(CameraRig.ISO_PITCH), cos(CameraRig.ISO_YAW) * cos(CameraRig.ISO_PITCH))
	var across := up.cross(to_cam).normalized()
	var facing := across.cross(up).normalized()
	# the low sun through the west gate: where its rays land, and the way back to the gate
	var feet: Array[Vector3] = [Vector3(-3.6, 0, WEST_GATE_Z - 0.9), Vector3(-4.4, 0, WEST_GATE_Z + 0.3), Vector3(-3.0, 0, WEST_GATE_Z + 1.2)]
	var widths: Array[float] = [0.9, 1.3, 0.8]
	for i in feet.size():
		var m := ShaderMaterial.new()
		m.shader = Mats.SHAFT
		m.render_priority = Mats.ORDER_SHAFT
		m.set_shader_parameter("color", Vector3(1.0, 0.68, 0.36))
		m.set_shader_parameter("opacity", 0.13)
		var length := 7.5
		var mi := Mats.mesh(Geo.plane(widths[i], length), m)
		mi.transform = Transform3D(Basis(across, up, facing), feet[i] + up * (length / 2.0))
		mi.extra_cull_margin = 4.0
		add_child(mi)


# ----- grass -----

## Grass clumps over the yard (short and patchy, thicker along the walls, thin on the paths) and outside
## it, on three MultiMeshes (plain, with white flowers, with purple ones).
func _add_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var kinds: Array[Clumps] = []  # (one per sprite)
	for k in GRASS_TEX.size():
		kinds.append(Clumps.new())
	var x := -GRASS_REACH
	while x <= GRASS_REACH:
		var z := -GRASS_REACH
		while z <= GRASS_REACH:
			var p := Vector3(x + rng.randf_range(-0.22, 0.22), 0.0, z + rng.randf_range(-0.22, 0.22))
			var at := _grass_at(p)
			if at.x > 0.0 and rng.randf() < at.x:
				var hgt := at.y * rng.randf_range(0.8, 1.2)
				var wide := rng.randf_range(0.85, 1.15)
				var spin := rng.randf() * TAU
				var k := rng.randf_range(0.82, 1.14)
				var yellow := rng.randf() * rng.randf() * 0.12
				var tint := Color(k * (1.0 + yellow), k, k * (1.0 - yellow))
				var roll := rng.randf()
				var sprite := PLAIN_KINDS[rng.rand_weighted(PackedFloat32Array(PLAIN_TALL if at.y > 0.4 else PLAIN_LOW))]
				if roll < FLOWER_SHARE.x:
					sprite = WHITE_FLOWERS
				elif roll < FLOWER_SHARE.x + FLOWER_SHARE.y:
					sprite = PURPLE_FLOWERS
				var size := hgt * GRASS_HEIGHT[sprite] / (1.0 - 2.0 * GRASS_PAD[sprite])  # (its card, border and all)
				var turn := Basis(Vector3.UP, spin).scaled(Vector3(size * wide, size, size * wide))
				kinds[sprite].xf.append(Transform3D(turn, p))
				kinds[sprite].tint.append(tint)
			z += GRASS_STEP
		x += GRASS_STEP
	for k in kinds.size():
		var mat := Mats.lambert(Mats.GRASS, GRASS_HEX, GRASS_TEX[k])
		_grass_mats.append(mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _grass_clump(GRASS_ASPECT[k], GRASS_PAD[k]).to_mesh()
		mm.instance_count = kinds[k].xf.size()
		for i in kinds[k].xf.size():
			mm.set_instance_transform(i, kinds[k].xf[i])
			mm.set_instance_color(i, kinds[k].tint[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


## Grass at a spot: Vector2(the chance a clump grows there, its height in metres); 0 chance where none does.
func _grass_at(p: Vector3) -> Vector2:
	var h := HALF
	var n := _noise.get_noise_2d(p.x, p.z)
	var inside := absf(p.x) < h - 0.15 and absf(p.z) < h - 0.15
	if inside:
		var near := minf(h - absf(p.x), h - absf(p.z))
		var edge := 1.0 - smoothstep(0.3, 3.2, near)
		var chance := clampf(0.05 + 0.55 * edge + 0.35 * n, 0.0, 0.8)
		var hgt := lerpf(0.22, 0.55, edge) * (0.85 + 0.3 * (n * 0.5 + 0.5))
		var slab := _paving_at(p.x, p.z)
		if slab >= 0.0:  # on a slab: a little in its joints
			chance = 0.3 * (1.0 - slab) * (1.0 - slab)
			hgt = 0.2
		elif _paving_inside(Vector2(p.x, p.z)) > -0.4:  # where a slab is missing: weeds in the hole
			chance = maxf(chance, 0.5)
			hgt = maxf(hgt, 0.3)
		for r in _solid:
			if r.grow(0.15).has_point(Vector2(p.x, p.z)):
				return Vector2.ZERO
		return Vector2(chance, hgt)
	if absf(p.x) < h + 1.25 and absf(p.z) < h + 1.25:
		return Vector2.ZERO  # the walls
	var outside := p.z > h + 1.25 or p.x > h + 1.25 or (p.x < -h - 1.25 and absf(p.z - WEST_GATE_Z) < 5.0)
	if not outside:
		return Vector2.ZERO  # behind the tall walls: out of sight
	for t in _trunks:
		if Vector2(p.x - t.x, p.z - t.y).length() < t.z:
			return Vector2.ZERO
	return Vector2(clampf(0.55 + 0.4 * n, 0.0, 1.0), 0.45 + 0.3 * (n * 0.5 + 0.5))


## One clump: three crossed cards, 1 m high and `aspect` m wide, sunk by `pad` m (its sprite's clear border) so the
## plant's foot is at y = 0 (UV.y 0 at the root, 1 at the tip).
static func _grass_clump(aspect: float, pad: float) -> Geo.Data:
	var g := Geo.Data.new()
	var foot := Vector3.DOWN * pad
	for k in 3:
		var a := k * PI / 3.0
		var d := Vector3(cos(a), 0.0, sin(a)) * (aspect / 2.0)
		var b := g.pos.size()
		g.add(foot - d, Vector3.UP, Vector2(0, 0))
		g.add(foot + d, Vector3.UP, Vector2(1, 0))
		g.add(foot - d + Vector3.UP, Vector3.UP, Vector2(0, 1))
		g.add(foot + d + Vector3.UP, Vector3.UP, Vector2(1, 1))
		g.tri(b, b + 1, b + 2)
		g.tri(b + 2, b + 1, b + 3)
	return g
