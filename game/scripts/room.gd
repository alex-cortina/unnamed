class_name Room
extends Stage
## Level 1: the overgrown prison yard. A 27 x 27 courtyard of pale sandstone in the evening sun,
## taken over by grass: a barred arch in the north wall, a barred gate in the west wall, sandstone
## paths breaking up into the grass (a broken column and its fallen drums: COLUMN). Its walls,
## paving, grass, ivy and forest are painted art (ChatGPT, Meshy); rocks and rubble are to come. A
## dense forest of oaks stands all round, as close as it can without hiding the yard from the
## camera.
##
## The Hades camera (CameraRig) looks in from the south-east, so the south and east walls
## face it: they are as tall as the others, and dither away where they hide the player, as in
## Hades (NEAR_TALL; false: low ledges, the east one full height with the old camera, key C).

const WALL_H := 4.2
const LOW_H := 0.7  # the low near walls; their caps sit on top, 0.9 high

# the north wall: one arch-wall module in its middle (art/models/prison: a Meshy wall section with an arched
# doorway, made by wall_module.py --scale 5.2), plain wall cut from the same module on either side
# (this stage's art is loaded when the stage is made, not when the game starts: as const preloads, every stage's art
# loaded at start, whichever level was played)
var ARCH_WALL: PackedScene = load("res://assets/props/prison/arch_wall.glb") as PackedScene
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
var PLAIN_WALL: PackedScene = load("res://assets/props/prison/plain_wall.glb") as PackedScene
const LONG_W := 3.843
const MID_W := 2.804
const SHORT_W := 2.243
const CUT_IN := 0.2
# ... and "post": an end pillar joined to its mirror image, finished at both ends (a gate post)
const POST_W := 0.725
const PLAIN_T := 0.59  # their thickness at their pillars (their plain wall 0.45)
# the near walls (south and east, facing the camera): tall (NEAR_TALL), the plain pieces, dithered away (FADE_MAX of
# them, over FADE_TIME s) where they hide the player from the camera (a ray from his feet, middle and head toward
# it, through a piece's box grown by FADE_MARGIN), as in Hades; or low: the same pieces' broken tops (wall_module.py
# --above 2.75: all of them above 2.75 m, moved down to the ground), 0.56 to 1.16 m high, their open feet just under
# the ground ("long" 0.60 m high at its cut end, "short" 0.90 m, their pillars 0.89 to 0.91 m); LOW_T thick either way
const NEAR_TALL := true
const FADE_MAX := 0.7
const FADE_TIME := 0.15
const FADE_MARGIN := 0.3
const FADE_AT: Array[float] = [0.3, 1.0, 1.7]  # heights on the player the rays leave from
var LOW_PIECES: PackedScene = load("res://assets/props/prison/low_pieces.glb") as PackedScene
const LOW_T := 0.59
const LOW_SINK := 0.04
# each piece's width, and whether its cut end is its west (-x) end (else its east end)
const PIECE_W: Dictionary[String, float] = {"long": LONG_W, "long_m": LONG_W, "mid": MID_W, "mid_m": MID_W,
	"short": SHORT_W, "short_m": SHORT_W}
const CUT_WEST: Dictionary[String, bool] = {"long": true, "mid": true, "short_m": true, "long_m": false, "mid_m": false,
	"short": false}
# the rows of pieces fill their stretch of wall exactly (_fill_row: as many long pieces as fit, a mid or short one
# or two among them, each join's overlap within CUT_GIVE of CUT_IN), of pieces with their cut ends one way (all the
# joins a cut end into a pillar): CUT_WEST_KINDS or CUT_EAST_KINDS (long, mid, short)
const CUT_GIVE := 0.12
const CUT_WEST_KINDS: Array[String] = ["long", "mid", "short_m"]
const CUT_EAST_KINDS: Array[String] = ["long_m", "mid_m", "short"]
# the pillar (art/models/prison: a Meshy pillar, textured from the arch wall's picture, made by pillar.py): the whole
# one ("pillar", 3.7 m, as tall as the walls), stumps of it ("stump_1" to "stump_5": its base and 1 to 5 drums) and a
# drum ("drum", centred on its middle); its base's width, a drum's height and radius (pillar.py SIZE, JOINTS)
var PILLAR: PackedScene = load("res://assets/props/prison/pillar.glb") as PackedScene
const PILLAR_W := 0.876
const DRUM_H := 0.49
const DRUM_R := 0.334
const COLUMN_AT := Vector2(-4.6, 3.6)  # the broken column
const DRUMS_AT := Vector3(4.1, 0.0, 2.2)  # the first of its fallen drums; the rest follow it along DRUMS_YAW
const DRUMS_YAW := 0.35
const COLUMN := false  # the column and its drums placed (off for now: round among the walls' blocks; maybe later)
# the gates' iron (art/textures/prison: ChatGPT's iron-chatgpt.png, made seamless by make_tile.py): its texture, metres
# per repeat of it, and its colour multiplied
var IRON_TEX: Texture2D = load("res://assets/textures/prison/iron.png") as Texture2D
const IRON_TILE := 0.9
const IRON_HEX := 0xffffff
# the arch wall's barred doorway, and the gate in the west wall (its z: where the west wall's two rows and its
# posts fit, each row's cut end CUT_IN into a post)
const CELL_GATE := Vector2(1.1, 2.09)  # width, height
const WEST_GATE_Z := 0.28
const WEST_GATE := Vector2(2.6, 3.66)  # (as high as its posts, their spear tips just under their tops)

# the ground: a painted, seamless texture (art/textures/prison: ChatGPT's, made seamless by make_tile.py), this many
# metres per tile
var GROUND_TEX: Texture2D = load("res://assets/textures/prison/ground_grass.png") as Texture2D
const GROUND_TILE := 6.0

# the paths: paving from the cell, and from the west gate, to where they cross in the middle
const PATH_W := 2.6  # (the west gate's width)
const PLAZA := 4.4  # a square of paving where they cross
# ... paved with a painted, seamless texture of rows of sandstone slabs (art/textures/prison: ChatGPT's, made in the
# walls' fork, made seamless by make_tile.py --crop-y 17:1170), laid in world space so the slabs run on where the
# paths meet: this many metres per tile across x (its rows of slabs 0.6 m deep, like the walls' blocks), and its
# height over its width (make_tile.py ASPECT)
var PAVING_TEX: Texture2D = load("res://assets/textures/prison/sandstone_paving.png") as Texture2D
const PAVING_TILE := 4.4
const PAVING_ASPECT := 0.9561
const PAVING_REPEAT := Vector2(1.0 / PAVING_TILE, 1.0 / (PAVING_TILE * PAVING_ASPECT))
# ... its slab map (art/textures/prison/slab_map.py: which slab each pixel is on), so whole slabs are kept or dropped:
# the share kept rises from PAVING_EDGE_KEEP on the paths' edges by 1 every PAVING_BREAKUP metres inwards, up to 96%
# (see PAVING in lit.gdshaderinc; _paving_at repeats it)
var PAVING_SLABS: Texture2D = load("res://assets/textures/prison/sandstone_paving_slabs.png") as Texture2D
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
const HEMI_INTENSITY := 2.4

