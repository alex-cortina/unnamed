class_name Wizard
extends Node3D
## The player: a hooded wanderer with fire in his hand. Movement, the dodge (afterimages + squash), the sword's hits
## and its trail, the cast pose for charging and throwing, his health and mana. The body is the wanderer
## (wanderer_model_h.gd), a skinned model (wanderer_skinned.gd) that animates itself: it takes the cast pose and
## poses its skeleton from it. It swings its sword in a combo from its own clips (WandererSkinned.request_slash),
## and the trail follows its blade.

const ModelH := preload("res://scripts/wanderer_model_h.gd")

signal died
signal dash_started

var abilities: ElementalAbilities

const RADIUS := 0.45
const MOVE_SPEED := 5.2
const CHARGE_MOVE_MUL := 0.32  # walk slowly while charging
const MOVE_RESPONSE := 12.0    # accel / decel smoothing rate
const DASH_TIME := 0.2
## The dodge's sound (the user's Firefly "prolonged whoosh", art/audio/dodge-fwoosh.wav): a soft fwoosh, at its own
## speed, starting as the dodge does (trimmed so its loudest moment comes mid-dash, its tail trailing after it).
const DODGE_SOUND := preload("res://assets/audio/dodge/fwoosh.ogg")
const DODGE_DB := -24.0
## A sword hit's sound (the user's "sword blade slicing flesh", art/audio/sword-slicing-flesh.mp3, trimmed to start on
## the impact): played as the blade lands (Zombie._start_hit, also the special's hits), louder than the swing's whoosh.
## The finisher deeper, the dash attack sharper, the others each a little different.
const HIT_SOUND := preload("res://assets/audio/hits/sword_flesh.ogg")
const HIT_DB := -18.0
const HIT_PITCH_FINISHER := 0.86
const HIT_PITCH_DASH := 1.1
const HIT_VARY := 0.04
const DASH_SPEED := 19.0
## A new dodge can start DASH_COOLDOWN s after the last one started (the user's call). A
## press is remembered DASH_BUFFER s (an input buffer), so one made a little early starts
## the next dodge the moment it can.
const DASH_COOLDOWN := 0.5
const DASH_BUFFER := 0.3
const DASH_CARRY_OUT := 0.1  # s: after a dash attack's dodge, its speed eases into the stab's own steps
const GHOST_LIFE := 0.32
const GHOST_COLOR := Vector3(0.9, 0.3, 0.06)  # the dash afterimages' glow (ElementalAbilities.ghost_color can change it)

# ----- fire arm + body poses -----
# yaw/pitch: left shoulder (YXZ), elbow: bend (negative folds the forearm up),
# twist/lean/roll: whole body (positive twist pulls the fire shoulder back), bal: sword arm reaching forward.
enum P { YAW, PITCH, ELBOW, TWIST, LEAN, ROLL, BAL }
const POSE_N := 7
const REST_L: Array[float] = [0.0, -0.12, -0.2, 0.0, 0.0, 0.0, 0.0]  # fire arm hangs at his side
const COCK_L: Array[float] = [2.0, -1.5, -1.5, 0.3, -0.08, -0.04, 1.0]     # quarterback hold
const PULL_L: Array[float] = [0.3, 0.05, -0.1, 0.12, -0.05, -0.02, 0.0]    # added at full charge
const OVER_L: Array[float] = [1.0, -2.4, -1.2, 0.12, 0.0, -0.02, 0.7]      # hand over the shoulder
const RELEASE_L: Array[float] = [0.25, -2.35, -0.35, -0.12, 0.1, 0.0, 0.35] # arm forward/high: let go
const FOLLOW_L: Array[float] = [-0.35, -1.35, -0.25, -0.3, 0.17, 0.03, 0.0] # follow-through
## Frost Bolt's swipe (the user's design): the left arm sweeps level across in front of him, through SWIPE_MID (the
## bolt leaves the hand there, SWIPE_RELEASE s in) to one side, ACROSS (over to his right) or OUT (out to his left),
## SWIPE_END s in, and holds there until SWIPE_HOLD s, then eases down. Each swipe goes to the other side from the
## last, so bolt after bolt he swipes back and forth.
const SWIPE_MID: Array[float] = [0.1, -1.5, -0.12, 0.0, 0.03, 0.0, 0.3]
const SWIPE_ACROSS: Array[float] = [-0.95, -1.42, -0.2, -0.38, 0.05, 0.02, 0.3]
const SWIPE_OUT: Array[float] = [1.35, -1.4, -0.15, 0.3, 0.03, -0.02, 0.3]
const SWIPE_RELEASE := 0.07
const SWIPE_END := 0.16
const SWIPE_HOLD := 1.0
const THROW_RELEASE := 0.11  # seconds after the button comes up
const THROW_FOLLOW := 0.3
const THROW_END := 0.62
## The boulder's own arm move (the user's call: made for the boulder only), timed from the click (Caster.boulder_t),
## so the push always lands on the launch (Caster.ROCK_HOLD). He reaches down as the rock tears up out of the floor
## (BOULDER_REACH), sweeps up with it to hold it out in front of him, open hand toward it, trembling more and more
## (BOULDER_HOLD), draws back (BOULDER_DRAW), and shoves it away, leaning in (BOULDER_PUSH). Then he eases back down.
const BOULDER_REACH: Array[float] = [-0.15, -0.6, -0.2, 0.1, 0.14, 0.0, 0.0]
const BOULDER_HOLD: Array[float] = [-0.25, -1.3, -0.3, 0.0, 0.02, 0.0, 0.0]
const BOULDER_DRAW: Array[float] = [-0.1, -0.6, -1.0, 0.4, -0.08, 0.0, 0.0]
const BOULDER_PUSH: Array[float] = [-0.3, -1.45, -0.05, -0.3, 0.2, 0.0, 0.0]
const BOULDER_REACHED := 0.12  # s after the click: the hand is down (the blend in from wherever it was)
const BOULDER_LIFTED := 0.4    # ... up with the rock, holding it
const BOULDER_STRAIN := 0.62   # ... starts to draw back
const BOULDER_GATHER := 0.9    # ... drawn back: the push starts (it lands on Caster.ROCK_HOLD)
const BOULDER_STAY := 1.18     # ... still leaning into the push
const BOULDER_END := 1.6       # ... back down
const BOULDER_SHAKE := Vector2(0.008, 0.06)  # radians the held arm trembles, as it lifts .. just before the push
const POSE_SPRING := 22.0    # ~0.22 s ease into / out of the hold

