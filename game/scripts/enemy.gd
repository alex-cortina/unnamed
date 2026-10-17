class_name Enemy
extends Node3D
## What every enemy (Zombie, Shackled) shares: his health and death, and everything the player's magic does to him.
## The elements' blows and their statuses (wet, chilled, frozen, burning; holy's smite), the boulder (rock_hit), the
## sword special (special_hit), the Tidal Wave's carry. The sword elements reach him through ElementalAbilities
## (sword_damage, weapon_hit), from his own sword hit. Each enemy says where his body is and how he reacts (the
## virtual functions below).

signal died

## A sword hit freezes the whole game ("hitstop", so the hit feels heavy) for as many
## frames as the attack asks (Wizard.sword_hitstop). Counted in frames, not seconds, so
## every hit of one kind freezes exactly as long. Hits during a freeze do not add to it.

## A boulder's damage (the user's call: 100).
const ROCK_DAMAGE := 100.0
## A rock (Rocks, the player's right click) makes him flinch as a sword hit does: this many frames of hitstop,
## this hitstun (seconds).
const ROCK_HITSTOP := 3
const ROCK_HITSTUN := 0.4
## The sword special (Wizard.special): its dash through him (SPECIAL_DASH_DAMAGE, the user's call), its wave
## (SPECIAL_DAMAGE): each with a short hitstop and a stagger (his attack cut short).
const SPECIAL_DASH_DAMAGE := 35.0
const SPECIAL_DAMAGE := 15.0
const SPECIAL_HITSTOP := 2
const SPECIAL_HITSTUN := 0.45
## An element's blow makes him flinch this long (seconds), standing and not frozen.
const ELEMENT_HITSTUN := 0.18
const CHILL_SLOW := 0.55  # chilled, he moves and acts at this speed

const WET_DRY := 1.0   # s: wet, he dries over the last this many seconds
const WET_DRIP := 0.3  # s: about this long between the drops that fall off him
const CHILL_THAW := 0.6    # s: chilled, his frost thaws over the last this many seconds
const CHILL_MIST := 14.0   # puffs of cold mist off him a second
const BURN_FADE := 0.6     # s: burning, his embers die down over the last this many seconds
const BURN_FLAMES := 40.0  # flames rising off him a second
const SMITE_TIME := 3.0    # s: holy's smite sword hangs over him this long, then falls on him ...
const SMITE_FALL := 0.15    # ... its last this many seconds crashing down
const SMITE_DAMAGE := 30.0  # its damage at rank 1
const SMITE_HEIGHT := 0.55  # m: its tip this far over his head
const SMITE_SCALE := 0.8    # its size, to the player's sword

var target: Node3D
var arena: LowPolyPrison
var health := 0.0  # (each enemy sets it to his max_health in _init)
var _dead := false
var wet_left := 0.0
var chill_left := 0.0
var frozen_left := 0.0
var burn_left := 0.0
var _burning := 0.0  # how much his body shows the burn (_tick_burn)
var _flame_t := 0.0
var _soaked := 0.0  # how wet his body shows (_tick_wet)
var _drip_t := 0.0  # s to his next drop
var _chilled := 0.0  # how much frost his body shows (_tick_chill)
var _mist_t := 0.0
var _meshes: Array[MeshInstance3D] = []  # his body's meshes (the actor shader: wet, chill, burn)
var _smite_left := 0.0      # s until the smite's sword falls on him (0: none)
var _smite_damage := 0.0
var _smite: Node3D          # the smite's sword (_smite_sword), made the first time
static var _stop_until := -1  # the process frame the hitstop ends on, or -1: none


# =====================================================================
# Each enemy's own (virtual)
# =====================================================================

## His full health.
func max_health() -> float:
	return 100.0


## True while he is still coming into the room (a zombie rising): nothing reaches him yet.
func spawning() -> bool:
	return false


## True while he is on the ground: the boulder still hits him, but he does not flinch, and the special misses him.
func lying() -> bool:
	return false


## True when he stops the player's swing lunge (Wizard._enemy_ahead).
func blocks_lunge() -> bool:
	return not _dead and not spawning()


## His state's name, for the flight recorder.
func state_name() -> String:
	return ""


func chest_point() -> Vector3:
	return global_position + Vector3(0.0, 1.2, 0.0)


