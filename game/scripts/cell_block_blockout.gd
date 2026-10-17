class_name CellBlockBlockout
extends Node3D
## Room 1's blockout for its target picture (concepts/forest-prison/cell-block-target-v1.jpg; the user's calls,
## 2026-10-10): plain shapes, before any art, laid out like the picture and checked from the game camera. The room
## stands on a high stone base over a forest floor far below; pines and huge old trunks stand all round, never between
## the camera and the floor; an old tree grows through the back corner, its roots over the floor; roots climb over the
## low front-right wall; a second crate by the barrel. All in world space (the room itself is turned: ROOM_YAW).
## Only the second crate blocks movement (CRATE); roots on the floor are walked over.

const FOREST_FLOOR := -7.0  # m: the forest floor, far below the room's floor (0)
const BASE := Rect2(-8.4, -8.4, 16.8, 21.2)  # the stone base's footprint (x, z): under the whole room, cells too
const CRATE := Rect2(4.86, -6.11, 1.1, 1.1)   # the second (big) crate (x, z): measured, by the barrel (BIG_CRATE)
const STONE := 0x77736a
const STONE_DARK := 0x5a574f
const GROUND := 0x2b3227
const BARK := 0x4a3524
const ROOT := 0x5c4129
const PINE := 0x2c4630
const WOOD := 0x7a5230

## Every spot below is measured from the target picture (2026-10-10: art/opening-cell-block/blockout-v1/): the
## picture lined up with the game camera on five points both show (the two gate torches, the cell torch, the floor
## grate, the barrel; each within 20 px of 2752), then each feature read off it. Spots on the floor are exact to about
## half a metre. Heights are the game's own (the painting draws its walls 2.4 to 5.9 m tall: no height is read off it).
## Things on a wall are pinned to that wall; the forest stands on FOREST_FLOOR.
const BIG_CRATE := Vector3(5.41, 0.0, -5.56)
const KIT_CRATE := preload("res://assets/props/act1-kit/crate.glb")
## The rest of the old props, as the Act 1 kit's (models/act1-kit, built in code, 2026-10-11), on the old ones' spots:
## [scene, (x, z), size, turn (degrees)]. The barrel and small crate in the right corner (the target picture's spots),
## the grate in the floor's middle, the bed in the start cell (its length along z, as the old one).
const KIT_PROPS: Array = [
	[preload("res://assets/props/act1-kit/barrel.glb"), Vector2(6.64, -5.31), 0.95, 30.0],
	[preload("res://assets/props/act1-kit/grate.glb"), Vector2(0.8, 0.0), 1.0, 0.0],
	[preload("res://assets/props/act1-kit/bed.glb"), Vector2(1.05, 10.75), 1.0, 0.0],
]
## Pines: Vector3(x, z, height). Only those the picture shows.
const PINES: Array[Vector3] = [Vector3(-20.4, -5.0, 26), Vector3(-19.6, -7.9, 24), Vector3(-8.6, -17.2, 27),
	Vector3(7.2, -14.4, 25)]
