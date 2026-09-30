class_name OpeningCellBlock
extends Stage
## The opening forest-prison cell block, measured against the supplied concept.
## The exported layout and meshes share world coordinates, with the floor at y = 0.

const ASSET_ROOT := "res://assets/props/opening-cell-block/"
const STONE_SHADER := "res://shaders/cell_block_stone.gdshader"
const FRONT_SHADER := "res://shaders/cell_block_front.gdshader"
const EMBERS_PER_TORCH := 6
const MOVEMENT_STEP := 0.14

var _spawn := Vector3(-5.35, 0.0, -4.25)
var _bounds := Rect2(-7.65, -6.65, 15.3, 13.3)
var _torches: Array[Vector3] = []
var _torch_lights: Array[OmniLight3D] = []
var _light_energy := 27.0
var _flames: Array[MeshInstance3D] = []
var _flame_bases: Array[Vector3] = []
var _cell_fronts: Array[MeshInstance3D] = []
var _front_fade := 0.0
var _sparks: Array[MeshInstance3D] = []
var _materials: Dictionary[String, ShaderMaterial] = {}
var _stone_shader: Shader
var _front_shader: Shader
var _character_lit := false


func _ready() -> void:
	name = "OpeningCellBlock"
	_read_layout()
	Stage.set_atmosphere(0x0b101b, 0.009, 0x080d16, 0x72809f, 0x282a35, 0.45)
	RenderingServer.global_shader_parameter_set(&"grade_amount", 0.25)
	_stone_shader = load(STONE_SHADER) as Shader
	_front_shader = load(FRONT_SHADER) as Shader
	_front_fade = 0.88 if _spawn.z < -3.2 else 0.0
	var filename := "opening_cell_block_blockout.glb" if "--cell-block-blockout" in OS.get_cmdline_user_args() else "opening_cell_block.glb"
	var packed := load(ASSET_ROOT + filename) as PackedScene
	if packed != null:
		var art := packed.instantiate() as Node3D
		add_child(art)
		_fit_materials(art)
	_lights()
	_embers()


func _read_layout() -> void:
	var source := FileAccess.get_file_as_string(ASSET_ROOT + "layout.json")
	var parsed: Variant = JSON.parse_string(source)
	if not parsed is Dictionary:
		push_error("Opening cell block layout is missing or invalid.")
		return
	var layout: Dictionary = parsed
	var spawn_values: Array = layout.get("spawn", [-5.35, 0.0, -4.25])
	_spawn = Vector3(_number(spawn_values[0]), _number(spawn_values[1]), _number(spawn_values[2]))
	var bounds_values: Array = layout.get("bounds", [-7.65, -6.65, 15.3, 13.3])
	_bounds = _rect(bounds_values)
	var boxes: Array = layout.get("obstacles", [])
	for values: Array in boxes:
		obstacles.append(_rect(values))
	var points: Array = layout.get("torches", [])
	for values: Array in points:
		_torches.append(Vector3(_number(values[0]), _number(values[1]), _number(values[2])))
	_light_energy = _number(layout.get("light_energy", 27.0))


func _rect(values: Array) -> Rect2:
	return Rect2(_number(values[0]), _number(values[1]), _number(values[2]), _number(values[3]))


func _number(value: Variant) -> float:
	if value is float:
		return value
	if value is int:
		return value
	push_error("Opening cell block layout contains a non-numeric coordinate.")
	return 0.0


func player_spawn() -> Vector3:
	return _spawn


func movement_bounds() -> Rect2:
	return _bounds


func _point_clear(point: Vector2, radius: float) -> bool:
	var inner := _bounds.grow(-radius)
	if point.x < inner.position.x or point.x > inner.end.x or point.y < inner.position.y or point.y > inner.end.y:
		return false
	for obstacle in obstacles:
		var box := obstacle.grow(radius)
		if point.x > box.position.x and point.x < box.end.x and point.y > box.position.y and point.y < box.end.y:
			return false
	return true


func constrain_player(previous: Vector3, proposed: Vector3) -> Vector3:
	# Testing only the final position misses thin bars during a dodge. Sweep small
	# steps, then keep the unblocked axis so ordinary movement slides along walls.
	var from := Vector2(previous.x, previous.z)
	var to := Vector2(proposed.x, proposed.z)
	var steps := maxi(1, int(ceilf(from.distance_to(to) / MOVEMENT_STEP)))
	var step := (to - from) / float(steps)
	var resolved := from
	for _i in steps:
		var candidate := resolved + step
		if _point_clear(candidate, Wizard.RADIUS):
			resolved = candidate
			continue
		var along_x := resolved + Vector2(step.x, 0.0)
		if _point_clear(along_x, Wizard.RADIUS):
			resolved = along_x
		var along_z := resolved + Vector2(0.0, step.y)
		if _point_clear(along_z, Wizard.RADIUS):
			resolved = along_z
	return Vector3(resolved.x, proposed.y, resolved.y)


func contains_projectile(point: Vector3, radius: float) -> bool:
	return _point_clear(Vector2(point.x, point.z), radius)