# the sword trail: a ribbon through the blade's last few frames
const BLADE_TRAIL_TIME := 0.12  # seconds of the blade's path it shows
const BLADE_TRAIL_SPEED := Vector2(14.0, 26.0)  # m/s of the tip, in his own frame: no trail below x, full above y
const BLADE_TRAIL_SUB := 4      # ribbon steps per frame (a smooth curve through the frames' blade places)

## Set by main before _ready.
var camera: Camera3D
var caster: Caster

## His health: he starts a run with max_health (the user's call: 100). take_damage takes from it; nothing heals
## or kills him yet.
const START_HEALTH := 100.0
var max_health := START_HEALTH
var health := START_HEALTH
## His mana (the user's calls: a rock push costs Caster.ROCK_COST, 25; it comes back at MANA_REGEN, 4 a second).
const START_MANA := 100.0
const MANA_REGEN := 4.0   # mana a second
var max_mana := START_MANA
var mana := START_MANA
var obstacles: Array[Rect2] = []
var stage: Stage
var walk_bounds := Rect2(-Stage.HALF, -Stage.HALF, Stage.HALF * 2.0, Stage.HALF * 2.0)

var vel := Vector3.ZERO
var _dodge_sound: AudioStreamPlayer
var _hit_sound: AudioStreamPlayer
var yaw := 0.0
var cast_pose := PackedFloat32Array(REST_L)
## 0..1: how far the left hand is open, palm out (the boulder's hold and push; WandererSkinned bends the wrist and
## opens the fingers).
var palm := 0.0

var lean: Node3D       # velocity lean, squash
var facing: Node3D     # aim yaw
var left_hand: Node3D  # where the flame sits (the body moves it to his left wrist)

var _skinned: WandererSkinned  # the body (the wanderer)
var _squash := 0.0
var _cast_vel := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
var _throw_from := PackedFloat32Array(REST_L)
var _boulder_from := PackedFloat32Array(REST_L)  # the arm where the boulder click found it
var swipe_t := -1.0  # seconds into Frost Bolt's swipe (begin_swipe), -1: none
var _swipe_from := PackedFloat32Array(REST_L)
var _swipe_across := false  # the side the last swipe went to (true: across to his right)
var _dash_buffer := 0.0  # s a dodge press is still remembered (DASH_BUFFER)
var _dash_t := 0.0
var _dash_since := 99.0  # s since the last dodge started
var _dash_dir := Vector3.ZERO
var _dash_locked := false  # this dodge's dash attack has aimed itself already (DASH_LOCK_*)
var _dash_target: Zombie  # ... at this enemy (its chest is the stab's aim), or null
var _dash_from := Vector3.ZERO  # where this dodge started (the auto-lock's cone starts there)
var _dash_dir0 := Vector3.ZERO  # ... and the way it went then
var _dash_carry := Vector3.ZERO  # the dodge's last velocity, under a dash attack (eased off: DASH_CARRY_OUT)
var _dash_carry_t := 99.0
var _ghost_timer := 0.0

var _trail: MeshInstance3D
var _trail_mesh: ArrayMesh
var _blade_hist: Array[PackedVector3Array] = []  # the sword, oldest first: [base, tip] in the facing node's space
var _blade_glow := PackedFloat32Array()          # ... how bright the trail is there
var _blade_age := PackedFloat32Array()           # ... seconds ago
var _ghosts: Array[Ghost] = []
var _ghost_cursor := 0


class Ghost:
	var root: Node3D
	var skeleton: Skeleton3D
	var material: ShaderMaterial
	var age := 0.0
	var active := false


func _ready() -> void:
	_hit_sound = AudioStreamPlayer.new()
	_hit_sound.stream = HIT_SOUND
	_hit_sound.volume_db = HIT_DB
	_hit_sound.max_polyphony = 4   # (one swing may hit several)
	add_child(_hit_sound)
	_dodge_sound = AudioStreamPlayer.new()
	_dodge_sound.stream = DODGE_SOUND
	_dodge_sound.volume_db = DODGE_DB
	add_child(_dodge_sound)
	_build_body()
	_build_ghosts()
	if _skinned.has_sword():
		_build_trail()
	_skinned.special_struck.connect(_special_strike)


# =====================================================================
# Body
# =====================================================================

## The body: the wanderer (wanderer_model_h.gd), the Mixamo-rigged wanderer, under the lean and facing nodes. It poses
## itself (WandererSkinned.animate, called from tick).
func _build_body() -> void:
	lean = Node3D.new()
	lean.rotation_order = EULER_ORDER_XYZ
	facing = Node3D.new()
	add_child(lean)
	lean.add_child(facing)
	_skinned = ModelH.build(facing)
	left_hand = _skinned.left_hand