## Huge old trunks: Vector3(x, z, radius), from the forest floor up past the walls.
const TRUNKS: Array[Vector3] = [Vector3(1.5, -13.9, 1.8), Vector3(13.3, -8.9, 1.7)]
## The corner tree (models/prison/corner-tree-v1, 2026-10-10: the user's ask, one piece for the back corner): an L of
## wall, its tall arm along the gate wall and its low arm along the back-right wall, a huge stump in the corner and its
## roots over both and over the floor. Fitted 4.85 m tall (the stump's top), its tall arm 3.3 m (0.65 below the gate
## wall) and its low arm 1.4 m (0.3 over the low wall): the piece's arms are 2.3 times apart in height, the room's
## walls 3.6, and this size runs the tall arm exactly from the corner to the gate. Measured from above (arms.py): the
## tall arm's stone faces the room 1.078 m back from the piece's front (of 1.295 at 1 m tall), the low arm's 0.455 m
## right of its middle. Turned a quarter (its back to the gate wall, its right to the back-right wall); both arms' stone
## faces on the walls' (-7.46). The stump stands about 0.8 m into the room from the corner: CORNER_TREE_BLOCK.
const CORNER_TREE := preload("res://assets/props/forest-prison/corner_tree.glb")
const CORNER_TREE_AT := Vector3(-2.23, 0.0, -5.25)
const CORNER_TREE_BLOCK := Rect2(-7.4, -7.4, 0.8, 0.75)
## The old tree's roots, the blockout's: [from, to, radius]. (Those from the old tree in the back corner are gone: the
## corner tree has its own.)
const ROOTS: Array = [
	# over the gate wall, left of the gate, onto the floor
	[Vector3(-8.0, 1.0, 3.6), Vector3(-7.1, 3.45, 3.6), 0.24],
	[Vector3(-7.1, 3.45, 3.6), Vector3(-6.75, 0.08, 3.0), 0.22],
	[Vector3(-6.75, 0.08, 3.0), Vector3(-7.13 + 0.4, 0.06, 2.19), 0.2],
	[Vector3(-6.73, 0.06, 2.19), Vector3(-3.3, 0.05, 0.66), 0.15],
	[Vector3(-6.0, 0.06, 1.75), Vector3(-2.94, 0.05, 3.36), 0.12],
	# over the back-right wall, in the middle
	[Vector3(-0.8, 3.45, -7.1), Vector3(-0.5, 0.08, -6.75), 0.18],
	[Vector3(-0.5, 0.08, -6.75), Vector3(0.63, 0.06, -6.15), 0.16],
	# the big root over the low front-right wall: up the stone base, over the wall, over the floor
	[Vector3(10.3, FOREST_FLOOR, -1.3), Vector3(8.4, -3.0, -2.5), 0.45],
	[Vector3(8.4, -3.0, -2.5), Vector3(7.1, 1.45, -1.0), 0.4],
	[Vector3(7.1, 1.45, -1.0), Vector3(5.88, 0.07, -0.26), 0.34],
	[Vector3(5.88, 0.07, -0.26), Vector3(4.4, 0.05, 0.99), 0.2],
	[Vector3(5.88, 0.07, -0.26), Vector3(5.66, 0.05, 2.95), 0.18],
	[Vector3(5.88, 0.07, -0.26), Vector3(6.6, 0.05, 2.86), 0.16],
]
## Broken blocks standing out of the stone base's right face (measured), and more along both faces the camera sees.
const BASE_BLOCKS: Array[Vector3] = [Vector3(8.4, -2.1, -1.9), Vector3(8.4, -2.6, -4.9)]

