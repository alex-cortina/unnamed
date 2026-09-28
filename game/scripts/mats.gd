class_name Mats
extends RefCounted
## Material factories. Colors given as 0xRRGGBB are sRGB like the sketch's hex colors;
## HDR effect colors are linear Vector3s, exactly the sketch's THREE.Color(r, g, b) values.

const LIT_ROOM := preload("res://shaders/lit_room.gdshader")
const LIT_ACTOR := preload("res://shaders/lit_actor.gdshader")
const LIT_CLOTH := preload("res://shaders/lit_cloth.gdshader")
const LIT_CAPE := preload("res://shaders/lit_cape.gdshader")
const LIT_ROOM_CUTOUT := preload("res://shaders/lit_room_cutout.gdshader")
const LIT_ROOM_SMOOTH := preload("res://shaders/lit_room_smooth.gdshader")
const PAVING := preload("res://shaders/paving.gdshader")
const GRASS := preload("res://shaders/grass.gdshader")
const LEAVES := preload("res://shaders/leaves.gdshader")
const LIT_WALL_FADE := preload("res://shaders/lit_wall_fade.gdshader")
const LIT_PROP := preload("res://shaders/lit_prop_gltf.gdshader")
const LIT_TREE := preload("res://shaders/lit_tree_gltf.gdshader")
const IVY := preload("res://shaders/ivy.gdshader")
const SHAFT := preload("res://shaders/shaft.gdshader")
const MIST := preload("res://shaders/mist.gdshader")
const FX_ADD := preload("res://shaders/fx_add.gdshader")
const FX_CORE := preload("res://shaders/fx_core.gdshader")
const RESOLVE := preload("res://shaders/resolve.gdshader")
const VOID := preload("res://shaders/void.gdshader")
const GLOW := preload("res://shaders/glow.gdshader")
const TRAIL := preload("res://shaders/trail.gdshader")
const SCORCH_MARK := preload("res://shaders/scorch_mark.gdshader")
const SCORCH_HOT := preload("res://shaders/scorch_hot.gdshader")
const PARTICLE_FIRE := preload("res://shaders/particle_fire.gdshader")
const PARTICLE_SMOKE := preload("res://shaders/particle_smoke.gdshader")

# Three's renderOrder for transparent things, reused as Godot render priority.
# The resolve pass goes first, then the fireball core (opaque in the sketch).
const ORDER_RESOLVE := -128
const ORDER_CORE := -1
const ORDER_SCORCH_MARK := 2
const ORDER_SCORCH_HOT := 3
const ORDER_MIST := 5
const ORDER_SMOKE := 9
const ORDER_FIRE := 10
const ORDER_GLOW := 11
const ORDER_SHAFT := 4
const ORDER_TRAIL := 12


static func srgb(hex: int) -> Color:
	return Color.hex((hex << 8) | 0xff)


static func lambert(shader: Shader, hex: int, map: Texture2D = null, repeat: Vector2 = Vector2.ONE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("albedo", srgb(hex))
	if map != null:
		m.set_shader_parameter("use_map", true)
		m.set_shader_parameter("map", map)
		m.set_shader_parameter("map_repeat", repeat)
	return m


static func additive(color: Vector3, opacity: float = 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FX_ADD
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("opacity", opacity)
	return m


static func glow(hex: int, opacity: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLOW
	m.render_priority = ORDER_GLOW
	var c := U.lin(hex)
	m.set_shader_parameter("color", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("opacity", opacity)
	return m


static func mesh(data: Geo.Data, material: Material, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = data.to_mesh()
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Camera-facing glow quad (THREE.Sprite with the radial glow texture).
static func glow_sprite(hex: int, opacity: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mi.mesh = quad
	mi.material_override = glow(hex, opacity)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	return mi


## Gives an imported mesh's materials (made by WandererSkinned.setup_mesh) `shader` instead (same parameters).
static func use_shader(mi: MeshInstance3D, shader: Shader) -> void:
	for k in mi.get_surface_override_material_count():
		(mi.get_surface_override_material(k) as ShaderMaterial).shader = shader