# =====================================================================
# Actions
# =====================================================================

## One line of his state, for the flight recorder (FlightRecorder): place, speed, facing, the dodge, the model's.
func debug_state() -> String:
	var line := "pos (%.2f, %.2f) vel (%.2f, %.2f) %.1f m/s yaw %.0f" % [position.x, position.z, vel.x, vel.z,
		Vector2(vel.x, vel.z).length(), rad_to_deg(yaw)]
	if _dash_t > 0.0:
		line += " DODGE %.2f" % _dash_t
	line += " | " + _skinned.debug_state()
	# the dash attack's lock, and each enemy as the lock sees it (why it could or could not lock)
	line += " | dash: window %s attack %s locked %s target %s" % [_skinned.dash_window,
		_skinned.dash_attack_active(), _dash_locked, String(_dash_target.name) if _dash_target != null and is_instance_valid(_dash_target) else "-"]
	for n in get_tree().get_nodes_in_group(&"enemies"):
		if n is Zombie:
			var z := n as Zombie
			var from_start := Vector3(z.position.x - _dash_from.x, 0.0, z.position.z - _dash_from.z)
			line += " | %s %s %.2f m (from dodge start %.2f m, %.0f deg off the dodge)" % [String(z.name), z.state_name(),
				Vector2(z.position.x - position.x, z.position.z - position.z).length(), from_start.length(),
				rad_to_deg(_dash_dir0.angle_to(from_start)) if from_start.length() > 0.001 and _dash_dir0 != Vector3.ZERO else 0.0]
	return line


func request_dash() -> void:
	_dash_buffer = DASH_BUFFER


## The sword's blade in world space, [base, tip], while it cuts (its trail glows); empty
## otherwise. Enemies test it for sword hits (zombie.gd).
func sword_cut() -> PackedVector3Array:
	if not _skinned.sword_out() or not _skinned.cutting() or _skinned.special_swing():  # (the special hits by its wave)
		return PackedVector3Array()
	return _skinned.blade_points()


## A sword attack's lunge (the combo's swings, and the dash attack's, dodge and all) stops,
## so he swings in place, while an enemy that can be hit stands within LUNGE_STOP metres,
## and within LUNGE_STOP_CONE of the way he lunges.
const LUNGE_STOP := 1.0
const LUNGE_STOP_CONE := deg_to_rad(60.0)


## True when an enemy that the sword can hit (Zombie.blocks_lunge) is in reach along
## `ahead` (LUNGE_STOP, LUNGE_STOP_CONE).
func _enemy_ahead(ahead: Vector3) -> bool:
	for n in get_tree().get_nodes_in_group(&"enemies"):
		if not (n is Zombie and (n as Zombie).blocks_lunge()):
			continue
		var to := (n as Zombie).position - position
		to.y = 0.0
		var d := to.length()
		if d <= LUNGE_STOP and (d < 0.001 or ahead.angle_to(to) <= LUNGE_STOP_CONE):
			return true
	return false


## Locked on, the dash attack slides him to where its blade's tip, at full reach
## (DASH_TIP_REACH in front of him, flat), meets the front of the enemy's chest (CHEST_FRONT
## before its middle): the sword always ends in the middle of the enemy, without sinking in
## (the user's call). In from further, back from closer.
const DASH_TIP_REACH := 1.55
const CHEST_FRONT := 0.12
## ... closing the gap to that spot at this rate (1/s), at most DASH_HOME_MAX m/s, and
## turning to face the enemy at DASH_STEER rad/s (smooth: about 0.2 s for 120 degrees).
const DASH_HOME_RATE := 14.0
const DASH_HOME_MAX := 9.0
const DASH_STEER := 10.0


## True while the dash attack plays locked on a target that can still be hit.
func _dash_homing() -> bool:
	return _dash_target != null and is_instance_valid(_dash_target) and _dash_target.blocks_lunge() 		and _skinned.dash_attack_active()


## Locked on: turns the dash (and his facing, through heavy_yaw) toward the target, and
## returns his velocity: toward the spot where the blade's tip meets its chest.
func _home_dash(dt: float) -> Vector3:
	var c := _dash_target.chest_point()
	var to := Vector3(c.x - position.x, 0.0, c.z - position.z)
	if to.length() < 0.001:
		return Vector3.ZERO
	var want := to.normalized()
	var turn := wrapf(atan2(want.x, want.z) - atan2(_dash_dir.x, _dash_dir.z), -PI, PI)
	var step := clampf(turn, -DASH_STEER * dt, DASH_STEER * dt)
	_dash_dir = _dash_dir.rotated(Vector3.UP, step).normalized()
	_skinned.heavy_yaw = atan2(_dash_dir.x, _dash_dir.z)
	var gap := to.length() - (DASH_TIP_REACH + CHEST_FRONT)  # + too far, - too close
	return (want * gap * DASH_HOME_RATE).limit_length(DASH_HOME_MAX)


## True when the dash attack must stop here: locked on, at its target's chest's reach
## (DASH_TIP_REACH, CHEST_FRONT); not locked on, an enemy ahead as for the combo.
func _dash_blocked(ahead: Vector3) -> bool:
	if _dash_target == null or not is_instance_valid(_dash_target) or not _dash_target.blocks_lunge():
		return _enemy_ahead(ahead)
	var c := _dash_target.chest_point()
	return Vector2(c.x - position.x, c.z - position.z).length() <= DASH_TIP_REACH + CHEST_FRONT