## The first real piece (models/prison/wall-section-v1: Voyager concept, Meshy model, 2026-10-10): the gate wall's two
## plain stretches, either side of the gate (the room is built without their old stones: build-prison.mjs
## --forest-walls). Each runs from the gate's shoulder (1.98 m out) to the corner pier (7.7 m), facing into the room,
## its front face on the old wall's inner face (x = -7.4). Stretched to the old wall's 3.95 m (the gate's arch reaches
## it): the model is 5.93 x 3.4 m, so its stones stand 16% taller than Meshy made them.
const WALL_SECTION := preload("res://assets/props/forest-prison/wall_section.glb")
const LIT_ROOM_GLTF := preload("res://shaders/lit_room_gltf.gdshader")
## The low wall (models/prison/low-wall-v1, 2026-10-10: the user's pick, two rows of stone and the caps, as the old low
## walls): the room's two low walls, each 14.4 m between its corner piers (inner faces at +-7.2), four sections a side.
## The back-right wall (z = -7.75) shows its front into the room; the front-right wall (x = +7.75) shows its outside to
## the camera, so its front faces out. Each stands where the old wall was (7.4 to 8.1 m out), its front on the face seen.
const LOW_WALL := preload("res://assets/props/forest-prison/low_wall.glb")
const LOW_WALL_SIZE := Vector2(3.68, 1.1)  # (wide, tall), as fitted (fit_fbx_piece.py --height 1.1)
## Each wall's span along it: both run on into the right corner, to 8.0 m (its pillar stands over the meeting).
## (the corner tree is gone, the user's call 2026-10-11: the back-right wall runs from the back corner's pillar again)
const BACK_LOW_SPAN := Vector2(-7.2, 8.0)    # the back-right wall, along x
const BACK_LOW_SECTIONS := 4
const FRONT_LOW_SPAN := Vector2(-8.0, 7.2)   # the front-right wall, along z
const LOW_WALL_SECTIONS := 4
const LOW_WALL_DEPTH := 0.569
## Below its caps, each Meshy wall stops short of its ends (measured, 2026-10-10: the caps overhang about 5 cm a side):
## lined up cap to cap, the stone between sections showed 10 cm gaps (the user saw them). So sections are lined up
## by their stone (*_BODY: its width below the caps); their caps overlap, every other one CAP_LIFT higher (no flicker).
const LOW_WALL_BODY := 3.58
const WALL_SECTION_BODY := 5.83
const CAP_LIFT := 0.003
## The corner pillar (models/prison/corner-pillar-v1, 2026-10-10): the room's three tall piers, each where the old one
## stood (build-prison.mjs, turned into the world), as tall as it was to the top of its cap. Fitted 4.2 m tall, it is
## 1.04 m wide below its cap (the old piers: 0.97), so only its height is fitted (at most 6%).
const CORNER_PILLAR := preload("res://assets/props/forest-prison/corner_pillar.glb")
const PILLAR_HEIGHT := 4.2
const PILLAR_DEPTH := 1.185
## (the left corner's, at (-7.7, 7.7), is gone: the user's call, 2026-10-10)
## (the back corner's is gone too: the corner tree stands there)
## (the back corner's is back: the corner tree is gone, the user's call 2026-10-11)
const TALL_PILLARS: Array[Vector3] = [Vector3(-7.7, 4.14, -7.7), Vector3(-0.7, 3.93, 7.7)]  # (x, top, z)
## The short pillar (models/prison/short-pillar-v1, 2026-10-10): the two short piers, where the low walls meet. Fitted
## 1.4 m tall (Meshy gave 308k triangles: cut to 100k), it is 0.89 m wide below its cap; the old piers were 0.97, so it is
## widened 9%, and fitted to each old pier's top.
const SHORT_PILLAR := preload("res://assets/props/forest-prison/short_pillar.glb")
const SHORT_PILLAR_HEIGHT := 1.4
const SHORT_PILLAR_DEPTH := 1.011
const SHORT_PILLAR_WIDEN := 1.09
## (the right corner's, at (7.7, -7.7), was taken out, then put back: the user's calls, 2026-10-10; the two low walls
## still run on into it)
const SHORT_PILLARS: Array[Vector3] = [Vector3(7.7, 1.51, 7.7), Vector3(7.7, 1.33, -7.7)]  # (x, top, z)
## The cell-arch wall (models/prison/cell-arch-wall-v1, 2026-10-10): the tall wall over the cells (z = +7.75), in its two
## stretches either side of the middle pier, each with its arch. Fitted 3.95 m tall (the old wall's), the model is
## 7.06 m wide below its caps, its hole 2.14 m wide, centred 1.33 m right of its middle (measured with rays: hole.py),
## its stone 0.95 m thick (squeezed to the old 0.7: CELL_WALL_DEPTH). The left stretch: as made, the hole on the old
## barred arch (x = -3.4), its ends in the corner pillar and the pier. The right stretch: turned round (its hole on
## the left), 15% wider, the hole on the old way out of the start cell (x = 2.25). The bars are sized to the holes
## (build-prison.mjs --forest-walls).
const CELL_ARCH_WALL := preload("res://assets/props/forest-prison/cell_arch_wall.glb")
const CELL_WALL_Z := 7.75
const CELL_WALL_HOLE := 1.33       # the hole's centre, right of the model's middle
const CELL_WALL_BODY_MID := 0.77   # the stone's middle, back from the model's front face (0.29 to 1.25)
const CELL_WALL_DEPTH := 0.73
const CELL_ARCHES: Array[Vector3] = [Vector3(-3.4, 1.0, 0.0), Vector3(2.25, 1.15, PI)]  # (hole x, width scale, turn)
## The gate arch (models/prison/gate-arch-v1, 2026-10-10): the gate between the gate wall's two sections. Fitted 3.95 m
## tall (Meshy gave about a million triangles: cut to 100k), it is 3.41 m wide below its caps, its hole 2.5 m wide, its
## top about 3.0 m up, its stone 0.30 to 1.24 m behind its front face (measured: hole.py, depth.py). Widened to fill
## the 3.96 m between the sections (the hole then 2.9 m: the old gate's was 3.0) and squeezed to the sections' 0.69 m
## of stone, its stone's face on theirs (0.06 m behind their front faces, at x = -7.4). The bars are sized to the hole
## (build-prison.mjs --forest-walls).
const GATE_ARCH := preload("res://assets/props/forest-prison/gate_arch.glb")
## Meshy's top sloped up toward the back (3.48 to 3.93 m): flattened to 3.48 (models/prison/flatten_top.py, the user's
## ask), then stretched to the walls' 3.95 m (14%: the sections stand 16% taller than made); the hole's top then 3.4 m.
const GATE_ARCH_BODY := Vector2(3.41, 0.94)       # its stone's width and thickness
const GATE_ARCH_TOP := 3.48
const GATE_ARCH_STONE_FRONT := 0.30               # its stone's face, behind its front face
const WALL_SECTION_STONE := Vector2(0.06, 0.69)   # the wall section's stone: behind its front face, and thick
const GATE_WALL_X := -7.4
## (the left corner has no pillar, the user's call 2026-10-10: the wall runs on into the cell wall, to 8.0 m)
## (its back stretch is a wall section again: the corner tree is gone, the user's call 2026-10-11)
const GATE_WALL_SPANS: Array[Vector2] = [Vector2(-7.7, -1.98), Vector2(1.98, 8.0)]  # (z from, z to)
const GATE_WALL_HEIGHT := 3.95
const WALL_SECTION_SIZE := Vector2(5.934, 3.4)  # (wide, tall), as fitted (fit_fbx_piece.py)