## His body, for hits: a capsule from his hips to his head (body_radius), and one from his hips down (legs_radius).
func hips_point() -> Vector3:
	return global_position + Vector3(0.0, 1.0, 0.0)


func head_point() -> Vector3:
	return global_position + Vector3(0.0, 1.7, 0.0)


func body_radius() -> float:
	return 0.5


func legs_radius() -> float:
	return 0.3


## A short stagger of `stun` seconds (an element's blow, a boulder, the special): whatever he was doing stops.
func _flinch(_stun: float) -> void:
	pass


## He bursts apart, flying on the way the blow went (`push`), and is gone. Each enemy calls _mark_dead first.
func _die(_push: Vector3) -> void:
	_mark_dead()


## He is dead: out of the "enemies" group, and `died` told (the room's count: PrisonEncounter).
func _mark_dead() -> void:
	_dead = true
	remove_from_group(&"enemies")
	died.emit()


## Something moved him `by` (carry_to, push_away): what he must move along with him.
func _shifted(_by: Vector3) -> void:
	pass


# =====================================================================
# Hits
# =====================================================================

func _hurt(amount: float, push: Vector3) -> bool:
	if _dead:
		return true
	health = maxf(0.0, health - amount)
	if health > 0.0:
		return false
	_die(push)
	return true


## True when segment a..b comes within `radius` of segment c..d.
func _near(a: Vector3, b: Vector3, c: Vector3, d: Vector3, radius: float) -> bool:
	var p := Geometry3D.get_closest_points_between_segments(a, b, c, d)
	return p[0].distance_to(p[1]) <= radius


## A rock flying from a to b, `radius` in size: if it passes through his body (as a sword hit tests it), it is true
## (the rock bursts on him) and he takes ROCK_DAMAGE. Standing, he flinches (ROCK_HITSTOP, ROCK_HITSTUN); lying on
## the ground (the user's call that the boulder hits him there too), he only takes the blow.
func rock_hit(a: Vector3, b: Vector3, radius: float) -> bool:
	if _dead or spawning():
		return false
	var hips := hips_point()
	var head := head_point()
	var feet := Vector3(hips.x, global_position.y, hips.z)
	if not (_near(a, b, hips, head, body_radius() + radius) or _near(a, b, feet, hips, legs_radius() + radius)):
		return false
	freeze(ROCK_HITSTOP)
	if _hurt(ROCK_DAMAGE, b - a):
		return true
	if not lying():
		_flinch(ROCK_HITSTUN)
	return true


## How high a thrown thing must fly to strike him (the boulder's aim): his chest standing, his body on the ground.
func strike_height() -> float:
	if not lying():
		return Rocks.HIT_HEIGHT
	return clampf((hips_point().y + head_point().y) * 0.5, 0.25, Rocks.HIT_HEIGHT)


## The sword special reaches him (from `from`, his place): standing, he takes `damage` (SPECIAL_DAMAGE, the
## wave's; SPECIAL_DASH_DAMAGE, its dash's) and is staggered (whatever he was doing, his attack too, cut short).
func special_hit(from: Vector3, damage: float = SPECIAL_DAMAGE) -> void:
	if _dead or spawning() or lying():
		return
	freeze(SPECIAL_HITSTOP)
	if target is Wizard:
		(target as Wizard).play_hit(1)
	if not _hurt(damage, position - from):
		_flinch(SPECIAL_HITSTUN)


## An element's blow: `amount` from his health, and its status on him. Holy smites him (one sword at a time):
## SMITE_DAMAGE times `power` (the rank strength of what struck him) when it falls.
func element_hit(amount: float, element: StringName, power := 1.0) -> void:
	if _dead or spawning():
		return
	if element == &"lightning" and wet_left > 0.0:
		amount *= 2.0
	match element:
		&"holy":
			smite(power)
		&"water":
			wet_left = 5.0
			burn_left = 0.0
		&"cold":
			chill_left = 3.0
			if wet_left > 0.0: frozen_left = 1.5
		&"fire":
			burn_left = 3.0
			wet_left = 0.0
			chill_left = 0.0
			frozen_left = 0.0
	if _hurt(amount, Vector3.ZERO):
		return
	if blocks_lunge() and not lying() and frozen_left <= 0.0:
		_flinch(ELEMENT_HITSTUN)


