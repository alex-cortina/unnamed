class_name LowPolyPrison
extends Stage
## Level 1's square prison and the matching two-gate room used for Level 2.

# (this stage's art is loaded when the stage is made, not when the game starts: as const preloads, every stage's art
# loaded at start, whichever level was played)
var ROOM: PackedScene = load("res://assets/props/low-poly-prison/low_poly_prison.glb") as PackedScene
var HALL_BLOCKOUT: PackedScene = load("res://assets/props/low-poly-prison/prison_gate_hall_blockout.glb") as PackedScene
const TORCHES: Array[Vector3] = [Vector3(-2.25, 2.35, -6.87), Vector3(2.25, 2.35, -6.87), Vector3(-6.90, 2.1, -0.85), Vector3(-6.90, 2.1, 4.45), Vector3(-10.6, 2.2, 0.38)]
const PROPS: Array[Rect2] = [Rect2(-6.55, 3.70, 1.5, 1.35), Rect2(5.4, -6.6, 1.3, 1.5), Rect2(-6.25, -6.45, 1.7, 1.25), Rect2(4.95, 5.50, 1.85, 1.10)]
const CELL_SPAWN := Vector3(-10.75, 0, 2.25)
# World-space rectangles: three floor regions join the yard, gate passage, and exterior cell.
const FLOOR_REGIONS: Array[Rect2] = [Rect2(-6.9, -6.9, 13.8, 13.8), Rect2(1.50, 6.5, 1.50, 2.20), Rect2(0.60, 8.25, 3.30, 3.60)]
const CELL_BOXES: Array[Rect2] = [Rect2(-0.15, 8.25, 0.30, 4.4), Rect2(4.35, 8.25, 0.30, 4.4), Rect2(-0.15, 12.35, 4.8, 0.3), Rect2(3.40, 7.29, 0.10, 2.40), Rect2(0.70, 9.975, 0.70, 1.55)]
const WALK_LIMIT := 6.90
const ROOM_YAW := PI * 0.5  # One counterclockwise quarter-turn viewed from above.

var _flames: Array[MeshInstance3D] = []
var _flame_bases: Array[Vector3] = []
var _sparks: Array[MeshInstance3D] = []
var _materials: Dictionary[int, ShaderMaterial] = {}
var gate_hall := false
var _torches: Array[Vector3] = []
## Rooms 2 to 7 of a run: their own shapes (RoomLayouts), built here as a blockout (the user's call: boxes first,
## walked through, before any art), or null (the square rooms).
var layout: RoomLayouts.Layout
var _walkable: Dictionary[Vector2i, bool] = {}  # the layout's floor cells (1 m) a creature can stand in
var _field_goal := Vector2i(1 << 20, 0)         # the cell the cached path field leads to ...
var _field: Dictionary[Vector2i, int] = {}       # ... and each cell's steps to it

const LAYOUT_WALL_HIGH := 3.4   # m: a layout's back walls (away from the camera) ...
const LAYOUT_WALL_LOW := 1.36   # ... and its front walls, 40% of them (the user's call for the square rooms)
const LAYOUT_PILLAR := 3.4      # its pillars' height, and its middle block's
const LAYOUT_BLOCK := 2.4
const SPAWN_CLEAR := 5.0        # m: no creature starts this close to where he comes in

## Room 1's night (its target picture, concepts/forest-prison/cell-block-target-v1.jpg: the user's ask, 2026-10-10),
## in place of the square rooms' warm sun: a pale moon from the sun's side, a cool rim, warmer and stronger torches,
## thin blue-grey fog (the mist itself lies below the floor, in the forest: CellBlockBlockout.MIST_LAYERS). Tuned against the target, spot by spot
## (art/opening-cell-block/lighting-v1/measure.py).
const NIGHT_MOON := 0xd6d2c4
const NIGHT_MOON_ENERGY := 1.15
const NIGHT_RIM := 0x8fa8cc
const NIGHT_RIM_ENERGY := 2.0
const NIGHT_TORCH := 0xff7a1e
const NIGHT_TORCH_ENERGY := 36.0
const NIGHT_TORCH_RANGE := 7.0
const NIGHT_FOG := 0x5a7084
const NIGHT_FOG_DENSITY := 0.018
const NIGHT_SKY := 0x1c2633
const NIGHT_HEMI_SKY := 0x9aa8b8
const NIGHT_HEMI_GROUND := 0x3a3428
const NIGHT_HEMI := 0.9
const NIGHT_GRADE := 0.35


