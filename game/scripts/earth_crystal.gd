class_name EarthCrystal
extends Node3D
## Blender-modelled pickup family. Interaction remains in EarthSpellPickup.

const ART_COLORS: Dictionary[StringName, int] = {&"earth": ElementCatalog.COLORS[&"earth"], &"fire": ElementCatalog.COLORS[&"fire"], &"water": ElementCatalog.COLORS[&"water"], &"cold": ElementCatalog.COLORS[&"cold"], &"lightning": ElementCatalog.COLORS[&"lightning"], &"life": ElementCatalog.COLORS[&"life"], &"holy": ElementCatalog.COLORS[&"holy"], &"arcane": 0xdf1538, &"ice": 0x80c9ff, &"poison": 0xd8ed08}
const GROUND_GLOW := preload("res://shaders/relic_ground_glow.gdshader")
const MINERAL_MATERIAL := preload("res://shaders/relic_meshy.gdshader")
var _gem: Node3D
var _time := 0.0
var _gem_height := 1.02
var _materials: Dictionary[int, ShaderMaterial] = {}
var _satellites: Array[Node3D] = []
var _satellite_positions: Array[Vector3] = []
var element: StringName = &"earth"


func _ready() -> void:
	name = String(element).capitalize() + "Crystal"
	var model_element: StringName = element if ART_COLORS.has(element) else &"earth"
	var scene := load("res://assets/props/element-crystals/meshy/%s.gltf" % model_element) as PackedScene
	var art := scene.instantiate() as Node3D
	add_child(art)
	art.rotation.y = PI / 4.0
	_fit_materials(art)
	_gem = art.find_child("Gem*", true, false) as Node3D
	_gem_height = _gem.position.y
	for child in _gem.get_children():
		if child is Node3D and String(child.name).begins_with("Shard_"):
			_satellites.append(child as Node3D)
			_satellite_positions.append((child as Node3D).position)
	var light := Lights.omni(ART_COLORS[model_element], 0.65, 1.8)
	light.position.y = 0.4
	add_child(light)
	var pool := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.3, 1.3)
	pool.mesh = plane
	var glow := ShaderMaterial.new()
	glow.shader = GROUND_GLOW
	glow.render_priority = Mats.ORDER_GLOW
	var color := Mats.srgb(ART_COLORS[model_element]).srgb_to_linear()
	glow.set_shader_parameter("color", Vector3(color.r, color.g, color.b))
	pool.material_override = glow
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.position.y = 0.075
	add_child(pool)


func _fit_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		for surface in instance.mesh.get_surface_count():
			var source := instance.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var id := source.get_instance_id()
			if not _materials.has(id):
				var material := ShaderMaterial.new()
				material.shader = MINERAL_MATERIAL
				material.set_shader_parameter("albedo", source.albedo_color)
				if source.albedo_texture != null:
					material.set_shader_parameter("use_map", true)
					material.set_shader_parameter("map", source.albedo_texture)
				if source.normal_enabled and source.normal_texture != null:
					material.set_shader_parameter("use_normal_map", true)
					material.set_shader_parameter("normal_map", source.normal_texture)
					material.set_shader_parameter("normal_depth", source.normal_scale)
				if source.emission_enabled:
					material.set_shader_parameter("emissive", source.emission * source.emission_energy_multiplier)
				_materials[id] = material
			instance.set_surface_override_material(surface, _materials[id])
	for child in node.get_children():
		_fit_materials(child)


func _process(dt: float) -> void:
	_time += dt
	_gem.position.y = _gem_height + sin(_time * 1.7) * 0.035
	# A slow rocking turn keeps the emblem readable from the play camera.
	_gem.rotation.y = sin(_time * 0.55) * 0.12
	for i in _satellites.size():
		_satellites[i].position = _satellite_positions[i] + Vector3(0, sin(_time * 1.3 + float(i) * 1.7) * 0.025, 0)