## The floor (models/prison/floor-v1, 2026-10-11): a seamless Voyager texture of squared flagstones in the walls'
## grey-tan stone, made calm (soft, faint joints, little contrast) so it is the quiet background under the busier walls
## (measured: the slab floor before it was as busy and bright as the walls, and the target's floor is half as busy as
## its walls; the user: "floor and walls together", "too busy"). About 8 slabs across (one quarter of Voyager's 2 x 2
## preview, 512 px), repeating every FLOOR_TILE metres, so its slabs are about 1 m.
const FLOOR_TEXTURE := preload("res://assets/textures/forest-prison/floor_slabs_calm.png")
const FLOOR_SIZE := 14.8   # m, wall to wall (under them)
const FLOOR_TILE := 8.0
const FLOOR_Y := 0.012

## The root cluster (models/prison/root-cluster-v1, 2026-10-10): one thick root fanning out into thin tips, lying on the
## floor. Fitted 0.65 m tall (3.1 m long), its thick end at the front, 0.55 m left of its middle (measured:
## profile.py), its tips toward its back. One where the target picture has roots on the floor (the measured spots of
## ROOTS; by the back corner, the corner tree's own): [thick end (x, z), where its tips point (x, z), size]. The blockout's sticks on the floor are gone; those up
## the walls stay, blockout, for now.
const ROOT_CLUSTER := preload("res://assets/props/forest-prison/root_cluster.glb")
const ROOT_THICK_END := Vector3(-0.55, 0.0, -0.3)  # (in the model, Godot's axes)
const ROOT_PLACES: Array = [
	[Vector2(-6.6, 2.4), Vector2(-3.1, 2.0), 1.1],     # left of the gate
	[Vector2(-0.5, -6.6), Vector2(1.0, -5.2), 0.6],    # the middle of the back wall
	[Vector2(6.6, -0.6), Vector2(4.6, 1.6), 1.0],      # under the low front-right wall, where the big root comes over
]

## The mist in the forest below the room (the target picture's night: blue-grey mist among the trunks): see-through
## layers, all below the room's floor, so none lies over the room. Drawn after the scene's tone-map (common.gdshaderinc):
## their colour is the screen's.
const MIST_COLOUR := Color(0.45, 0.55, 0.63)
const MIST_LAYERS: Array[Vector2] = [Vector2(-1.5, 0.22), Vector2(-3.5, 0.28), Vector2(-5.5, 0.34)]  # (height, opacity)

