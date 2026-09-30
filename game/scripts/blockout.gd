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
# (this stage's art is loaded when the stage is made, not when the game starts: as const preloads, every stage's art
# loaded at start, whichever level was played)
var RUINS: PackedScene = load("res://assets/props/prison/ruins_blockout.glb") as PackedScene
## The real pieces so far, each in its place instead of its boxes: the north wall with the three cells (Meshy, from
## art/models/prison/cell-wall-v2-concept.png, fitted by fit_piece.py: 10.96 m wide, 3.66 m tall, its front at 0).
## Its doorways go right through it: a dark space (CELLS_DEPTH deep) stands behind them, the cells.
var CELL_WALL: PackedScene = load("res://assets/props/prison/cell_wall_v2.glb") as PackedScene
var GATE_WALL: PackedScene = load("res://assets/props/prison/gate_wall_astra.glb") as PackedScene
var FRONT_SOUTH: PackedScene = load("res://assets/props/prison/front_wall_south_reused.glb") as PackedScene
var FRONT_EAST: PackedScene = load("res://assets/props/prison/front_wall_east_reused.glb") as PackedScene
const FRONT_POST_W := 1.1 / Stage.WORLD_SCALE
var IVY_WIDE: Texture2D = load("res://assets/textures/prison/ivy_curtain_wide.png") as Texture2D
var IVY_NARROW: Texture2D = load("res://assets/textures/prison/ivy_curtain_narrow.png") as Texture2D
const IVY_TINT := Color(1.1, 1.3, 1.02)
var BACKDROP: Texture2D = load("res://assets/textures/prison/vibe_painting.png") as Texture2D   # (a vibe test: the target picture itself)
const VIBE := true   # (the vibe test: the whole picture behind the yard, filling the screen; no outside trees or ground)
var BACKDROP_LEFT: Texture2D = load("res://assets/textures/prison/backdrop_left.png") as Texture2D   # (art/textures/prison/backdrop-left.png)
var BACKDROP_GATE: Texture2D = load("res://assets/textures/prison/backdrop_gate.png") as Texture2D   # (art/textures/prison/backdrop-gate.png)
var BACKDROP_GATE_APRON: Texture2D = load("res://assets/textures/prison/backdrop_gate_apron.png") as Texture2D
var BACKDROP_LEFT_APRON: Texture2D = load("res://assets/textures/prison/backdrop_left_apron.png") as Texture2D
# the wide guide's camera (art/textures/prison/guide-wide.png, halved into guide-left.png ...): the game's camera in the
# middle of its scroll, zoomed out to GUIDE_SIZE m top to bottom, GUIDE_ASPECT wide, so its view covers every spot the
# game's camera can scroll to, on screens up to 21:9 wide
const GUIDE_WIDE := Transform3D(Basis(Vector3(0.707107, 0, -0.707107), Vector3(-0.435338, 0.788011, -0.435338),
		Vector3(0.557208, 0.615662, 0.557208)), Vector3(9.449, 12.91323, 9.449))
# (its picture: 2400 x 1350 px, 18 m top to bottom)
const GUIDE_PX_M := 1350.0 / 18.0
const GUIDE_MID_PX := Vector2(1200, 675)
# (the game draws its view 7.8% of its height higher than its camera's own maths put it: measured, 84 px of 1080 in the
# guide's view, 1.4 m; its pictures were drawn so, so its pieces hang that much lower than the maths)
const GUIDE_DROP := 1.4
# the camera its guide was drawn from (art/textures/prison/guide-top-left.png: the game's view scrolled fully up, the
# player at (-6.8, -6.8) in the world's metres), in the world's metres: the piece fills that view's top-left quarter
const GUIDE_CAM := Transform3D(Basis(Vector3(0.707107, 0, -0.707107), Vector3(-0.435338, 0.788011, -0.435338),
		Vector3(0.557208, 0.615662, 0.557208)), Vector3(7.223248, 12.91323, 7.223461))