# the grass: candidates on a jittered grid, kept by density (see _grass_at)
const GRASS_STEP := 0.5
const GRASS_REACH := HALF + 12.0  # metres from the middle the grass grows out to
const FLOWER_SHARE := Vector2(0.04, 0.025)  # of the clumps: with white flowers, with purple ones
# ... each clump one of six painted sprites (art/textures/prison: ChatGPT's grass-sprites-chatgpt.png, cut by
# cut_sprites.py): short, medium, tall, with white flowers, with purple flowers, broad-leaved weeds; for each, its width
# over its height, its plant's height against the medium one's, and its clear border (of its height; cut_sprites.py
# SPRITE)
var GRASS_TEX: Array[Texture2D] = [
	load("res://assets/textures/prison/grass_0.png") as Texture2D, load("res://assets/textures/prison/grass_1.png") as Texture2D,
	load("res://assets/textures/prison/grass_2.png") as Texture2D, load("res://assets/textures/prison/grass_3.png") as Texture2D,
	load("res://assets/textures/prison/grass_4.png") as Texture2D, load("res://assets/textures/prison/grass_5.png") as Texture2D]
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
const FOREST_REACH := HALF + 25.0
# ... and first, a close row along the far walls (the part of the forest the camera sees most): trunks WALL_ROW
# metres behind them (a range), about ROW_STEP apart; no two trunks closer than TRUNK_GAP
const WALL_ROW := Vector2(1.5, 3.0)
const ROW_STEP := 3.6
const TRUNK_GAP := 2.4
# ... and the undergrowth outside the near (south and east) walls (forest.gd's loose cards over a dark core), right up
# to the walls, so the yard reads as a clearing cut into the forest: its top UNDER_BASE m up at the walls, rising
# UNDER_RISE m per metre out, lumpy (UNDER_LUMP m of noise, from nothing at the walls), up to UNDER_MAX; never so high
# that, seen from the Hades camera, it covers the low walls' tops (LOW_TOP up at their lowest); its cards UNDER_GAP
# apart, over a core laid on a grid UNDER_CELL m square, as far as the screen can reach
const UNDER_BASE := 0.3
const UNDER_RISE := 0.8
const UNDER_LUMP := 1.8
const UNDER_MAX := 5.5
const UNDER_GAP := 0.7
const UNDER_CELL := 0.5
const LOW_TOP := 0.56
# ... the widest screen it is made for (width over height), and a margin round the screen, in metres
const VIEW_ASPECT := 2.0
const VIEW_MARGIN := 1.0

# the ivy (art/models/prison: ChatGPT's ivy-sprites-chatgpt.png, cut by cut_sprites.py --row --match: recoloured to
# the grass sprites' palette): curtains of it hanging from the walls' broken tops (measured from their pieces'
# meshes), flat on the faces the camera sees (the far walls' inner faces, the near walls' outer ones), tinted as the
# grass. They grow in masses, as a designer would place them (see _ivy_masses): the biggest in the corners, masses
# framing the arch and the west gate, and a few smaller ones along long bare stretches; each mass a few overlapping
# curtains, the longest in its middle, shorter to its edges. None over the west gate, only short ones over the
# arch's doorway (their strands ending above it). The sprites' sizes in pixels, and their clear border (of their
# height), at IVY_PX metres per pixel (so the leaves are the same size on all), each scaled by IVY_SCALE's range
var IVY: Array[Texture2D] = [
	load("res://assets/props/prison/ivy_0.png") as Texture2D, load("res://assets/props/prison/ivy_1.png") as Texture2D,
	load("res://assets/props/prison/ivy_2.png") as Texture2D, load("res://assets/props/prison/ivy_3.png") as Texture2D]
const IVY_SIZE: Array[Vector2] = [Vector2(252, 768), Vector2(454, 344), Vector2(507, 773), Vector2(433, 590)]
const IVY_PAD: Array[float] = [0.0104, 0.0233, 0.0103, 0.0136]
const IVY_PX := 0.0045
const IVY_SCALE := Vector2(0.85, 1.05)
const IVY_LONG: Array[int] = [0, 2]  # (the sprites by length: long, medium, short)
const IVY_MEDIUM: Array[int] = [3]
const IVY_SHORT: Array[int] = [1]
# ... the masses: in the corners IVY_CORNER m wide (a range), framing the arch and gate IVY_FRAME, and between them
# IVY_FILL wide, with bare stone IVY_BARE m wide (a range) between each and the next; each curtain overlapping the one
# before by IVY_OVERLAP of its width (a range)
const IVY_CORNER := Vector2(2.6, 4.0)
const IVY_FRAME := Vector2(1.4, 2.2)
const IVY_FILL := Vector2(1.4, 3.2)
const IVY_BARE := Vector2(0.7, 2.2)
const IVY_OVERLAP := Vector2(0.25, 0.45)
const IVY_OVER := 0.06  # metres its top leaves reach over the wall's top
const IVY_OUT := 0.03   # metres off the wall's face
# ... and each curtain drapes, hanging from the wall's top every IVY_COLUMN m along it, and goes on up over the wall's
# edge and across its top, IVY_BACK_OVER past its back edge (painted with the curtain sprite's own top part, at most
# IVY_TOP_BAND of it, so its leaves carry on over the edge and end in its ragged top edge)
const IVY_COLUMN := 0.1
const IVY_BACK_OVER := 0.12
const IVY_TOP_BAND := 0.45

## Which camera a piece belongs to (see set_cutaway).
enum Part { ALWAYS, OLD_CAMERA, CUTAWAY }


## Grass clumps of one kind: their transforms and tints.
class Clumps:
	var xf: Array[Transform3D] = []
	var tint: Array[Color] = []


var _wall_mat: ShaderMaterial
var _cap_mat: ShaderMaterial
var _grass_mats: Array[ShaderMaterial] = []
var _old_nodes: Array[Node3D] = []
var _cut_nodes: Array[Node3D] = []
var _solid: Array[Rect2] = []
var _old_solid: Array[Rect2] = []
var _cut_solid: Array[Rect2] = []
var _noise := FastNoiseLite.new()
var _slabs: Image  # (PAVING_SLABS, read by _paving_at)
var _trunks: Array[Vector3] = []  # the forest's trees: x, z, and their trunk's radius (no grass on it)
var _fading: Array[MeshInstance3D] = []  # the near walls' pieces and ivy, dithered away where they hide the player ...
var _fade_box: Array[AABB] = []  # ... their boxes, in world space (from the first tick) ...
var _fade: Array[float] = []  # ... how far faded each is ...
var _fade_lead: Array[int] = []  # ... and the wall piece it fades with (its own index: a piece; -1: not yet found)
var _wall_meshes: Array[MeshInstance3D] = []  # every wall piece (for the ivy: the walls' tops and faces)