## A click up to this long after a dodge ends still gives the dash attack (forgiving: a
## click at the very end of the dash).
const DASH_ATTACK_GRACE := 0.2


## The way a swing starting now lunges: a dash attack along its dodge (turned to its target
## when locked on: _lock_dash, _home_dash), never toward the mouse; other swings the aim.
func _dash_lunge_yaw(aim_yaw: float) -> float:
	if not _skinned.dash_attack_active():
		return aim_yaw
	if not _dash_locked:
		_dash_locked = true
		_lock_dash()
	return atan2(_dash_dir.x, _dash_dir.z)


## The dash attack's auto-lock (aim assist, the dash attack only, very forgiving: the
## user's calls): when the click comes in the dodge (or just after), it locks onto the
## enemy the sword can hit that lies closest to the way he dodged, within DASH_LOCK_CONE of
## it (seen from where the dodge started: the dodge is fast, and by the click he has already
## moved on) and DASH_LOCK_RANGE metres (from there or from him); failing that, the nearest within
## DASH_LOCK_NEAR metres of him, in any direction. Locked, he slides and turns to it
## (_home_dash), and the stab aims at its chest (WandererSkinned.dash_aim).
## (the dodge carries him about 2.4 m and the stab reaches 1.67 m more: 4 m is in reach)
const DASH_LOCK_RANGE := 4.5
const DASH_LOCK_NEAR := 2.0
const DASH_LOCK_CONE := deg_to_rad(120.0)


func _lock_dash() -> void:
	var best := DASH_LOCK_CONE
	var aim := Vector3.ZERO
	var best_enemy: Zombie = null
	for n in get_tree().get_nodes_in_group(&"enemies"):
		if not (n is Zombie and (n as Zombie).blocks_lunge()):
			continue
		var to := (n as Zombie).position - position
		to.y = 0.0
		var from_start := (n as Zombie).position - _dash_from
		from_start.y = 0.0
		# in range from where the dodge started, or from where he is now (an enemy running at him
		# closes in during the dodge)
		if minf(from_start.length(), to.length()) > DASH_LOCK_RANGE or to.length() < 0.001 or from_start.length() < 0.001:
			continue
		var off := _dash_dir0.angle_to(from_start)
		if off <= best:
			best = off
			aim = to.normalized()
			best_enemy = n as Zombie
	if aim == Vector3.ZERO:  # nothing in the cone: the nearest one close by, any way
		var nearest := DASH_LOCK_NEAR
		for n in get_tree().get_nodes_in_group(&"enemies"):
			if not (n is Zombie and (n as Zombie).blocks_lunge()):
				continue
			var to := (n as Zombie).position - position
			to.y = 0.0
			if to.length() <= nearest and to.length() > 0.001:
				nearest = to.length()
				aim = to.normalized()
				best_enemy = n as Zombie
	if aim != Vector3.ZERO:
		_dash_target = best_enemy  # (_home_dash then slides and turns him to it)


## Hitstop per sword attack, in frames (the whole game freezes this long when it hits):
## the more brutal the hit, the longer. The combo's swings 1, 2, 3, then the dash attack.
const HITSTOP_COMBO: Array[int] = [3, 3, 5]
const HITSTOP_DASH := 5


## Hitstun per sword attack, in seconds: how long a hit enemy stays in its reaction before
## it can act. Each combo swing's lasts until 0.05 s before the next swing's hit, at full
## combo speed (hits 0.45, 0.87 and 1.01 s apart, the third to the next combo's first), so
## a combo keeps him flinching but a pause lets him act. Then the dash attack's: its
## double-over plays at its own speed for exactly this long (struck, doubled over, just
## starting to rise), then he blends out (sped up to fit a stun, it looked uncanny).
const HITSTUN_COMBO: Array[float] = [0.40, 0.82, 0.96]
const HITSTUN_DASH := 0.55


## How long the playing sword attack's hit stuns an enemy (HITSTUN_*).
func sword_hitstun() -> float:
	var swing := sword_swing()
	return HITSTUN_DASH if swing < 0 else HITSTUN_COMBO[clampi(swing, 0, HITSTUN_COMBO.size() - 1)]


## The playing sword attack: the combo's swing 0, 1 or 2; -1 for the dash attack (or none).
func sword_swing() -> int:
	if _skinned.dash_swing():
		return -1
	return _skinned.swing_index()


## How many frames the playing sword attack's hit freezes the game (HITSTOP_*).
func sword_hitstop() -> int:
	if _skinned.dash_swing():
		return HITSTOP_DASH
	return HITSTOP_COMBO[clampi(_skinned.swing_index(), 0, HITSTOP_COMBO.size() - 1)]


## The sword special (key Q; the user's call: like Hades' special, spammable, lower damage, with a use): a wide
## crouched slash that sends a crescent of force out in front (SpecialWave). Every enemy within SPECIAL_REACH and
## SPECIAL_CONE of his facing takes Zombie.SPECIAL_DAMAGE and is staggered (his attack cut short; no knockback).
## No mana: only SPECIAL_COOLDOWN between, and not during a dodge.
const SPECIAL_REACH := 4.0
const SPECIAL_CONE := deg_to_rad(60.0)   # each side of his facing
const SPECIAL_COOLDOWN := 0.6
var _special_since := INF
const SPECIAL_DASH_REACH := 1.0   # m: an enemy this near his path as he dashes is cut (once a special)
var _special_cut: Dictionary[int, bool] = {}   # (the enemies its dash has cut, this special)


