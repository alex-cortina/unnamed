class_name LightningRod
extends Node3D
## Lightning's special (key Q; the user's design, 2026-10-09): he throws his sword where he aims; it sticks in the ground,
## and lightning strikes it every STRIKE_EVERY seconds, hurting every foe within RADIUS (double on wet foes), until he
## calls it back (recall: the user's design, 2026-10-11; walking over it no longer picks it up): an attack click
## while it is stuck, and he reaches his hand out and the sword tears out of the ground and flies back into his hand,
## cutting what it passes; the same timing every time (RECALL_REACH, RECALL_FLIGHT, RECALL_LOCK), after which he can
## swing again. While it is away he has no sword attacks (no combo, no dash attack: Wizard.request_swing); the dodge and
## the spells still work.
## The throw is a stand-in for now (the user's call: a Mixamo throw comes later): Cold Bolt's toss with the left hand,
## the sword leaving that hand at the flick (ModelH.TOSS_RELEASE) and flying straight to the spot.

enum State { IDLE, CASTING, FLYING, STUCK, RECALLING }

const RANGE := 8.0            # m: it flies to the aim, this far at most ...
const MIN_RANGE := 2.0        # ... and this far at least (an aim at his feet throws it a little ahead)
const SPEED := 26.0           # m/s in flight
const ARC := 0.6              # m: how high its flight bows up over the straight line
const PASS_DAMAGE := 20.0     # its flight cuts each foe it passes once (at rank 1) ...
const PASS_REACH := 0.8       # ... within this of its path (m)
const STRIKE_EVERY := 1.0     # s between strikes (the first: as it lands)
const STRIKE_DAMAGE := 25.0   # each strike's damage (at rank 1; double on a wet foe: Zombie.element_hit) ...
const RADIUS := 2.5           # ... to every foe this near the sword (m)
const TILT := deg_to_rad(25.0)  # stuck in the ground leaning back toward him, its point this far off straight down ...
const SINK := 0.25            # ... this deep (m)
const BLADE_TIP := 0.97       # the sword's tip, down its local -Y (WandererSword.BLADE_TIP)
const SPARK_EVERY := Vector2(0.1, 0.3)  # s: a spark crawls off the stuck blade every this long (random)
## Its glow, so he can find it (measured 2026-10-09 from the game camera: bare, the stuck sword was a thin dark line
## ~25 px long, easily lost behind a foe): a violet halo a hair bigger than the sword (as the sword's own appearing
## flash: WandererSword), GLOW_FLY in flight, stuck pulsing round GLOW_STUCK, flaring to GLOW_STRIKE as each strike
## lands and dying back over GLOW_FADE.
const GLOW_COLOR := Vector3(0.75, 0.38, 1.4)
const GLOW_FLY := 0.6
const GLOW_STUCK := Vector2(0.35, 0.15)   # (its middle, and how far it pulses either way)
const GLOW_PULSE := 2.5                   # pulses a second (radians: about 0.4 a second)
const GLOW_STRIKE := 1.0
const GLOW_FADE := 0.35
## The recall: his hand reaches out (Wizard.ModelH's "recall" cast) and the sword shakes in the ground for RECALL_REACH
## s, then tears out and flies to his sword hand in RECALL_FLIGHT s, whatever the distance (the same timing every time:
## CLAUDE.md), hilt first, cutting each foe it passes (PASS_DAMAGE, as the throw); in his hand, no swing for RECALL_LOCK
## s more (the user: "a little delay before you can attack again").
const RECALL_REACH := 0.12
const RECALL_FLIGHT := 0.3
const RECALL_LOCK := 0.15
const RECALL_SHAKE := 0.04   # m: how far the stuck sword shakes as he pulls

var abilities: ElementalAbilities
var state := State.IDLE
var _t := 0.0
var _aim := Vector3.ZERO
var _from := Vector3.ZERO      # the flight's start (his hand) ...
var _to := Vector3.ZERO        # ... and end: the sword's grip, stuck
var _spot := Vector3.ZERO      # where it stands, on the ground
var _flight := 0.0             # s the flight takes
var _fly_basis := Basis()      # its turn in flight (point first) ...
var _stuck_basis := Basis()    # ... and stuck
var _scale := Vector3.ONE      # the hand sword's size in the world
var _strike_wait := 0.0
var _spark_wait := 0.0
var _cut: Dictionary[int, bool] = {}
var _sword: Node3D
var _glow: Node3D
var _glow_mat: ShaderMaterial
var _flare := 0.0   # s since the last strike (GLOW_FADE)
var _lock := 0.0    # s left of the recall's RECALL_LOCK (no swing yet)
var _recall_from := Transform3D()


## The E press: throws it (not while it is away, while he swings, dodges or is held by a chain).
func press(aim: Vector3) -> void:
	var wizard := abilities.wizard
	if state != State.IDLE or wizard.dodging() or wizard.grabbed() or wizard.sword_busy() or abilities.rooted():
		return
	state = State.CASTING
	_t = 0.0
	_aim = aim
	wizard.put_sword_away()   # (if it is out after a swing, it goes: it is about to leave his hand)
	wizard.begin_cast(&"toss")