func _ready() -> void:
	Stage.set_atmosphere(HAZE_HEX, HAZE_DENSITY, SKY_HEX, HEMI_SKY_HEX, HEMI_GROUND_HEX, HEMI_INTENSITY)
	RenderingServer.global_shader_parameter_set(&"grade_amount", 1.0)  # (the painted look: resolve.gdshader)
	var wall_tex := ProcTextures.prison_wall()
	_wall_mat = Mats.lambert(Mats.LIT_ROOM, 0xffffff, wall_tex)
	_cap_mat = Mats.lambert(Mats.LIT_ROOM, 0xc8c0b0, wall_tex)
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


func tick(dt: float, _time: float) -> void:
	_tick_fade(dt)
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
	_add_ivy()
	if COLUMN:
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
	_arch_gate(Vector3(ARCH_X, 0.0, zc))
	var arch_end := ARCH_WALL_W / 2.0 - CUT_IN
	_fill_lay(PLAIN_WALL, CUT_WEST_KINDS, corner - arch_end, Vector3(arch_end, 0.0, zc), 0.0, Part.ALWAYS)
	_fill_lay(PLAIN_WALL, CUT_EAST_KINDS, corner - arch_end, Vector3(-corner, 0.0, zc), 0.0, Part.ALWAYS)
	# the west wall: two rows of plain pieces, their fronts to the yard, a gate post either side of the gate (each row's
	# cut end in a post), iron bars between the posts
	var xc := -h - PLAIN_T / 2.0
	var g0 := WEST_GATE_Z - WEST_GATE.x / 2.0
	var g1 := WEST_GATE_Z + WEST_GATE.x / 2.0
	var south_post := g1 + POST_W - CUT_IN  # (each row's cut end CUT_IN into its post)
	var north_post := g0 - POST_W + CUT_IN
	var north_end := -h - 0.03  # (against the north wall's end pillar)
	_fill_lay(PLAIN_WALL, CUT_EAST_KINDS, corner - south_post, Vector3(xc, 0.0, corner), PI / 2.0, Part.ALWAYS)
	_fill_lay(PLAIN_WALL, CUT_WEST_KINDS, north_post - north_end, Vector3(xc, 0.0, north_post), PI / 2.0, Part.ALWAYS)
	_place_piece(PLAIN_WALL, "post", Vector3(xc, 0.0, g1 + POST_W / 2.0), PI / 2.0)
	_place_piece(PLAIN_WALL, "post", Vector3(xc, 0.0, g0 - POST_W / 2.0), PI / 2.0)
	_west_gate(Vector3(xc, 0, WEST_GATE_Z), Vector3.BACK, Vector3.RIGHT, WEST_GATE)
	# the near walls: rows of pieces, their fronts to the camera; tall ones fade where they hide the player (the low
	# east one, with the old camera, a full-height block instead)
	# (the south wall from its west end, hidden in the west wall, to its end pillar at the south-east corner; the east
	# wall from its south end, hidden in that corner, north to its north end, in the north wall)
	var south_from := -h - 0.27
	var east_from := h + 0.415
	var east_to := -h - CUT_IN
	var scene := PLAIN_WALL if NEAR_TALL else LOW_PIECES
	var y := 0.0 if NEAR_TALL else -LOW_SINK
	_fill_lay(scene, CUT_WEST_KINDS, corner - south_from, Vector3(south_from, y, h + LOW_T / 2.0), 0.0, Part.ALWAYS, NEAR_TALL)
	_fill_lay(scene, CUT_WEST_KINDS, east_from - east_to, Vector3(h + LOW_T / 2.0, y, east_from), PI / 2.0,
		Part.ALWAYS if NEAR_TALL else Part.CUTAWAY, NEAR_TALL)
	if not NEAR_TALL:
		_block(1, WALL_H, 2 * h, h + 0.5, WALL_H / 2, 0, null, false, true, Part.OLD_CAMERA)
		_block(1.3, 0.25, 2 * h, h + 0.5, WALL_H + 0.125, 0, _cap_mat, false, true, Part.OLD_CAMERA)


## A Meshy wall module (its foot's middle at `at`, turned `yaw` about the vertical), lit as the room is, in the
## shadows that fall on it.
func _place(scene: PackedScene, at: Vector3, yaw: float, part: Part = Part.ALWAYS) -> void:
	var node := scene.instantiate() as Node3D
	node.position = at
	node.rotation.y = yaw
	for n in node.find_children("*", "MeshInstance3D", true, false):
		WandererSkinned.setup_mesh(n as MeshInstance3D)
		Mats.use_shader(n as MeshInstance3D, Mats.LIT_PROP)
		_wall_meshes.append(n as MeshInstance3D)
	add_child(node)
	_register(node, part)


## One piece (the mesh named `piece`) of a file of Meshy pieces, its foot's middle at `at`, turned `yaw` about the
## vertical, in the shadows that fall on it. With `fading`, it fades where it hides the player (see NEAR_TALL).
func _place_piece(scene: PackedScene, piece: String, at: Vector3, yaw: float = 0.0, part: Part = Part.ALWAYS,
		fading: bool = false) -> Node3D:
	var node := scene.instantiate() as Node3D
	for n in node.find_children("*", "MeshInstance3D", true, false):
		if n.name != piece:
			n.free()
			continue
		var mi := n as MeshInstance3D
		WandererSkinned.setup_mesh(mi)
		Mats.use_shader(mi, Mats.LIT_WALL_FADE if fading else Mats.LIT_PROP)
		if scene == PLAIN_WALL:
			_wall_meshes.append(mi)
		if fading:
			_fading.append(mi)
			_fade.append(0.0)
			_fade_lead.append(_fading.size() - 1)
	node.position = at
	node.rotation.y = yaw
	add_child(node)
	_register(node, part)
	return node


## A row of wall pieces (`names`, in order along the pieces' own east), the first one's west end at `start`, turned
## `yaw` about the vertical. Where a cut end meets an end pillar it goes `overlap` into it; two pillars just touch.
## With `fading`, they fade where they hide the player.
func _lay_row(scene: PackedScene, names: Array[String], start: Vector3, yaw: float, part: Part, fading: bool = false,
		overlap: float = CUT_IN) -> void:
	var east := Vector3(cos(yaw), 0.0, -sin(yaw))
	var along := 0.0
	for i in names.size():
		var piece := names[i]
		if i > 0:
			assert(not (CUT_WEST[piece] and not CUT_WEST[names[i - 1]]), "two cut ends meet in a row of wall pieces")
			if CUT_WEST[piece] or not CUT_WEST[names[i - 1]]:
				along -= overlap
		_place_piece(scene, piece, start + east * (along + PIECE_W[piece] / 2.0), yaw, part, fading)
		along += PIECE_W[piece]


