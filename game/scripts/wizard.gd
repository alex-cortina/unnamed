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
## The dodge's sound (the user's Firefly "prolonged whoosh", audio/dodge-fwoosh.wav): a soft fwoosh, at its own
## speed, starting as the dodge does (trimmed so its loudest moment comes mid-dash, its tail trailing after it).
const DODGE_SOUND := preload("res://assets/audio/dodge/fwoosh.ogg")
const DODGE_DB := -24.0
## A sword hit's sound (the user's "sword blade slicing flesh", audio/sword-slicing-flesh.mp3, trimmed to start on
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
# (the charge's lean and roll: he stands upright, leaning a little forward into it, not tipped back and to the side;
# the user's call, 2026-10-16: "he leans back a little, and it looks kind of strange": measured 5.7 deg back and 2.3
# deg to the side at full charge, from lean -0.08 - 0.05 and roll -0.04 - 0.02)
const COCK_L: Array[float] = [2.0, -1.5, -1.5, 0.3, 0.04, 0.0, 1.0]     # quarterback hold
const PULL_L: Array[float] = [0.3, 0.05, -0.1, 0.12, 0.0, 0.0, 0.0]    # added at full charge
# The throw is a push from the palm (the user's call, 2026-10-17: the overhand toss "jerks his arm forward ... jarring
# and out of place"; they picked the push): from the hold beside his head, the open hand drives straight ahead at
# shoulder height (the flame leaves it on the way, at THROW_RELEASE: the spell's timing as before), slows to a stop at
# PUSH_TIME and sinks back to his side.
# It ends at the user's pose (2026-10-17, the pose tool: the elbow bent, the open hand up before his chest; "that should
# be the end of the fireball throw, and then after this frame, he should bring his arm back down"): PUSH_L's arm and
# their turns on it, in fireball_throw.json's key at PUSH_TIME. From there it sinks straight back to his side.
const PUSH_L: Array[float] = [0.2, -1.45, -0.4, -0.1, 0.08, 0.0, 0.5]       # arm ahead: let go
const THROW_RELEASE := 0.11  # seconds after the button comes up
const PUSH_TIME := 0.24      # the push's arm reaches PUSH_L
const THROW_FOLLOW := PUSH_TIME  # the arm starts down
const THROW_END := 0.62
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

var lean: Node3D       # velocity lean, squash
var facing: Node3D     # aim yaw
var left_hand: Node3D  # where the flame sits (the body moves it to his left wrist)

var _skinned: WandererSkinned  # the body (the wanderer)
var _squash := 0.0
var _cast_vel := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0])
var _throw_from := PackedFloat32Array(REST_L)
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
	if grabbed():
		return
	_dash_buffer = DASH_BUFFER


## The Shackled's chain (Shackled): while grab_to is set, he is pulled straight to it at grab_speed, and the move
## keys, the dodge and his attacks wait (main.gd too). Vector3.INF: free.
var grab_to := Vector3.INF
var grab_speed := 0.0


func grab(to: Vector3, speed: float) -> void:
	grab_to = Vector3(to.x, 0.0, to.z)
	grab_speed = speed
	_dash_t = 0.0
	_dash_buffer = 0.0


func release() -> void:
	grab_to = Vector3.INF
	vel = Vector3.ZERO  # (he lands where the pull dropped him: no slide on)


func grabbed() -> bool:
	return grab_to != Vector3.INF


## Where the pull takes him this frame: straight at grab_to, landing on it.
func _grab_velocity(dt: float) -> Vector3:
	var to := Vector3(grab_to.x - position.x, 0.0, grab_to.z - position.z)
	if dt <= 0.0:
		return Vector3.ZERO
	if to.length() <= grab_speed * dt:
		return to / dt
	return to.normalized() * grab_speed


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
		var reach := LUNGE_STOP
		if n is Shackled:
			reach += Shackled.BULK
		elif not (n is Zombie and (n as Zombie).blocks_lunge()):
			continue
		var to := (n as Node3D).position - position
		to.y = 0.0
		var d := to.length()
		if d <= reach and (d < 0.001 or ahead.angle_to(to) <= LUNGE_STOP_CONE):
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
## SPECIAL_CONE of his facing takes Enemy.SPECIAL_DAMAGE and is staggered (his attack cut short; no knockback).
## No mana: only SPECIAL_COOLDOWN between, and not during a dodge.
const SPECIAL_REACH := 4.0
const SPECIAL_CONE := deg_to_rad(60.0)   # each side of his facing
const SPECIAL_COOLDOWN := 0.6
var _special_since := INF
const SPECIAL_DASH_REACH := 1.0   # m: an enemy this near his path as he dashes is cut (once a special)
var _special_cut: Dictionary[int, bool] = {}   # (the enemies its dash has cut, this special)


func request_special() -> void:
	if dodging() or grabbed() or _special_since < SPECIAL_COOLDOWN:
		return
	if _skinned.request_special():
		_special_since = 0.0
		_special_cut.clear()


## The special's dash: every enemy within SPECIAL_DASH_REACH of his path from `from` to here is cut (once a special),
## Enemy.SPECIAL_DASH_DAMAGE and a stagger.
func _special_dash_hits(from: Vector3) -> void:
	for n in get_tree().get_nodes_in_group(&"enemies"):
		if not n is Enemy:
			continue
		var z := n as Enemy
		var id := z.get_instance_id()
		if _special_cut.has(id):
			continue
		var p := Geometry3D.get_closest_point_to_segment(Vector3(z.position.x, 0, z.position.z),
				Vector3(from.x, 0, from.z), Vector3(position.x, 0, position.z))
		if p.distance_to(Vector3(z.position.x, 0, z.position.z)) <= SPECIAL_DASH_REACH:
			_special_cut[id] = true
			z.special_hit(from, Enemy.SPECIAL_DASH_DAMAGE)


