class_name Effects
extends Node3D
## Pooled fireball projectiles, explosions and scorch marks.

signal shake_requested(amount: float)
signal blast_occurred(at: Vector3, charge: float)

const THROW_RANGE := 12.0


class Projectile:
	var active := false
	var visual: FireballVisual
	var light: OmniLight3D
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var pos := Vector3.ZERO
	var t := 0.0
	var duration := 1.0
	var height := 1.0
	var charge := 0.0
	var radius := 0.1
	var emit := 0.0


class Explosion:
	var active := false
	var group: Node3D
	var dome: MeshInstance3D
	var flash: MeshInstance3D
	var ring: MeshInstance3D
	var dome_mat: ShaderMaterial
	var flash_mat: ShaderMaterial
	var ring_mat: ShaderMaterial
	var light: OmniLight3D
	var age := 0.0
	var radius := 1.0
	var charge := 0.0
	var peak := 0.0


class Scorch:
	var active := false
	var mark: MeshInstance3D
	var hot: MeshInstance3D
	var mark_mat: ShaderMaterial
	var hot_mat: ShaderMaterial
	var age := 0.0
	var life := 14.0


var _fire: ParticlePool
var _smoke: ParticlePool
var _projectiles: Array[Projectile] = []
var _explosions: Array[Explosion] = []
var _explosion_cursor := 0
var _scorches: Array[Scorch] = []
var _scorch_cursor := 0


func _init(fire: ParticlePool, smoke: ParticlePool) -> void:
	_fire = fire
	_smoke = smoke


func _ready() -> void:
	for _i in 3:
		var p := Projectile.new()
		p.visual = FireballVisual.new()
		p.visual.visible = false
		add_child(p.visual)
		p.light = Lights.omni(0xff8a3a, 0.0, 12.0)  # stays in the scene so the light count never changes
		add_child(p.light)
		_projectiles.append(p)

	var ico := Geo.icosahedron().to_mesh()
	var ring_mesh := Geo.ring(0.9, 1.0, 32).transformed(Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO)).to_mesh()
	for _i in 4:
		var e := Explosion.new()
		e.dome_mat = Mats.additive(Vector3(1.5, 0.42, 0.07))
		e.flash_mat = Mats.additive(Vector3(3.0, 2.0, 1.0))
		e.ring_mat = Mats.additive(Vector3(1.4, 0.38, 0.06))
		e.dome = _mesh_instance(ico, e.dome_mat)
		e.flash = _mesh_instance(ico, e.flash_mat)
		e.ring = _mesh_instance(ring_mesh, e.ring_mat)
		e.ring.position.y = 0.05
		e.group = Node3D.new()
		e.group.add_child(e.dome)
		e.group.add_child(e.flash)
		e.group.add_child(e.ring)
		e.group.visible = false
		add_child(e.group)
		e.light = Lights.omni(0xffa050, 0.0, 20.0)
		add_child(e.light)
		_explosions.append(e)

	var scorch_tex := ProcTextures.scorch()
	var scorch_mesh := Geo.floor_plane(1, 1).to_mesh()
	for i in 16:
		var s := Scorch.new()
		s.mark_mat = ShaderMaterial.new()
		s.mark_mat.shader = Mats.SCORCH_MARK
		s.mark_mat.render_priority = Mats.ORDER_SCORCH_MARK
		s.mark_mat.set_shader_parameter("map", scorch_tex)
		s.hot_mat = ShaderMaterial.new()
		s.hot_mat.shader = Mats.SCORCH_HOT
		s.hot_mat.render_priority = Mats.ORDER_SCORCH_HOT
		s.hot_mat.set_shader_parameter("map", scorch_tex)
		s.mark = _mesh_instance(scorch_mesh, s.mark_mat)
		s.hot = _mesh_instance(scorch_mesh, s.hot_mat)
		s.mark.position.y = 0.012 + i * 0.0006
		s.hot.position.y = 0.02 + i * 0.0006
		s.mark.visible = false
		s.hot.visible = false
		add_child(s.mark)
		add_child(s.hot)
		_scorches.append(s)