## A row of wall pieces of `kinds` (see CUT_WEST_KINDS) filling `length` m exactly from `start` (as _lay_row lays it).
func _fill_lay(scene: PackedScene, kinds: Array[String], length: float, start: Vector3, yaw: float, part: Part,
		fading: bool = false) -> void:
	var names: Array[String] = []
	var overlap := _fill_row(length, kinds, names)
	_lay_row(scene, names, start, yaw, part, fading, overlap)


## Picks the pieces (of `kinds`: long, mid, short) for a row `length` m long, into `names`: the fewest that fill it
## (their joins' overlaps within CUT_GIVE of CUT_IN), as many long ones as can be, the others spread among them.
## Returns the overlap at each join.
static func _fill_row(length: float, kinds: Array[String], names: Array[String]) -> float:
	var w: Array[float] = [PIECE_W[kinds[0]], PIECE_W[kinds[1]], PIECE_W[kinds[2]]]
	var best := Vector3i(-1, 0, 0)
	var best_score := INF
	for a in 16:
		for b in 3:
			for c in 3:
				var n := a + b + c
				if n == 0:
					continue
				var slack := length - (a * w[0] + b * w[1] + c * w[2] - CUT_IN * (n - 1))
				if absf(slack) > CUT_GIVE * maxf(n - 1, 0.25):
					continue
				var score := n * 10.0 + b + c * 2.0 + absf(slack)
				if score < best_score:
					best_score = score
					best = Vector3i(a, b, c)
	assert(best.x >= 0, "no row of wall pieces fills %.2f m" % length)
	names.clear()
	for i in best.x:
		names.append(kinds[0])
	var others: Array[String] = []
	for i in best.y:
		others.append(kinds[1])
	for i in best.z:
		others.append(kinds[2])
	for i in others.size():  # (spread among the long ones)
		names.insert(roundi(float(i + 1) * names.size() / (others.size() + 1)), others[i])
	var count := names.size()
	var total := best.x * w[0] + best.y * w[1] + best.z * w[2]
	return CUT_IN if count < 2 else (total - length) / (count - 1)


## Hangs the ivy on the four walls (see IVY).
func _add_ivy() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2718
	var mats: Array[ShaderMaterial] = []
	for tex in IVY:
		mats.append(Mats.lambert(Mats.IVY, GRASS_HEX, tex))
	var sides := _wall_sides()
	for s in sides.size():
		var side := sides[s]
		var a: Vector3 = side[0]
		var n: Vector3 = side[1]
		var mid: Vector3 = side[2]
		var fades: bool = side[3]
		var profile := _wall_profile(a, n, mid)
		if profile.is_empty():
			continue
		var n_out := 0.0
		for mass in _ivy_masses(s, profile, rng):
			# its curtains, from one edge to the other, each overlapping the one before; how long each hangs follows
			# its place in the mass (longest in the middle) and the mass's weight
			var t := mass.x - mass.y / 2.0
			var last := false
			while not last:
				var sc := rng.randf_range(IVY_SCALE.x, IVY_SCALE.y)
				var guess := IVY_SIZE[1].x * IVY_PX * sc
				var place := absf(t + guess / 2.0 - mass.x) / (mass.y / 2.0)
				var reach := mass.z * (1.0 - 0.6 * minf(place, 1.0)) + rng.randf_range(-0.12, 0.12)
				var kinds := IVY_LONG if reach > 0.68 else (IVY_MEDIUM if reach > 0.4 else IVY_SHORT)
				var k := kinds[rng.randi_range(0, kinds.size() - 1)]
				var w := IVY_SIZE[k].x * IVY_PX * sc
				if t + w >= mass.x + mass.y / 2.0:  # (the last: it ends at the mass's edge)
					t = maxf(mass.x + mass.y / 2.0 - w, mass.x - mass.y / 2.0)
					last = true
				_hang_ivy(k, sc, t, t + w, a, n, profile, mats[k], fades, n_out)
				n_out = fmod(n_out + 0.005, 0.015)  # (overlapping ones a hair apart: they do not flicker)
				t += w * (1.0 - rng.randf_range(IVY_OVERLAP.x, IVY_OVERLAP.y))


## Where the ivy grows on wall `s` (_wall_sides: 0 north, 1 west, 2 south, 3 east; its profile: _wall_profile): masses, as Vector3(middle, width, weight: 0..1, how long its middle curtains hang). One in each
## corner (hugging it: the wall's ends), one either side of the arch and one over it (north), one either side of the
## west gate (west), then the stretches between them filled with more, bare stone between each (IVY_BARE).
func _ivy_masses(s: int, profile: Dictionary, rng: RandomNumberGenerator) -> Array[Vector3]:
	var tops: PackedFloat32Array = profile["top"]
	var from: float = profile["from"]
	var lo := INF
	var hi := -INF
	for i in tops.size():
		if tops[i] > 0.0:
			lo = minf(lo, from + i * 0.1)
			hi = maxf(hi, from + (i + 1) * 0.1)
	var masses: Array[Vector3] = []
	for end: float in [lo, hi]:
		var w := rng.randf_range(IVY_CORNER.x, IVY_CORNER.y)
		var inward := 1.0 if end == lo else -1.0
		masses.append(Vector3(end + inward * (w / 2.0 + 0.05), w, rng.randf_range(0.85, 1.0)))
	if s == 0:  # the arch
		var t := ARCH_X  # (along the north wall, a: +x)
		for way: float in [-1.0, 1.0]:
			var w := rng.randf_range(IVY_FRAME.x, IVY_FRAME.y)
			masses.append(Vector3(t + way * (CELL_GATE.x / 2.0 + 0.35 + w / 2.0), w, rng.randf_range(0.7, 0.9)))
		masses.append(Vector3(t, CELL_GATE.x + 0.4, 0.3))
	if s == 1:  # the west gate (along the west wall, a: -z)
		for way: float in [-1.0, 1.0]:
			var edge := -WEST_GATE_Z + way * (WEST_GATE.x / 2.0 + POST_W)
			var w := rng.randf_range(IVY_FRAME.x, IVY_FRAME.y)
			masses.append(Vector3(edge + way * (w / 2.0 + 0.1), w, rng.randf_range(0.65, 0.9)))
	masses.sort_custom(func(p: Vector3, q: Vector3) -> bool: return p.x < q.x)
	var fill: Array[Vector3] = []
	for i in masses.size() - 1:
		var gap_to := masses[i + 1].x - masses[i + 1].y / 2.0
		var t := masses[i].x + masses[i].y / 2.0 + rng.randf_range(IVY_BARE.x, IVY_BARE.y)
		while true:
			var w := rng.randf_range(IVY_FILL.x, IVY_FILL.y)
			if t + w + IVY_BARE.x > gap_to:
				break
			fill.append(Vector3(t + w / 2.0, w, rng.randf_range(0.45, 0.9)))
			t += w + rng.randf_range(IVY_BARE.x, IVY_BARE.y)
	masses.append_array(fill)
	return masses