## Props where the target picture has them (2026-10-10, the user's ask): only the right corner's. The room script
## (build-prison.mjs --forest-walls) moves its barrel and small crate onto the picture's spots; this blocks them.
## (only the barrel now: the crates are gone, the user's call 2026-10-11)
const RIGHT_CORNER_PROPS := Rect2(6.21, -5.74, 0.86, 0.86)

## What the target picture has that no piece makes yet, as plain placeholders on their measured spots (2026-10-10; spots
## outside the room left out: the picture draws the outside taller than the room, so they land inside walls or in the
## air). Ferns: (x, z, size), green. Flower patches: (x, z, purple?), white or purple. Fallen leaves: (x, z), orange.
## Ivy: [from, to] corners of a flat green patch on a wall face.
const FERNS: Array[Vector3] = [Vector3(-1.97, -5.47, 1.3), Vector3(-6.8, -2.67, 0.7)]
const FLOWERS: Array[Vector3] = [Vector3(-6.48, 1.35, 0), Vector3(-6.04, 1.03, 0), Vector3(-3.58, 2.88, 0),
	Vector3(-4.61, -3.22, 0), Vector3(-6.18, -6.03, 1), Vector3(2.25, -6.09, 0), Vector3(5.09, -5.24, 0),
	Vector3(6.45, -4.18, 1), Vector3(6.34, -1.86, 0), Vector3(4.65, 3.0, 0), Vector3(6.78, 1.33, 0), Vector3(6.37, 3.6, 1)]
const LEAVES: Array[Vector2] = [Vector2(-4.9, 0.89), Vector2(-3.29, -4.34), Vector2(0.55, -5.09), Vector2(-1.21, 3.08),
	Vector2(-2.42, -0.03)]
const IVY: Array = [
	[Vector3(1.3, 0.0, -7.38), Vector3(2.6, 1.15, -7.38)],    # the back-right low wall, inside
	[Vector3(4.0, 0.0, 8.12), Vector3(5.5, 3.0, 8.12)],       # the cell wall, outside, right of the cell's way out
	[Vector3(8.42, -3.8, -7.0), Vector3(8.42, -1.2, -5.4)],   # the stone base, right
]
const FERN_GREEN := 0x4f8a2e
const IVY_GREEN := 0x3f7a2a
const FLOWER_WHITE := 0xf0ecf4
const FLOWER_PURPLE := 0xa070c8
const LEAF_ORANGE := 0xb0602a

## The blockout's plain shapes (the pines and trunks, the root sticks up the walls, and the
## placeholders: ferns, flowers, leaves, ivy): off, the user's call (2026-10-11: "remove all the work-in-progress
## block-out stuff"). Their spots stay here, for the real pieces; true shows them again. The stone base under the room
## and its broken blocks stay, and the forest floor under the mist (the misty background) (the user's call, the same day: "that's the one thing we should keep").
const SHOW_BLOCKOUT := false
## The root clusters on the floor: off too (the user's call, 2026-10-11: "get rid of all the trees that are sitting on
## the ground"). The corner tree stays.
const SHOW_ROOT_CLUSTERS := false
## The corner tree and the crates: off too (the user's call, 2026-10-11). The corner's walls and pillar are back.
const SHOW_CORNER_TREE := false
const SHOW_CRATES := false

var _materials: Dictionary[int, ShaderMaterial] = {}