var YARD_GROUND: Texture2D = load("res://assets/textures/prison/yard_ground.png") as Texture2D
var IVY_MATS: Array[Texture2D] = [load("res://assets/textures/prison/ivy_mat_0.png") as Texture2D,
	load("res://assets/textures/prison/ivy_mat_1.png") as Texture2D, load("res://assets/textures/prison/ivy_mat_2.png") as Texture2D]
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
var _cards := 0   # curtain cards made so far (each stands a set step out from the wall: _ivy_card)
static var guide := false   # (for a backdrop guide picture: no ivy, no bars; set before it is made)
var _ivy: Array[Node3D] = []   # all the ivy (curtains and mats): key I shows or hides it
var _riders: Array[GeometryInstance3D] = []   # things lying on a front wall's piece (the ivy mats) ...
var _ridden: Array[int] = []                  # ... and which piece: they fade with it, never on their own


func _ready() -> void:
	Stage.set_atmosphere(Room.HAZE_HEX, Room.HAZE_DENSITY, Room.SKY_HEX, Room.HEMI_SKY_HEX, Room.HEMI_GROUND_HEX, Room.HEMI_INTENSITY)
	RenderingServer.global_shader_parameter_set(&"grade_amount", 1.0)
	_rng.seed = 5
	scale = Vector3.ONE * Stage.WORLD_SCALE
	_ground()
	_trees()
	_flat_box(Vector3(0, -0.09, 0), Vector3(2 * H, 0.1, 2 * H), GROUND)  # (just under the ruins' stones; only inside the
	# walls: past the low walls' outer faces it showed as a green strip)
	_build(self)
	_boxes = Node3D.new()
	add_child(_boxes)
	_back_walls()
	_painted_ground()
	_backdrop()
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
	if not guide:
		_ivy_cards()
		_ivy_mats()
	_add_sun()
	# every model at its full detail always: swapping to its simpler versions as the camera moves shifts its shadow,
	# and the ivy hanging a hand's width in front of the walls pops from sunlit to shaded and back (LOD popping)
	for n in find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).lod_bias = 1000.0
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
		if key.pressed and not key.echo and key.keycode == KEY_I:
			for n in _ivy:
				n.visible = not n.visible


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
	for j in _riders.size():
		_riders[j].set_instance_shader_parameter(&"fade", _fade[_ridden[j]])


# ----- the layout

func _ground() -> void:
	# (only in front of the back walls' outer faces: behind them, the backdrop's foot shows, which the ground would cover)
	var back := -H - T
	if not VIBE:
		_flat_box(Vector3((back + 45.0) / 2, -0.05, (back + 45.0) / 2), Vector3(45.0 - back, 0.1, 45.0 - back), FOREST_FLOOR)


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
## The yard's floor: one painted ground (ChatGPT, from the target picture and a map of our paths: art/textures/prison/
## yard-ground.png), from wall to wall, north up. It holds the paving, the grass and the bare earth that _paths built.
func _painted_ground() -> void:
	# (a grid of 3 x 3: the picture in the middle; round it, a strip of it mirrored at its edge, under the walls, so the
	# floor reaches every wall's real face, some of which stand a little back from the yard's lines)
	var at: Array[float] = [-H - T, -H, H, H + 0.25]   # (south and east only just under the low walls (5.33 .. 6.15 m
	# out): past their outer faces it would show as a strip of ground)
	var g := Geo.Data.new()
	for zi in 4:
		for xi in 4:
			g.add(Vector3(at[xi], 0.002, at[zi]), Vector3.UP,
					Vector2(_mirror((at[xi] + H) / (2 * H)), _mirror((at[zi] + H) / (2 * H))))
	for zi in 3:
		for xi in 3:
			var i := zi * 4 + xi
			g.tri(i, i + 5, i + 1)
			g.tri(i, i + 4, i + 5)
	_boxes.add_child(Mats.mesh(g, Mats.lambert(Mats.LIT_ROOM_SMOOTH, 0xffffff, YARD_GROUND)))


