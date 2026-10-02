class_name Rocks
extends Node3D
## The boulder throw (right click, Caster.throw_rock; the user's design): a boulder is torn up out of the ground in
## front of him (summon: it rises from the floor over LIFT_TIME, growing, with dust bursting up), held there by his
## magic, rumbling and turning slowly, following in front of him as he walks (move_held), then hurled forward (push),
## level and fast (a standing enemy's chest), tumbling, up to RANGE. It hits the first enemy it
## passes within RADIUS of (Zombie.rock_hit: his reaction, no knockback; the camera shakes), or a wall, or the end of
## its flight, and bursts into chips and dust there.
## The rock is placeholder art: a lumpy, flat-shaded stone in the walls' sandstone colour.

const SPEED := 30.0      # metres per second
const RANGE := 14.0      # metres it flies at most
const RADIUS := 0.4      # metres: its size (half across: a boulder), and how near it passes an enemy to hit him
const HIT_HEIGHT := 1.1  # metres up it flies at
const DROP_TIME := 0.12  # seconds from where it was held to HIT_HEIGHT
const LIFT_TIME := 0.35  # seconds it takes to rise out of the ground
const RUMBLE := 0.02     # metres it shakes while held
const HIT_SHAKE := 0.28  # the camera's shake when it smashes into an enemy
const SPIN := 14.0       # radians per second it tumbles
const AIM_ASSIST := 2.0  # metres: an enemy this near the crosshair is the one it is thrown at (the user's call) ...
const HOMING := 5.0      # ... and it turns toward him at most this fast (radians per second) as it flies
const STONE_HEX := 0xa08e72
const POOL := 6          # rocks in flight at once, at most
const CHIPS := 10        # chips it bursts into
const CHIP_LIFE := 0.7   # seconds a chip lasts

## Set by main before _ready.
var smoke: ParticlePool
var stage: Stage
var camera: CameraRig

## Its smash (the user's "boulder impact", art/audio/boulder-impact.mp3, trimmed to start on the crack): as it bursts,
## full on an enemy, quieter on a wall or at the end of its flight.
const IMPACT := preload("res://assets/audio/spells/boulder_impact.ogg")
const IMPACT_DB := -27.0
const IMPACT_MISS_DB := -6.0   # (on top: a wall, or nothing)
const IMPACT_VARY := 0.05
var _impact: AudioStreamPlayer


class Rock:
	var node: MeshInstance3D
	var active := false
	var pos := Vector3.ZERO
	var dir := Vector3.ZERO
	var y0 := 0.0
	var t := 0.0
	var axis := Vector3.UP
	var held := false   # formed, hanging, not pushed yet
	var at := Vector3.ZERO   # (held: where it hangs)
	var target: Zombie       # the enemy it was thrown at (pick_target), or null: straight on
	var height := HIT_HEIGHT # how high it flies (his strike_height: low at one on the ground)


class Chip:
	var node: MeshInstance3D
	var t := -1.0  # -1: unused
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO


var _rocks: Array[Rock] = []
var _chips: Array[Chip] = []
var _chip_next := 0


func _ready() -> void:
	_impact = AudioStreamPlayer.new()
	_impact.stream = IMPACT
	_impact.max_polyphony = 3
	add_child(_impact)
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


var _held: Rock = null


## A rock forms at `at`, out of thin air, and hangs there until push.
func summon(at: Vector3) -> void:
	var r: Rock = null
	for q in _rocks:
		if not q.active:
			r = q
			break
	if r == null:
		r = _rocks[0]
		for q in _rocks:
			if not q.held and q.t > r.t:
				r = q  # (the oldest one in flight bursts early to make room)
		_burst(r)
	r.active = true
	r.held = true
	r.at = at
	r.pos = Vector3(at.x, 0.0, at.z)
	r.t = 0.0
	r.axis = U.random_unit()
	r.node.position = r.pos
	r.node.scale = Vector3.ONE * 0.3
	r.node.visible = true
	_held = r
	if smoke != null:   # (dust bursting up off the floor where it tears free)
		for i in 14:
			var v := U.random_unit()
			v.y = absf(v.y) * 1.5
			smoke.spawn(Vector3(at.x, 0.1, at.z) + Vector3(v.x, 0.0, v.z) * 0.4, v * 2.5, U.rand(0.4, 0.7), 0.15, 0.45,
				ParticlePool.Ramp.SMOKE, -0.5, 3.0, 0.7)


## The held boulder follows him: it is held at `at` now.
func move_held(at: Vector3) -> void:
	if _held != null:
		_held.at = at


## The held boulder crumbles (a dodge cut the throw short): it bursts where it is, without its smash.
func crumble() -> void:
	if _held != null:
		var r := _held
		_held = null
		r.dir = Vector3.ZERO
		r.active = true
		r.held = true   # (still held: no smash sound)
		_burst(r)


## Where the held rock hangs (else the origin).
func held_position() -> Vector3:
	return _held.pos if _held != null else Vector3.ZERO


## A rock straight from `from` along `dir`, with no hang (for tests).
func throw(from: Vector3, dir: Vector3) -> void:
	summon(from)
	_held.node.scale = Vector3.ONE
	push(dir)