## Chilled, without a blow (Winter Form's blizzard): as cold's element_hit (a wet foe freezes), but no damage and no
## flinch.
func chill() -> void:
	if _dead or spawning():
		return
	chill_left = maxf(chill_left, 3.0)
	if wet_left > 0.0:
		frozen_left = maxf(frozen_left, 1.5)


## On fire, without a blow (Phoenix Form's dash): as fire's element_hit (it dries and thaws him), but no damage
## and no flinch.
func ignite() -> void:
	if _dead or spawning():
		return
	burn_left = 3.0
	wet_left = 0.0
	chill_left = 0.0
	frozen_left = 0.0


## Wet, without a blow (Water Form's dash): as water's element_hit, but no damage and no flinch.
func soak() -> void:
	if _dead or spawning():
		return
	wet_left = 5.0
	burn_left = 0.0


## Carried to `at` (Tidal Wave's front: the user's call), as far as the walls let him.
func carry_to(at: Vector3) -> void:
	if _dead: return
	var proposed := Vector3(at.x, position.y, at.z)
	var resolved := arena.constrain_enemy(position, proposed) if arena != null else proposed
	_shifted(resolved - position)
	position = resolved


func push_away(from: Vector3, distance: float) -> void:
	if _dead: return
	var direction := (position - from).normalized()
	var proposed := position + direction * distance
	var resolved := arena.constrain_enemy(position, proposed) if arena != null else proposed
	_shifted(resolved - position)
	position = resolved


## Smites him (holy damage does; Seraph Form's barrier does to whoever hits it): one sword at a time, falling after
## SMITE_TIME s for SMITE_DAMAGE times `power` (the rank strength of what smote him).
func smite(power := 1.0) -> void:
	if _dead or spawning() or _smite_left > 0.0:
		return
	_smite_left = SMITE_TIME
	_smite_damage = SMITE_DAMAGE * power
	_smite_sword()


# =====================================================================
# The statuses, each frame
# =====================================================================

## The statuses' clocks and looks, each frame. False when he must not act this frame: dead (a burn killed him), or
## frozen.
func _tick_elements(dt: float) -> bool:
	_tick_smite(dt)
	if _dead:
		return false
	wet_left = maxf(0.0, wet_left - dt)
	chill_left = maxf(0.0, chill_left - dt)
	frozen_left = maxf(0.0, frozen_left - dt)
	if burn_left > 0.0:
		var burning_time := minf(dt, burn_left)
		burn_left = maxf(0.0, burn_left - dt)
		if _hurt(6.0 * burning_time, Vector3.ZERO): return false
	_tick_wet(dt)
	_tick_chill(dt)
	_tick_burn(dt)
	return frozen_left <= 0.0


## Wet (wet_left): his body soaked (the actor shader's `wet`: darker, with a cool sheen), drying over its last
## WET_DRY s, and a drop falling off him every WET_DRIP s or so.
func _tick_wet(dt: float) -> void:
	var soaked := clampf(wet_left / WET_DRY, 0.0, 1.0)
	if soaked != _soaked:
		_soaked = soaked
		for mesh in _meshes:
			mesh.set_instance_shader_parameter(&"wet", soaked)
	if soaked <= 0.0 or not (target is Wizard) or (target as Wizard).abilities == null:
		return
	_drip_t -= dt
	if _drip_t <= 0.0:
		_drip_t = WET_DRIP * randf_range(0.6, 1.4)
		var at := position + Vector3(randf_range(-0.25, 0.25), randf_range(0.6, 1.4), randf_range(-0.25, 0.25))
		(target as Wizard).abilities.mote(at, Vector3.DOWN * 0.3, 0.5, randf_range(0.025, 0.04), &"splash", false, 9.0)


## The smite's sword (Hallowed Blade's look: a small glowing copy of his own sword), point down over his head.
func _smite_sword() -> void:
	if _smite == null:
		_smite = Node3D.new()
		_smite.top_level = true
		add_child(_smite)
		var sword := WandererModel.build_sword(_smite)
		sword.scale = Vector3.ONE * SMITE_SCALE
		sword.position.y = SMITE_SCALE * 0.98  # (its tip, at -0.98, on the node)
		var glow := Mats.additive(Vector3(1.0, 0.72, 0.28))
		for n in sword.find_children("*", "MeshInstance3D", true, false):
			var mesh := n as MeshInstance3D
			mesh.material_override = glow
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smite.visible = true