## The four walls: for each, the way along it (a), the way the camera sees it from (n: its ivy faces that way), its
## middle line, whether it fades, the share of it its ivy covers.
func _wall_sides() -> Array[Array]:
	var h := HALF
	return [
		[Vector3.RIGHT, Vector3.BACK, Vector3(0.0, 0.0, -h - ARCH_WALL_D / 2.0), false, 0.85],  # north, inner face
		[Vector3.FORWARD, Vector3.RIGHT, Vector3(-h - PLAIN_T / 2.0, 0.0, 0.0), false, 0.85],  # west, inner face
		[Vector3.RIGHT, Vector3.BACK, Vector3(0.0, 0.0, h + LOW_T / 2.0), NEAR_TALL, 0.65],  # south, outer face
		[Vector3.FORWARD, Vector3.RIGHT, Vector3(h + LOW_T / 2.0, 0.0, 0.0), NEAR_TALL, 0.65],  # east, outer face
	]


## A piece that fades with the near wall piece it is on (ivy; found on the first tick).
func _add_follower(mi: MeshInstance3D) -> void:
	_fading.append(mi)
	_fade.append(0.0)
	_fade_lead.append(-1)


## One ivy curtain (sprite k, scaled by sc) along a wall from t0 to t1 (along `a`; its profile: _wall_profile), `out`
## m further off the wall than IVY_OUT, unless it would hang over the west gate; over the arch's doorway it is cut
## short. It drapes: every IVY_COLUMN m along it, it hangs from the wall's top there (so it covers the stone: none
## pokes through), and goes on over the top and across it, past its back edge (see IVY_TOP).
func _hang_ivy(k: int, sc: float, t0: float, t1: float, a: Vector3, n: Vector3, profile: Dictionary, mat: ShaderMaterial,
		fading: bool, out: float) -> void:
	var tops: PackedFloat32Array = profile["fine_top"]
	var fronts: PackedFloat32Array = profile["front"]
	var backs: PackedFloat32Array = profile["back"]
	var from: float = profile["from"]
	var front := -INF
	var back := INF
	var lowest := INF
	for i in range(int((t0 - from) / 0.1), int((t1 - from) / 0.1) + 1):
		if i < 0 or i >= tops.size() or tops[i] <= 0.0:
			return  # (off the wall's end, or a gap in it: the west gate)
		front = maxf(front, fronts[i])
		back = minf(back, backs[i])
		lowest = minf(lowest, tops[i])
	if front == -INF or back == INF:
		return
	var full := IVY_SIZE[k].y * IVY_PX * sc  # (the sprite's height at this scale: the same size of leaf everywhere)
	var hgt := full
	# over the arch's doorway: the strands end above it
	var mid_t := (t0 + t1) / 2.0
	if n == Vector3.BACK and front < 0.0 and absf((a * mid_t).x - ARCH_X) < (t1 - t0) / 2.0 + CELL_GATE.x / 2.0 + 0.2:
		var room := lowest + IVY_OVER - (ARCH_TOP + 0.15)
		if room < 0.6:
			return
		hgt = minf(hgt, room)
	hgt = minf(hgt, lowest + IVY_OVER - 0.05)
	var w := (t1 - t0) * hgt / full
	var pad := IVY_PAD[k] * hgt
	var depth := front - back + IVY_OUT + IVY_BACK_OVER
	var band := minf(depth / full, IVY_TOP_BAND)
	var cols := maxi(int(ceilf(w / IVY_COLUMN)), 1)
	var face := Geo.Data.new()
	var over := Geo.Data.new()
	for c in cols + 1:
		var x := -w / 2.0 + w * c / cols
		var b := clampi(int((mid_t + x - from) / 0.1), 0, tops.size() - 1)
		var plant_top := tops[b] + IVY_OVER
		var u := float(c) / cols
		face.add(Vector3(x, plant_top + pad, 0.0), Vector3.BACK, Vector2(u, 1.0))
		face.add(Vector3(x, plant_top + pad - hgt, 0.0), Vector3.BACK, Vector2(u, 0.0))
		var y := plant_top - 0.03 + out
		over.add(Vector3(x, y, 0.0), Vector3.UP, Vector2(u, 1.0 - band))
		over.add(Vector3(x, y, -depth), Vector3.UP, Vector2(u, 1.0))
		if c > 0:
			var q := 2 * c
			# (the face: as Geo.plane winds it; the top: counter-clockwise from above, so its lit front faces up)
			face.tri(q - 2, q - 1, q)
			face.tri(q - 1, q + 1, q)
			over.tri(q - 2, q, q - 1)
			over.tri(q - 1, q, q + 1)
	var turn := Basis(a, Vector3.UP, n)
	var at := a * mid_t + n * (front + IVY_OUT + out)
	for g: Geo.Data in [face, over]:
		var mi := Mats.mesh(g, mat, true)
		mi.transform = Transform3D(turn, at)
		add_child(mi)
		if fading:
			_add_follower(mi)


## A wall's top and face, every 0.1 m along it (along `a`, from its start `from`): "top" (the highest point of its
## pieces within 0.3 m, 0 where none stands), "fine_top" (within 0.2 m), "front" and "back" (how far its faces stand
## out there, along `n`, 0.8 m up and more), from the vertices of the wall pieces whose middle is on the wall's line (through `mid`).
func _wall_profile(a: Vector3, n: Vector3, mid: Vector3) -> Dictionary:
	var from := -HALF - 2.0
	var count := int((2.0 * HALF + 4.0) / 0.1) + 1
	var tops := PackedFloat32Array()
	var fronts := PackedFloat32Array()
	var backs := PackedFloat32Array()
	tops.resize(count)
	fronts.resize(count)
	backs.resize(count)
	fronts.fill(-INF)
	backs.fill(INF)
	var found := false
	for mi in _wall_meshes:
		var xf := mi.global_transform
		if absf((xf.origin - mid).dot(n)) > 0.6:
			continue
		found = true
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in verts:
			var p := xf * v
			var b := int((p.dot(a) - from) / 0.1)
			if b < 0 or b >= count:
				continue
			tops[b] = maxf(tops[b], p.y)
			if p.y > 0.8:
				fronts[b] = maxf(fronts[b], p.dot(n))
				backs[b] = minf(backs[b], p.dot(n))
	if not found:
		return {}
	# (each 0.1 m holds only some of the vertices: the highest within 0.3 m, and within 0.2 m; the furthest out and
	# back within 0.3 m)
	var near_tops := PackedFloat32Array()
	var fine_tops := PackedFloat32Array()
	var near_fronts := PackedFloat32Array()
	var near_backs := PackedFloat32Array()
	near_tops.resize(count)
	fine_tops.resize(count)
	near_fronts.resize(count)
	near_backs.resize(count)
	for i in count:
		var top := 0.0
		var fine := 0.0
		var front := -INF
		var back := INF
		for j in range(maxi(i - 3, 0), mini(i + 4, count)):
			top = maxf(top, tops[j])
			front = maxf(front, fronts[j])
			back = minf(back, backs[j])
			if absi(j - i) <= 2:
				fine = maxf(fine, tops[j])
		near_tops[i] = top
		fine_tops[i] = fine
		near_fronts[i] = front
		near_backs[i] = back
	return {"top": near_tops, "fine_top": fine_tops, "front": near_fronts, "back": near_backs, "from": from}