## The world outside, behind the back walls: a painted backdrop (sky, far hills, trees), a card square to the camera
## (so from every spot it shows as painted: the camera never turns), far behind the yard's north-west corner, its
## foot hidden behind the walls. Unlit: its light is painted in.
func _backdrop() -> void:
	var yaw := CameraRig.ISO_YAW
	var pitch := CameraRig.ISO_PITCH
	var flat := Vector3(-sin(yaw), 0, -cos(yaw))                  # the way the camera looks, level
	var fwd := flat * cos(pitch) + Vector3.DOWN * sin(pitch)
	var up := flat * sin(pitch) + Vector3.UP * cos(pitch)
	var right := up.cross(-fwd).normalized()
	var w := 24.0   # (a little wider than the view: the camera follows the player)
	if VIBE:   # (the picture's width the screen's, its middle the view's middle when the camera is centred)
		w = CameraRig.ISO_SIZE * 16.0 / 9.0 / Stage.WORLD_SCALE
	var h := w * BACKDROP.get_height() / BACKDROP.get_width()
	if VIBE:   # (stretched to the screen exactly: each of its corners in the screen's)
		h = CameraRig.ISO_SIZE / Stage.WORLD_SCALE * 1.3
	# (just behind the yard's far corner, not far off: the scene's haze grows with distance, and would wash it out;
	# along fwd it stays put on screen)
	var foot := Vector3(-H, 0, -H) + fwd * 2.0 + up * -6.0
	if VIBE:
		foot = fwd * 8.0 + up * (CameraRig.ISO_CENTER_UP / Stage.WORLD_SCALE - h * 0.62)
	var g := Geo.Data.new()
	g.add(foot - right * w / 2, -fwd, Vector2(0, 1))
	g.add(foot + right * w / 2, -fwd, Vector2(1, 1))
	g.add(foot + right * w / 2 + up * h, -fwd, Vector2(1, 0))
	g.add(foot - right * w / 2 + up * h, -fwd, Vector2(0, 0))
	g.tri(0, 1, 2)
	g.tri(0, 2, 3)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = BACKDROP
	if VIBE:   # (the picture's ruin cut away: our walls in its place)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if VIBE:   # (the vibe test: four cards instead, one per quarter of the picture, each blown up from its own screen
		# corner toward the middle, so the picture's world outside fills the screen's corners round our smaller yard)
		g = Geo.Data.new()
		var sw := CameraRig.ISO_SIZE * 16.0 / 9.0 / Stage.WORLD_SCALE
		var sh := CameraRig.ISO_SIZE / Stage.WORLD_SCALE
		var mid := fwd * 8.0 + up * (CameraRig.ISO_CENTER_UP / Stage.WORLD_SCALE)
		var k := 2.1   # (how far toward the middle each quarter reaches, in quarter-screens)
		var out := 0.4   # (and how far past the screen's edge, for the camera's drift)
		for q in 4:
			var sx := -1.0 if q % 2 == 0 else 1.0
			var sy := 1.0 if q < 2 else -1.0
			var corner := mid + right * sx * sw / 2 * (1 + out) + up * sy * sh / 2 * (1 + out) + fwd * 0.02 * q
			var kq := k if sy < 0 else 2.8   # (the top quarters further: the picture's band of trees over its walls is thin)
			var inner := corner - right * sx * sw / 2 * (kq + out) - up * sy * sh / 2 * (kq + out)
			var uc := Vector2(0.0 if sx < 0 else 1.0, 0.0 if sy > 0 else 1.0)
			var ui := Vector2(0.5, 0.5)
			var n := g.pos.size()
			g.add(corner, -fwd, uc)
			g.add(corner + (inner - corner).project(right), -fwd, Vector2(ui.x, uc.y))
			g.add(inner, -fwd, ui)
			g.add(corner + (inner - corner).project(up), -fwd, Vector2(uc.x, ui.y))
			g.tri(n, n + 1, n + 2)
			g.tri(n, n + 2, n + 3)
	add_child(Mats.mesh(g, m))
	_backdrop_piece(BACKDROP_LEFT, GUIDE_WIDE, Rect2(0, 0, 1200, 1350), BACKDROP_LEFT_APRON)
	# over it, sharper, the gate's own piece (art/textures/prison/guide-gate.json: that guide's camera, drawn exactly)
	var gc := Transform3D(GUIDE_WIDE.basis, GUIDE_WIDE.origin + GUIDE_WIDE.basis.x * -6.0 + GUIDE_WIDE.basis.y * 3.17)
	_backdrop_piece(BACKDROP_GATE, gc, Rect2(0, 0, 2400, 1350), BACKDROP_GATE_APRON, 1350.0 / 10.7, 0.0, 0.2)


