class_name Rocks
extends Node3D
## The rock throw (right click, Caster.throw_rock): a chunk of stone thrown straight and fast from the left
## hand, toward the aim. It drops from the hand to HIT_HEIGHT over DROP_TIME, then flies level (a standing enemy's
## chest), tumbling, up to RANGE. It hits the first enemy it passes within RADIUS of (Zombie.rock_hit: his
## reaction, no knockback), or a wall, or the end of its flight, and bursts into chips and dust there.
## The rock is placeholder art: a lumpy, flat-shaded stone in the walls' sandstone colour.

const SPEED := 24.0      # metres per second
const RANGE := 14.0      # metres it flies at most
const RADIUS := 0.16     # metres: its size (half across), and how near it passes an enemy to hit him
const HIT_HEIGHT := 1.1  # metres up it flies at
const DROP_TIME := 0.08  # seconds from the hand down to HIT_HEIGHT
const SPIN := 14.0       # radians per second it tumbles
const STONE_HEX := 0xa08e72
const POOL := 6          # rocks in flight at once, at most
const CHIPS := 7         # chips it bursts into
const CHIP_LIFE := 0.7   # seconds a chip lasts

## Set by main before _ready.
var smoke: ParticlePool
var stage: Stage


class Rock:
	var node: MeshInstance3D
	var active := false
	var pos := Vector3.ZERO
	var dir := Vector3.ZERO
	var y0 := 0.0
	var t := 0.0
	var axis := Vector3.UP


class Chip:
	var node: MeshInstance3D
	var t := -1.0  # -1: unused
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO


var _rocks: Array[Rock] = []
var _chips: Array[Chip] = []
var _chip_next := 0


func _ready() -> void:
	var mat := Mats.lambert(Mats.LIT_ACTOR, STONE_HEX)
	for i in POOL:
		var r := Rock.new()
		r.node = Mats.mesh(_lump(RADIUS, 11 + i), mat, true)
		r.node.visible = false
		add_child(r.node)
		_rocks.append(r)
	for i in POOL * CHIPS:
		var c := Chip.new()
		c.node = Mats.mesh(_lump(RADIUS * 0.4, 50 + i), mat, false)
		c.node.visible = false
		add_child(c.node)
		_chips.append(c)


## Throws a rock from `from` (the hand) along `dir` (flat, made unit here).
func throw(from: Vector3, dir: Vector3) -> void:
	var r: Rock = null
	for q in _rocks:
		if not q.active:
			r = q
			break
	if r == null:
		r = _rocks[0]
		for q in _rocks:
			if q.t > r.t:
				r = q  # (the oldest one in flight bursts early to make room)
		_burst(r)
	r.active = true
	r.pos = from
	r.y0 = from.y
	r.dir = Vector3(dir.x, 0.0, dir.z).normalized()
	r.t = 0.0
	r.axis = r.dir.cross(Vector3.UP).normalized() if r.dir.length() > 0.0 else Vector3.RIGHT
	r.node.position = from
	r.node.visible = true


func tick(dt: float) -> void:
	for r in _rocks:
		if r.active:
			_fly(r, dt)
	for c in _chips:
		if c.t < 0.0:
			continue
		c.t += dt
		c.vel.y -= 9.8 * dt
		var p := c.node.position + c.vel * dt
		if p.y < 0.03:  # (one bounce on the ground, then it rolls to a stop)
			p.y = 0.03
			c.vel = Vector3(c.vel.x * 0.4, absf(c.vel.y) * 0.25, c.vel.z * 0.4)
		c.node.position = p
		c.node.rotate(c.spin.normalized(), c.spin.length() * dt)
		var fade := 1.0 - smoothstep(CHIP_LIFE * 0.6, CHIP_LIFE, c.t)
		c.node.scale = Vector3.ONE * maxf(fade, 0.01)
		if c.t >= CHIP_LIFE:
			c.t = -1.0
			c.node.visible = false


func _fly(r: Rock, dt: float) -> void:
	var last := r.pos
	r.t += dt
	r.pos += r.dir * SPEED * dt
	r.pos.y = lerpf(r.y0, HIT_HEIGHT, smoothstep(0.0, 1.0, r.t / DROP_TIME))
	r.node.position = r.pos
	r.node.rotate(r.axis, SPIN * dt)
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if e is Zombie and (e as Zombie).rock_hit(last, r.pos, RADIUS):
			_burst(r)
			return
	var lim := Stage.HALF - RADIUS
	var outside := not stage.contains_projectile(r.pos, RADIUS) if stage != null else absf(r.pos.x) > lim or absf(r.pos.z) > lim
	if outside or r.t * SPEED >= RANGE:
		_burst(r)


## The rock bursts where it is: chips flying off, a puff of dust.
func _burst(r: Rock) -> void:
	r.active = false
	r.node.visible = false
	for i in CHIPS:
		var c := _chips[_chip_next]
		_chip_next = (_chip_next + 1) % _chips.size()
		c.t = 0.0
		c.node.position = r.pos
		c.node.scale = Vector3.ONE
		c.node.visible = true
		var out := U.random_unit()
		c.vel = (out * U.rand(1.0, 2.5) - r.dir * 1.5) + Vector3.UP * U.rand(0.5, 2.0)
		c.spin = U.random_unit() * U.rand(6.0, 14.0)
	if smoke != null:
		for i in 6:
			var v := U.random_unit() * U.rand(0.3, 0.9) + Vector3.UP * 0.3
			smoke.spawn(r.pos, v, U.rand(0.4, 0.8), 0.12, 0.35, ParticlePool.Ramp.SMOKE, -0.3, 3.0, 0.7)


## A lumpy stone about `size` across (half), flat shaded: an icosahedron, each corner pushed in or out a little.
static func _lump(size: float, seed_value: int) -> Geo.Data:
	var g := Geo.icosahedron()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bumps := {}
	for i in g.pos.size():
		var key := g.pos[i].snapped(Vector3.ONE * 0.001)
		if not bumps.has(key):
			bumps[key] = rng.randf_range(0.7, 1.15)
		var bump: float = bumps[key]
		g.pos[i] = g.pos[i].normalized() * size * bump * Vector3(1.0, 0.8, 0.95)
	for t in range(0, g.pos.size(), 3):
		var n := (g.pos[t + 2] - g.pos[t + 1]).cross(g.pos[t] - g.pos[t + 1]).normalized()
		for k in 3:
			g.nrm[t + k] = n
	return g
