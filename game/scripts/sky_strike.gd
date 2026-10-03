class_name SkyStrike
extends Node3D
## Lightning Bolt's strike from the sky (the user's design): a jagged bolt of light from high above down onto a spot on
## the ground, with a few short branches. It flashes white-hot, flickers once and fades over LIFE, lighting the ground
## round the spot. Pooled (POOL strikes and one light, so the scene's light count never changes).
## Smooth, not blocky (the user's call): its path is big bends with smaller and smaller wiggles on them (each half split
## again, KINK halving each time), drawn as one joined band per fork whose light fades out to its edges (fx_bolt).

const POOL := 3
const HEIGHT := 14.0       # m: it starts this high over the spot ...
const LEAN := 1.5          # ... and up to this far off to one side
const KINK := 1.6          # m: the first split's bend, sideways at most (each finer split: half) ...
const SPLITS := 6          # ... split this many times over (the bolt: 65 points)
const BRANCH_SPLITS := 4
const CORE_WIDTH := 0.16   # m: the white-hot core (it fades to its edges) ...
const GLOW_WIDTH := 0.9    # ... and the violet glow round it
const CORE_FALLOFF := 1.6  # (fx_bolt: higher, a thinner bright middle)
const GLOW_FALLOFF := 2.5
const SHADER := preload("res://shaders/fx_bolt.gdshader")
const BRANCHES := 3        # short forks off the bolt ...
const BRANCH_LENGTH := Vector2(1.2, 2.6)  # ... this long (m)
const STREAKS := 6         # thin streaks crawling out flat over the ground from the spot (the user's call: no circle) ...
const STREAK_LENGTH := Vector2(0.9, 1.6)  # ... this long (m) ...
const STREAK_LIFT := 0.04  # ... just over the ground
const LIFE := 0.3          # s: the flash, a flicker and the fade
const CORE_COLOR := Vector3(1.5, 1.35, 2.0)    # linear, over 1: white-hot
const GLOW_COLOR := Vector3(0.5, 0.24, 0.95)  # the lightning violet (ElementCatalog: 0xc16bff)
const LIGHT_PEAK := 70.0   # the flash's light at its brightest (the sketch's intensity; the charged fireball: 45) ...
const LIGHT_RANGE := 10.0  # ... and how far it reaches (m)


class Strike:
	var core: MeshInstance3D
	var glow: MeshInstance3D
	var core_mat: ShaderMaterial
	var glow_mat: ShaderMaterial
	var age := -1.0  # -1: idle


var _strikes: Array[Strike] = []
var _cursor := 0
var _light: OmniLight3D


func _ready() -> void:
	name = "SkyStrike"
	for _i in POOL:
		var s := Strike.new()
		s.core_mat = _material(CORE_COLOR, CORE_FALLOFF)
		s.glow_mat = _material(GLOW_COLOR, GLOW_FALLOFF)
		s.core = _part(s.core_mat)
		s.glow = _part(s.glow_mat)
		_strikes.append(s)
	_light = Lights.omni(0xc16bff, 0.0, LIGHT_RANGE)
	add_child(_light)


