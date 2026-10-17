class_name Caster
extends Node3D
## The left hand's spells. The rock push (right click, throw_rock; the user's design): it costs ROCK_COST mana. A
## rock forms out of thin air in front of him (Rocks.summon), hangs a beat as his magic holds it, then his push slams it
## forward (Rocks.push): always ROCK_HOLD after the click, the arm's push timed to it (from wherever the arm is). Then
## ROCK_COOLDOWN before the next; a click too early (or short of mana) is remembered (ROCK_BUFFER) and pushes as soon
## as it may. Later (the user's plan) it will grab real loose rocks lying in the room instead.
## The fireball (unlocked by the Fire crystal): the flame in the open hand (a real light, the only shadow caster), the
## charge -> throw state machine, and the charging ball that grows in the hand.

const ROCK_COOLDOWN := 1.2   # seconds from one throw to the next (the hold, and a little)
const ROCK_COST := 25.0     # mana
const ROCK_HOLD := 1.0      # seconds from the click to the throw (the user's: lift it, hold it a second, fire it)
const ROCK_AHEAD := 1.05    # metres in front of him it is held (toward the aim), just past his reaching hand ...
const ROCK_UP := 1.2        # ... and this high (chest height: about the height it flies at, Rocks.HIT_HEIGHT)
const ROCK_GATHER := 0.9   # seconds from the click: his push starts (it lands on ROCK_HOLD; ModelH's boulder cast) ...
const ROCK_SHOVE := 0.3     # ... and moves it this far forward (m) before it flies
const ROCK_WALK := 0.4      # of his speed, walking while he holds it (the user's call: he can walk slowly)
## Its sounds (the user's "earth magic", audio/earth-magic.mp3, trimmed): from the click, as it tears up out of
## the ground (its peak, ROCK_SOUND_PEAK s into it, as it comes free); and again, from its peak, as he hurls it.
const ROCK_SOUND := preload("res://assets/audio/spells/earth_magic.ogg")
const ROCK_SOUND_PEAK := 0.24
const ROCK_SOUND_DB := -23.0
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
var _fire_since := 99.0


func uses_fire() -> bool:
	return wizard.abilities != null and wizard.abilities.spell_element == &"fire"


## Tidal Wave (the water spell) is gathered as the boulder is held (ElementalAbilities.press_cast): a ball of water
## grows in the hand (_tick_water_orb) while he gathers it.
func uses_water() -> bool:
	return wizard.abilities != null and wizard.abilities.spell_element == &"water"


## The spells that charge (and pay as they charge): the fireball.
func charged_spell() -> bool:
	return uses_fire()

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
var _palm_hooked := false  # (_hold_in_palm runs after each update of his skeleton)
var _time := 0.0
var _rock_since := INF   # seconds since the last rock throw began
var _rock_buffer := 0.0   # seconds a remembered click still counts
var _rock_pending := false  # summoned, but not pushed yet
## True while he holds a boulder (lifted, not thrown yet): he walks slowly (ROCK_WALK), his arm up (wizard.gd).
var rock_holding := false
var _flame: FireballVisual
var _water_orb: MeshInstance3D  # Tidal Wave's charge in the hand (_tick_water_orb)
var _water_suck := 0.0
var _light: OmniLight3D
var _rock_sound: AudioStreamPlayer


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
	_rock_sound = AudioStreamPlayer.new()
	_rock_sound.stream = ROCK_SOUND
	_rock_sound.volume_db = ROCK_SOUND_DB
	_rock_sound.max_polyphony = 2
	add_child(_rock_sound)


## A right click: throws a rock now if it may (no cooldown, no dodge), else remembers the click (ROCK_BUFFER).
func throw_rock() -> void:
	if not rock_unlocked:
		return
	_rock_buffer = ROCK_BUFFER
	_try_rock()


func _try_rock() -> void:
	if wizard.sword_busy():  # (a click remembered from before the swing is dropped: no spells while he swings)
		_rock_buffer = 0.0
		return
	if wizard.abilities != null and wizard.abilities.spell_element != &"":
		_rock_buffer = 0.0
		return
	if not rock_unlocked:
		return
	if _rock_buffer <= 0.0 or _rock_since < ROCK_COOLDOWN - 1e-4 or wizard.dodging() or _rock_pending:  # (1e-4: frame sums)
		return
	if wizard.mana < ROCK_COST:
		return
	wizard.mana -= ROCK_COST
	_rock_buffer = 0.0
	_rock_since = 0.0
	_rock_pending = true
	rocks.summon(_held_at())
	rock_holding = true
	wizard.begin_cast(&"boulder")  # (the open palm holds it, then pushes it as it flies)
	_rock_sound.play(maxf(0.0, ROCK_SOUND_PEAK - Rocks.LIFT_TIME))


## Where he holds the boulder: in front of his reaching hand toward the aim, at chest height; his push carries it
## forward (ROCK_SHOVE) just before it flies.
func _held_at() -> Vector3:
	var shove := U.ease_in_quad(clampf((_rock_since - ROCK_GATHER) / (ROCK_HOLD - ROCK_GATHER), 0.0, 1.0))
	return wizard.position + _aim_dir(wizard.position) * (ROCK_AHEAD + ROCK_SHOVE * shove) + Vector3.UP * ROCK_UP


## Flat, unit: from `from` toward the aim point (his facing when the aim is right on top of it).
func _aim_dir(from: Vector3) -> Vector3:
	var aim := Vector3(camera_rig.aim_point.x - from.x, 0.0, camera_rig.aim_point.z - from.z)
	if aim.length() < 0.5:
		aim = Vector3(sin(wizard.yaw), 0.0, cos(wizard.yaw))
	return aim.normalized()