## True (and the enemy struck, the camera shaken) if an enemy is within RADIUS of the segment a..b.
func _hits(a: Vector3, b: Vector3) -> bool:
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if e is Zombie and (e as Zombie).rock_hit(a, b, RADIUS):
			if camera != null:
				camera.add_shake(HIT_SHAKE)
			return true
	return false


## The enemy the crosshair (`aim`) means: the nearest to it within AIM_ASSIST, standing or on the ground, or null.
func pick_target(aim: Vector3) -> Zombie:
	var best: Zombie = null
	var best_d := AIM_ASSIST
	for e in get_tree().get_nodes_in_group(&"enemies"):
		var z := e as Zombie
		if z == null or z._dead or z._state == Zombie.State.SPAWN:
			continue
		var d := Vector2(z.global_position.x - aim.x, z.global_position.z - aim.z).length()
		if d < best_d:
			best_d = d
			best = z
	return best


## Slams the held rock forward along `dir` (flat, made unit here). `from`: where his push comes from; an enemy
## between there and the rock (closer to him than it formed) is hit at once. `target`: the enemy it is thrown at (it
## flies at him, low if he is on the ground, and turns after him as it goes), or null.
func push(dir: Vector3, from: Vector3 = Vector3.INF, target: Zombie = null) -> void:
	var r := _held
	_held = null
	if r == null or not r.active:
		return
	r.target = target
	r.height = target.strike_height() if target != null else HIT_HEIGHT
	if target != null:
		dir = target.global_position - r.pos
	if from != Vector3.INF and _hits(from, r.pos):
		r.dir = Vector3(dir.x, 0.0, dir.z).normalized()
		r.held = false
		_burst(r, true)
		return
	r.held = false
	r.y0 = r.pos.y
	r.dir = Vector3(dir.x, 0.0, dir.z).normalized()
	r.t = 0.0
	r.axis = r.dir.cross(Vector3.UP).normalized() if r.dir.length() > 0.0 else Vector3.RIGHT
	r.node.scale = Vector3.ONE


func tick(dt: float) -> void:
	for r in _rocks:
		if r.active and r.held:
			_hang(r, dt)
		elif r.active:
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


## Held: it rises out of the floor to where he holds it (growing to full size as it comes free), then hangs there,
## rumbling and turning slowly, following him (its `at`).
func _hang(r: Rock, dt: float) -> void:
	r.t += dt
	var k := U.ease_out_cubic(clampf(r.t / LIFT_TIME, 0.0, 1.0))
	r.node.scale = Vector3.ONE * lerpf(0.3, 1.0, k)
	var floor_at := Vector3(r.at.x, 0.0, r.at.z)
	var rumble := U.random_unit() * RUMBLE * (1.0 if k >= 1.0 else 0.5)
	r.pos = floor_at.lerp(r.at, k) + rumble + Vector3.UP * sin(r.t * 4.0) * 0.03 * k
	r.node.position = r.pos
	r.node.rotate(r.axis, 1.5 * dt)


func _fly(r: Rock, dt: float) -> void:
	var last := r.pos
	r.t += dt
	if is_instance_valid(r.target) and not r.target._dead:
		# (it turns after the one it was thrown at, a little: HOMING)
		var to := r.target.global_position - r.pos
		to.y = 0.0
		if to.length() > 0.2:
			var turn := r.dir.signed_angle_to(to.normalized(), Vector3.UP)
			r.dir = r.dir.rotated(Vector3.UP, clampf(turn, -HOMING * dt, HOMING * dt))
		r.height = r.target.strike_height()
	r.pos += r.dir * SPEED * dt
	r.pos.y = lerpf(r.y0, r.height, smoothstep(0.0, 1.0, r.t / DROP_TIME))
	r.node.position = r.pos
	r.node.rotate(r.axis, SPIN * dt)
	if _hits(last, r.pos):
		_burst(r, true)
		return
	var lim := Stage.HALF - RADIUS
	var outside := not stage.contains_projectile(r.pos, RADIUS) if stage != null else absf(r.pos.x) > lim or absf(r.pos.z) > lim
	if outside or r.t * SPEED >= RANGE:
		_burst(r)


## The rock bursts where it is: chips flying off, a puff of dust.
func _burst(r: Rock, on_enemy: bool = false) -> void:
	if r == _held:
		_held = null
	if r.active and not r.held:   # (a rock in flight: its smash; not one evicted while it forms)
		_impact.volume_db = IMPACT_DB + (0.0 if on_enemy else IMPACT_MISS_DB)
		_impact.pitch_scale = randf_range(1.0 - IMPACT_VARY, 1.0 + IMPACT_VARY)
		_impact.play()
	r.active = false
	r.held = false
	r.node.scale = Vector3.ONE
	r.node.visible = false
	for i in CHIPS:
		var c := _chips[_chip_next]
		_chip_next = (_chip_next + 1) % _chips.size()
		c.t = 0.0
		c.node.position = r.pos
		c.node.scale = Vector3.ONE
		c.node.visible = true
		var out := U.random_unit()
		c.vel = (out * U.rand(1.5, 3.5) - r.dir * 1.5) + Vector3.UP * U.rand(0.8, 2.6)
		c.spin = U.random_unit() * U.rand(6.0, 14.0)
	if smoke != null:
		for i in 10:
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
