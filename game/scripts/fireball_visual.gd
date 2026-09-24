class_name FireballVisual
extends Node3D
## Bright core, flickering additive shell and a glow sprite. Used for the hand flame,
## the charging ball and the thrown projectiles.

static var _ico: ArrayMesh

var _core: MeshInstance3D
var _shell: MeshInstance3D
var _glow: MeshInstance3D


func _init() -> void:
	if _ico == null:
		_ico = Geo.icosahedron().to_mesh()
	var core_mat := ShaderMaterial.new()
	core_mat.shader = Mats.FX_CORE
	core_mat.render_priority = Mats.ORDER_CORE
	core_mat.set_shader_parameter("color", Vector3(3.2, 1.7, 0.55))
	_core = _mesh(core_mat)
	_core.rotation_order = EULER_ORDER_XYZ
	_shell = _mesh(Mats.additive(Vector3(2.2, 0.6, 0.1), 0.55))
	_shell.rotation_order = EULER_ORDER_XYZ
	_glow = Mats.glow_sprite(0xff6a1a, 0.75)
	add_child(_core)
	add_child(_shell)
	add_child(_glow)


func _mesh(mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _ico
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func set_state(r: float, t: float, jitter: float = 0.0) -> void:
	_core.scale = Vector3.ONE * (r * 0.72)
	_core.rotation = Vector3(-t * 1.3, t * 0.9, 0.0)
	_shell.scale = Vector3.ONE * (r * (1.08 + 0.08 * sin(t * 21.0) + jitter * 0.1 * sin(t * 57.0)))
	_shell.rotation = Vector3(t * 2.1, t * 3.3, t * 0.7)
	_glow.scale = Vector3.ONE * (r * 7.0 + 0.3)