func _launch_rock() -> void:
	_rock_pending = false
	rock_holding = false
	_rock_sound.play(ROCK_SOUND_PEAK - 0.05)   # (the throw: its sound again, from its peak)
	rocks.push(_aim_dir(rocks.held_position()), wizard.position + Vector3.UP * ROCK_UP, rocks.pick_target(camera_rig.aim_point))


func start_charge() -> void:
	if charging or _pending or _rock_pending or wizard.dodging() or _fire_since < 0.45:
		return
	if charged_spell():
		if wizard.mana < 18.0:
			return
		wizard.mana -= 18.0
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


## Tidal Wave's charge in the hand: a ball of water (as big as the fireball would be), water drawn in to it from all
## round, drops running off it.
func _tick_water_orb(on: bool, r: float, dt: float) -> void:
	if _water_orb == null:
		_water_orb = MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		_water_orb.mesh = ball
		_water_orb.material_override = Mats.additive(Vector3(0.12, 0.42, 1.0), 0.85)
		_water_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_water_orb)
	_water_orb.visible = on
	if not on or wizard.abilities == null:
		return
	_water_orb.global_position = _center
	_water_orb.scale = Vector3.ONE * maxf(r, 0.06)
	var gather := maxf(wizard.abilities.wave_gathered(), 0.0)
	_water_suck += (40.0 + 80.0 * gather) * dt
	while _water_suck >= 1.0:
		_water_suck -= 1.0
		var life := U.rand(0.25, 0.4)
		var v := U.random_unit()
		var reach := 0.6 + r * 2.5
		wizard.abilities.mote(_center + v * reach, v * (-reach / life), life, U.rand(0.03, 0.06), &"splash")
	if randf() < dt * (6.0 + 12.0 * gather):
		wizard.abilities.mote(_center + U.random_unit() * r, Vector3.DOWN * 0.5, 0.5, 0.04, &"splash", false, 9.0)


func _launch() -> void:
	if not _pending:
		return
	_pending = false
	_fire_since = 0.0
	effects.throw_fireball(charge, _center, _radius, wizard.position, camera_rig.aim_point)
	charge = 0.0
	_reignite = 0.0


## The ball in his palm (the user's ask, 2026-10-17: "it should always be in the palm of his hand until he releases
## it"; it sat above where the arm's code put the wrist, before the move changes: about 30 cm off the hand as drawn in
## the hold). After each update of his skeleton: the ball's middle a radius out of the palm, and the flame, its light
## and the water orb moved there. The throw lets it go from there (_launch, at THROW_RELEASE).
func _hold_in_palm() -> void:
	var palm := wizard.left_palm()
	if palm.size() < 2:
		return
	_center = palm[0] + palm[1] * (_radius * 0.85 + 0.015)
	_flame.position = _center
	if _maxed:
		_flame.position.x += sin(_time * 60.0) * 0.012
	_light.position = _center + Vector3(0.0, 0.05, 0.0)
	if _water_orb != null and _water_orb.visible:
		_water_orb.global_position = _center


func tick(dt: float, time: float) -> void:
	_fire_since += dt
	_rock_since += dt
	_rock_buffer -= dt
	_try_rock()
	if _rock_pending and wizard.dodging():   # (a dodge cuts the throw short: the boulder crumbles, the mana is spent)
		_rock_pending = false
		rock_holding = false
		wizard.cancel_cast()   # (the arm eases back down)
		rocks.crumble()
	if _rock_pending:
		rocks.move_held(_held_at())
	if _rock_pending and _rock_since >= ROCK_HOLD - 1e-4:
		_launch_rock()
	if charging:
		var charge_dt := dt
		if charged_spell() and charge < 1.0:
			var paid := minf(wizard.mana, dt * 18.0)
			wizard.mana -= paid
			charge_dt = paid / 18.0
		charge = minf(1.0, charge + charge_dt / CHARGE_TIME)
		if charged_spell() and wizard.mana <= 0.001:
			release_charge()
		if charge >= 1.0 and not _maxed:
			_maxed = true
			# little burst so full charge reads
			for _i in 24:
				var v := U.random_unit() * U.rand(1.5, 3.0)
				fire.spawn(_center, v, U.rand(0.3, 0.6), 0.1, 0.02, ParticlePool.Ramp.SPARK, 0.0, 3.0, 1.0)
	_reignite = U.damp(_reignite, 1.0, 5.0, dt)

	var c := charge
	var held := charging or _pending  # the charged ball stays in the hand until the throw lets go
	var water := uses_water()
	if water:  # (Tidal Wave: the ball of water grows as he gathers it)
		var gather := wizard.abilities.wave_gathered()
		held = gather >= 0.0
		c = maxf(gather, 0.0)
	var idle_k := 1.0 if IDLE_FLAME else 0.0
	var target_r := IDLE_FLAME_R + 0.34 * U.ease_out_quad(c) if held else IDLE_FLAME_R * _reignite * idle_k
	_radius = U.damp(_radius, target_r, 18.0, dt)
	var r := _radius
	var lit := held or IDLE_FLAME or r > 0.004
	_flame.visible = lit and not water
	_light.visible = lit and not water
	_tick_water_orb(water and held, r, dt)

	# the ball sits in his palm as the hand is drawn: placed after each update of his skeleton (_hold_in_palm); without
	# a body, above the wrist
	_time = time
	if not _palm_hooked and wizard.body_skeleton() != null:
		wizard.body_skeleton().skeleton_updated.connect(_hold_in_palm)
		_palm_hooked = true
	if not _palm_hooked:
		_center = wizard.left_hand.global_position + Vector3(0.0, 0.08 + r * 0.75, 0.0)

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

	if water:
		return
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
