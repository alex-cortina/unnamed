class_name Swatches
extends RefCounted
## The code-built kit pieces' materials (the Act 1 kit, 2026-10-11: the user's pipeline). A piece built in Blender
## (models/act1-kit) has no textures, only material names: "worn_wood", or with a tint, "worn_wood#b08060". Each name
## is a seamless hand-painted swatch (assets/textures/swatches/NAME.png), painted over the piece from three sides
## (lit_swatch.gdshader), one swatch every SWATCH_METRES, tinted by the hex (multiplied: it can only darken). "@90"
## after the name turns the swatch a quarter turn on the sides: "worn_wood@90#8a6a4a" (a barrel's upright staves).

const SHADER := preload("res://shaders/lit_swatch.gdshader")
const FOLDER := "res://assets/textures/swatches/"
const SWATCH_METRES := 1.0

static var _made: Dictionary[String, ShaderMaterial] = {}


## Gives every surface of `node` and its children the material its name asks for.
static func paint(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for surface in mi.mesh.get_surface_count():
			var source := mi.mesh.surface_get_material(surface)
			if source != null:
				mi.set_surface_override_material(surface, material(source.resource_name))
	for child in node.get_children():
		paint(child)


## The material for a name ("worn_wood" or "worn_wood#b08060"), made the first time.
static func material(full_name: String) -> ShaderMaterial:
	if _made.has(full_name):
		return _made[full_name]
	var turned := full_name.contains("@90")
	var parts := full_name.replace("@90", "").split("#")
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var path := FOLDER + parts[0] + ".png"
	if ResourceLoader.exists(path):
		m.set_shader_parameter("use_map", true)
		m.set_shader_parameter("map", load(path) as Texture2D)
	else:
		push_error("Swatches: no swatch for %s (%s)" % [full_name, path])
	m.set_shader_parameter("map_repeat", Vector2.ONE / SWATCH_METRES)
	m.set_shader_parameter("swatch_turn", turned)
	m.set_shader_parameter("albedo", Color.html(parts[1]) if parts.size() > 1 else Color.WHITE)
	_made[full_name] = m
	return m