## Fades the near walls' pieces that hide the player from the camera (see NEAR_TALL), and brings back the rest.
func _tick_fade(dt: float) -> void:
	if _fading.is_empty() or focus == null:
		return
	if _fade_box.is_empty():
		for mi in _fading:
			_fade_box.append((mi.global_transform * mi.get_aabb()).grow(FADE_MARGIN))
		_link_fades()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for i in _fading.size():
		if _fade_lead[i] != i:
			continue  # (it fades with its wall piece, below)
		var hides := false
		for hgt in FADE_AT:
			var p := focus.global_position + Vector3.UP * hgt
			var to_cam := cam.global_basis.z if cam.projection == Camera3D.PROJECTION_ORTHOGONAL \
				else (cam.global_position - p).normalized()
			if _fade_box[i].intersects_ray(p, to_cam) != null:
				hides = true
				break
		_fade[i] = move_toward(_fade[i], FADE_MAX if hides else 0.0, dt * FADE_MAX / FADE_TIME)
		_fading[i].set_instance_shader_parameter(&"fade", _fade[i])
	for i in _fading.size():
		if _fade_lead[i] != i:
			_fade[i] = _fade[_fade_lead[i]]
			_fading[i].set_instance_shader_parameter(&"fade", _fade[i])


## Finds the wall piece each follower (ivy) is on: the one under its middle (seen from above, within
## 0.25 m); one on none fades on its own.
func _link_fades() -> void:
	for i in _fading.size():
		if _fade_lead[i] >= 0:
			continue
		_fade_lead[i] = i
		var p := _fading[i].global_position
		for j in _fading.size():
			if _fade_lead[j] != j or _fading[j].get_parent() == self:
				continue  # (only the wall pieces, which sit in their model's node)
			var box := _fade_box[j].grow(0.25 - FADE_MARGIN)
			if p.x >= box.position.x and p.x <= box.end.x and p.z >= box.position.z and p.z <= box.end.z:
				_fade_lead[i] = j
				break


## How long a row of wall pieces is, laid by _lay_row.
func _row_length(names: Array[String]) -> float:
	var length := 0.0
	for i in names.size():
		if i > 0 and (CUT_WEST[names[i]] or not CUT_WEST[names[i - 1]]):
			length -= CUT_IN
		length += PIECE_W[names[i]]
	return length


## The arch's gate: a barred door filling the doorway (`at`: its foot, in the wall's middle), its top rail following
## the arch (ARCH_SPRING, rounding up to ARCH_TOP), with two rails, hinges on its left, a lock plate on its right, and
## one bar bowed toward the yard.
func _arch_gate(at: Vector3) -> void:
	var g := Geo.Data.new()
	var across := Vector3.RIGHT
	var toward := Vector3.BACK  # (into the yard)
	var half := CELL_GATE.x / 2.0 - 0.02
	# the frame: stiles, the arched top rail (in straight pieces round the curve), the rails
	for way: float in [-1.0, 1.0]:
		_beam(g, _gp(at, across, toward, way * (half - 0.03), -0.05), _gp(at, across, toward, way * (half - 0.03), ARCH_SPRING + 0.02), across, 0.06, 0.05)
	var arc := 10
	for k in arc:
		var x0 := -half + 0.03 + (2.0 * half - 0.06) * k / arc
		var x1 := -half + 0.03 + (2.0 * half - 0.06) * (k + 1) / arc
		_beam(g, _gp(at, across, toward, x0, _arch_top(x0, half) - 0.03), _gp(at, across, toward, x1, _arch_top(x1, half) - 0.03), toward, 0.05, 0.07, false)
	for y: float in [0.2, 1.05]:
		_beam(g, _gp(at, across, toward, -half + 0.03, y), _gp(at, across, toward, half - 0.03, y), toward, 0.045, 0.08, false)
	# the bars, up into the arched rail; the middle one bowed toward the yard between the rails
	var count := 6
	for i in count:
		var x := -half + 0.03 + (2.0 * half - 0.06) * (i + 1) / (count + 1)
		var y1 := _arch_top(x, half) - 0.03
		if i == 3:
			_bowed(g, _gp(at, across, toward, x, -0.05), _gp(at, across, toward, x, 0.2), _gp(at, across, toward, x, 1.05), _gp(at, across, toward, x, y1), toward * 0.1, across)
		else:
			_beam(g, _gp(at, across, toward, x, -0.05), _gp(at, across, toward, x, y1), across, 0.042, 0.042)
	# hinges (knuckles into the wall's side) and a lock plate
	for y: float in [0.35, 1.35]:
		_beam(g, _gp(at, across, toward, -half - 0.06, y - 0.07), _gp(at, across, toward, -half - 0.06, y + 0.07), across, 0.07, 0.07)
		_beam(g, _gp(at, across, toward, -half - 0.06, y), _gp(at, across, toward, -half + 0.08, y), toward, 0.03, 0.06, false)
	_beam(g, _gp(at, across, toward, half - 0.13, 0.95, 0.03), _gp(at, across, toward, half - 0.13, 1.13, 0.03), across, 0.14, 0.04)
	_add_iron(g)