## A painted piece of the world outside (ChatGPT, painted into a guide's magenta, its grey shapes cut away), hung
## exactly where it was in its guide: the guide's view from `cam` (GUIDE_PX_M ...), its part `part` (pixels of the
## guide's picture, from the top left), on a plane square to the camera just behind the yard's far corner (so everything in the yard stands in front
## of it). The camera only slides, never turns: it stays lined up.
func _backdrop_piece(tex: Texture2D, cam: Transform3D, part: Rect2, apron_tex: Texture2D = null,
		px_m: float = GUIDE_PX_M, drop: float = GUIDE_DROP, behind: float = 0.3) -> void:
	var r := cam.basis.x
	var u := cam.basis.y
	var f := -cam.basis.z
	var far := Vector3(-H - T, 0, -H - T) * Stage.WORLD_SCALE
	var mid := cam.origin + f * ((far - cam.origin).dot(f) + behind) - u * drop
	var x0 := (part.position.x - GUIDE_MID_PX.x) / px_m
	var x1 := (part.end.x - GUIDE_MID_PX.x) / px_m
	var y0 := (GUIDE_MID_PX.y - part.end.y) / px_m
	var y1 := (GUIDE_MID_PX.y - part.position.y) / px_m
	var g := Geo.Data.new()
	g.add(mid + r * x0 + u * y1, -f, Vector2(0, 0))
	g.add(mid + r * x1 + u * y1, -f, Vector2(1, 0))
	g.add(mid + r * x1 + u * y0, -f, Vector2(1, 1))
	g.add(mid + r * x0 + u * y0, -f, Vector2(0, 1))
	g.tri(0, 2, 1)
	g.tri(0, 3, 2)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.texture_repeat = false   # (else its edges blend with the far side's pixels: a thin line along them)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := Mats.mesh(g, m)
	mi.top_level = true   # (in the world's metres, not the blockout's)
	add_child(mi)
	mi.global_transform = Transform3D.IDENTITY
	if apron_tex != null:   # (over its top, its own top strip mirrored, every gap in it filled (apron_tex: its top rows,
		# cut_backdrop.py): GUIDE_DROP left the view's top uncovered with the camera scrolled fully up; more sky there)
		var apron := GUIDE_DROP + 1.1
		var v := apron * px_m * tex.get_height() / part.size.y / apron_tex.get_height()
		var ag := Geo.Data.new()
		ag.add(mid + r * x0 + u * y1, -f, Vector2(0, 0))
		ag.add(mid + r * x1 + u * y1, -f, Vector2(1, 0))
		ag.add(mid + r * x1 + u * (y1 + apron), -f, Vector2(1, v))
		ag.add(mid + r * x0 + u * (y1 + apron), -f, Vector2(0, v))
		ag.tri(0, 1, 2)
		ag.tri(0, 2, 3)
		var am := m.duplicate() as StandardMaterial3D
		am.albedo_texture = apron_tex
		am.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		var ami := Mats.mesh(ag, am)
		ami.top_level = true
		add_child(ami)
		ami.global_transform = Transform3D.IDENTITY


## `u` (0..1 across the picture) mirrored at its edges, for a little way past them.
static func _mirror(u: float) -> float:
	return -u if u < 0.0 else (2.0 - u if u > 1.0 else u)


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
	# (each card a step further out than its neighbours, in the order 0 3 1 4 2: overlapping cards on one plane would
	# fight over which shows, their leaves popping in and out as the camera moves)
	var top := Vector3(at.x, BACK_TOP + 0.12, at.z) + out * (0.012 * float((_cards * 3) % 5))
	_cards += 1
	var mi := Mats.mesh(g, mat, true)
	mi.transform = Transform3D(Basis(r, Vector3.UP * h, out).rotated(out, rng.randf_range(-0.04, 0.04)), top)
	_boxes.add_child(mi)
	_ivy.append(mi)