func request_special() -> void:
	if dodging() or _special_since < SPECIAL_COOLDOWN:
		return
	if _skinned.request_special():
		_special_since = 0.0
		_special_cut.clear()


## The special's dash: every enemy within SPECIAL_DASH_REACH of his path from `from` to here is cut (once a special),
## Zombie.SPECIAL_DASH_DAMAGE and a stagger.
func _special_dash_hits(from: Vector3) -> void:
	for n in get_tree().get_nodes_in_group(&"enemies"):
		if not n is Zombie:
			continue
		var z := n as Zombie
		var id := z.get_instance_id()
		if _special_cut.has(id):
			continue
		var p := Geometry3D.get_closest_point_to_segment(Vector3(z.position.x, 0, z.position.z),
				Vector3(from.x, 0, from.z), Vector3(position.x, 0, position.z))
		if p.distance_to(Vector3(z.position.x, 0, z.position.z)) <= SPECIAL_DASH_REACH:
			_special_cut[id] = true
			z.special_hit(from, Zombie.SPECIAL_DASH_DAMAGE)


## The special's strike: its wave goes out, and hits every enemy in its cone.
func _special_strike() -> void:
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	get_parent().add_child(SpecialWave.new(position + Vector3.UP * 1.0, yaw, SPECIAL_REACH))
	for n in get_tree().get_nodes_in_group(&"enemies"):
		if not n is Zombie:
			continue
		var z := n as Zombie
		var to := z.position - position
		to.y = 0.0
		if to.length() > SPECIAL_REACH or (to.length() > 0.3 and fwd.angle_to(to) > SPECIAL_CONE):
			continue
		z.special_hit(position)


## A sword hit lands (`swing`: the combo's 0, 1, 2; -1 the dash attack): its sound.
func play_hit(swing: int) -> void:
	var pitch := randf_range(1.0 - HIT_VARY, 1.0 + HIT_VARY)
	if swing == 2:
		pitch *= HIT_PITCH_FINISHER
	elif swing < 0:
		pitch *= HIT_PITCH_DASH
	_hit_sound.pitch_scale = pitch
	_hit_sound.play()


func request_swing() -> void:
	_skinned.request_slash()  # (a body without a sword ignores it)


## Takes `amount` from his health (not below 0); `from`: who struck him, if anyone (Seraph Form's barrier smites them).
func take_damage(amount: float, from: Node3D = null) -> void:
	if health <= 0.0:
		return
	if abilities != null:
		amount = abilities.absorb_damage(amount, from)
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		died.emit()


## Back to full health.
func heal_full() -> void:
	health = max_health


## True during a dodge.
func dodging() -> bool:
	return _dash_t > 0.0


## The pose values at the moment the throw starts (the throw animates from here).
func begin_throw() -> void:
	_throw_from = cast_pose.duplicate()


## A Frost Bolt swipe begins (see SWIPE_MID): from wherever the arm is, through the middle, to the side it is not on.
func begin_swipe() -> void:
	_swipe_from = cast_pose.duplicate()
	_swipe_across = not _swipe_across
	swipe_t = 0.0
	caster.throw_t = -1.0  # (a swipe cuts a throw's follow-through short)
	caster.boulder_t = -1.0


## Lightning Bolt's cast begins: the left fist jabs out (WandererSkinned.quick_cast); it ends any swipe or throw.
func begin_quick_cast() -> void:
	swipe_t = -1.0
	caster.throw_t = -1.0
	caster.boulder_t = -1.0
	_skinned.quick_cast()


func _tick_swipe(dt: float) -> void:
	swipe_t += dt
	var t := swipe_t
	var end := SWIPE_ACROSS if _swipe_across else SWIPE_OUT
	if t >= SWIPE_HOLD:
		swipe_t = -1.0  # (the arm eases down from the hold: _tick_fire_arm's spring)
		return
	for k in POSE_N:
		var v: float
		if t < SWIPE_END:
			# one sweep, quick then settling, from where it was through the middle to the side
			var u := U.ease_out_cubic(t / SWIPE_END)
			var a := _swipe_from[k]
			var b: float = end[k]
			var c := 2.0 * SWIPE_MID[k] - (a + b) / 2.0
			v = (1.0 - u) * (1.0 - u) * a + 2.0 * u * (1.0 - u) * c + u * u * b
		else:
			v = end[k]
		_cast_vel[k] = (v - cast_pose[k]) / dt if dt > 0.0 else 0.0
		cast_pose[k] = v


# =====================================================================
# Update
# =====================================================================

func _resolve_collisions(p: Vector3) -> Vector3:
	var bounds := walk_bounds.grow(-RADIUS)
	p.x = clampf(p.x, bounds.position.x, bounds.end.x)
	p.z = clampf(p.z, bounds.position.y, bounds.end.y)
	for b in obstacles:
		var cx := clampf(p.x, b.position.x, b.end.x)
		var cz := clampf(p.z, b.position.y, b.end.y)
		var dx := p.x - cx
		var dz := p.z - cz
		var d2 := dx * dx + dz * dz
		if d2 < RADIUS * RADIUS and d2 > 1e-8:
			var d := sqrt(d2)
			var push := (RADIUS - d) / d
			p.x += dx * push
			p.z += dz * push
	return stage.constrain_player(position, p) if stage != null else p