func _ready() -> void:
	name = "PrisonGateHall" if gate_hall else "LowPolyPrison"
	if gate_hall and PrisonRun.active and "--gate-hall-blockout" not in OS.get_cmdline_user_args():
		layout = RoomLayouts.for_room(PrisonRun.room_number)
	if layout != null:
		_build_layout()
		return
	_torches.assign(TORCHES)
	if gate_hall:
		_torches.pop_back()
		_torches.append_array([Vector3(-2.25, 2.35, 6.87), Vector3(2.25, 2.35, 6.87)])
	rotation.y = ROOM_YAW
	if gate_hall:
		Stage.set_atmosphere(0x17232d, 0.013, 0x17232d, 0x94b6d0, 0x554b35, 1.05)
		Stage.set_grade(0.35)
	else:
		Stage.set_atmosphere(NIGHT_FOG, NIGHT_FOG_DENSITY, NIGHT_SKY, NIGHT_HEMI_SKY, NIGHT_HEMI_GROUND, NIGHT_HEMI)
		Stage.set_grade(NIGHT_GRADE)
	var room_scene: PackedScene = ROOM
	if not gate_hall and Room1V2.ON:  # (room 1 v2: the user's experiment, 2026-10-11)
		room_scene = load(Room1V2.SCENE_PATH) as PackedScene
	if gate_hall:
		room_scene = HALL_BLOCKOUT if "--gate-hall-blockout" in OS.get_cmdline_user_args() else load("res://assets/props/low-poly-prison/prison_gate_hall.glb") as PackedScene
	var art := room_scene.instantiate() as Node3D
	add_child(art)
	_fit_materials(art)
	if not gate_hall and Room1V2.ON:
		Room1V2.paint(art)
	_lights()
	if not gate_hall:  # (room 1: its forest-prison blockout, the user's call 2026-10-10)
		add_child(CellBlockBlockout.new())
		if CellBlockBlockout.SHOW_CRATES and not Room1V2.ON:
			obstacles.append(CellBlockBlockout.CRATE)
		if CellBlockBlockout.SHOW_CORNER_TREE and not Room1V2.ON:
			obstacles.append(CellBlockBlockout.CORNER_TREE_BLOCK)
	for box in PROPS:
		if not gate_hall and not Room1V2.ON and box != PROPS[3]:
			continue  # (room 1: only the right corner's props, as in its target picture: CellBlockBlockout)
		if not gate_hall and not Room1V2.ON:
			obstacles.append(CellBlockBlockout.RIGHT_CORNER_PROPS)  # (moved onto the picture's spots)
			continue
		# Collision rectangles live in world x/z; scene children inherit the rotation.
		obstacles.append(Rect2(Vector2(box.position.y, -box.end.x), Vector2(box.size.y, box.size.x)))
	obstacles.append(Rect2(-12, -12, 4.65, 24))
	obstacles.append(Rect2(7.35, -12, 4.65, 24))
	obstacles.append(Rect2(-12, -12, 24, 4.65))
	if gate_hall:
		obstacles.append(Rect2(-12, 7.35, 24, 4.65))
	else:
		obstacles.append(Rect2(-12, 7.35, 13.05, 0.9))
		obstacles.append(Rect2(3.45, 7.35, 8.55, 0.9))
		for box in CELL_BOXES:
			obstacles.append(box)
	var spark_material := Mats.lambert(Mats.LIT_ROOM, 0xffc864)
	spark_material.set_shader_parameter("emissive", Mats.srgb(0xffc864) * 2.0)
	for i in _torches.size() * 4:
		var spark := Mats.mesh(Geo.icosahedron(), spark_material)
		spark.position = _torches[int(i / 4.0)]
		spark.scale = Vector3.ONE * 0.018
		add_child(spark)
		_sparks.append(spark)


func player_spawn() -> Vector3:
	if layout != null:
		return Vector3(layout.entry.x - 1.6, 0, layout.entry.y)
	return to_global(Vector3(0, 0, 4.0) if gate_hall else CELL_SPAWN)