## The west gate: a double gate of barred leaves filling the gateway (`at`: its foot, in the wall's middle; `across`:
## along the wall; `toward`: into the yard), `size` wide and high: stiles, four rails, bars with spear tips over the
## top rail; one bar broken off (its stubs left), two bars prised apart between the low rails.
func _west_gate(at: Vector3, across: Vector3, toward: Vector3, size: Vector2) -> void:
	var g := Geo.Data.new()
	var rails: Array[float] = [0.22, 1.35, 2.45, size.y - 0.42]
	var bar_top := size.y - 0.2
	for leaf: float in [-1.0, 1.0]:
		var outer := leaf * (size.x / 2.0 - 0.05)
		var inner := leaf * 0.035
		# stiles, with a pyramid cap
		for x: float in [outer, inner]:
			_beam(g, _gp(at, across, toward, x, -0.05), _gp(at, across, toward, x, bar_top - 0.05), across, 0.07, 0.06)
			_spear(g, _gp(at, across, toward, x, bar_top - 0.05), across, toward, 0.08, 0.1)
		for y in rails:
			_beam(g, _gp(at, across, toward, outer, y), _gp(at, across, toward, inner, y), toward, 0.045, 0.09, false)
		# the bars
		var count := 7
		for i in count:
			var x := lerpf(inner, outer, (i + 1.0) / (count + 1.0))
			if leaf > 0.0 and i == 4:  # broken off: a stub on the low rail, and its top still over the high one
				_beam(g, _gp(at, across, toward, x, rails[0]), _gp(at, across, toward, x, rails[0] + 0.14), across, 0.042, 0.042)
				_beam(g, _gp(at, across, toward, x, rails[-1] - 0.1), _gp(at, across, toward, x, bar_top), across, 0.042, 0.042)
				_spear(g, _gp(at, across, toward, x, bar_top), across, toward, 0.07, 0.15)
				continue
			if leaf < 0.0 and (i == 2 or i == 3):  # prised apart between the low rails
				var way := -1.0 if i == 2 else 1.0
				_bowed(g, _gp(at, across, toward, x, -0.05), _gp(at, across, toward, x, rails[0]), _gp(at, across, toward, x, rails[1]), _gp(at, across, toward, x, bar_top), across * (way * 0.07), across)
			else:
				_beam(g, _gp(at, across, toward, x, -0.05), _gp(at, across, toward, x, bar_top), across, 0.042, 0.042)
			_spear(g, _gp(at, across, toward, x, bar_top), across, toward, 0.07, 0.15)
	_add_iron(g)


## Where the arch's gate's top rail is, `x` along it (its half width `half`).
static func _arch_top(x: float, half: float) -> float:
	var u := clampf(x / half, -1.0, 1.0)
	return ARCH_SPRING + (ARCH_TOP - 0.04 - ARCH_SPRING) * sqrt(maxf(0.0, 1.0 - u * u))


## A point on a gate: `x` along it (`across`), `y` up, `z` toward the yard (`toward`), from its foot `at`.
static func _gp(at: Vector3, across: Vector3, toward: Vector3, x: float, y: float, z: float = 0.0) -> Vector3:
	return at + across * x + Vector3.UP * y + toward * z


## The gates' iron, as one mesh (IRON: its painted, rusty texture; UVs in texture repeats), casting shadows.
func _add_iron(g: Geo.Data) -> void:
	add_child(Mats.mesh(g, Mats.lambert(Mats.LIT_ROOM_SMOOTH, IRON_HEX, IRON_TEX), true))


## A bar from a to d, straight to b and from c, bowed by `bow` (at its most) between b and c, in 6 straight pieces.
static func _bowed(g: Geo.Data, a: Vector3, b: Vector3, c: Vector3, d: Vector3, bow: Vector3, side: Vector3) -> void:
	_beam(g, a, b, side, 0.042, 0.042)
	var last := b
	for k in range(1, 7):
		var f := k / 6.0
		var q := b.lerp(c, f) + bow * sin(f * PI)
		_beam(g, last, q, side, 0.042, 0.042)
		last = q
	_beam(g, c, d, side, 0.042, 0.042)


## A square iron bar to `g` from `a` to `b`, `w` wide along `side` (square to the bar) and `h` deep, flat faced. Its
## texture runs along it (its rust streaks down a standing bar) if `streaks_along`, else across it (a rail's).
static func _beam(g: Geo.Data, a: Vector3, b: Vector3, side: Vector3, w: float, h: float, streaks_along: bool = true) -> void:
	var length := a.distance_to(b)
	if length < 1e-4:
		return
	var d := (b - a) / length
	var sd := (side - d * side.dot(d)).normalized()
	var td := d.cross(sd)
	var corners: Array[Vector3] = [sd * (w / 2.0) + td * (h / 2.0), -sd * (w / 2.0) + td * (h / 2.0),
		-sd * (w / 2.0) - td * (h / 2.0), sd * (w / 2.0) - td * (h / 2.0)]
	var off := Vector2(fposmod(a.x * 1.37 + a.z * 2.11, 1.0), fposmod(a.y * 0.73 + a.x * 0.51, 1.0))
	var run := length / IRON_TILE
	for i in 4:
		var c0 := corners[i]
		var c1 := corners[(i + 1) % 4]
		var wide := c0.distance_to(c1) / IRON_TILE
		var n := ((c0 + c1) / 2.0).normalized()
		var u0 := off.x + i * 0.25
		var uv: Array[Vector2] = [Vector2(u0, off.y), Vector2(u0 + wide, off.y), Vector2(u0 + wide, off.y + run), Vector2(u0, off.y + run)]
		if not streaks_along:
			uv = [Vector2(off.x, u0), Vector2(off.x, u0 + wide), Vector2(off.x + run, u0 + wide), Vector2(off.x + run, u0)]
		_quad(g, [a + c0, a + c1, b + c1, b + c0], uv, n)
	var cap: Array[Vector2] = [off, off + Vector2(w, 0.0) / IRON_TILE, off + Vector2(w, h) / IRON_TILE, off + Vector2(0.0, h) / IRON_TILE]
	for k in 2:
		var at := a if k == 0 else b
		_quad(g, [at + corners[0], at + corners[1], at + corners[2], at + corners[3]], cap, -d if k == 0 else d)


## A four-sided spear tip to `g`, its square base `w` wide at `base`, `h` high (flat faced).
static func _spear(g: Geo.Data, base: Vector3, across: Vector3, toward: Vector3, w: float, h: float) -> void:
	var apex := base + Vector3.UP * h
	var c: Array[Vector3] = [base + (across + toward) * (w / 2.0), base + (-across + toward) * (w / 2.0),
		base + (-across - toward) * (w / 2.0), base + (across - toward) * (w / 2.0)]
	for i in 4:
		var a := c[i]
		var b := c[(i + 1) % 4]
		var n := (b - a).cross(apex - a).normalized()
		if n.dot((a + b) / 2.0 - base) < 0.0:
			n = -n
		var k := g.pos.size()
		g.add(a, n, Vector2(0.0, 0.0))
		g.add(b, n, Vector2(w / IRON_TILE, 0.0))
		g.add(apex, n, Vector2(w / 2.0 / IRON_TILE, h / IRON_TILE))
		if (b - a).cross(apex - a).dot(n) >= 0.0:
			g.tri(k, k + 1, k + 2)
		else:
			g.tri(k, k + 2, k + 1)


## A flat four-cornered face to `g` (corners in order round it), facing `n` (its winding made to match).
static func _quad(g: Geo.Data, p: Array[Vector3], t: Array[Vector2], n: Vector3) -> void:
	var k := g.pos.size()
	for i in 4:
		g.add(p[i], n, t[i])
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) >= 0.0:
		g.tri(k, k + 1, k + 2)
		g.tri(k, k + 2, k + 3)
	else:
		g.tri(k, k + 2, k + 1)
		g.tri(k, k + 3, k + 2)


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
		Vector4(-PATH_W / 2.0, -h, PATH_W / 2.0, WEST_GATE_Z),  # the cell to where they cross (not on to the south wall,
		                                                      # where it went nowhere: the user's call)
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
	# (no leaf or branch inside the walls below their tops: the tallest, the arch wall's, is 3.98 m)
	forest.keep_out = Rect2(Vector2(-HALF - PLAIN_T, -HALF - ARCH_WALL_D),
		Vector2(2.0 * HALF + PLAIN_T + LOW_T, 2.0 * HALF + ARCH_WALL_D + LOW_T))
	forest.keep_out_top = 4.1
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
	_add_undergrowth(forest)
	forest.build()