## True while the sword is not in his hand (from the press until he picks it up).
func away() -> bool:
	return state != State.IDLE


## True while he cannot swing: the sword away, or just caught (RECALL_LOCK).
func blocks_swing() -> bool:
	return away() or _lock > 0.0


## The attack click while it is away: calls it back, if it is stuck in the ground (ignored in its throw and flight).
func recall() -> void:
	if state != State.STUCK:
		return
	state = State.RECALLING
	_t = 0.0
	_recall_from = _sword.global_transform
	_cut.clear()
	abilities.wizard.begin_cast(&"recall")
	abilities.burst(_spot + Vector3.UP * 0.1, &"earth", 10)


## Gives the sword back at once (the special taken off).
func reset() -> void:
	state = State.IDLE
	_lock = 0.0
	if _sword != null:
		_sword.queue_free()
		_sword = null
	if _glow != null:
		_glow.queue_free()
		_glow = null


func tick(dt: float) -> void:
	_t += dt
	_lock = maxf(0.0, _lock - dt)
	match state:
		State.CASTING:
			if _t >= Wizard.ModelH.TOSS_RELEASE:
				_release()
		State.FLYING:
			_fly()
		State.STUCK:
			_stand(dt)
		State.RECALLING:
			_recall_fly()


## It leaves his hand: where it lands is fixed now (the aim, kept within RANGE and on ground he can walk to).
func _release() -> void:
	var wizard := abilities.wizard
	var ahead := Vector3(_aim.x - wizard.position.x, 0.0, _aim.z - wizard.position.z)
	var length := ahead.length()
	var dir := ahead / length if length > 0.05 else Vector3(sin(wizard.yaw), 0.0, cos(wizard.yaw))
	_spot = wizard.reachable(wizard.position + dir * clampf(length, MIN_RANGE, RANGE))
	_spot.y = 0.0
	_from = wizard.left_hand.global_position
	if Vector2(_from.x - wizard.position.x, _from.z - wizard.position.z).length() > 1.0:
		_from = wizard.position + dir * 0.5 + Vector3.UP * 1.2   # (the body not posed this frame)
	# stuck: the point down into the ground, leaning back toward him
	var flat := Vector3(_spot.x - wizard.position.x, 0.0, _spot.z - wizard.position.z)
	flat = flat.normalized() if flat.length() > 0.05 else dir
	var down := (flat * sin(TILT) + Vector3.DOWN * cos(TILT)).normalized()
	_stuck_basis = _blade_basis(down)
	_scale = wizard.sword_scale()
	_to = _spot + down * SINK - down * BLADE_TIP * _scale.y
	var path := _to - _from
	_fly_basis = _blade_basis(path.normalized() if path.length() > 0.05 else down)
	_flight = maxf(0.08, path.length() / SPEED)
	_sword = WandererModel.build_sword(self)
	_sword.top_level = true
	if _glow_mat == null:
		_glow_mat = Mats.additive(GLOW_COLOR, GLOW_FLY)
	_glow = WandererModel.build_sword(self)
	_glow.top_level = true
	for n in _glow.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.material_override = _glow_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow_mat.set_shader_parameter("opacity", GLOW_FLY)
	_cut.clear()
	_place(0.0)
	abilities.burst(_from, &"lightning", 10)
	state = State.FLYING
	_t = 0.0


## A basis whose -Y (the blade, grip to tip) points along `blade`.
static func _blade_basis(blade: Vector3) -> Basis:
	var y := -blade.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.99 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y).normalized())


## The sword `u` of the way through its flight (0 at his hand, 1 stuck).
func _place(u: float) -> void:
	var at := _from.lerp(_to, u) + Vector3.UP * ARC * sin(PI * u)
	var turn := _fly_basis.slerp(_stuck_basis, smoothstep(0.6, 1.0, u))
	_sword.global_transform = Transform3D(turn.scaled(_scale), at)
	_glow.global_transform = Transform3D(turn.scaled(_scale * 1.04), at)   # (a hair bigger: a halo)


func _fly() -> void:
	var u := minf(1.0, _t / _flight)
	var last := Vector3(_sword.global_position.x, 0.0, _sword.global_position.z)
	_place(u)
	var now := Vector3(_sword.global_position.x, 0.0, _sword.global_position.z)
	var strength := abilities.power(&"lightning", &"special")
	for foe in abilities.foes():
		var id := foe.get_instance_id()
		if _cut.has(id):
			continue
		var foot := Vector3(foe.position.x, 0.0, foe.position.z)
		if Geometry3D.get_closest_point_to_segment(foot, last, now).distance_to(foot) <= PASS_REACH:
			_cut[id] = true
			foe.element_hit(PASS_DAMAGE * strength, &"lightning", strength)
			abilities.burst(foe.position + Vector3.UP, &"lightning", 9)
	abilities.mote(_sword.global_position, Vector3.UP * 0.3, 0.2, 0.05, &"lightning")
	if u >= 1.0:
		state = State.STUCK
		_t = 0.0
		_strike_wait = 0.0   # (the first strike as it lands)
		abilities.burst(_spot + Vector3.UP * 0.1, &"earth", 14)   # (it bites into the ground)


