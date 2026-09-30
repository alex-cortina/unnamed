class_name Caster
extends Node3D
## The left hand's spells. The rock throw (right click, throw_rock): no charge; the rock leaves the hand
## Wizard.THROW_RELEASE after the click, every time (the fireball's overhand throw, from wherever the arm is), then
## ROCK_COOLDOWN before the next; a click too early is remembered (ROCK_BUFFER) and throws as soon as it may.
## The fireball (shelved: FIRE false): the flame in the open hand (a real light, the only shadow caster), the
## charge -> throw state machine, and the charging ball that grows in the hand.

const FIRE := false  # the fireball on right click (shelved for now: the rock throw instead)
const ROCK_COOLDOWN := 0.4  # seconds from one rock throw to the next
const ROCK_BUFFER := 0.3    # seconds a click too early (in the cooldown, or a dodge) is remembered

const CHARGE_TIME := 1.5  # seconds to full charge
const IDLE_FLAME_R := 0.075
const IDLE_FLAME := false  # off for now: no flame (and no light) in the hand at rest, only while charging

## Set by main before _ready.
var wizard: Wizard
var effects: Effects
var fire: ParticlePool
var camera_rig: CameraRig
var rocks: Rocks
var rock_unlocked := true  # Other test stages keep their original spell access.

var charging := false
var charge := 0.0
var throw_t := -1.0  # time since throw, -1 when not throwing

var _maxed := false
var _pending := false   # thrown, but the fireball has not left the hand yet
var _reignite := 1.0    # 0 right after a throw, eases back to 1
var _radius := IDLE_FLAME_R
var _emit := 0.0
var _suck := 0.0
var _center := Vector3.ZERO
var _rock_since := INF   # seconds since the last rock throw began
var _rock_buffer := 0.0   # seconds a remembered click still counts
var _rock_pending := false  # thrown, but the rock has not left the hand yet
var _flame: FireballVisual
var _light: OmniLight3D


func _ready() -> void:
	_flame = FireballVisual.new()
	add_child(_flame)
	_light = Lights.omni(0xff8a3a, 9.0, 12.0)
	_light.shadow_enabled = true
	_light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	_light.shadow_bias = 0.03
	_light.shadow_normal_bias = 1.0
	_light.shadow_blur = 1.5
	add_child(_light)


## A right click: throws a rock now if it may (no cooldown, no dodge), else remembers the click (ROCK_BUFFER).
func throw_rock() -> void:
	if not rock_unlocked:
		return
	_rock_buffer = ROCK_BUFFER
	_try_rock()


func _try_rock() -> void:
	if not rock_unlocked:
		return
	if _rock_buffer <= 0.0 or _rock_since < ROCK_COOLDOWN - 1e-4 or wizard.dodging() or _rock_pending:  # (1e-4: frame sums)
		return
	_rock_buffer = 0.0
	_rock_since = 0.0
	_rock_pending = true
	throw_t = 0.0
	wizard.begin_throw()


func _launch_rock() -> void:
	_rock_pending = false
	var from := wizard.left_hand.global_position
	var aim := Vector3(camera_rig.aim_point.x - wizard.position.x, 0.0, camera_rig.aim_point.z - wizard.position.z)
	if aim.length() < 0.5:
		aim = Vector3(sin(wizard.yaw), 0.0, cos(wizard.yaw))
	rocks.throw(from, aim)


func start_charge() -> void:
	if charging:
		return
	_launch()  # a throw still whipping forward lets go now
	charging = true
	charge = 0.0
	_maxed = false
	throw_t = -1.0
	_reignite = 1.0


## Starts the overhand throw; the fireball leaves the hand at the top of the whip (see tick).
func release_charge() -> void:
	if not charging:
		return
	charging = false
	_pending = true
	throw_t = 0.0
	wizard.begin_throw()


## Losing focus mid-charge fizzles the charge instead of lobbing it at a stale aim point.
func cancel_charge() -> void:
	if not charging:
		return
	charging = false
	charge = 0.0
	_maxed = false