## The undergrowth outside the near walls (see UNDER_BASE): its core, a height field on a grid, and its cards, on a
## jittered grid over it, each lit by the core's normal there.
func _add_undergrowth(forest: Forest) -> void:
	var reach := FOREST_REACH
	var n := int(2.0 * reach / UNDER_CELL) + 1
	var heights := PackedFloat32Array()
	heights.resize(n * n)
	for i in n:
		for j in n:
			heights[i * n + j] = _under_height(-reach + i * UNDER_CELL, -reach + j * UNDER_CELL)
	var core := Geo.Data.new()
	for i in n - 1:
		for j in n - 1:
			var hs: Array[float] = [heights[i * n + j], heights[(i + 1) * n + j], heights[i * n + j + 1], heights[(i + 1) * n + j + 1]]
			if hs.min() < 0.0:
				continue
			var x0 := -reach + i * UNDER_CELL
			var z0 := -reach + j * UNDER_CELL
			var b := core.pos.size()
			for k in 4:
				var px := x0 + (k % 2) * UNDER_CELL
				var pz := z0 + (k >> 1) * UNDER_CELL
				core.add(Vector3(px, hs[k], pz), _under_normal(px, pz), Vector2(px, pz))
			core.tri(b, b + 2, b + 1)
			core.tri(b + 1, b + 2, b + 3)
	forest.add_core(core)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var x := -reach
	while x <= reach:
		var z := -reach
		while z <= reach:
			var px := x + rng.randf_range(-0.35, 0.35) * UNDER_GAP
			var pz := z + rng.randf_range(-0.35, 0.35) * UNDER_GAP
			var hgt := _under_height(px, pz)
			if hgt >= 0.0:
				# smaller near the walls; each card's top edge (half its size up the screen, turned) kept under the
				# height that still shows the walls' tops; the hollows between the lumps in shade
				var outer := HALF + LOW_T
				var out := Vector2(maxf(px - outer, 0.0), maxf(pz - outer, 0.0)).length()
				var size := rng.randf_range(Forest.CARD_SIZE.x, Forest.CARD_SIZE.y) * lerpf(0.55, 1.0, smoothstep(0.0, 3.0, out))
				var nrm := _under_normal(px, pz)
				var y := minf(hgt + 0.15, _under_cap(px, pz) - 0.75 * size)
				var shade := lerpf(0.45, 0.95, _under_lump(px, pz)) * rng.randf_range(0.85, 1.05)
				forest.add_card(Vector3(px, y, pz), nrm, size, shade)
			z += UNDER_GAP
		x += UNDER_GAP


## The undergrowth's height at (x, z) (see UNDER_BASE); -1 where there is none: inside the near walls' outer faces,
## or off every screen the Hades camera can show (with a margin, so its edges never show).
func _under_height(x: float, z: float) -> float:
	var outer := HALF + LOW_T
	if x <= outer and z <= outer:
		return -1.0
	if not (_seen(Vector3(x, 0.0, z), 3.0) or _seen(Vector3(x, UNDER_MAX, z), 3.0)):
		return -1.0
	var out := Vector2(maxf(x - outer, 0.0), maxf(z - outer, 0.0)).length()
	var hgt := UNDER_BASE + UNDER_RISE * out + UNDER_LUMP * _under_lump(x, z) * smoothstep(0.0, 2.5, out)
	return minf(minf(hgt, _under_cap(x, z)), UNDER_MAX)


## The undergrowth's lumps at (x, z): 0 in a hollow to 1 on a top.
func _under_lump(x: float, z: float) -> float:
	return _noise.get_noise_2d(x * 1.7, z * 1.7) * 0.5 + 0.5


## The highest anything outside the near walls may be at (x, z) and still, seen from the Hades camera, leave the
## low walls' tops in sight (INF where it never covers them): a point h up covers the ground h / tan(pitch) further
## along the view (toward the north-west), and the view from here enters the walls' outer square after `t` metres.
func _under_cap(x: float, z: float) -> float:
	var outer := HALF + LOW_T
	var t := sqrt(2.0) * maxf(x - outer, z - outer)
	var at := Vector2(x, z) - Vector2.ONE * t / sqrt(2.0)
	if t < 0.0 or at.x < -outer or at.y < -outer:
		return INF
	return LOW_TOP - 0.06 + tan(CameraRig.ISO_PITCH) * t


## The undergrowth's normal at (x, z), from its heights round it.
func _under_normal(x: float, z: float) -> Vector3:
	var e := UNDER_CELL
	var h0 := _under_height(x, z)
	var hx := _under_height(x + e, z)
	var hz := _under_height(x, z + e)
	if hx < 0.0:
		hx = h0 - (_under_height(x - e, z) - h0)
	if hz < 0.0:
		hz = h0 - (_under_height(x, z - e) - h0)
	return Vector3(h0 - hx, e, h0 - hz).normalized()


## True when a point is on screen with the Hades camera somewhere it can go, or within `margin` metres of it (see
## _tree_seen).
func _seen(p: Vector3, margin: float) -> bool:
	var back := Vector3(sin(CameraRig.ISO_YAW), 0.0, cos(CameraRig.ISO_YAW))
	var fwd := -(back * cos(CameraRig.ISO_PITCH) + Vector3.UP * sin(CameraRig.ISO_PITCH))
	var right := Vector3(back.z, 0.0, -back.x)
	var up := right.cross(fwd)
	var half := Vector2(CameraRig.ISO_SIZE * VIEW_ASPECT / 2.0 + CameraRig.ISO_REACH_RIGHT,
		CameraRig.ISO_SIZE / 2.0 + CameraRig.ISO_REACH_UP * absf(back.dot(up))) + Vector2.ONE * VIEW_MARGIN
	var sweep := Rect2(Vector2(-half.x, Vector3(0.0, 0.6, 0.0).dot(up) - half.y), half * 2.0)
	return _rect_distance(sweep, Vector2(p.dot(right), p.dot(up))) < margin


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
	var feet: Array[Vector3] = [Vector3(-HALF + 5.4, 0, WEST_GATE_Z - 0.9), Vector3(-HALF + 4.6, 0, WEST_GATE_Z + 0.3),
		Vector3(-HALF + 6.0, 0, WEST_GATE_Z + 1.2)]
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
	if _under_height(p.x, p.z) >= 0.0:
		return Vector2.ZERO  # under the undergrowth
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
