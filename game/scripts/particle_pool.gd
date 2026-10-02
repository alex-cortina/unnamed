class_name ParticlePool
extends MultiMeshInstance3D
## CPU particle pool drawn as one MultiMesh of soft round camera-facing quads.
## Same simulation as the sketch: ring-buffer spawn, drag, gravity, floor bounce, color ramps.

## (MIST: Frost Blade's cold mist, pale; SNOW: Winter Form's blizzard flakes, white: both for the smoke pool)
enum Ramp { FIRE, EMBER, SMOKE, SPARK, MIST, SNOW }

const FLOATS := 16  # 12 transform + 4 custom (rgba)

var max_count: int
var _cursor := 0
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _s0 := PackedFloat32Array()
var _s1 := PackedFloat32Array()
var _grav := PackedFloat32Array()
var _drag := PackedFloat32Array()
var _bright := PackedFloat32Array()
var _ramp := PackedInt32Array()
var _spin := PackedFloat32Array()     # rad/s it whirls round _pivot's upright axis (0: none; Winter Form's blizzard)
var _pivot := PackedVector3Array()
var _buf := PackedFloat32Array()


func _init(count: int, shader: Shader, priority: int) -> void:
	max_count = count
	_age.resize(count)
	_life.resize(count)
	_s0.resize(count)
	_s1.resize(count)
	_grav.resize(count)
	_drag.resize(count)
	_bright.resize(count)
	_pos.resize(count)
	_vel.resize(count)
	_ramp.resize(count)
	_spin.resize(count)
	_pivot.resize(count)
	_life.fill(0.0)
	_buf.resize(count * FLOATS)

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	quad.material = mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-100, -100, -100), Vector3(200, 200, 200))
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = mm.custom_aabb


## `spin` (rad/s), `pivot`: it also whirls round the upright axis through pivot (its velocity turning with it).
func spawn(p: Vector3, v: Vector3, life: float, s0: float, s1: float, ramp: Ramp, grav: float = 0.0, drag: float = 0.0, bright: float = 1.0,
		spin: float = 0.0, pivot: Vector3 = Vector3.ZERO) -> void:
	var i := _cursor
	_cursor = (_cursor + 1) % max_count
	_pos[i] = p
	_vel[i] = v
	_age[i] = 0.0
	_life[i] = life
	_s0[i] = s0
	_s1[i] = s1
	_ramp[i] = ramp
	_grav[i] = grav
	_drag[i] = drag
	_bright[i] = bright
	_spin[i] = spin
	_pivot[i] = pivot


func tick(dt: float) -> void:
	var n := 0
	for i in max_count:
		if _life[i] <= 0.0:
			continue
		_age[i] += dt
		if _age[i] >= _life[i]:
			_life[i] = 0.0
			continue
		var t := _age[i] / _life[i]
		var k := exp(-_drag[i] * dt)
		var v := _vel[i]
		v = Vector3(v.x * k, v.y * k + _grav[i] * dt, v.z * k)
		var p := _pos[i] + v * dt
		if _spin[i] != 0.0:
			var turn := _spin[i] * dt
			p = _pivot[i] + (p - _pivot[i]).rotated(Vector3.UP, turn)
			v = v.rotated(Vector3.UP, turn)
		if p.y < 0.02:
			p.y = 0.02
			v.y *= -0.3
		_vel[i] = v
		_pos[i] = p
		var size := lerpf(_s0[i], _s1[i], t)
		var c := _ramp_color(_ramp[i], t, _bright[i])
		if size <= 0.0 or c.a <= 0.0:
			continue
		var o := n * FLOATS
		_buf[o] = size
		_buf[o + 1] = 0.0
		_buf[o + 2] = 0.0
		_buf[o + 3] = p.x
		_buf[o + 4] = 0.0
		_buf[o + 5] = size
		_buf[o + 6] = 0.0
		_buf[o + 7] = p.y
		_buf[o + 8] = 0.0
		_buf[o + 9] = 0.0
		_buf[o + 10] = size
		_buf[o + 11] = p.z
		_buf[o + 12] = c.r
		_buf[o + 13] = c.g
		_buf[o + 14] = c.b
		_buf[o + 15] = c.a
		n += 1
	multimesh.buffer = _buf
	multimesh.visible_instance_count = n


static func _ramp_color(ramp: int, t: float, b: float) -> Color:
	match ramp:
		Ramp.FIRE:
			var r: float
			var g: float
			var bl: float
			if t < 0.2:
				var k := t / 0.2
				r = lerpf(5.0, 3.4, k)
				g = lerpf(3.0, 1.15, k)
				bl = lerpf(1.3, 0.22, k)
			else:
				var k := (t - 0.2) / 0.8
				r = lerpf(3.4, 0.5, k)
				g = lerpf(1.15, 0.06, k)
				bl = lerpf(0.22, 0.01, k)
			return Color(r * b, g * b, bl * b, minf(1.0, t * 12.0) * pow(1.0 - t, 1.3))
		Ramp.EMBER:
			return Color(4.0 * b, 1.5 * b, 0.35 * b, 1.0 - t * t)
		Ramp.SMOKE:
			return Color(0.004, 0.0035, 0.003, 0.4 * sin(PI * t) * b)
		Ramp.SNOW:
			return Color(1.3 * b, 1.45 * b, 1.6 * b, 0.9 * minf(1.0, t * 8.0) * (1.0 - t))
		Ramp.MIST:
			return Color(0.55 * b, 0.75 * b, 0.95 * b, 0.35 * sin(PI * t))
		_:
			return Color(3.5 * b, 1.8 * b, 0.6 * b, sin(PI * t))
