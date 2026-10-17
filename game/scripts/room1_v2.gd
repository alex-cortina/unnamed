class_name Room1V2
extends RefCounted
## Room 1, version 2 (the user's experiment, 2026-10-11: "3D model everything, design it ... make it look good"): the
## whole room built in code in Blender (models/room1-v2/build_room.py), in the old room's layout and space, so walls,
## gates, spawns, torches and obstacles stay as they were. ON swaps it in for the old room and its pieces
## (LowPolyPrison, CellBlockBlockout); false brings them back.
##
## Its meshes carry vertex colours and a material name; paint() gives each name its shader and painted detail map
## (models/room1-v2/make_textures.py). The flames keep the room's own (LowPolyPrison._fit_materials).

const ON := true
const SCENE_PATH := "res://assets/room1-v2/room1_v2.glb"
const SOLID := preload("res://shaders/lit_room_v2.gdshader")
const CARD := preload("res://shaders/lit_room_card.gdshader")
const FOLDER := "res://assets/room1-v2/"
## Material name: [detail map, metres per repeat].
const DETAILS := {
	"stone": ["stone_detail.png", 1.1], "core": ["stone_detail.png", 1.1], "slab": ["slab_detail.png", 1.6],
	"grout": ["slab_detail.png", 0.8], "wood": ["wood_detail.png", 0.9], "woodv": ["wood_detail.png", 0.9],
	"iron": ["iron_detail.png", 0.6], "bark": ["bark_detail.png", 1.5], "straw": ["straw_detail.png", 0.5],
}

static var _made: Dictionary[String, ShaderMaterial] = {}


## Rooms 2 to 7, built the same way on their layouts (models/room1-v2/build_layout_room.py).
static func layout_scene(room: int) -> String:
	return FOLDER + "room%d_v2.glb" % room


## A layout room's props (crates, barrels), as squares to walk round (the build's room<N>_v2_props.json).
static func layout_props(room: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var path := FOLDER + "room%d_v2_props.json" % room
	if not FileAccess.file_exists(path):
		return out
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Array:
		var items: Array = data
		for item: Variant in items:
			var d: Dictionary = item
			var r: float = d["r"]
			var x: float = d["x"]
			var z: float = d["z"]
			out.append(Rect2(x - r, z - r, r * 2.0, r * 2.0))
	return out


static func paint(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for surface in mi.mesh.get_surface_count():
			var source := mi.mesh.surface_get_material(surface)
			if source == null:
				continue
			var m := _material(source.resource_name)
			if m != null:
				mi.set_surface_override_material(surface, m)
	for child in node.get_children():
		paint(child)


static func _material(name: String) -> ShaderMaterial:
	if _made.has(name):
		return _made[name]
	var m := ShaderMaterial.new()
	if name == "card":
		m.shader = CARD
		m.set_shader_parameter("use_map", true)
		m.set_shader_parameter("map", load(FOLDER + "cards.png") as Texture2D)
		m.set_shader_parameter("cutout", 0.45)
	elif DETAILS.has(name):
		var d: Array = DETAILS[name]
		var path: String = d[0]
		var metres: float = d[1]
		m.shader = SOLID
		m.set_shader_parameter("use_map", true)
		m.set_shader_parameter("map", load(FOLDER + path) as Texture2D)
		m.set_shader_parameter("map_repeat", Vector2.ONE / metres)
		m.set_shader_parameter("swatch_turn", name == "woodv")
	else:
		return null  # (the flames: the room's own)
	_made[name] = m
	return m