func crystal_spawn() -> Vector3:
	return Vector3(2.25, 0, 9.05)


## The middle of the exit gate's opening, in the world (for tests, and anything that points the way out).
func exit_point() -> Vector3:
	if layout != null:
		return Vector3(layout.exit.x, 1.4, layout.exit.y)
	return to_global(Vector3(0, 1.4, -7.29))


## The middle of the entry gate's opening (the run comes in there; it never leads back).
func entry_point() -> Vector3:
	if layout != null:
		return Vector3(layout.entry.x, 1.0, layout.entry.y)
	return to_global(Vector3(0, 1.4, 7.29))


## Where a cleared room's crystal appears.
func reward_spawn() -> Vector3:
	if layout != null:
		return Vector3(layout.reward.x, 0, layout.reward.y)
	return Vector3.ZERO


## Pick the gate itself in 3D, so clicking it cannot also trigger a sword strike.
func gate_destination(screen_point: Vector2, camera: Camera3D) -> int:
	if layout != null:
		return _layout_gate(screen_point, camera)
	var origin := to_local(camera.project_ray_origin(screen_point))
	var direction := global_basis.inverse() * camera.project_ray_normal(screen_point)
	if absf(direction.z) < 0.0001:
		return -1
	# A run always travels bottom to top. The old return door remains a dev shortcut.
	var gate_z := 7.29 if gate_hall and not PrisonRun.active else -7.29
	var distance := (gate_z - origin.z) / direction.z
	if distance < 0.0:
		return -1
	var hit := origin + direction * distance
	if absf(hit.x) > 1.5 or hit.y < 0.05:
		return -1
	var top := 2.0 + sqrt(maxf(0.0, 2.25 - hit.x * hit.x))
	if hit.y > top:
		return -1
	return StageSelect.Kind.SQUARE_PRISON if gate_hall and not PrisonRun.active else StageSelect.Kind.GATE_HALL


## Keep the arrival area free; spread even the largest wave across the open floor.
func encounter_positions(count: int) -> Array[Vector3]:
	if layout != null:
		return _layout_positions(count)
	var points: Array[Vector3] = []
	for column in 5:
		for row in 6:
			points.append(Vector3(-4.7 + float(column) * 1.35, 0, -4.5 + float(row) * 1.8))
	points.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.distance_squared_to(Vector3(-2, 0, 0)) < b.distance_squared_to(Vector3(-2, 0, 0)))
	points.resize(mini(count, points.size()))
	return points


## Route through the cell doorway instead of chasing straight through its wall.
func enemy_goal(from: Vector3, goal: Vector3) -> Vector3:
	if layout != null:
		return _layout_goal(from, goal)
	if not gate_hall:
		if from.z < 6.5 and goal.z > 6.5:
			return Vector3(2.25, 0, 6.7)
		if from.z > 8.3 and goal.z < 8.3:
			return Vector3(2.25, 0, 8.0)
		if from.z >= 6.5 and from.z <= 8.3:
			return Vector3(2.25, 0, 8.6 if goal.z > 8.3 else 6.2)
	return goal


func constrain_enemy(previous: Vector3, proposed: Vector3) -> Vector3:
	var resolved := constrain_player(previous, proposed)
	for box in obstacles:
		var near := Vector2(clampf(resolved.x, box.position.x, box.end.x), clampf(resolved.z, box.position.y, box.end.y))
		var offset := Vector2(resolved.x, resolved.z) - near
		var distance := offset.length()
		if distance > 0.0001 and distance < 0.35:
			var push := offset * ((0.35 - distance) / distance)
			resolved += Vector3(push.x, 0, push.y)
	return _clip_to_floor(resolved)


func movement_bounds() -> Rect2:
	if layout != null:
		var all := layout.floors[0]
		for r in layout.floors:
			all = all.merge(r)
		return all.grow(0.45)
	if gate_hall:
		return Rect2(-7.35, -7.35, 14.7, 14.7)
	return Rect2(-7.35, -7.35, 14.7, 19.65)


func camera_yard_limited() -> bool:
	return false