func tick(dt: float, time: float, aim_point: Vector3) -> void:
	mana = minf(max_mana, mana + MANA_REGEN * dt)
	_special_since += dt
	# camera-relative input
	var fwd := -camera.global_transform.basis.z
	fwd = Vector3(fwd.x, 0.0, fwd.z).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var ix := (1.0 if Input.is_action_pressed("move_right") else 0.0) - (1.0 if Input.is_action_pressed("move_left") else 0.0)
	var iz := (1.0 if Input.is_action_pressed("move_up") else 0.0) - (1.0 if Input.is_action_pressed("move_down") else 0.0)
	var move := right * ix + fwd * iz
	var has_input := move.length_squared() > 0.0
	if has_input:
		move = move.normalized()

	# aim direction (a heavy swing holds him on the way he lunges)
	var aim := Vector3(aim_point.x - position.x, 0.0, aim_point.z - position.z)
	var aim_yaw := atan2(aim.x, aim.z) if aim.length() > 0.05 else yaw
	if _skinned.heavy_holds_aim():
		yaw = U.angle_damp(yaw, _skinned.heavy_yaw, WandererSkinned.HEAVY_AIM_RATE, dt)
	elif aim.length() > 0.05:
		yaw = U.angle_damp(yaw, aim_yaw, 22.0, dt)

	# dodge
	_dash_since += dt
	_dash_buffer -= dt
	if _dash_buffer > 0.0 and _dash_t <= 0.0 and _dash_since >= DASH_COOLDOWN:
		_dash_buffer = 0.0
		_dash_since = 0.0
		_dash_dir = move if has_input else Vector3(sin(yaw), 0.0, cos(yaw))
		_dash_locked = false
		_dash_target = null
		_dash_from = position
		_dash_dir0 = _dash_dir
		_dash_t = DASH_TIME
		dash_started.emit()
		_ghost_timer = 0.0
		_squash = 0.3
		_dodge_sound.play()
		_skinned.cancel_stop()
		_skinned.dodge()  # (the combo starts over; a click during it gives the dash attack)
	_skinned.dodging = _dash_t > 0.0
	# the dodge and the grace after it, until this dodge's dash attack has started: a click
	# after that goes on into the combo, not into a second stab
	_skinned.dash_window = _dash_since < DASH_TIME + DASH_ATTACK_GRACE and not _dash_locked

	var max_speed := MOVE_SPEED * (CHARGE_MOVE_MUL if caster.charging else (Caster.ROCK_WALK if caster.rock_holding else 1.0))
	if _dash_t > 0.0:
		_dash_t -= dt
		if not _dash_locked and _skinned.dash_attack_active():
			_dash_locked = true
			_lock_dash()
		var k := maxf(0.0, _dash_t / DASH_TIME)
		vel = _dash_dir * (DASH_SPEED * (0.45 + 0.55 * k))
		_ghost_timer -= dt
		if _ghost_timer <= 0.0:
			_spawn_ghost()
			_ghost_timer = 0.035
		var dash_attack := _skinned.dash_attack_active()
		if dash_attack:
			# a click in the dodge: the stab plays, along the dodge, while the dodge carries him the rest of its way
			_skinned.heavy_tick(dt, atan2(_dash_dir.x, _dash_dir.z), vel, false)
			vel += _skinned.heavy_lunge_velocity  # (its lunge, on top of the dodge)
			if _dash_homing():
				vel = _home_dash(dt)  # locked on: he slides and turns to where the stab meets its chest
			elif _dash_blocked(_dash_dir):
				vel = Vector3.ZERO  # an enemy in reach: the stab roots him and hits in place
		if _dash_t <= 0.0:
			if dash_attack:
				_dash_carry = vel  # (eased off into the stab's own steps: DASH_CARRY_OUT)
				_dash_carry_t = 0.0
			if not _dash_homing():
				vel = _dash_dir * max_speed
	elif _skinned.heavy_tick(dt, _dash_lunge_yaw(aim_yaw), vel, has_input):
		vel = _skinned.heavy_velocity  # the heavy swing's lunge: its clip's own steps (move keys wait)
		if _dash_carry_t < DASH_CARRY_OUT:  # (the dash attack's dodge easing off)
			vel = _dash_carry.lerp(vel, smoothstep(0.0, DASH_CARRY_OUT, _dash_carry_t))
			_dash_carry_t += dt
		var ahead := Vector3(sin(yaw), 0.0, cos(yaw))
		if _dash_homing():
			vel = _home_dash(dt)  # locked on (also clicked just after the dodge): slide and turn to him
		elif not _skinned.special_swing() and (_dash_blocked(ahead) if _skinned.dash_swing() else _enemy_ahead(ahead)):  # (the special dashes through)
			vel = Vector3.ZERO  # an enemy in reach: the swing roots him and hits in place (as in Hades)
	elif _skinned.stop_tick(dt, self, has_input):
		vel = _skinned.stop_velocity  # the run-to-stop clip's own steps set the pace
	else:
		var target := move * max_speed
		var rate := MOVE_RESPONSE if has_input else MOVE_RESPONSE * 0.8
		vel.x = U.damp(vel.x, target.x, rate, dt)
		vel.z = U.damp(vel.z, target.z, rate, dt)

	var was := position
	position = _resolve_collisions(position + vel * dt)
	if _skinned.special_dashing():
		_special_dash_hits(was)

	# body motion: lean into velocity, squash (the clips bob on their own)
	var stop_w := maxf(_skinned.stop_blend(), _skinned.heavy_blend())
	var lean_k := 0.028 * (1.0 - stop_w)  # a run-to-stop clip (or the heavy swing) leans him itself ...
	var lean_rate := 10.0 + 20.0 * stop_w  # ... and plants a foot ahead of him: unlean quickly
	lean.rotation.x = U.damp(lean.rotation.x, vel.z * lean_k, lean_rate, dt)
	lean.rotation.z = U.damp(lean.rotation.z, -vel.x * lean_k, lean_rate, dt)
	_squash = U.damp(_squash, 0.0, 9.0, dt)
	lean.scale = Vector3(1.0 + _squash * 0.6, 1.0 - _squash, 1.0 + _squash * 0.6)
	facing.rotation.y = yaw

	_tick_fire_arm(dt, time)
	_skinned.dash_aim_on = _dash_target != null and is_instance_valid(_dash_target) and _skinned.dash_swing()
	if _skinned.dash_aim_on:
		_skinned.dash_aim = _dash_target.chest_point()
	_skinned.animate(dt, self)
	if _skinned.has_sword():
		_tick_blade_trail(dt)