## The ivy on the walls' tops: painted mats (ChatGPT, one step from the target picture: art/textures/prison/
## ivy-mats.png, cut by cut_ivy_mats.py into three), laid along a wall's top as the picture has its ivy, the curtains
## growing out of them. Each mat is a bendable sheet: across its width it lies on the wall's real top (rays down on the
## wall's own meshes, its bumps smoothed a little, so it drapes over the blocks and does not cling to every chip), then
## folds over the front edge and hangs a little way down the face, where the curtains start. Along its length it bows
## a little and lies a little skewed. Placed by eye, in patches with bare stone between, as a painter would (the
## picture's ivy is thick over the curtains and at the corners, thin elsewhere). On the near walls it hangs toward the
## camera and fades with them. (along, which mat, length, flipped)
func _ivy_mats() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var mats: Array[ShaderMaterial] = []
	for t in IVY_MATS:
		var m := Mats.lambert(Mats.IVY, 0xffffff, t)
		m.set_shader_parameter("albedo", IVY_TINT)
		m.set_shader_parameter("wind", 0.0)   # (it lies on the stone: no swaying)
		mats.append(m)
	var gate := _boxes.get_node(^"GateWall") as Node3D
	var cell: Node3D = null
	for n in _boxes.get_children():
		if n is Node3D and (n as Node3D).scene_file_path == CELL_WALL.resource_path:
			cell = n as Node3D
	var west := IvyWall.new(Vector3(0, 0, 1), Vector3(1, 0, 0), -H, BACK_TOP)
	west.add(gate, self)
	var north := IvyWall.new(Vector3(1, 0, 0), Vector3(0, 0, 1), -H, BACK_TOP)
	north.add(cell, self)
	var south := IvyWall.new(Vector3(1, 0, 0), Vector3(0, 0, 1), H + T, FRONT_H)
	south.add(_front.get_node(^"SouthWall") as Node3D, self)
	var east := IvyWall.new(Vector3(0, 0, 1), Vector3(1, 0, 0), H + T, FRONT_H)
	east.add(_front.get_node(^"EastWall") as Node3D, self)
	# the west wall (the gate's), north to south: over the curtains by the tower, a short one, over the curtains by the
	# gate's north shoulder; clear over the gate itself; over the curtains south of it, a short one at the end
	for c: Vector4 in [Vector4(-4.5, 0, 2.0, 0), Vector4(-3.4, 2, 0.7, 1), Vector4(-2.35, 1, 2.0, 0), Vector4(1.6, 0, 1.9, 1),
			Vector4(3.6, 1, 1.8, 0), Vector4(4.75, 2, 1.1, 1)]:
		_ivy_mat(west, mats[int(c.y)], IVY_MATS[int(c.y)], c.x, c.z, c.w > 0.5, false, rng)
	# the north wall (the cells'), west to east: the corner mass, a sprig by the first door, between the doors, past the
	# last door to the corner
	for c: Vector4 in [Vector4(-4.6, 0, 2.0, 1), Vector4(-3.3, 2, 0.7, 0), Vector4(-1.15, 1, 1.8, 0), Vector4(1.4, 0, 1.7, 1),
			Vector4(3.0, 2, 0.6, 0), Vector4(4.95, 1, 1.6, 1)]:
		_ivy_mat(north, mats[int(c.y)], IVY_MATS[int(c.y)], c.x, c.z, c.w > 0.5, false, rng)
	# the near walls, spilling toward the camera: fading with them
	for c: Vector4 in [Vector4(-4.4, 1, 1.5, 0), Vector4(-1.9, 2, 1.0, 1), Vector4(0.9, 0, 1.1, 0)]:
		_ivy_mat(south, mats[int(c.y)], IVY_MATS[int(c.y)], c.x, c.z, c.w > 0.5, true, rng)
	for c: Vector4 in [Vector4(-4.2, 2, 1.3, 1), Vector4(-1.3, 0, 1.5, 0), Vector4(1.4, 1, 1.0, 1)]:
		_ivy_mat(east, mats[int(c.y)], IVY_MATS[int(c.y)], c.x, c.z, c.w > 0.5, true, rng)


