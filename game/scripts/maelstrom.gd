class_name Maelstrom
extends Node3D
## Water's special spell (key E; the user's pick, a prototype): he casts for CAST seconds, walking at CAST_WALK of his speed, his left hand
## rising, then pointing down at the spot (ModelH's "maelstrom" cast); a dodge cuts it short and the mana is lost. Then,
## where he aimed at the click, a whirlpool opens (RADIUS): for LIFE seconds it pulls the foes in it toward its eye and
## hurts them every TICK; then it bursts (BURST damage) and everyone caught is wet (Zombie.element_hit: water), set up
## for lightning and cold. Its mana is COST (the special spells' share: large; Lightning Bolt is 8, the boulder 25).

const COST := 60.0
const CAST := 1.2            # s: from the press to the whirlpool opening ...
const CAST_WALK := 0.1       # ... while he walks at this much of his speed (the user's call)
const RADIUS := 1.75         # m: the whirlpool's pull (3.5 m across) ...
const REACH := 0.5           # ... and a foe whose body (Zombie.BODY_RADIUS) reaches into it is caught
const LIFE := 3.0            # s: it spins this long, then bursts
const PULL := 2.2            # m/s: how fast a caught foe is drawn in (slowing near the eye)
const EYE := 0.35            # m: the pull stops this near the middle
const TICK := 0.5            # s between its hurts ...
const TICK_DAMAGE := 6.0     # ... each this much (at rank 1)
const BURST := 70.0          # the burst at its end (at rank 1)
const OPEN := 0.3            # s: it opens (fades in) ...
const SPIN := Vector2(3.0, 9.0)  # ... and spins up from x to y rad/s
const LIFT := 0.04           # m over the ground


class Pool:
	var at := Vector3.ZERO
	var age := 0.0
	var spin := 0.0
	var next_tick := 0.0
	var node: MeshInstance3D
	var mat: ShaderMaterial


var abilities: ElementalAbilities
var _cast_t := -1.0          # s into the cast, -1: not casting
var _aim := Vector3.ZERO     # where the whirlpool opens: the spot under the mouse at the press
var _pools: Array[Pool] = []
var _shader: Shader = preload("res://shaders/fx_maelstrom.gdshader")


## The E press: starts the cast if he may (not swinging, dodging or already casting; mana for it). True if it started.
func press(aim: Vector3) -> bool:
	var w := abilities.wizard
	if _cast_t >= 0.0 or w.dodging() or w.sword_busy() or w.mana < COST:
		return false
	w.mana -= COST
	_aim = Vector3(aim.x, 0.0, aim.z)
	_cast_t = 0.0
	w.begin_cast(&"maelstrom")
	return true


## True while he casts it (he walks slowly: Wizard's speed, CAST_WALK).
func casting() -> bool:
	return _cast_t >= 0.0


func tick(dt: float) -> void:
	if _cast_t >= 0.0:
		if abilities.wizard.dodging():  # (a dodge cuts the cast short: the mana is spent)
			_cast_t = -1.0
			abilities.wizard.cancel_cast()
		else:
			_cast_t += dt
			if _cast_t >= CAST:
				_cast_t = -1.0
				_open(_aim)
	var live: Array[Pool] = _pools.duplicate()
	for pool in live:
		_tick_pool(pool, dt)


func _open(at: Vector3) -> void:
	var pool := Pool.new()
	pool.at = at
	pool.next_tick = TICK
	pool.mat = ShaderMaterial.new()
	pool.mat.shader = _shader
	pool.node = MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * (RADIUS + REACH) * 2.0
	pool.node.mesh = quad
	pool.node.material_override = pool.mat
	pool.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.node.top_level = true
	add_child(pool.node)
	pool.node.global_position = at + Vector3.UP * LIFT
	_pools.append(pool)
	abilities.burst(at + Vector3.UP * 0.3, &"splash", 24)


func _tick_pool(pool: Pool, dt: float) -> void:
	pool.age += dt
	var t := pool.age
	pool.spin += lerpf(SPIN.x, SPIN.y, smoothstep(0.0, LIFE, t)) * dt
	pool.mat.set_shader_parameter(&"spin", pool.spin)
	pool.mat.set_shader_parameter(&"fade", smoothstep(0.0, OPEN, t))
	var strength := abilities.power(&"water", &"special_spell")
	var caught: Array[Zombie] = []
	for foe in abilities.foes():
		var flat := Vector2(foe.position.x - pool.at.x, foe.position.z - pool.at.z)
		if flat.length() <= RADIUS + REACH:
			caught.append(foe)
			var d := flat.length()
			if d > EYE:  # (drawn in, slowing as it nears the eye)
				var step := minf(PULL * dt * smoothstep(EYE, EYE + 0.6, d), d - EYE)
				var to := Vector3(-flat.x, 0.0, -flat.y).normalized() * step
				foe.carry_to(foe.position + to)
	if t >= pool.next_tick:
		pool.next_tick += TICK
		for foe in caught:
			foe.element_hit(TICK_DAMAGE * strength, &"water", strength)
	# spray off the rim, thrown round with the spin
	if randf() < dt * 30.0:
		var a := randf() * TAU
		var rim := pool.at + Vector3(cos(a), 0.0, sin(a)) * RADIUS + Vector3.UP * 0.1
		var round_way := Vector3(-sin(a), 0.0, cos(a))
		abilities.mote(rim, round_way * randf_range(2.0, 3.5) + Vector3.UP * randf_range(1.0, 2.5), 0.5, 0.05, &"splash", false, 9.0)
	if t >= LIFE:
		for foe in caught:
			foe.element_hit(BURST * strength, &"water", strength)
		abilities.burst(pool.at + Vector3.UP * 0.4, &"splash", 40)
		abilities.ring(pool.at, RADIUS, &"water")
		pool.node.queue_free()
		_pools.erase(pool)
