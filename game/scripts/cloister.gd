class_name Cloister
extends Stage
## Level 3: the approved Ember Cloister study, with the game's existing player and combat.

# (this stage's art is loaded when the stage is made, not when the game starts: as const preloads, every stage's art
# loaded at start, whichever level was played)
var ROOM: PackedScene = load("res://assets/props/cloister/ember_cloister.glb") as PackedScene
var PORTAL: Shader = load("res://shaders/cloister_portal.gdshader") as Shader
var LEAF: Shader = load("res://shaders/cloister_leaf.gdshader") as Shader
const ROOM_SCALE := 1.2
const FLOOR_Y := 0.23
const BRAZIERS: Array[Vector2] = [Vector2(-0.05, -3.6), Vector2(3.5, -3.6), Vector2(-4.8, 2.0)]
const PROP_BOXES: Array[Rect2] = [
	Rect2(-4.0, -2.45, 1.1, 1.1), Rect2(4.05, -2.65, 1.1, 1.1),
	Rect2(3.95, 3.05, 1.1, 1.1), Rect2(-3.95, 1.95, 2.55, 1.65),
	Rect2(-5.23, -3.03, 0.66, 0.66), Rect2(4.04, -4.61, 0.72, 0.72),
	Rect2(-4.48, -4.73, 0.56, 0.56), Rect2(-5.11, -0.47, 1.12, 0.74),
	Rect2(3.81, -0.08, 0.98, 1.46), Rect2(5.24, -0.56, 0.52, 0.52),
]

var _flames: Array[MeshInstance3D] = []
var _sparks: Array[MeshInstance3D] = []
var _materials: Dictionary[int, ShaderMaterial] = {}
var _art: Node3D


func _ready() -> void:
	name = "EmberCloister"
	# (the light pass: a warm dusk. Little ambient light, so the braziers' pools and the low sun do the work; a cool
	# evening sky in the shade; a warm violet haze; the game's warm colour grade on)
	Stage.set_atmosphere(0x2d2638, 0.016, 0x241c2c, 0x6f8fd8, 0x4e5236, 1.6)
	RenderingServer.global_shader_parameter_set(&"grade_amount", 0.55)
	_art = ROOM.instantiate() as Node3D
	_art.scale = Vector3.ONE * ROOM_SCALE
	_art.position.y = -FLOOR_Y * ROOM_SCALE
	add_child(_art)
	_fit_materials(_art)
	_lights()
	_colliders()
	_embers()


## Join the existing linear-light/resolve pipeline, including two-sided leaf cards.
func _fit_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if String(mi.name).begins_with("BrazierFlame"):
			_flames.append(mi)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.name == &"CloisterPortal":
			var portal_material := ShaderMaterial.new()
			portal_material.shader = PORTAL
			mi.material_override = portal_material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			for surface in mi.mesh.get_surface_count():
				var source := mi.mesh.surface_get_material(surface) as StandardMaterial3D
				if source == null:
					continue
				var material_id := source.get_instance_id()
				if not _materials.has(material_id):
					var converted := ShaderMaterial.new()
					converted.shader = LEAF if source.cull_mode == BaseMaterial3D.CULL_DISABLED else Mats.LIT_ROOM
					converted.set_shader_parameter("albedo", source.albedo_color)
					if source.emission_enabled:
						converted.set_shader_parameter("emissive", source.emission * source.emission_energy_multiplier)
					_materials[material_id] = converted
				mi.set_surface_override_material(surface, _materials[material_id])
	for child in node.get_children():
		_fit_materials(child)


func _lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Mats.srgb(0xffb46a)   # (low and golden, from the open front left: the far wall glows, the
	# gate's wall stands in its own cool shade, long shadows run back across the floor)
	sun.light_energy = Lights.energy(4.2)
	sun.light_specular = 0.0
	sun.basis = Basis.looking_at(Vector3(0.55, -0.5, -0.7).normalized(), Vector3.UP)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 45.0
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.1
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.light_color = Mats.srgb(0x6d86cc)   # (the cool evening sky's edge light)
	rim.light_energy = Lights.energy(0.7)
	rim.basis = Basis.looking_at(Vector3(-6, -6, 8).normalized(), Vector3.UP)
	add_child(rim)
	var portal_light := Lights.omni(0x65ead1, 22.0, 8.0)
	portal_light.position = Vector3(1.7, 1.6, -3.9) * ROOM_SCALE
	add_child(portal_light)
	for point in BRAZIERS:
		var light := Lights.omni(0xff9442, 24.0, 5.5)   # (warm pools that really light the floor and walls)
		light.position = Vector3(point.x, 1.9 - FLOOR_Y, point.y) * ROOM_SCALE
		add_child(light)


func _colliders() -> void:
	for box in PROP_BOXES:
		obstacles.append(Rect2(box.position * ROOM_SCALE, box.size * ROOM_SCALE))
	for point in BRAZIERS:
		obstacles.append(Rect2((point - Vector2.ONE * 0.3) * ROOM_SCALE, Vector2.ONE * 0.6 * ROOM_SCALE))
	# Thick boundary strips keep walking and dodging on the raised room foundation.
	obstacles.append(Rect2(-12.0, -12.0, 4.65, 24.0))
	obstacles.append(Rect2(7.8, -12.0, 4.2, 24.0))
	obstacles.append(Rect2(-12.0, -12.0, 24.0, 6.1))
	obstacles.append(Rect2(-12.0, 6.55, 24.0, 5.45))


func _embers() -> void:
	var material := Mats.lambert(Mats.LIT_ROOM, 0xffc864)
	material.set_shader_parameter("emissive", Mats.srgb(0xffc864) * 3.0)
	for point in BRAZIERS:
		for _i in 8:
			var spark := Mats.mesh(Geo.icosahedron(), material)
			spark.position = Vector3(point.x, 1.6, point.y)
			spark.scale = Vector3.ONE * 0.02
			_art.add_child(spark)
			_sparks.append(spark)


func tick(_dt: float, time: float) -> void:
	for i in _flames.size():
		var flame := _flames[i]
		flame.scale.y = 1.0 + sin(time * 9.0 + float(i)) * 0.18
		flame.rotation.y = time * 0.8 + float(i)
	for i in _sparks.size():
		var point := BRAZIERS[int(i / 8.0)]
		var phase := float(i % 8) / 8.0
		var life := fposmod(time * 0.4 + phase, 1.0)
		_sparks[i].position = Vector3(point.x + sin(time + phase * 8.0) * life * 0.23,
			1.6 + life * 1.3, point.y + cos(phase * 9.0) * life * 0.2)
		_sparks[i].scale = Vector3.ONE * (0.018 * sin(life * PI))