## A wall for the ivy mats: `along` its length, `out` the way its ivy hangs (the face it spills over), `face` where that
## face lies (out . p); its meshes, as rays hit them.
class IvyWall:
	var along: Vector3
	var out: Vector3
	var face: float
	var ref_top: float   # about how high its top is (hits well below it are not its top: a doorway, a notch)
	var meshes: Array[TriangleMesh] = []
	var xforms: Array[Transform3D] = []

	func _init(a: Vector3, o: Vector3, f: float, ref: float) -> void:
		along = a
		out = o
		face = f
		ref_top = ref

	## The wall's top at `u`, `s` out from `face`, if it is the top (not a doorway's floor or a notch); -INF if not.
	func top_ok(u: float, s: float) -> float:
		var y := top(u, s)
		return y if y > ref_top * 0.75 else -INF

	## How far out from `face` the top's front edge is at `u` (the outermost top hit, scanning in from in front); NAN
	## if there is no top there.
	func edge(u: float) -> float:
		var sv := 0.3
		while sv > -1.0:
			if not is_inf(top_ok(u, sv)):
				return sv
			sv -= 0.02
		return NAN

	func add(root: Node3D, stage: Node3D) -> void:
		if root == null:
			return
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			meshes.append(mi.mesh.generate_triangle_mesh())
			xforms.append(stage.global_transform.affine_inverse() * mi.global_transform)

	## The wall's top at a point `u` along it and `s` out from its face (negative: back over the top); -INF if none.
	func top(u: float, s: float) -> float:
		var p := along * u + out * (face + s) + Vector3.UP * 20.0
		var best := -INF
		for i in meshes.size():
			var inv := xforms[i].affine_inverse()
			var h: Dictionary = meshes[i].intersect_ray(inv * p, inv.basis * Vector3.DOWN)
			if not h.is_empty():
				var hp: Vector3 = h["position"]
				best = maxf(best, (xforms[i] * hp).y)
		return best


