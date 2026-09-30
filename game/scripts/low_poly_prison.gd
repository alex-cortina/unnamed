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


func _ready() -> void:
	name = "PrisonGateHall" if gate_hall else "LowPolyPrison"
	_torches.assign(TORCHES)
	if gate_hall:
		_torches.pop_back()
		_torches.append_array([Vector3(-2.25, 2.35, 6.87), Vector3(2.25, 2.35, 6.87)])
	rotation.y = ROOM_YAW
	Stage.set_atmosphere(0x17232d, 0.013, 0x17232d, 0x94b6d0, 0x554b35, 1.05)
	RenderingServer.global_shader_parameter_set(&"grade_amount", 0.35)
	var room_scene: PackedScene = ROOM
	if gate_hall:
		room_scene = HALL_BLOCKOUT if "--gate-hall-blockout" in OS.get_cmdline_user_args() else load("res://assets/props/low-poly-prison/prison_gate_hall.glb") as PackedScene
	var art := room_scene.instantiate() as Node3D
	add_child(art)
	_fit_materials(art)
	_lights()
	for box in PROPS:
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
	return to_global(Vector3(0, 0, 4.0) if gate_hall else CELL_SPAWN)


func crystal_spawn() -> Vector3:
	return Vector3(2.25, 0, 9.05)


## Pick the gate itself in 3D, so clicking it cannot also trigger a sword strike.
func gate_destination(screen_point: Vector2, camera: Camera3D) -> int:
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
	return InspectCamera.StageKind.SQUARE_PRISON if gate_hall and not PrisonRun.active else InspectCamera.StageKind.GATE_HALL


## Keep the arrival area free; spread even the largest wave across the open floor.
func encounter_positions(count: int) -> Array[Vector3]:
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
	if gate_hall:
		return Rect2(-7.35, -7.35, 14.7, 14.7)
	return Rect2(-7.35, -7.35, 14.7, 19.65)


func camera_yard_limited() -> bool:
	return false


func _clip_to_floor(point: Vector3) -> Vector3:
	if gate_hall:
		return Vector3(clampf(point.x, -WALK_LIMIT, WALK_LIMIT), point.y, clampf(point.z, -WALK_LIMIT, WALK_LIMIT))
	var at := Vector2(point.x, point.z)
	var nearest := at
	var distance := INF
	for region in FLOOR_REGIONS:
		var candidate := Vector2(clampf(at.x, region.position.x, region.end.x), clampf(at.y, region.position.y, region.end.y))
		var d := at.distance_squared_to(candidate)
		if d < distance:
			distance = d
			nearest = candidate
	return Vector3(nearest.x, point.y, nearest.y)


func constrain_player(previous: Vector3, proposed: Vector3) -> Vector3:
	# Small steps prevent a long-frame dodge from crossing the wall beside the gate.
	var steps := maxi(1, int(ceilf(previous.distance_to(proposed) / 0.18)))
	var step := (proposed - previous) / float(steps)
	var resolved := _clip_to_floor(previous)
	for _i in steps:
		resolved = _clip_to_floor(resolved + step)
	return resolved


func contains_projectile(point: Vector3, radius: float) -> bool:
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


func _lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Mats.srgb(0xffd08a)
	sun.light_energy = Lights.energy(3.0)
	sun.light_specular = 0.0
	sun.basis = Basis.looking_at(Vector3(8, -11, 5).normalized(), Vector3.UP)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 45.0
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.1
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.light_color = Mats.srgb(0x7299cf)
	rim.light_energy = Lights.energy(0.9)
	rim.basis = Basis.looking_at(Vector3(-6, -6, 8).normalized(), Vector3.UP)
	add_child(rim)
	for point in _torches:
		var light := Lights.omni(0xff9b45, 24.0, 6.0)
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