## The smite (_smite_left): the sword hangs over his head, bobbing and turning, for SMITE_TIME s, its last
## SMITE_FALL s crashing down into him; then its damage, in a burst of holy light.
func _tick_smite(dt: float) -> void:
	if _smite_left <= 0.0:
		return
	_smite_left = maxf(0.0, _smite_left - dt)
	var head := head_point()
	var hang := SMITE_HEIGHT + 0.05 * sin(_smite_left * 5.0)
	var fall := clampf(1.0 - _smite_left / SMITE_FALL, 0.0, 1.0)
	_smite.global_position = head + Vector3.UP * lerpf(hang, -0.6, fall * fall)
	_smite.rotation.y += dt * (1.5 if fall <= 0.0 else 0.0)
	if _smite_left > 0.0:
		return
	_smite.visible = false
	if target is Wizard and (target as Wizard).abilities != null:
		var abilities := (target as Wizard).abilities
		abilities.burst(head, &"holy", 26)
		abilities.ring(global_position, 1.0, &"holy")
	element_hit(_smite_damage, &"smite")


## Chilled (chill_left, or frozen_left): frost over his body (the actor shader's `chill`), thawing over its last
## CHILL_THAW s, and a thin cold mist sinking off him (CHILL_MIST puffs a second), like the Frost Blade's.
func _tick_chill(dt: float) -> void:
	var chilled := clampf(maxf(chill_left, frozen_left) / CHILL_THAW, 0.0, 1.0)
	if chilled != _chilled:
		_chilled = chilled
		for mesh in _meshes:
			mesh.set_instance_shader_parameter(&"chill", chilled)
	if chilled <= 0.0 or not (target is Wizard) or (target as Wizard).abilities == null:
		return
	var smoke := (target as Wizard).abilities.smoke
	if smoke == null:
		return
	_mist_t += dt * CHILL_MIST * chilled
	while _mist_t >= 1.0:
		_mist_t -= 1.0
		var at := position + Vector3(randf_range(-0.3, 0.3), randf_range(0.5, 1.5), randf_range(-0.3, 0.3))
		var drift := Vector3(randf_range(-0.15, 0.15), -0.25, randf_range(-0.15, 0.15))
		smoke.spawn(at, drift, randf_range(0.7, 1.1), 0.12, 0.45, ParticlePool.Ramp.MIST, -0.4, 1.5)


## Burning (burn_left): charred patches with glowing embers over his body (the actor shader's `burn`), dying down
## over its last BURN_FADE s, and flames rising off him (BURN_FLAMES a second), like the Flame Blade's.
func _tick_burn(dt: float) -> void:
	var burning := clampf(burn_left / BURN_FADE, 0.0, 1.0)
	if burning != _burning:
		_burning = burning
		for mesh in _meshes:
			mesh.set_instance_shader_parameter(&"burn", burning)
	if burning <= 0.0 or not (target is Wizard) or (target as Wizard).abilities == null:
		return
	var fire := (target as Wizard).abilities.fire
	if fire == null:
		return
	_flame_t += dt * BURN_FLAMES * burning
	while _flame_t >= 1.0:
		_flame_t -= 1.0
		var at := position + Vector3(randf_range(-0.3, 0.3), randf_range(0.3, 1.5), randf_range(-0.3, 0.3))
		fire.spawn(at, Vector3.UP * 0.9, randf_range(0.35, 0.5), 0.24, 0.03, ParticlePool.Ramp.FIRE)


# =====================================================================
# Hitstop
# =====================================================================

## The hitstop itself, for anything that hits an enemy: one freeze at a time, shared.
static func freeze(frames: int) -> void:
	if _stop_until >= 0:
		return
	Engine.time_scale = 0.0
	_stop_until = Engine.get_process_frames() + frames
	var tree := Engine.get_main_loop() as SceneTree
	if not tree.process_frame.is_connected(_tick_hitstop):
		tree.process_frame.connect(_tick_hitstop)


## Every frame (SceneTree.process_frame): ends the hitstop on its frame.
static func _tick_hitstop() -> void:
	if _stop_until >= 0 and Engine.get_process_frames() >= _stop_until:
		_stop_until = -1
		Engine.time_scale = 1.0