func _material(color: Vector3, falloff: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("falloff", falloff)
	return m


func _part(mat: ShaderMaterial) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = ImmediateMesh.new()
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.top_level = true
	m.visible = false
	add_child(m)
	return m


## A bolt strikes down onto `at` (on the ground).
func strike(at: Vector3) -> void:
	var s := _strikes[_cursor]
	_cursor = (_cursor + 1) % _strikes.size()
	var ground := Vector3(at.x, 0.0, at.z)
	var top := ground + Vector3(randf_range(-LEAN, LEAN), HEIGHT, randf_range(-LEAN, LEAN))
	var main := _path(top, ground, KINK, SPLITS)
	var forks: Array[PackedVector3Array] = []
	for _i in BRANCHES:
		var from := main[randi_range(main.size() >> 3, (main.size() * 3) >> 2)]
		var away := Vector3(randf_range(-1.0, 1.0), -randf_range(0.6, 1.2), randf_range(-1.0, 1.0)).normalized()
		var length := randf_range(BRANCH_LENGTH.x, BRANCH_LENGTH.y)
		forks.append(_path(from, from + away * length, KINK * length / HEIGHT * 2.0, BRANCH_SPLITS))
	var streaks: Array[PackedVector3Array] = []
	var turn := randf() * TAU
	for i in STREAKS:
		var angle := turn + TAU * (i + randf_range(-0.3, 0.3)) / STREAKS
		var start := ground + Vector3.UP * STREAK_LIFT
		var end := start + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(STREAK_LENGTH.x, STREAK_LENGTH.y)
		var path := _path(start, end, 0.35, 4)
		for k in path.size():
			path[k].y = STREAK_LIFT  # (flat on the ground)
		streaks.append(path)
	var cam := get_viewport().get_camera_3d()
	var view := -cam.global_transform.basis.z if cam != null else Vector3.FORWARD
	for part: Array in [[s.core, CORE_WIDTH], [s.glow, GLOW_WIDTH]]:
		var mi: MeshInstance3D = part[0]
		var width: float = part[1]
		var im := mi.mesh as ImmediateMesh
		im.clear_surfaces()
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_band(im, main, width, view, false)
		for f in forks:
			_band(im, f, width * 0.55, view, true)
		for g in streaks:
			_band(im, g, width * 0.6, Vector3.UP, true)  # (lying flat: facing up)
		im.surface_end()
		mi.global_transform = Transform3D.IDENTITY
		mi.visible = true
	s.age = 0.0
	_light.global_position = ground + Vector3.UP * 1.5
	_tick(0.0)


## Points from `a` to `b` (the ends exact): the line split in half `splits` times over, each new middle point pushed
## sideways up to `kink` (and a little along), `kink` halving with each finer split: big bends, smaller wiggles on them.
func _path(a: Vector3, b: Vector3, kink: float, splits: int) -> PackedVector3Array:
	var pts := PackedVector3Array([a, b])
	var k := kink
	for _s in splits:
		var finer := PackedVector3Array()
		for i in pts.size() - 1:
			var p := pts[i]
			var q := pts[i + 1]
			var along := (q - p).normalized()
			var push := Vector3(randf_range(-k, k), randf_range(-k, k), randf_range(-k, k))
			push -= along * push.dot(along) * 0.7  # (mostly sideways)
			finer.append(p)
			finer.append((p + q) * 0.5 + push)
		finer.append(pts[pts.size() - 1])
		pts = finer
		k *= 0.5
	return pts


## One joined band `width` wide along the points, turned to face the camera (looking along `view`): at each point its
## two edges sit either side of the line's direction there (between the two pieces), so the bends have no corners.
## UV.x runs 0..1 across it (fx_bolt fades its light to the edges). `taper`: it narrows to nothing at its end (a fork).
func _band(im: ImmediateMesh, pts: PackedVector3Array, width: float, view: Vector3, taper: bool) -> void:
	var n := pts.size()
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in n:
		var dir := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		var w := width * (1.0 - float(i) / (n - 1) if taper else 1.0)
		var side := dir.cross(view).normalized() * w * 0.5
		left.append(pts[i] - side)
		right.append(pts[i] + side)
	for i in n - 1:
		_vertex(im, left[i], 0.0)
		_vertex(im, right[i], 1.0)
		_vertex(im, right[i + 1], 1.0)
		_vertex(im, left[i], 0.0)
		_vertex(im, right[i + 1], 1.0)
		_vertex(im, left[i + 1], 0.0)


func _vertex(im: ImmediateMesh, at: Vector3, across: float) -> void:
	im.surface_set_uv(Vector2(across, 0.0))
	im.surface_add_vertex(at)


## How bright a strike is `t` s in: a full flash, a dip, a second flash, then a fade to nothing at LIFE.
static func brightness(t: float) -> float:
	if t < 0.05:
		return 1.0
	if t < 0.08:
		return 0.25
	if t < 0.12:
		return 0.85
	return clampf(1.0 - (t - 0.12) / (LIFE - 0.12), 0.0, 1.0) * 0.85


func _process(dt: float) -> void:
	_tick(dt)


func _tick(dt: float) -> void:
	var light := 0.0
	for s in _strikes:
		if s.age < 0.0:
			continue
		s.age += dt
		if s.age >= LIFE:
			s.age = -1.0
			s.core.visible = false
			s.glow.visible = false
			continue
		var k := brightness(s.age)
		s.core_mat.set_shader_parameter("opacity", k)
		s.glow_mat.set_shader_parameter("opacity", k * 0.45)
		light = maxf(light, k)
	_light.light_energy = Lights.energy(LIGHT_PEAK * light)