func _mesh_instance(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Lob a fireball from `from` toward `aim` (clamped to range and room), landing as a bomb.
func throw_fireball(charge: float, from: Vector3, radius: float, thrower_pos: Vector3, aim: Vector3) -> void:
	var p: Projectile = null
	for q in _projectiles:
		if not q.active:
			p = q
			break
	if p == null:
		# all in flight: detonate the oldest one early rather than letting it vanish
		p = _projectiles[0]
		for q in _projectiles:
			if q.t > p.t:
				p = q
		p.active = false
		p.light.light_energy = 0.0
		explode(p.pos, p.charge)
	var to := Vector3(aim.x, 0.0, aim.z)
	# clamp to max range, then to the room
	var dir := Vector3(to.x - thrower_pos.x, 0.0, to.z - thrower_pos.z)
	if dir.length() > THROW_RANGE:
		to = thrower_pos + dir.normalized() * THROW_RANGE
	var lim := Stage.HALF - 0.6
	to.x = clampf(to.x, -lim, lim)
	to.z = clampf(to.z, -lim, lim)
	to.y = 0.1

	var dist := Vector2(to.x - from.x, to.z - from.z).length()
	p.active = true
	p.from = from
	p.to = to
	p.pos = from
	p.t = 0.0
	p.duration = 0.35 + dist * 0.035
	p.height = 0.8 + dist * 0.22
	p.charge = charge
	p.radius = radius
	p.emit = 0.0
	p.visual.visible = true


func explode(at: Vector3, charge: float) -> void:
	blast_occurred.emit(at, charge)
	var e := _explosions[_explosion_cursor]
	_explosion_cursor = (_explosion_cursor + 1) % _explosions.size()
	var r := 1.2 + 3.4 * charge
	e.active = true
	e.age = 0.0
	e.radius = r
	e.charge = charge
	e.peak = 50.0 + 260.0 * charge
	e.group.position = Vector3(at.x, 0.0, at.z)
	e.group.visible = true
	e.light.position = Vector3(at.x, 1.2 + charge, at.z)
	e.light.omni_range = r * 6.0

	var s := _scorches[_scorch_cursor]
	_scorch_cursor = (_scorch_cursor + 1) % _scorches.size()
	s.active = true
	s.age = 0.0
	s.life = 10.0 + 8.0 * charge
	s.mark.position.x = at.x
	s.hot.position.x = at.x
	s.mark.position.z = at.z
	s.hot.position.z = at.z
	s.mark.scale = Vector3.ONE * (r * 2.1)
	s.hot.scale = Vector3.ONE * (r * 1.1)
	var yaw := U.rand(0.0, TAU)
	s.mark.rotation.y = yaw
	s.hot.rotation.y = yaw
	s.mark.visible = true
	s.hot.visible = true

	var n_fire := roundi(30 + 170 * charge)
	for _i in n_fire:
		var v := U.random_unit()
		v.y = absf(v.y) * 0.8 + 0.2
		v = v.normalized()
		var p := Vector3(at.x, 0.3, at.z) + v * (r * 0.15)
		v *= r * U.rand(1.5, 4.5)
		var s0 := U.rand(0.5, 1.3) * (0.7 + charge * 0.7)
		_fire.spawn(p, v, U.rand(0.45, 1.05), s0, s0 * 1.7, ParticlePool.Ramp.FIRE, 1.5, 4.5, U.rand(0.35, 0.7))
	var n_ember := roundi(12 + 70 * charge)
	for _i in n_ember:
		var v := U.random_unit()
		v.y = absf(v.y) + 0.3
		v = v.normalized() * (U.rand(4.0, 11.0) * (0.6 + 0.6 * charge))
		_fire.spawn(Vector3(at.x, 0.4, at.z), v, U.rand(0.8, 2.2), U.rand(0.07, 0.14), 0.03, ParticlePool.Ramp.EMBER, -9.0, 1.2, 1.0)
	var n_smoke := roundi(6 + 24 * charge)
	for _i in n_smoke:
		var p := Vector3(at.x + U.rand(-1, 1) * r * 0.5, U.rand(0.3, 1.2), at.z + U.rand(-1, 1) * r * 0.5)
		var v := Vector3(U.rand(-1.2, 1.2), U.rand(1.0, 2.5), U.rand(-1.2, 1.2))
		_smoke.spawn(p, v, U.rand(1.5, 3.0), r * 0.5, r * 1.3, ParticlePool.Ramp.SMOKE, 0.5, 1.5, 1.0)

	shake_requested.emit(0.28 + 0.55 * charge)


func tick(dt: float, time: float) -> void:
	_tick_projectiles(dt, time)
	_tick_explosions(dt, time)
	_tick_scorches(dt)


func _tick_projectiles(dt: float, time: float) -> void:
	for p in _projectiles:
		if not p.active:
			continue
		p.t += dt
		var s := minf(1.0, p.t / p.duration)
		p.pos = p.from.lerp(p.to, s)
		p.pos.y = lerpf(p.from.y, p.to.y + p.radius * 0.5, s) + 4.0 * p.height * s * (1.0 - s)
		p.visual.position = p.pos
		p.visual.set_state(p.radius, time * 1.6)
		p.light.position = p.pos
		p.light.light_energy = Lights.energy((8.0 + 34.0 * p.charge) * (1.0 + U.flicker(time, 9.0) * 0.1))

		p.emit += (70.0 + 150.0 * p.charge) * dt
		while p.emit >= 1.0:
			p.emit -= 1.0
			var v := U.random_unit()
			var sp := p.pos + v * (p.radius * 0.7)
			v *= 0.4
			v.y += 0.4
			var s0 := 0.15 + p.radius * 1.5
			_fire.spawn(sp, v, U.rand(0.25, 0.5), s0, s0 * 0.2, ParticlePool.Ramp.FIRE, 0.5, 2.0, 0.9)

		if s >= 1.0:
			p.active = false
			p.visual.visible = false
			p.light.light_energy = 0.0
			explode(p.to, p.charge)


func _tick_explosions(dt: float, time: float) -> void:
	for e in _explosions:
		if not e.active:
			continue
		e.age += dt
		var a := e.age
		var r := e.radius

		e.light.light_energy = Lights.energy(e.peak * exp(-a * 5.5) * (1.0 + U.flicker(time * 2.0, 5.0) * 0.15))

		var flash_k := clampf(1.0 - a / 0.14, 0.0, 1.0)
		e.flash.visible = flash_k > 0.0
		e.flash.scale = Vector3.ONE * (r * (0.35 + a * 2.5))
		e.flash_mat.set_shader_parameter("opacity", flash_k)

		var ds := U.ease_out_cubic(minf(1.0, a / 0.4))
		e.dome.scale = Vector3(r * (0.3 + 0.75 * ds), r * (0.25 + 0.6 * ds), r * (0.3 + 0.75 * ds))
		e.dome.rotation.y = a * 2.0
		e.dome_mat.set_shader_parameter("opacity", pow(clampf(1.0 - a / 0.5, 0.0, 1.0), 1.5) * 0.8)

		var rs := U.ease_out_cubic(minf(1.0, a / 0.45))
		e.ring.scale = Vector3.ONE * (r * (0.4 + 1.1 * rs))
		e.ring_mat.set_shader_parameter("opacity", pow(clampf(1.0 - a / 0.45, 0.0, 1.0), 1.5) * 0.7)

		if a > 1.4:
			e.active = false
			e.group.visible = false
			e.light.light_energy = 0.0


func _tick_scorches(dt: float) -> void:
	for s in _scorches:
		if not s.active:
			continue
		s.age += dt
		var k := s.age / s.life
		s.mark_mat.set_shader_parameter("opacity", 0.9 * (1.0 - k * k))
		var hot := maxf(pow(clampf(1.0 - s.age / 4.5, 0.0, 1.0), 1.6) * 0.9, 0.12 * (1.0 - k))
		s.hot_mat.set_shader_parameter("opacity", hot)
		s.hot.visible = hot > 0.001
		if k >= 1.0:
			s.active = false
			s.mark.visible = false
			s.hot.visible = false