## One mat: its middle `u` along `w`, `length` long, `flip`ped end for end; `fades` with a near wall.
func _ivy_mat(w: IvyWall, mat: ShaderMaterial, tex: Texture2D, u: float, length: float, flip: bool, fades: bool,
		rng: RandomNumberGenerator) -> void:
	var width := length * tex.get_width() / tex.get_height()
	var drape := clampf(width * 0.3, 0.12, 0.3)      # how much of its width folds down the face
	var back := width - drape                         # how much lies on the top
	var na := maxi(4, ceili(length / 0.07))
	var nw := 9
	var bow := rng.randf_range(-0.06, 0.06)           # (it bows a little along its length ...)
	var drift := rng.randf_range(-0.04, 0.04)         # (... and lies a little skewed)
	# per row along the mat: where the top's front edge is (found, not assumed: the faces are not all where their walls
	# are said to be), smoothed along the length; then the top's height under each vertex, back from that edge
	var edges := PackedFloat32Array()
	for i in na + 1:
		var f := float(i) / na
		edges.append(w.edge(u + (f - 0.5) * length))
	var known := 0
	var sum := 0.0
	for e in edges:
		if not is_nan(e):
			known += 1
			sum += e
	if known * 2 < na + 1:
		return   # (not over a wall top for most of its length: left out)
	for i in na + 1:   # (gaps, a doorway's width say, bridged at the mean edge)
		if is_nan(edges[i]):
			edges[i] = sum / known
	var sm_e := PackedFloat32Array()
	for i in na + 1:
		sm_e.append((edges[maxi(i - 1, 0)] + 2.0 * edges[i] + edges[mini(i + 1, na)]) / 4.0)
	var tops: Array[PackedFloat32Array] = []
	for i in na + 1:
		var f := float(i) / na
		var ua := u + (f - 0.5) * length
		var off := bow * sin(f * PI) + drift * (f - 0.5)
		var row := PackedFloat32Array()
		for j in nw + 1:
			var sj := sm_e[i] - back + back * float(j) / nw + off
			row.append(w.top_ok(ua, minf(sj, sm_e[i] - 0.01)))
		# (misses within the row: the nearest hit toward its edge, else the row's last hit)
		var last := -INF
		for j in range(nw, -1, -1):
			if is_inf(row[j]):
				row[j] = last
			else:
				last = row[j]
		for j in nw + 1:
			if is_inf(row[j]):
				row[j] = last
		tops.append(row)
	for i in na + 1:   # (whole rows missed: the row before, or after)
		if is_inf(tops[i][nw]):
			tops[i] = tops[i - 1] if i > 0 else tops[mini(i + 1, na)]
	for j in nw + 1:   # (a light smoothing along the length: it drapes over the blocks' bumps, never sinks into them)
		var sm := PackedFloat32Array()
		for i in na + 1:
			var a := tops[maxi(i - 1, 0)][j]
			var b := tops[i][j]
			var c := tops[mini(i + 1, na)][j]
			sm.append(maxf(b, (a + 2.0 * b + c) / 4.0))
		for i in na + 1:
			tops[i][j] = sm[i]
	var cols := nw + 1 + 4   # (the top's columns, then 4 down the face)
	var g := Geo.Data.new()
	for i in na + 1:
		var f := float(i) / na
		var ua := u + (f - 0.5) * length
		var off := bow * sin(f * PI) + drift * (f - 0.5)
		var e := sm_e[i]
		var edge_y := tops[i][nw]
		for j in cols:
			var p: Vector3
			var uv_w: float
			if j <= nw:   # lying on the top
				var sj := minf(e - back + back * float(j) / nw + off, e + 0.02)
				p = w.along * ua + w.out * (w.face + sj) + Vector3.UP * (tops[i][j] + 0.03)
				uv_w = back * float(j) / nw / width
			else:          # folded over the edge, hanging down the face (a little out from it)
				var k := float(j - nw) / 4.0
				p = w.along * ua + w.out * (w.face + e + 0.045 + 0.02 * k) + Vector3.UP * (edge_y + 0.03 - drape * k)
				uv_w = (back + drape * k) / width
			g.add(p, Vector3.UP, Vector2(uv_w, 1.0 - f if flip else f))
	for i in na:
		for j in cols - 1:
			var a := i * cols + j
			g.tri(a, a + cols, a + 1)
			g.tri(a + 1, a + cols, a + cols + 1)
	g.compute_normals()
	var mi := Mats.mesh(g, mat, true)
	(_front if fades else _boxes).add_child(mi)
	_ivy.append(mi)
	if fades:   # (it fades with the wall's piece it lies on most: the one its box overlaps most)
		var box := mi.get_aabb().grow(0.05)
		var best := -1
		var most := 0.0
		for k in _fading.size():
			var v := _fade_box[k].intersection(box).get_volume()
			if v > most:
				most = v
				best = k
		if best >= 0:
			_riders.append(mi)
			_ridden.append(best)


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
		if j < front or VIBE:
			continue   # (behind the back walls: the backdrop's trees now, _backdrop)
		_add(Geo.cylinder(0.25, 0.35, h, 6), Transform3D(Basis.IDENTITY, Vector3(p.x, h / 2, p.y)), TRUNK, true)
		_add(Geo.sphere(1.0, 10, 7), Transform3D(Basis.from_scale(Vector3(cr, cr * 0.8, cr)), Vector3(p.x, h, p.y)), TREE, true)
	# bushes along the walls' outer feet
	for i in 32:
		var along := _rng.randf_range(-H - 1.0, H + 1.0)
		var p := Vector3(-H - 1.2 - _rng.randf(), 0, along) if i % 4 == 0 else Vector3(along, 0, -H - 1.2 - _rng.randf()) if i % 4 == 1 \
			else Vector3(along, 0, H + 1.4 + _rng.randf()) if i % 4 == 2 else Vector3(H + 1.4 + _rng.randf(), 0, along)
		var s := _rng.randf_range(0.7, 1.3)
		if VIBE:
			continue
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
	if guide:
		return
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