# left arm + body: spring into the quarterback hold while charging, keyframed overhand throw on release
func _tick_fire_arm(dt: float, time: float) -> void:
	var open := caster.boulder_t >= 0.0 and caster.boulder_t < BOULDER_STAY
	palm = move_toward(palm, 1.0 if open else 0.0, dt / 0.12)
	if caster.boulder_t >= 0.0:
		_tick_boulder_arm(dt, time)
		return
	if swipe_t >= 0.0 and caster.throw_t < 0.0 and not caster.charging and not caster.rock_holding:
		_tick_swipe(dt)
		return
	swipe_t = -1.0
	if caster.throw_t >= 0.0:
		caster.throw_t += dt
		var t := caster.throw_t
		for k in POSE_N:
			var v: float
			if t < THROW_RELEASE:
				# accelerating whip from the hold, up over the shoulder (through OVER_L), to the release point
				var u := U.ease_in_quad(t / THROW_RELEASE)
				var a := _throw_from[k]
				var b := RELEASE_L[k]
				var c := 2.0 * OVER_L[k] - (a + b) / 2.0
				v = (1.0 - u) * (1.0 - u) * a + 2.0 * u * (1.0 - u) * c + u * u * b
			elif t < THROW_FOLLOW:
				v = lerpf(RELEASE_L[k], FOLLOW_L[k], U.ease_out_cubic((t - THROW_RELEASE) / (THROW_FOLLOW - THROW_RELEASE)))
			else:
				v = lerpf(FOLLOW_L[k], REST_L[k], U.ease_in_out_quad(minf(1.0, (t - THROW_FOLLOW) / (THROW_END - THROW_FOLLOW))))
			_cast_vel[k] = (v - cast_pose[k]) / dt if dt > 0.0 else 0.0  # so an interrupting charge picks up smoothly
			cast_pose[k] = v
		if t >= THROW_END:
			caster.throw_t = -1.0
			_cast_vel.fill(0.0)
	else:
		var c := caster.charge if caster.charging else 0.0  # pull a touch further back as the charge grows
		for k in POSE_N:
			var target: float = COCK_L[k] + PULL_L[k] * c if caster.charging else (COCK_L[k] if caster.rock_holding else REST_L[k])
			if k == P.PITCH:
				target += sin(time * 1.9) * 0.03
			_spring_pose(k, target, dt)


## The boulder's arm (see BOULDER_REACH): keyed on the time since the click, from wherever the arm was.
func _tick_boulder_arm(dt: float, time: float) -> void:
	if caster.boulder_t == 0.0:
		_boulder_from = cast_pose.duplicate()
	caster.boulder_t += dt
	var t := caster.boulder_t
	if t >= BOULDER_END:
		caster.boulder_t = -1.0
		_cast_vel.fill(0.0)
		return
	var shake := 0.0
	if t > BOULDER_REACHED and t < BOULDER_GATHER:
		shake = lerpf(BOULDER_SHAKE.x, BOULDER_SHAKE.y, U.ease_in_quad((t - BOULDER_REACHED) / (BOULDER_GATHER - BOULDER_REACHED)))
	for k in POSE_N:
		var v: float
		if t < BOULDER_REACHED:
			v = lerpf(_boulder_from[k], BOULDER_REACH[k], U.ease_in_out_quad(t / BOULDER_REACHED))
		elif t < BOULDER_LIFTED:
			v = lerpf(BOULDER_REACH[k], BOULDER_HOLD[k], U.ease_in_out_quad((t - BOULDER_REACHED) / (BOULDER_LIFTED - BOULDER_REACHED)))
		elif t < BOULDER_STRAIN:
			v = BOULDER_HOLD[k]
		elif t < BOULDER_GATHER:
			v = lerpf(BOULDER_HOLD[k], BOULDER_DRAW[k], U.ease_in_out_quad((t - BOULDER_STRAIN) / (BOULDER_GATHER - BOULDER_STRAIN)))
		elif t < Caster.ROCK_HOLD:
			v = lerpf(BOULDER_DRAW[k], BOULDER_PUSH[k], U.ease_in_quad((t - BOULDER_GATHER) / (Caster.ROCK_HOLD - BOULDER_GATHER)))
		elif t < BOULDER_STAY:
			v = BOULDER_PUSH[k]
		else:
			v = lerpf(BOULDER_PUSH[k], REST_L[k], U.ease_in_out_quad((t - BOULDER_STAY) / (BOULDER_END - BOULDER_STAY)))
		if k == P.PITCH:
			v += shake * sin(time * 47.0)
		elif k == P.YAW:
			v += shake * 0.7 * sin(time * 61.0 + 1.3)
		_cast_vel[k] = (v - cast_pose[k]) / dt if dt > 0.0 else 0.0  # (so whatever takes the arm next picks it up smoothly)
		cast_pose[k] = v