func _ready() -> void:
	name = "CellBlockBlockout"
	top_level = true  # (world space: the room it stands in is turned) ...
	global_transform = Transform3D.IDENTITY  # (... and top_level keeps the turn it had: undone)
	# the forest floor far below, under the mist (the misty background: the user's call, 2026-10-11; no trees)
	_box(Vector3(0, FOREST_FLOOR - 0.5, 2.0), Vector3(140, 1, 140), GROUND)
	if Room1V2.ON:  # (room 1 v2 brings its own room: here only the forest floor and the mist)
		_add_mist()
		return
	# the stone base, and broken blocks standing out of its faces
	var base_top := -1.1
	_box(Vector3(BASE.get_center().x, (base_top + FOREST_FLOOR) * 0.5, BASE.get_center().y),
			Vector3(BASE.size.x, base_top - FOREST_FLOOR, BASE.size.y), STONE_DARK)
	for at in BASE_BLOCKS:
		_box(at + Vector3.RIGHT * 0.35, Vector3(1.2, 0.9, 1.4), STONE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1010
	for i in 26:
		var on_x := i % 2 == 0  # (the two faces the camera sees: x = +8.4 and z = +12.8)
		var along := rng.randf_range(-7.5, 12.0) if on_x else rng.randf_range(-7.5, 7.5)
		var y := rng.randf_range(FOREST_FLOOR + 0.6, base_top - 0.6)
		var size := Vector3(rng.randf_range(0.6, 1.5), rng.randf_range(0.5, 1.1), rng.randf_range(0.6, 1.5))
		var at := Vector3(BASE.end.x + size.x * 0.3, y, along) if on_x else Vector3(along, y, BASE.end.y + size.z * 0.3)
		_box(at, size, STONE)
	if SHOW_BLOCKOUT:
		_build_blockout()
	# the corner tree, and the old roots
	if SHOW_CORNER_TREE:
		var corner := CORNER_TREE.instantiate() as Node3D
		corner.position = CORNER_TREE_AT
		corner.rotation.y = PI * 0.5  # (its back to the gate wall, its right to the back-right wall)
		_lit_like_the_room(corner)
		add_child(corner)
	for place: Array in ROOT_PLACES if SHOW_ROOT_CLUSTERS else []:
		var thick: Vector2 = place[0]
		var aim: Vector2 = place[1]
		var size: float = place[2]
		var root := ROOT_CLUSTER.instantiate() as Node3D
		var way := aim - thick
		root.rotation.y = atan2(-way.x, -way.y)  # (its tips, local -Z, toward the aim)
		root.scale = Vector3.ONE * size
		root.position = Vector3(thick.x, FLOOR_Y, thick.y) - root.basis * ROOT_THICK_END
		_lit_like_the_room(root)
		add_child(root)
	for span in GATE_WALL_SPANS:
		var wall := WALL_SECTION.instantiate() as Node3D
		wall.position = Vector3(GATE_WALL_X, 0.0, (span.x + span.y) * 0.5)
		wall.rotation.y = PI * 0.5  # (its front, +Z, turned to +X: into the room)
		wall.scale = Vector3((span.y - span.x) / WALL_SECTION_BODY, GATE_WALL_HEIGHT / WALL_SECTION_SIZE.y, 1.0)
		_lit_like_the_room(wall)
		add_child(wall)
	var back_length := (BACK_LOW_SPAN.y - BACK_LOW_SPAN.x) / BACK_LOW_SECTIONS
	for k in BACK_LOW_SECTIONS:
		# the back-right wall: front into the room (+Z), on its inner face
		_low_wall(Vector3(BACK_LOW_SPAN.x + back_length * (float(k) + 0.5), CAP_LIFT * float(k % 2), -7.4), 0.0, back_length)
	var length := (FRONT_LOW_SPAN.y - FRONT_LOW_SPAN.x) / LOW_WALL_SECTIONS
	for k in LOW_WALL_SECTIONS:
		# the front-right wall: front out to the camera (+X), on its outer face; its caps a little higher again, where
		# they cross the back wall's in the corner (no flicker)
		var along := FRONT_LOW_SPAN.x + length * (float(k) + 0.5)
		_low_wall(Vector3(7.4 + LOW_WALL_DEPTH, CAP_LIFT * float(k % 2) + CAP_LIFT * 2.0, along), PI * 0.5, length)
	for p in TALL_PILLARS:
		var pillar := CORNER_PILLAR.instantiate() as Node3D
		pillar.position = Vector3(p.x, 0.0, p.z + PILLAR_DEPTH * 0.5)  # (its front face at its origin: centred)
		pillar.scale = Vector3(1.0, p.y / PILLAR_HEIGHT, 1.0)
		_lit_like_the_room(pillar)
		add_child(pillar)
	for p in SHORT_PILLARS:
		var pillar := SHORT_PILLAR.instantiate() as Node3D
		pillar.position = Vector3(p.x, 0.0, p.z + SHORT_PILLAR_DEPTH * SHORT_PILLAR_WIDEN * 0.5)
		pillar.scale = Vector3(SHORT_PILLAR_WIDEN, p.y / SHORT_PILLAR_HEIGHT, SHORT_PILLAR_WIDEN)
		_lit_like_the_room(pillar)
		add_child(pillar)
	for arch in CELL_ARCHES:
		var wall := CELL_ARCH_WALL.instantiate() as Node3D
		var turned := arch.z != 0.0
		var side := -1.0 if turned else 1.0  # (turned round, its +x runs to -x)
		var back := CELL_WALL_BODY_MID * CELL_WALL_DEPTH
		wall.position = Vector3(arch.x - side * CELL_WALL_HOLE * arch.y, 0.0, CELL_WALL_Z + side * back)
		wall.rotation.y = arch.z
		wall.scale = Vector3(arch.y, 1.0, CELL_WALL_DEPTH)
		_lit_like_the_room(wall)
		add_child(wall)
	var gate := GATE_ARCH.instantiate() as Node3D
	var thin := WALL_SECTION_STONE.y / GATE_ARCH_BODY.y
	gate.position = Vector3(GATE_WALL_X - WALL_SECTION_STONE.x + GATE_ARCH_STONE_FRONT * thin, 0.0, 0.0)
	gate.rotation.y = PI * 0.5  # (its front, +Z, turned to +X: into the room, as the sections)
	gate.scale = Vector3(1.98 * 2.0 / GATE_ARCH_BODY.x, GATE_WALL_HEIGHT / GATE_ARCH_TOP, thin)
	_lit_like_the_room(gate)
	add_child(gate)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2.ONE * FLOOR_SIZE
	var floor_material := Mats.lambert(Mats.LIT_ROOM, 0xffffff, FLOOR_TEXTURE, Vector2.ONE * (FLOOR_SIZE / FLOOR_TILE))
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	floor_node.material_override = floor_material
	floor_node.position = Vector3(0.0, FLOOR_Y, 0.0)
	add_child(floor_node)
	_add_mist()
	# the second crate, the big one: the Act 1 kit's crate (models/act1-kit/crate.py: built in code, painted with its
	# materials' swatches, the user's new pipeline, 2026-10-11), turned a little, as on the target picture
	if SHOW_CRATES:
		var crate := KIT_CRATE.instantiate() as Node3D
		crate.position = BIG_CRATE
		crate.rotation.y = deg_to_rad(8.0)
		Swatches.paint(crate)
		add_child(crate)
	for prop: Array in KIT_PROPS:
		var scene: PackedScene = prop[0]
		var at: Vector2 = prop[1]
		var size: float = prop[2]
		var turn: float = prop[3]
		var node := scene.instantiate() as Node3D
		node.position = Vector3(at.x, 0.0, at.y)
		node.scale = Vector3.ONE * size
		node.rotation.y = deg_to_rad(turn)
		Swatches.paint(node)
		add_child(node)


func _low_wall(at: Vector3, yaw: float, length: float) -> void:
	var wall := LOW_WALL.instantiate() as Node3D
	wall.position = at
	wall.rotation.y = yaw
	wall.scale = Vector3(length / LOW_WALL_BODY, 1.0, 1.0)
	_lit_like_the_room(wall)
	add_child(wall)


## The mist over the forest floor, below the room (MIST_LAYERS).
func _add_mist() -> void:
	for layer in MIST_LAYERS:
		var mist := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(140.0, 140.0)
		mist.mesh = plane
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(MIST_COLOUR, layer.y)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mist.material_override = m
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist.position = Vector3(0.0, layer.x, 2.0)
		add_child(mist)


## The blockout's plain shapes (SHOW_BLOCKOUT).
func _build_blockout() -> void:
	# the forest
	for p in PINES:
		_pine(p)
	for t in TRUNKS:
		_trunk(Vector3(t.x, FOREST_FLOOR, t.y), t.z, 16.0)
	# the root sticks up the walls (those on the floor are the root clusters)
	for r: Array in ROOTS:
		var from: Vector3 = r[0]
		var to: Vector3 = r[1]
		var radius: float = r[2]
		if from.y < 0.1 and to.y < 0.1:
			continue  # (on the floor: the root clusters, below)
		_limb(from, to, radius, ROOT)
	# what no piece makes yet: placeholders
	for f in FERNS:
		var fern := CylinderMesh.new()
		fern.top_radius = 0.0
		fern.bottom_radius = 0.5 * f.z
		fern.height = 0.45 * f.z
		fern.radial_segments = 7
		var fern_node := MeshInstance3D.new()
		fern_node.mesh = fern
		fern_node.material_override = _material(FERN_GREEN)
		fern_node.position = Vector3(f.x, fern.height * 0.5, f.y)
		add_child(fern_node)
	for f in FLOWERS:
		_patch(Vector3(f.x, FLOOR_Y + 0.01, f.y), 0.25, FLOWER_PURPLE if f.z > 0.5 else FLOWER_WHITE)
	for l in LEAVES:
		_patch(Vector3(l.x, FLOOR_Y + 0.008, l.y), 0.35, LEAF_ORANGE)
	for patch: Array in IVY:
		var a: Vector3 = patch[0]
		var b: Vector3 = patch[1]
		var size := (b - a).abs()
		_box((a + b) * 0.5, Vector3(maxf(size.x, 0.04), maxf(size.y, 0.04), maxf(size.z, 0.04)), IVY_GREEN)


## Meshy's materials (Godot's own, lit their way) turned into the room's (LIT_ROOM_GLTF: LIT_ROOM, as
## LowPolyPrison._fit_materials gives the old room, with glTF's own UVs): the same light, with Meshy's colour texture and normal map.
func _lit_like_the_room(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for surface in mi.mesh.get_surface_count():
			var source := mi.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var lit := ShaderMaterial.new()
			lit.shader = LIT_ROOM_GLTF
			lit.set_shader_parameter("albedo", source.albedo_color)
			if source.albedo_texture != null:
				lit.set_shader_parameter("use_map", true)
				lit.set_shader_parameter("map", source.albedo_texture)
			if source.normal_enabled and source.normal_texture != null:
				lit.set_shader_parameter("use_normal_map", true)
				lit.set_shader_parameter("normal_map", source.normal_texture)
			mi.set_surface_override_material(surface, lit)
	for child in node.get_children():
		_lit_like_the_room(child)


func _material(hex: int) -> ShaderMaterial:
	if not _materials.has(hex):
		_materials[hex] = Mats.lambert(Mats.LIT_ROOM, hex)
	return _materials[hex]


func _box(at: Vector3, size: Vector3, hex: int) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _material(hex)
	mi.position = at
	add_child(mi)


## A flat round patch on the floor (a placeholder: flowers, leaves).
func _patch(at: Vector3, radius: float, hex: int) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	disc.radial_segments = 10
	var node := MeshInstance3D.new()
	node.mesh = disc
	node.material_override = _material(hex)
	node.position = at
	add_child(node)


## A round limb (a root, a branch) from a to b, `radius` thick.
func _limb(a: Vector3, b: Vector3, radius: float, hex: int) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.8
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 8
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _material(hex)
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)
	add_child(mi)


func _trunk(foot: Vector3, radius: float, height: float) -> void:
	_limb(foot, foot + Vector3(0.6, height, -0.4), radius, BARK)


## A pine (PINES: x, z, height): a trunk and three stacked cones.
func _pine(p: Vector3) -> void:
	var foot := Vector3(p.x, FOREST_FLOOR, p.y)
	var height := p.z
	_limb(foot, foot + Vector3.UP * height * 0.35, 0.45, BARK)
	for k in 3:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = 3.4 - float(k) * 0.8
		mesh.height = height * 0.42
		mesh.radial_segments = 9
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _material(PINE)
		mi.position = foot + Vector3.UP * (height * (0.3 + 0.22 * float(k)) + mesh.height * 0.5)
		add_child(mi)