func _fit_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		var is_cell_front := String(instance.name).begins_with("CellFront")
		if is_cell_front:
			_cell_fronts.append(instance)
			instance.set_instance_shader_parameter(&"fade", _front_fade)
		if String(instance.name).begins_with("TorchFlame"):
			_flames.append(instance)
			_flame_bases.append(instance.scale)
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in instance.mesh.get_surface_count():
			var source := instance.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null:
				continue
			# A shared imported stone material is also used by solid back walls.
			# Keep its fading cell-front variant separate from the ordinary one.
			var material_key := "%d:%s" % [source.get_instance_id(), str(is_cell_front)]
			if not _materials.has(material_key):
				var converted := ShaderMaterial.new()
				if is_cell_front:
					converted.shader = _front_shader
				else:
					converted.shader = _stone_shader if source.vertex_color_use_as_albedo else Mats.LIT_ROOM
				converted.set_shader_parameter("albedo", source.albedo_color)
				if source.emission_enabled:
					converted.set_shader_parameter("emissive", source.emission * source.emission_energy_multiplier)
				_materials[material_key] = converted
			instance.set_surface_override_material(surface, _materials[material_key])
	for child in node.get_children():
		_fit_materials(child)


func _lights() -> void:
	# A little cool light picks out stone edges; torch pools carry the room's warmth.
	var skylight := DirectionalLight3D.new()
	skylight.light_color = Mats.srgb(0x849ed4)
	skylight.light_energy = Lights.energy(0.40)
	skylight.light_specular = 0.0
	skylight.basis = Basis.looking_at(Vector3(0.6, -1.0, 0.35).normalized(), Vector3.UP)
	skylight.shadow_enabled = true
	skylight.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	skylight.directional_shadow_max_distance = 45.0
	skylight.shadow_bias = 0.02
	skylight.shadow_normal_bias = 0.1
	add_child(skylight)
	var front_fill := DirectionalLight3D.new()
	front_fill.light_color = Mats.srgb(0xa0a9b9)
	front_fill.light_energy = Lights.energy(0.15)
	front_fill.light_specular = 0.0
	front_fill.basis = Basis.looking_at(Vector3(-0.6, -0.7, -0.6).normalized(), Vector3.UP)
	front_fill.shadow_enabled = false
	add_child(front_fill)
	# Keep the prison dark while separating the player's robe from its shadows.
	var character_fill := DirectionalLight3D.new()
	character_fill.light_color = Mats.srgb(0xaab6cf)
	character_fill.light_energy = Lights.energy(1.8)
	character_fill.light_specular = 0.0
	character_fill.basis = Basis.looking_at(Vector3(-0.6, -0.7, -0.6).normalized(), Vector3.UP)
	character_fill.shadow_enabled = false
	character_fill.light_cull_mask = 2
	add_child(character_fill)
	for point in _torches:
		var light := Lights.omni(0xff9b43, _light_energy, 4.7)
		light.position = point + Vector3(0.0, 0.12, 0.0)
		light.shadow_enabled = true
		light.shadow_bias = 0.09
		light.shadow_normal_bias = 0.06
		add_child(light)
		_torch_lights.append(light)


func _embers() -> void:
	var material := Mats.lambert(Mats.LIT_ROOM, 0xffc16a)
	material.set_shader_parameter("emissive", Mats.srgb(0xffc16a) * 2.0)
	for point in _torches:
		for _i in EMBERS_PER_TORCH:
			var spark := Mats.mesh(Geo.icosahedron(), material)
			spark.position = point
			spark.scale = Vector3.ONE * 0.017
			add_child(spark)
			_sparks.append(spark)


func _set_character_light_layer(node: Node) -> void:
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		geometry.layers |= 2
	for child in node.get_children():
		_set_character_light_layer(child)


func tick(dt: float, time: float) -> void:
	if not _character_lit and is_instance_valid(focus):
		_set_character_light_layer(focus)
		_character_lit = true
	# From the game camera the cell fronts cover a prisoner standing behind them.
	# Restore the full masonry as soon as the player steps into the main hall.
	var fade_target := 0.88 if is_instance_valid(focus) and focus.position.z < -3.2 else 0.0
	_front_fade = move_toward(_front_fade, fade_target, dt * 4.0)
	for front in _cell_fronts:
		front.set_instance_shader_parameter(&"fade", _front_fade)
		if is_instance_valid(focus):
			front.set_instance_shader_parameter(&"prisoner", focus.global_position)
	for i in _flames.size():
		var phase := float(i) * 1.71
		var flicker := sin(time * 8.3 + phase) * 0.11 + sin(time * 13.1 + phase) * 0.05
		_flames[i].scale = _flame_bases[i] * Vector3(1.0 - flicker * 0.4, 1.0 + flicker, 1.0 - flicker * 0.4)
	for i in _torch_lights.size():
		_torch_lights[i].light_energy = Lights.energy(_light_energy * (1.0 + sin(time * 7.0 + float(i) * 2.1) * 0.035))
	for i in _sparks.size():
		var phase := float(i % EMBERS_PER_TORCH) / float(EMBERS_PER_TORCH)
		var life := fposmod(time * 0.43 + phase, 1.0)
		var point := _torches[int(i / float(EMBERS_PER_TORCH))]
		_sparks[i].position = point + Vector3(sin(time * 1.3 + float(i)) * life * 0.17, 0.12 + life * 0.9, cos(float(i) * 1.9) * life * 0.12)
		_sparks[i].scale = Vector3.ONE * (0.017 * sin(life * PI))