## The special's strike: its wave goes out, and hits every enemy in its cone.
func _special_strike() -> void:
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	get_parent().add_child(SpecialWave.new(position + Vector3.UP * 1.0, yaw, SPECIAL_REACH))
	for n in get_tree().get_nodes_in_group(&"enemies"):
		if not n is Enemy:
			continue
		var z := n as Enemy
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
	if grabbed():
		return
	if abilities != null and abilities.sword_away():  # (Lightning Rod: no sword in his hand: the click calls it back)
		abilities.recall_sword()
		return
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
## The left palm as drawn (WandererSkinned.left_palm: [its middle, the way it faces]), and the skeleton whose update
## draws it.
func left_palm() -> PackedVector3Array:
	return _skinned.left_palm() if _skinned != null else PackedVector3Array()


func body_skeleton() -> Skeleton3D:
	return _skinned.rig.skeleton if _skinned != null else null


func begin_throw() -> void:
	_throw_from = cast_pose.duplicate()


## A cast begins (WandererSkinned.cast; `kind`: one of ModelH.casts: Lightning Bolt's jab, the boulder's, Maelstrom's,
## Cold Bolt's toss); it ends any throw.
func begin_cast(kind: StringName) -> void:
	caster.throw_t = -1.0
	_skinned.cast(kind)


## Where he would end up walking straight to `p` from here (in the walls and off the blocks): ground he can reach.
func reachable(p: Vector3) -> Vector3:
	return _resolve_collisions(p)


## What he is doing, in a few words (the pose tool's label for the frame it froze him in).
func pose_note() -> String:
	if _skinned.casting():
		return "%s cast at %.2f s" % [_skinned.cast_kind, _skinned._cast_t]
	if _skinned.swinging():
		return "sword swing %d" % _skinned.swing_index()
	if dodging():
		return "dodge"
	var speed := Vector2(vel.x, vel.z).length()
	return "standing" if speed < 0.3 else "moving %.1f m/s" % speed


## World: between his palms (Cold Bolt's push: the bolt gathers and leaves there).
func palms() -> Vector3:
	return _skinned.palms


## The sword leaves his hand now, if it is out (Lightning Rod's throw): it vanishes as it does after a fight.
func put_sword_away() -> void:
	_skinned.put_sword_away()


## The sword appears in his hand (Lightning Rod: he picked it up).
func draw_sword() -> void:
	_skinned.draw_sword()


## Where the sword sits in his hand, in the world (even while it is away): Lightning Rod's recall flies it there.
func sword_hand() -> Transform3D:
	return _skinned.blade_world() if _skinned.has_sword() else Transform3D(Basis(), position + Vector3.UP * 1.1)


## The sword's size in the world (its hand's scale), for a sword out of his hand to match it.
func sword_scale() -> Vector3:
	return _skinned.blade_world().basis.get_scale() if _skinned.has_sword() else Vector3.ONE


## True while he swings the sword: no spell starts then (the user's call: a spell click during a swing is ignored).
func sword_busy() -> bool:
	return _skinned.swinging()


## The cast stops where it is and the arm eases back (a dodge cut the boulder throw short).
func cancel_cast() -> void:
	_skinned.cancel_cast()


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
	if _dash_buffer > 0.0 and _dash_t <= 0.0 and _dash_since >= DASH_COOLDOWN and not grabbed():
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
	if abilities != null and abilities.rooted():
		max_speed = MOVE_SPEED * Maelstrom.CAST_WALK  # (a special spell's cast: he walks very slowly; the user's call)
	if grabbed():
		vel = _grab_velocity(dt)  # the chain has him: nothing else moves him
	elif _dash_t > 0.0:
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


# left arm + body: spring into the hold while charging, the palm's push on release
func _tick_fire_arm(dt: float, time: float) -> void:
	if caster.throw_t >= 0.0:
		caster.throw_t += dt
		var t := caster.throw_t
		for k in POSE_N:
			var v: float
			if t < PUSH_TIME:
				v = lerpf(_throw_from[k], PUSH_L[k], U.ease_in_out_quad(t / PUSH_TIME))  # the push, eased in and out
			else:
				v = lerpf(PUSH_L[k], REST_L[k], U.ease_in_out_quad(minf(1.0, (t - THROW_FOLLOW) / (THROW_END - THROW_FOLLOW))))
			_cast_vel[k] = (v - cast_pose[k]) / dt if dt > 0.0 else 0.0  # so an interrupting charge picks up smoothly
			cast_pose[k] = v
		if t >= THROW_END:
			caster.throw_t = -1.0
			_cast_vel.fill(0.0)
	else:
		var c := caster.charge if caster.charging else 0.0  # the body pulls a touch further back as the charge grows
		for k in POSE_N:
			# (the arm does not: it stays in the user's relaxed hold the whole charge, the hand up beside his head; the
			# user's call, 2026-10-17: "stay in my pose for the whole charge". Their pose rides on this full-charge arm
			# in the move file fireball_charge.json, and the throw starts from it: fireball_throw.json)
			var pull := 1.0 if k <= P.ELBOW else c
			var target: float = COCK_L[k] + PULL_L[k] * pull if caster.charging else REST_L[k]
			if k == P.PITCH:
				target += sin(time * 1.9) * 0.03
			_spring_pose(k, target, dt)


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
