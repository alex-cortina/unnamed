class_name SpecialWave
extends MeshInstance3D
## The sword special's crescent of force (Wizard.special): a flat glowing arc, waist high, that sweeps out from him
## over LIFE seconds to its full reach, fading as it goes. Only its look: the hits are Wizard._special_strike's.

const LIFE := 0.28           # seconds it lasts
const FROM := 0.6            # its radius at the start, of its reach ...
const HALF_ANGLE := deg_to_rad(60.0)   # ... its half-width (as the hits' cone)
const THICK := 0.22          # its band's depth, of its radius
const SEGS := 24
const COLOR := Vector3(1.4, 1.2, 0.85)   # (linear: a warm white-gold, brighter than 1)

var _reach := 4.0
var _t := 0.0
var _mat: ShaderMaterial


## At `at` (his place, waist high), facing `yaw`, sweeping out to `reach` metres.
func _init(at: Vector3, yaw: float, reach: float) -> void:
	_reach = reach
	position = at
	rotation.y = yaw
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/special_wave.gdshader")
	_mat.set_shader_parameter("color", COLOR)
	mesh = _arc()
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scale = Vector3.ONE * _reach * FROM


func _process(dt: float) -> void:
	_t += dt
	var k := clampf(_t / LIFE, 0.0, 1.0)
	scale = Vector3.ONE * _reach * lerpf(FROM, 1.0, U.ease_out_cubic(k))
	_mat.set_shader_parameter("fade", 1.0 - k * k)
	if _t >= LIFE:
		queue_free()


## A crescent of radius 1 in front (+z), its outer edge bright in the middle and soft toward its tips and inside.
func _arc() -> ArrayMesh:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for i in SEGS + 1:
		var u := float(i) / SEGS
		var a := lerpf(-HALF_ANGLE, HALF_ANGLE, u)
		var tip := sin(u * PI)   # (0 at the tips, 1 in the middle)
		var out := Vector3(sin(a), 0.0, cos(a))
		verts.append(out * (1.0 - THICK * tip))
		colors.append(Color(1, 1, 1, 0.0))
		verts.append(out)
		colors.append(Color(1, 1, 1, tip))
	for i in SEGS:
		var j := i * 2
		index.append_array([j, j + 1, j + 2, j + 1, j + 3, j + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