func _clip_to_floor(point: Vector3) -> Vector3:
	if gate_hall and layout == null:
		return Vector3(clampf(point.x, -WALK_LIMIT, WALK_LIMIT), point.y, clampf(point.z, -WALK_LIMIT, WALK_LIMIT))
	var at := Vector2(point.x, point.z)
	var nearest := at
	var distance := INF
	var regions: Array[Rect2] = FLOOR_REGIONS
	if layout != null:
		regions = layout.floors
	for region in regions:
		var candidate := Vector2(clampf(at.x, region.position.x, region.end.x), clampf(at.y, region.position.y, region.end.y))
		var d := at.distance_squared_to(candidate)
		if d < distance:
			distance = d
			nearest = candidate
	if layout != null:  # (and his radius off the wall blocks round him: each 1 m cell that is not floor)
		var cell := Vector2i(floori(nearest.x), floori(nearest.y))
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var c := cell + Vector2i(dx, dz)
				if _floor_cell(c):
					continue
				var box := Rect2(Vector2(c), Vector2.ONE)
				var near := Vector2(clampf(nearest.x, box.position.x, box.end.x), clampf(nearest.y, box.position.y, box.end.y))
				var off := nearest - near
				if off.length() < Wizard.RADIUS:
					nearest = near + (off.normalized() if off.length() > 0.0001 else -Vector2(dx, dz).normalized()) * Wizard.RADIUS
	return Vector3(nearest.x, point.y, nearest.y)


## True if the layout's 1 m cell `c` (its corner at c) is floor.
func _floor_cell(c: Vector2i) -> bool:
	var centre := Vector2(c) + Vector2(0.5, 0.5)
	for r in layout.floors:
		if r.has_point(centre):
			return true
	return false


func constrain_player(previous: Vector3, proposed: Vector3) -> Vector3:
	# Small steps prevent a long-frame dodge from crossing the wall beside the gate.
	var steps := maxi(1, int(ceilf(previous.distance_to(proposed) / 0.18)))
	var step := (proposed - previous) / float(steps)
	var resolved := _clip_to_floor(previous)
	for _i in steps:
		resolved = _clip_to_floor(resolved + step)
	return resolved


func contains_projectile(point: Vector3, radius: float) -> bool:
	if layout != null:
		var at := Vector2(point.x, point.z)
		for b in layout.blocks:
			if b.grow(radius).has_point(at):
				return false
		for r in layout.floors:
			if r.grow(-radius).has_point(at):
				return true
		return false
	if gate_hall:
		return movement_bounds().grow(-radius).has_point(Vector2(point.x, point.z))
	for region in FLOOR_REGIONS:
		if region.grow(Wizard.RADIUS - radius).has_point(Vector2(point.x, point.z)):
			return true
	return false


func _fit_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if String(mi.name).begins_with("PrisonFlame"):
			_flames.append(mi)
			_flame_bases.append(mi.scale)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in mi.mesh.get_surface_count():
			var source := mi.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var material_id := source.get_instance_id()
			if not _materials.has(material_id):
				var converted := ShaderMaterial.new()
				converted.shader = Mats.LIT_ROOM
				converted.set_shader_parameter("albedo", source.albedo_color)
				if source.emission_enabled:
					converted.set_shader_parameter("emissive", source.emission * source.emission_energy_multiplier)
				_materials[material_id] = converted
			mi.set_surface_override_material(surface, _materials[material_id])
	for child in node.get_children():
		_fit_materials(child)


## The sun, the rim light and the torches' lights. `sun_parent`: where the sun and rim go (the layout rooms, unturned,
## give a node turned as the square rooms are, so their light falls the same way); the torches go on the stage.
func _lights(sun_parent: Node3D = null) -> void:
	if sun_parent == null:
		sun_parent = self
	var night := (layout == null and not gate_hall) or (layout != null and Room1V2.ON)  # (room 1's night, and v2's rooms)
	var sun := DirectionalLight3D.new()
	sun.light_color = Mats.srgb(NIGHT_MOON if night else 0xffd08a)
	sun.light_energy = Lights.energy(NIGHT_MOON_ENERGY if night else 3.0)
	sun.light_specular = 0.0
	sun.basis = Basis.looking_at(Vector3(8, -11, 5).normalized(), Vector3.UP)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 45.0
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.1
	sun_parent.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.light_color = Mats.srgb(NIGHT_RIM if night else 0x7299cf)
	rim.light_energy = Lights.energy(NIGHT_RIM_ENERGY if night else 0.9)
	rim.basis = Basis.looking_at(Vector3(-6, -6, 8).normalized(), Vector3.UP)
	sun_parent.add_child(rim)
	for point in _torches:
		var light := Lights.omni(NIGHT_TORCH, NIGHT_TORCH_ENERGY, NIGHT_TORCH_RANGE) if night else Lights.omni(0xff9b45, 24.0, 6.0)
		light.position = point + Vector3(0.1, 0.25, 0.1)
		add_child(light)