func _launch() -> void:
	if not _pending:
		return
	_pending = false
	effects.throw_fireball(charge, _center, _radius, wizard.position, camera_rig.aim_point)
	charge = 0.0
	_reignite = 0.0


func tick(dt: float, time: float) -> void:
	_rock_since += dt
	_rock_buffer -= dt
	_try_rock()
	if _rock_pending and throw_t >= Wizard.THROW_RELEASE:
		_launch_rock()
	if charging:
		charge = minf(1.0, charge + dt / CHARGE_TIME)
		if charge >= 1.0 and not _maxed:
			_maxed = true
			# little burst so full charge reads
			for _i in 24:
				var v := U.random_unit() * U.rand(1.5, 3.0)
				fire.spawn(_center, v, U.rand(0.3, 0.6), 0.1, 0.02, ParticlePool.Ramp.SPARK, 0.0, 3.0, 1.0)
	_reignite = U.damp(_reignite, 1.0, 5.0, dt)

	var c := charge
	var held := charging or _pending  # the charged ball stays in the hand until the throw lets go
	var idle_k := 1.0 if IDLE_FLAME else 0.0
	var target_r := IDLE_FLAME_R + 0.34 * U.ease_out_quad(c) if held else IDLE_FLAME_R * _reignite * idle_k
	_radius = U.damp(_radius, target_r, 18.0, dt)
	var r := _radius
	var lit := held or IDLE_FLAME or r > 0.004
	_flame.visible = lit
	_light.visible = lit

	# ball sits on the palm: ahead of the open hand at rest, straight above it when the elbow is cocked
	var elbow_k := clampf(wizard.cast_pose[Wizard.P.ELBOW] / Wizard.COCK_L[Wizard.P.ELBOW], 0.0, 1.0)
	var ahead := r * 0.7 * (1.0 - elbow_k)
	_center = wizard.left_hand.global_position
	_center.y += 0.08 + r * 0.75
	_center.x += sin(wizard.yaw) * ahead
	_center.z += cos(wizard.yaw) * ahead

	# top of the whip: launch from exactly where the hand holds it now
	if _pending and throw_t >= Wizard.THROW_RELEASE:
		_launch()

	var jitter := 1.0 if _maxed else 0.0
	var wob := U.flicker(time, 3.3)
	_flame.position = _center
	if _maxed:
		_flame.position.x += sin(time * 60.0) * 0.012
	_flame.set_state(r * (1.0 + wob * 0.05), time, jitter)

	_light.position = _center + Vector3(0.0, 0.05, 0.0)
	var base_i := 9.0 + 36.0 * c if held else (9.0 * _reignite + 1.0) * r / IDLE_FLAME_R
	_light.light_energy = Lights.energy(base_i * (1.0 + wob * 0.12))
	_light.omni_range = 12.0 + 8.0 * c
	_light.light_color = Color(1.0, 0.62 + 0.12 * c, 0.32 + 0.12 * c).linear_to_srgb()

	# flames licking up off the ball
	_emit = _emit + (40.0 + 140.0 * c) * dt if lit else 0.0
	while _emit >= 1.0:
		_emit -= 1.0
		var v := U.random_unit()
		var p := _center + v * (r * 0.6)
		v = v * 0.25 + wizard.vel * 0.3
		v.y += 0.7 + r * 1.5
		var s0 := 0.12 + r * 1.4
		fire.spawn(p, v, U.rand(0.3, 0.55), s0, s0 * 0.3, ParticlePool.Ramp.FIRE, 0.8, 1.5, 0.9)
	# sparks drawn inward while charging
	if charging:
		_suck += (30.0 + 50.0 * c) * dt
		while _suck >= 1.0:
			_suck -= 1.0
			var life := U.rand(0.25, 0.4)
			var v := U.random_unit()
			var reach := 0.5 + r * 2.5
			fire.spawn(_center + v * reach, v * (-reach / life), life, 0.07, 0.03, ParticlePool.Ramp.SPARK, 0.0, 0.0, 1.0)