func _stand(dt: float) -> void:
	_strike_wait -= dt
	if _strike_wait <= 0.0:
		_strike_wait += STRIKE_EVERY
		_strike()
		_flare = 0.0
	_flare += dt
	var flare := 1.0 - minf(1.0, _flare / GLOW_FADE)
	var glow := GLOW_STUCK.x + GLOW_STUCK.y * sin(_t * GLOW_PULSE)
	_glow_mat.set_shader_parameter("opacity", lerpf(glow, GLOW_STRIKE, flare * flare))
	_spark_wait -= dt
	if _spark_wait <= 0.0:
		_spark_wait = randf_range(SPARK_EVERY.x, SPARK_EVERY.y)
		var grip := _sword.global_position
		var tip := _spot
		var from := grip.lerp(tip, randf_range(0.0, 0.8))
		abilities.spark(from, from + U.random_unit() * randf_range(0.25, 0.5))


## Lightning strikes the sword: every foe within RADIUS takes STRIKE_DAMAGE, an arc jumping to each from the blade.
func _strike() -> void:
	abilities.sky_strike(_spot)
	var strength := abilities.power(&"lightning", &"special")
	var hilt := _sword.global_position
	for foe in abilities.foes():
		if Vector2(foe.position.x - _spot.x, foe.position.z - _spot.z).length() > RADIUS:
			continue
		var chest := foe.position + Vector3.UP * 1.1
		abilities.beam(hilt, chest, &"lightning")
		abilities.burst(chest, &"lightning", 10)
		foe.element_hit(STRIKE_DAMAGE * strength, &"lightning", strength)


## The recall: it shakes in the ground, then flies to his sword hand (where the hand sword will appear), hilt first,
## its turn easing into the hand's as it arrives.
func _recall_fly() -> void:
	var hand := abilities.wizard.sword_hand()
	if _t < RECALL_REACH:
		var shake := Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)) * RECALL_SHAKE * (_t / RECALL_REACH)
		_sword.global_transform = Transform3D(_recall_from.basis, _recall_from.origin + shake)
		_glow.global_transform = Transform3D(_recall_from.basis.scaled(Vector3.ONE * 1.04), _sword.global_position)
		_glow_mat.set_shader_parameter("opacity", lerpf(GLOW_STUCK.x, GLOW_STRIKE, _t / RECALL_REACH))
		return
	var u := minf(1.0, (_t - RECALL_REACH) / RECALL_FLIGHT)
	var e := u * u * (3.0 - 2.0 * u) * 0.5 + u * 0.5  # (quick off the ground, slowing a little into the hand)
	var last := Vector3(_sword.global_position.x, 0.0, _sword.global_position.z)
	var at := _recall_from.origin.lerp(hand.origin, e) + Vector3.UP * ARC * 0.6 * sin(PI * e)
	var away_from_hand := _recall_from.origin - hand.origin
	var fly := _blade_basis(away_from_hand.normalized() if away_from_hand.length() > 0.05 else Vector3.DOWN)
	var turn := _recall_from.basis.orthonormalized().slerp(fly, smoothstep(0.0, 0.25, u))
	turn = turn.slerp(hand.basis.orthonormalized(), smoothstep(0.7, 1.0, u))
	_sword.global_transform = Transform3D(turn.scaled(_scale), at)
	_glow.global_transform = Transform3D(turn.scaled(_scale * 1.04), at)
	_glow_mat.set_shader_parameter("opacity", GLOW_FLY)
	var now := Vector3(at.x, 0.0, at.z)
	var strength := abilities.power(&"lightning", &"special")
	for foe in abilities.foes():
		var id := foe.get_instance_id()
		if _cut.has(id):
			continue
		var foot := Vector3(foe.position.x, 0.0, foe.position.z)
		if Geometry3D.get_closest_point_to_segment(foot, last, now).distance_to(foot) <= PASS_REACH:
			_cut[id] = true
			foe.element_hit(PASS_DAMAGE * strength, &"lightning", strength)
			abilities.burst(foe.position + Vector3.UP, &"lightning", 9)
	abilities.mote(at, Vector3.UP * 0.3, 0.2, 0.05, &"lightning")
	if u >= 1.0:
		_pick_up()
		_lock = RECALL_LOCK


## He takes it back: it is gone from the ground and in his hand again (it appears there, with its flash).
func _pick_up() -> void:
	abilities.burst(_sword.global_position, &"lightning", 16)
	reset()
	abilities.wizard.draw_sword()