func tick(_dt: float, time: float) -> void:
	if is_instance_valid(focus):
		focus.position = _clip_to_floor(focus.position)
	for i in _flames.size():
		_flames[i].scale.y = _flame_bases[i].y * (1.0 + sin(time * 8.0 + float(i)) * 0.16)
	for i in _sparks.size():
		var phase := float(i % 4) / 4.0
		var life := fposmod(time * 0.45 + phase, 1.0)
		_sparks[i].position = _torches[int(i / 4.0)] + Vector3(sin(time + float(i)) * life * 0.12, 0.4 + life * 0.75, 0.12)
		_sparks[i].scale = Vector3.ONE * (0.018 * sin(life * PI))


# =====================================================================
# Layout rooms (rooms 2 to 7 of a run: RoomLayouts), as a blockout
# =====================================================================

## Builds a layout room: its floor, its walls round it (each 1 m cell outside the floor that touches it: tall on the
## sides away from the camera, low on the two toward it), the gates (gaps in the outer wall, framed by posts and a
## lintel), its blocks (pillars, the middle block), torches by the exit; and the cells its creatures can stand in.
func _build_layout() -> void:
	name = "PrisonLayoutRoom%d" % PrisonRun.room_number
	var v2 := Room1V2.ON and ResourceLoader.exists(Room1V2.layout_scene(PrisonRun.room_number))
	if v2:  # (the room built in code, as room 1 v2: models/room1-v2/build_layout_room.py; its night, as room 1's)
		Stage.set_atmosphere(NIGHT_FOG, NIGHT_FOG_DENSITY, NIGHT_SKY, NIGHT_HEMI_SKY, NIGHT_HEMI_GROUND, NIGHT_HEMI)
		Stage.set_grade(NIGHT_GRADE)
		var art := (load(Room1V2.layout_scene(PrisonRun.room_number)) as PackedScene).instantiate() as Node3D
		add_child(art)
		_fit_materials(art)
		Room1V2.paint(art)
		add_child(CellBlockBlockout.new())  # (with v2 on: only the forest floor far below and the mist)
		for prop in Room1V2.layout_props(PrisonRun.room_number):
			obstacles.append(prop)
	else:
		Stage.set_atmosphere(0x17232d, 0.013, 0x17232d, 0x94b6d0, 0x554b35, 1.05)
		Stage.set_grade(0.35)
	for b in layout.blocks:
		obstacles.append(b)
	var floor_st := _surface()
	var high_st := _surface()
	var low_st := _surface()
	var block_st := _surface()
	var base_st := _surface()
	var gate_st := _surface()
	var bounds := movement_bounds().grow(1.5)
	_box(base_st, Vector3(bounds.get_center().x, -0.7, bounds.get_center().y), Vector3(bounds.size.x, 1.2, bounds.size.y))
	for r in layout.floors:
		_box(floor_st, Vector3(r.get_center().x, -0.1, r.get_center().y), Vector3(r.size.x, 0.2, r.size.y))
	# the cells: floor, and the walls round it
	var cells: Dictionary[Vector2i, bool] = {}
	for r in layout.floors:
		for z in range(int(r.position.y), int(r.end.y)):
			for x in range(int(r.position.x), int(r.end.x)):
				cells[Vector2i(x, z)] = true
	var walls: Dictionary[Vector2i, bool] = {}
	for c in cells:
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var n := c + Vector2i(dx, dz)
				if not cells.has(n):
					walls[n] = true
	for w in walls:
		if _in_gate(w, layout.entry) or _in_gate(w, layout.exit):
			continue
		var high := _back_wall(w, cells)
		var h := LAYOUT_WALL_HIGH if high else LAYOUT_WALL_LOW
		_box(high_st if high else low_st, Vector3(w.x + 0.5, h * 0.5, w.y + 0.5), Vector3(1.0, h, 1.0))
	# the gates: a post each side and a lintel over the exit; the entry's posts low, as its wall
	for gate: Vector2 in [layout.exit, layout.entry]:
		var outward := -1.0 if gate == layout.exit else 1.0
		var x := gate.x + outward * 0.5
		var h := LAYOUT_WALL_HIGH if gate == layout.exit else LAYOUT_WALL_LOW
		for side: float in [-1.0, 1.0]:
			_box(gate_st, Vector3(x, h * 0.5 + 0.1, gate.y + side * (RoomLayouts.GATE_WIDTH * 0.5 + 0.25)), Vector3(1.2, h + 0.2, 0.5))
		if gate == layout.exit:
			_box(gate_st, Vector3(x, h + 0.2, gate.y), Vector3(1.2, 0.5, RoomLayouts.GATE_WIDTH + 1.0))
	for b in layout.blocks:
		var h := LAYOUT_PILLAR if b.size.x < 3.0 else LAYOUT_BLOCK
		_box(block_st, Vector3(b.get_center().x, h * 0.5, b.get_center().y), Vector3(b.size.x, h, b.size.y))
	if not v2:
		_add_surface(base_st, 0x354143)
		_add_surface(floor_st, 0x6e7570)
		_add_surface(high_st, 0x8a8a77)
		_add_surface(low_st, 0x777e71)
		_add_surface(block_st, 0x99947b)
		_add_surface(gate_st, 0x4a4f4a)
	# the cells a creature can stand in (floor, clear of the blocks), for their paths
	for c in cells:
		var centre := Vector2(c) + Vector2(0.5, 0.5)
		var free := true
		for b in layout.blocks:
			if b.grow(0.4).has_point(centre):
				free = false
		if free:
			_walkable[c] = true
	# torches by the exit, on its wall
	_torches.clear()
	for side: float in [-1.0, 1.0]:
		_torches.append(Vector3(layout.exit.x + 0.1, 2.35, layout.exit.y + side * (RoomLayouts.GATE_WIDTH * 0.5 + 0.9)))
	var pivot := Node3D.new()
	pivot.rotation.y = ROOM_YAW
	add_child(pivot)
	_lights(pivot)
	var spark_material := Mats.lambert(Mats.LIT_ROOM, 0xffc864)
	spark_material.set_shader_parameter("emissive", Mats.srgb(0xffc864) * 2.0)
	for i in _torches.size() * 4:
		var spark := Mats.mesh(Geo.icosahedron(), spark_material)
		spark.position = _torches[int(i / 4.0)]
		spark.scale = Vector3.ONE * 0.018
		add_child(spark)
		_sparks.append(spark)