# critically damped spring: eases in and out, and keeps velocity when interrupted
func _spring_pose(k: int, target: float, dt: float) -> void:
	var w := POSE_SPRING
	var y0 := cast_pose[k] - target
	var j := _cast_vel[k] + w * y0
	var e := exp(-w * dt)
	cast_pose[k] = target + (y0 + j * dt) * e
	_cast_vel[k] = (_cast_vel[k] - w * j * dt) * e


# =====================================================================
# Sword trail
# =====================================================================

func _build_trail() -> void:
	_trail_mesh = ArrayMesh.new()
	_trail = MeshInstance3D.new()
	_trail.mesh = _trail_mesh
	var mat := ShaderMaterial.new()
	mat.shader = Mats.TRAIL
	mat.render_priority = Mats.ORDER_TRAIL
	_trail.material_override = mat
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.top_level = true
	_trail.visible = false
	_trail.extra_cull_margin = 16384.0
	add_child(_trail)


## The sword trail: the blade's place each frame (in the facing node's space, so
## it keeps its shape as he moves and turns), shown for BLADE_TRAIL_TIME as a ribbon through
## those places. It glows only where the tip moves fast and a swing has the arm.
func _tick_blade_trail(dt: float) -> void:
	var to_facing := facing.global_transform.affine_inverse()
	var world := _skinned.blade_points()
	var blade := PackedVector3Array([to_facing * world[0], to_facing * world[1]])
	var glow := 0.0
	if not _blade_hist.is_empty() and dt > 0.0:
		var speed := (blade[1] - _blade_hist[-1][1]).length() / dt
		var swinging := 1.0 if _skinned.cutting() else 0.0
		glow = smoothstep(BLADE_TRAIL_SPEED.x, BLADE_TRAIL_SPEED.y, speed) * swinging
	for i in _blade_age.size():
		_blade_age[i] += dt
	_blade_hist.append(blade)
	_blade_glow.append(glow)
	_blade_age.append(0.0)
	while _blade_age.size() > 2 and _blade_age[1] >= BLADE_TRAIL_TIME:
		_blade_hist.pop_front()
		_blade_glow.remove_at(0)
		_blade_age.remove_at(0)
	var lit := false
	for g in _blade_glow:
		lit = lit or g > 0.01
	if not lit or _blade_hist.size() < 2:
		_trail.visible = false
		return
	_trail.visible = true

	var verts := PackedVector3Array()
	var col_rg := PackedVector2Array()
	var col_b := PackedVector2Array()
	var n := _blade_hist.size()
	for j in n - 1:
		var steps := BLADE_TRAIL_SUB if j < n - 2 else BLADE_TRAIL_SUB + 1
		for k in steps:
			var t := float(k) / BLADE_TRAIL_SUB
			var fade := clampf(1.0 - lerpf(_blade_age[j], _blade_age[j + 1], t) / BLADE_TRAIL_TIME, 0.0, 1.0)
			var b := pow(fade, 1.6) * lerpf(_blade_glow[j], _blade_glow[j + 1], t)
			for e in 2:
				verts.append(_catmull(_blade_hist[maxi(j - 1, 0)][e], _blade_hist[j][e], _blade_hist[j + 1][e], _blade_hist[mini(j + 2, n - 1)][e], t))
			col_rg.append(Vector2(1.3 * b, 1.0 * b))
			col_b.append(Vector2(0.75 * b, 0.0))
			col_rg.append(Vector2(0.12 * b, 0.08 * b))
			col_b.append(Vector2(0.05 * b, 0.0))
	var index := PackedInt32Array()
	for a in range(0, verts.size() - 2, 2):
		index.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = col_rg
	arrays[Mesh.ARRAY_TEX_UV2] = col_b
	arrays[Mesh.ARRAY_INDEX] = index
	_trail_mesh.clear_surfaces()
	_trail_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_trail.global_transform = facing.global_transform


## A point on the Catmull-Rom curve through b and c (a and d: the points around them).
static func _catmull(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	var t2 := t * t
	return 0.5 * ((2.0 * b) + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t2 + (3.0 * b - a - 3.0 * c + d) * t2 * t)


# =====================================================================
# Dash afterimages
# =====================================================================

## The afterimages: copies of his skeleton and mesh, frozen in the pose of the moment they are spawned.
func _build_ghosts() -> void:
	for _i in 8:
		var g := Ghost.new()
		g.material = Mats.additive(GHOST_COLOR, 0.0)
		g.skeleton = _skinned.make_ghost(g.material)
		g.root = Node3D.new()
		g.root.add_child(g.skeleton)
		g.root.top_level = true
		g.root.visible = false
		add_child(g.root)
		_ghosts.append(g)


func _spawn_ghost() -> void:
	var g := _ghosts[_ghost_cursor]
	_ghost_cursor = (_ghost_cursor + 1) % _ghosts.size()
	_skinned.pose_ghost(g.skeleton, g.root)
	g.material.set_shader_parameter("color", abilities.ghost_color() if abilities != null else GHOST_COLOR)
	g.root.visible = true
	g.active = true
	g.age = 0.0


func tick_ghosts(dt: float) -> void:
	for g in _ghosts:
		if not g.active:
			continue
		g.age += dt
		var k := g.age / GHOST_LIFE
		g.material.set_shader_parameter("opacity", 0.32 * (1.0 - k) * (1.0 - k))
		if k >= 1.0:
			g.active = false
			g.root.visible = false