## True if wall cell `w` is in the gap of the gate at `gate` (a point on the +x or -x wall).
func _in_gate(w: Vector2i, gate: Vector2) -> bool:
	var on_wall := (w.x == int(gate.x)) if gate.x > 0.0 else (w.x == int(gate.x) - 1)
	return on_wall and absf(w.y + 0.5 - gate.y) < RoomLayouts.GATE_WIDTH * 0.5


## True if wall cell `w` stands tall: on a side of the floor away from the camera (-x or -z of it), or a corner
## that meets such a wall; the walls on the floor's +x and +z sides (toward the camera) stand low.
func _back_wall(w: Vector2i, cells: Dictionary[Vector2i, bool]) -> bool:
	var low := false
	for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
		if cells.has(w + d):
			if d.x > 0 or d.y > 0:
				return true  # (the floor is on its +x or +z side: it is on the floor's -x or -z side)
			low = true
	if low:
		return false
	return not (cells.has(w + Vector2i(-1, -1)))  # (a corner: low only where two low walls meet)


func _surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## A box centred at `c`, `s` in size, into `st` (flat faces, their normals out).
func _box(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	var faces: Array[Array] = [
		[Vector3.RIGHT, Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)],
		[Vector3.LEFT, Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)],
		[Vector3.UP, Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)],
		[Vector3.DOWN, Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)],
		[Vector3.BACK, Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)],
		[Vector3.FORWARD, Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var a: Vector3 = f[1]
		var b: Vector3 = f[2]
		var cc: Vector3 = f[3]
		var d: Vector3 = f[4]
		for v: Vector3 in [a, cc, b, a, d, cc]:
			st.set_normal(n)
			st.add_vertex(c + v)


func _add_surface(st: SurfaceTool, hex: int) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Mats.lambert(Mats.LIT_ROOM, hex)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)


## The exit gate under the cursor: its opening on the -x wall.
func _layout_gate(screen_point: Vector2, camera: Camera3D) -> int:
	var origin := camera.project_ray_origin(screen_point)
	var direction := camera.project_ray_normal(screen_point)
	if absf(direction.x) < 0.0001:
		return -1
	var distance := (layout.exit.x - origin.x) / direction.x
	if distance < 0.0:
		return -1
	var hit := origin + direction * distance
	if absf(hit.z - layout.exit.y) > RoomLayouts.GATE_WIDTH * 0.5 or hit.y < 0.05 or hit.y > LAYOUT_WALL_HIGH:
		return -1
	return StageSelect.Kind.GATE_HALL


## The wave's places: spread over the whole room (the user wants its shape to matter), each new one the free cell
## furthest from the ones taken (and from his entry), never within SPAWN_CLEAR of where he comes in. Each wave is
## laid out the same way every time (no randomness).
func _layout_positions(count: int) -> Array[Vector3]:
	var spawn := player_spawn()
	var candidates: Array[Vector3] = []
	for c in _walkable:
		var p := Vector3(c.x + 0.5, 0, c.y + 0.5)
		if p.distance_to(spawn) > SPAWN_CLEAR:
			candidates.append(p)
	candidates.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return a.x < b.x or (a.x == b.x and a.z < b.z))  # (a fixed order, so the result never changes)
	var taken: Array[Vector3] = [spawn]
	var points: Array[Vector3] = []
	while points.size() < count and not candidates.is_empty():
		var best := 0
		var best_d := -1.0
		for i in candidates.size():
			var d := INF
			for t in taken:
				d = minf(d, candidates[i].distance_squared_to(t))
			if d > best_d:
				best_d = d
				best = i
		points.append(candidates[best])
		taken.append(candidates[best])
		candidates.remove_at(best)
	return points


## A creature at `from` going to `goal`: straight there if the way is clear, else the next cell along the shortest
## way round (the path field to the goal's cell: steps across free cells).
func _layout_goal(from: Vector3, goal: Vector3) -> Vector3:
	if _clear_line(from, goal):
		return goal
	var goal_cell := Vector2i(floori(goal.x), floori(goal.z))
	var from_cell := Vector2i(floori(from.x), floori(from.z))
	if not _walkable.has(goal_cell) or not _walkable.has(from_cell):
		return goal
	if goal_cell != _field_goal:
		_field_goal = goal_cell
		_field.clear()
		_field[goal_cell] = 0
		var queue: Array[Vector2i] = [goal_cell]
		var head := 0
		while head < queue.size():
			var c := queue[head]
			head += 1
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n := c + d
				if _walkable.has(n) and not _field.has(n):
					_field[n] = _field[c] + 1
					queue.append(n)
	var best := from_cell
	var best_steps: int = _field.get(from_cell, 1 << 20)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var n := from_cell + Vector2i(dx, dz)
			if n == from_cell or not _field.has(n):
				continue
			if dx != 0 and dz != 0 and not (_walkable.has(from_cell + Vector2i(dx, 0)) and _walkable.has(from_cell + Vector2i(0, dz))):
				continue  # (no cutting a corner)
			if _field[n] < best_steps:
				best_steps = _field[n]
				best = n
	return Vector3(best.x + 0.5, from.y, best.y + 0.5)


## True if a creature can walk straight from `a` to `b`: every point along the way on a free cell.
func _clear_line(a: Vector3, b: Vector3) -> bool:
	var length := Vector2(b.x - a.x, b.z - a.z).length()
	var steps := maxi(1, int(ceilf(length / 0.4)))
	for i in steps + 1:
		var p := a.lerp(b, float(i) / float(steps))
		if not _walkable.has(Vector2i(floori(p.x), floori(p.z))):
			return false
	return true