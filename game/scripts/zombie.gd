class_name Zombie
extends Node3D
## The zombie: the Bloomrot (models/bloomrot), a Meshy model rigged by Mixamo, with the old flower
## zombie's clips (models/zombie) moved onto him by models/bloomrot/scripts/clips.py. He crawls after
## `target` for CRAWL_TIME, stands up, then runs at it (Mixamo "Zombie Running"). Within
## ATTACK_RANGE he attacks (Mixamo "Zombie Attack"), running on through it (see ATTACK_STOP); the swipe throws him
## down, and he gets up and runs at the target again (see SWIPE_END). The player's sword makes him
## flinch once he is on his feet (Mixamo's two "Zombie Reaction Hit": `hit`, a head snap,
## `hit_light`, the same muted, and `hit_2`, a double-over; see _start_hit). Hits do not
## move him (no knockback); on the ground (crawling, standing up) he ignores it for now. Hits take his health; at 0
## he bursts into his bones (see MAX_HEALTH). Key 1 puts a new one in
## front of the player (see main.gd). He faces +Z, like the wanderer.

signal died

enum State { CRAWL, STAND, RUN, ATTACK, HIT, FALL, SPAWN }

const SCENE := preload("res://assets/characters/bloomrot/bloomrot_clips.glb")
const SPAWN_DIST := 3.0  # meters in front of the player
const BLEND := 0.14  # seconds: every clip change blends in over this fixed time
const STOP_DIST := 1.0  # the crawl stops (and holds still) this close to the target

## The crawl's own speed: 2.43 m per 5.13 s loop (clips.py prints it as STRIDE).
## Moving at a clip's own speed keeps his hands and feet from sliding.
const CRAWL_SPEED := 0.4732
const CRAWL_TURN := deg_to_rad(90.0)  # per second
const CRAWL_TIME := 2.0  # seconds of crawl before he stands (clips.py CRAWL_TIME)

## The stand-up plays this much faster than Mixamo's (2.35 s long there).
const STAND_PLAYBACK := 1.5

## The run's own speed: 3.13 m per 0.73 s loop (STRIDE in clips.py).
const RUN_CLIP_SPEED := 4.2747
## ... but he runs a little faster than the player (the user's call): RUN_FASTER times his speed, the run clip sped up
## to match (RUN_PLAYBACK), so his feet still keep to the ground.
const RUN_FASTER := 1.1
const RUN_SPEED := Wizard.MOVE_SPEED * RUN_FASTER
const RUN_PLAYBACK := RUN_SPEED / RUN_CLIP_SPEED
const RUN_TURN := deg_to_rad(180.0)  # per second

## The attack: 2.38 s, the swipe's hit at about 0.92 s (ATTACK in clips.py). He starts it
## this close to the target, and turns toward it only in the wind-up's first
## ATTACK_TRACK seconds; after that he is committed.
const ATTACK_RANGE := 2.2
const ATTACK_TRACK := 0.5
## He keeps running through his attack (the user's call): until the swipe's hit he runs on toward the target (his
## wind-up's ATTACK_TRACK s turning to it, then committed), slowing to stop once ATTACK_STOP m from him; after the
## hit he turns and runs after him again. His legs run (the run clip, laid over the attack's: RUN_LEGS) as fast as he moves; his
## upper body swipes.
const ATTACK_STOP := 1.35  # (he slows to a stop about 0.5 m nearer)
const RUN_LEGS: Array[String] = ["Hips", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg",
	"RightFoot", "RightToeBase"]
const ATTACK_TURN := deg_to_rad(180.0)  # per second
## The swipe hurts the player at its hit (SWIPE_AT s into the attack), once, if he is then within SWIPE_REACH m and
## SWIPE_CONE of the way the zombie faces: SWIPE_DAMAGE (the user's call: 33, three hits and a bit to kill).
const SWIPE_AT := 0.92
const SWIPE_REACH := 1.5
const SWIPE_CONE := deg_to_rad(70.0)
const SWIPE_DAMAGE := 33.0
## The swipe throws him down (the user's call): once its follow-through ends (SWIPE_END s in), he falls over FALL_TIME s
## (`fall`: Mixamo's "Fall Flat", its fall only, played to fit FALL_TIME, blending in over BLEND; the user's ask,
## 2026-10-09), sliding on with his momentum (slowing FALL_SLOW m/s each second), then lies FALL_LIE s, easing over it
## into the stand-up's first pose (the fall ends far from it: a BLEND-long change would jump), then stands up and runs
## again. While down his hits are ignored, as on the ground before he first stands.
const SWIPE_END := 1.1
const FALL_TIME := 0.4
const FALL_LIE := 0.35
const FALL_SLOW := 8.0
## His arms come into the fall slower than the rest of him: over FALL_ARM_BLEND s (eased), from where the swipe would
## have taken them, not BLEND's 0.14 s (the user's ask, 2026-10-09: "his arms kind of snap into the falling animation
## from his swipe"; measured: the fall starts with his arms flung up, far from the swipe's end, so in BLEND they turned
## up to 249 degrees a frame, summed over FALL_ARMS, against the swipe's own 45-56).
const FALL_ARM_BLEND := 0.3
const FALL_ARMS: Array[String] = ["LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "RightShoulder", "RightArm",
	"RightForeArm", "RightHand"]

## Several of them do not bunch into one (the user's call): no two stand nearer than BODY_GAP m (they push each other
## apart), and running at the target each makes for his own place round it (RING m out), their places shared out
## round it (see _surround_goal), so they come at it from all sides.
const BODY_GAP := 0.9
const RING := 1.4
## ... getting there he goes round the target, not through: toward a point at most CIRCLE_STEP further round, a
## little further out; he swipes only once he is within ON_SPOT of the way to his place.
const CIRCLE_STEP := deg_to_rad(55.0)
const ON_SPOT := deg_to_rad(30.0)

## His body, for sword hits: a capsule from his hips to his head, and one from his hips
## down to the ground (his legs), both from this frame's pose. Generous (his arms and
## chest reach out in front of that line): at 0.3 m, swings that went through his arms
## missed.
const BODY_RADIUS := 0.5
const LEGS_RADIUS := 0.3
## A hit jumps straight to its reaction's "struck" pose (the snap's fastest frame, IMPACT in
## clips.py), with no blend in: he is already struck while the hitstop holds the game
## still. (The one exception to "every move blends in": the snap is the point of a hit.)
const HIT_IMPACT := 0.367
## The head snap (swing 1's, with a short hitstun) ends here, not at its clip's end: by
## then he has mostly recovered (about 70%), and the rest is a slow settle that the blend
## into his next move covers. Less to play in the hitstun, so it plays slower (about
## 2.1 times, not 3.8).
const HIT_END := 1.1
const HIT_LIGHT_IMPACT := 0.367
const HIT_2_IMPACT := 0.333

## A sword hit freezes the whole game ("hitstop", so the hit feels heavy) for as many
## frames as the attack asks (Wizard.sword_hitstop). Counted in frames, not seconds, so
## every hit of one kind freezes exactly as long. Hits during a freeze do not add to it.

## His health (the user's call: 100), and what each hit takes from it (the user's calls: the combo's swings 33, 25
## and 50, the dash attack 40; a boulder 100). At 0 he dies: he bursts into his bones (BoneBurst).
const MAX_HEALTH := 100.0
const SWING_DAMAGE: Array[float] = [33.0, 25.0, 50.0]
const DASH_DAMAGE := 40.0
const ROCK_DAMAGE := 100.0

## A rock (Rocks, the player's right click) makes him flinch as a sword hit does: this many frames of hitstop,
## this hitstun (seconds), the muted head snap (`hit_light`), sped to end with it.
const ROCK_HITSTOP := 3
const ROCK_HITSTUN := 0.4
## The sword special (Wizard.special): its dash through him (SPECIAL_DASH_DAMAGE, the user's call), its wave
## (SPECIAL_DAMAGE): each with a short hitstop and a stagger (his attack cut short).
const SPECIAL_DASH_DAMAGE := 35.0
const SPECIAL_DAMAGE := 15.0
const SPECIAL_HITSTOP := 2
const SPECIAL_HITSTUN := 0.45

## The blade moves far in one frame at a swing's peak: test it at this many places between
## last frame's and this frame's, so it cannot pass through him unseen.
const BLADE_STEPS := 4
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
var _spawn_left := 0.0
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
var _meshes: Array[MeshInstance3D] = []
var _smite_left := 0.0      # s until the smite's sword falls on him (0: none)
var _smite_damage := 0.0
var _smite: Node3D          # the smite's sword (_smite_sword), made the first time

var _skeleton: Skeleton3D
var _hips_bone := -1
var _head_bone := -1
var _chest_bone := -1
var _blade_last := PackedVector3Array()  # the blade last frame, while it cuts
var _cut_hit := false  # this cut has hit him already (one hit per cut)
var health := MAX_HEALTH
var _swiped := false  # this attack's swipe has come (it hits once)
var _fall_t := 0.0     # seconds since he began to fall
var _fall_lying := false  # he is down: easing into the stand-up's first pose
var _fall_from := 0.0     # the attack clip's time he began to fall at
var _fall_arms: Array[Vector2i] = []  # FALL_ARMS: bone, and its rotation track in the attack clip (-1: none)
var _on_spot := true   # he is round the target where his place is (see _surround_goal): he may swipe
var _stun_left := 0.0  # seconds of hitstun left (Wizard.sword_hitstun), while in HIT
static var _stop_until := -1  # the process frame the hitstop ends on, or -1: none

var _anim: AnimationPlayer
var _run_clip: Animation
var _legs: Array[Vector3i] = []  # RUN_LEGS: bone, and its rotation and position tracks in the run clip (-1: none)
var _run_t := 0.0     # the run clip's time the legs are at, in the attack
var _attack_speed := 0.0  # metres per second he moves in the attack
var _state := State.CRAWL
var _crawl_left := CRAWL_TIME
## Root motion (stand_up): the clip's rig position track, which this script
## follows instead of the rig (so he really moves, and his feet stay planted).
var _root_tracks := {}  # clip name -> its root track
var _root_clip: Animation  # the playing clip whose root motion moves him, or null
var _root_track := -1
var _root_from := Vector3.ZERO  # where he was when it started
var _root_basis := Basis.IDENTITY


func _init() -> void:
	name = "Zombie"
	add_to_group(&"enemies")
	var body := SCENE.instantiate() as Node3D
	add_child(body)
	for n in body.find_children("*", "MeshInstance3D", true, false):
		WandererSkinned.setup_mesh(n as MeshInstance3D)
		_meshes.append(n as MeshInstance3D)
	_anim =body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_hips_bone = _find_bone("Hips")
	_head_bone = _find_bone("Head")
	_chest_bone = _find_bone("Spine2")
	_anim.get_animation("crawl").loop_mode = Animation.LOOP_LINEAR
	_anim.get_animation("run").loop_mode = Animation.LOOP_LINEAR
	for clip: String in ["stand_up"]:
		var a := _anim.get_animation(clip)
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D and a.track_get_path(t).get_subname_count() == 0:
				_root_tracks[clip] = t
				a.track_set_enabled(t, false)
	_anim.animation_finished.connect(_on_clip_done)
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL  # (advanced in _process, then
	# the legs laid over it)
	_run_clip = _anim.get_animation("run")
	for bone_name in RUN_LEGS:
		var b := _find_bone(bone_name)
		if b < 0:
			continue
		var rot := -1
		var pos := -1
		for t in _run_clip.get_track_count():
			if _run_clip.track_get_path(t).get_concatenated_subnames() != _skeleton.get_bone_name(b):
				continue
			if _run_clip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				rot = t
			elif _run_clip.track_get_type(t) == Animation.TYPE_POSITION_3D:
				pos = t
		_legs.append(Vector3i(b, rot, pos))
	var attack_clip := _anim.get_animation("attack")
	for bone_name in FALL_ARMS:
		var b := _find_bone(bone_name)
		if b < 0:
			continue
		var rot := -1
		for t in attack_clip.get_track_count():
			if attack_clip.track_get_path(t).get_concatenated_subnames() == _skeleton.get_bone_name(b) 					and attack_clip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				rot = t
		_fall_arms.append(Vector2i(b, rot))
	_anim.play("crawl")


func _ready() -> void:
	BoneBurst.warmup(_skeleton)


## Stands him SPAWN_DIST in front of `from`, toward `toward` (the aim), facing back at `from`.
func place(from: Vector3, toward: Vector3) -> void:
	var dir := Vector3(toward.x - from.x, 0.0, toward.z - from.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3.BACK
	position = Vector3(from.x, 0.0, from.z) + dir.normalized() * SPAWN_DIST
	rotation.y = atan2(from.x - position.x, from.z - position.z)


## The skeleton's bone for a Mixamo bone name (the importer may have changed the ":").
func _find_bone(mixamo: String) -> int:
	for prefix: String in ["mixamorig:", "mixamorig_"]:
		var i := _skeleton.find_bone(prefix + mixamo)
		if i >= 0:
			return i
	push_error("zombie: no bone %s" % mixamo)
	return -1


func _process(dt: float) -> void:
	if _dead or (target is Wizard and (target as Wizard).health <= 0.0):
		return
	if _state == State.SPAWN:
		_anim.advance(minf(dt, _spawn_left))
		_spawn_left = maxf(0.0, _spawn_left - dt)
		if _spawn_left <= 0.0:
			_act()
		return
	if not _tick_elements(dt):
		return
	if chill_left > 0.0:
		dt *= 0.55
	var previous := position
	_anim.advance(dt)
	if _state == State.ATTACK:
		_run_legs(dt)
	_check_sword()
	match _state:
		State.CRAWL:
			_crawl_left -= dt
			if _crawl_left <= 0.0:
				_start_stand()
			else:
				_chase(dt, CRAWL_SPEED, CRAWL_TURN, 1.0)
		State.STAND:
			_follow_root(_anim.current_animation_position)
		State.RUN:
			if _distance() <= ATTACK_RANGE and _on_spot:
				_start_attack()
			else:
				_chase(dt, RUN_SPEED, RUN_TURN, RUN_PLAYBACK)
		State.ATTACK:
			var at := _anim.current_animation_position
			if at < ATTACK_TRACK:
				_turn_to_target(dt, ATTACK_TURN)
			elif at >= SWIPE_AT:
				_turn_to_target(dt, RUN_TURN)
			var want := RUN_SPEED if _distance() > ATTACK_STOP else 0.0
			_attack_speed = move_toward(_attack_speed, want, dt * RUN_SPEED * 6.0)
			position += Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * _attack_speed * dt
			if not _swiped and at >= SWIPE_AT:
				_swiped = true
				_swipe()
			if at >= SWIPE_END:
				_start_fall()
		State.FALL:
			_fall_t += dt
			if _fall_t < FALL_ARM_BLEND:
				_arms_into_fall()
			_attack_speed = maxf(0.0, _attack_speed - FALL_SLOW * dt)
			position += Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * _attack_speed * dt
			if not _fall_lying and _fall_t >= FALL_TIME:
				_fall_lying = true
				_play("stand_up", 0.0, FALL_LIE)  # (its first pose, held: he eases into it while he lies)
			if _fall_t >= FALL_TIME + FALL_LIE:
				_start_stand()
		State.HIT:
			_stun_left -= dt  # (frozen by the hitstop: it counts from the end of the freeze)
			if _stun_left <= 0.0:
				_act()
	_keep_apart()
	if arena != null:
		var resolved := arena.constrain_enemy(previous, position)
		_root_from += resolved - position
		position = resolved


## The encounter uses the existing rise animation, fitted to exactly two seconds.
func begin_spawn(duration: float) -> void:
	_state = State.SPAWN
	_spawn_left = duration
	_anim.speed_scale = 1.0
	_play("stand_up", _anim.get_animation("stand_up").length / duration, 0.0)
	_root_clip = null
	_anim.advance(0.0)


## How far the target is along the ground (far away when there is none).
func _distance() -> float:
	if target == null:
		return INF
	return Vector2(target.position.x - position.x, target.position.z - position.z).length()


func _turn_to_target(dt: float, turn_rate: float) -> void:
	if target == null:
		return
	_turn_to(target.position, dt, turn_rate)


## Turns toward `point` (at most turn_rate a second).
func _turn_to(point: Vector3, dt: float, turn_rate: float) -> void:
	var to := Vector3(point.x - position.x, 0.0, point.z - position.z)
	if to.length_squared() < 1e-6:
		return
	var turn := wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI)
	rotation.y = wrapf(rotation.y + clampf(turn, -turn_rate * dt, turn_rate * dt), -PI, PI)


## Where he makes for, running at the target (see RING): his place round it. The zombies after this target share
## the circle round it out evenly (one place each, TAU / how many apart); their places turn with the one nearest
## the target (he keeps his own way in), and each of the rest takes the free place nearest the way he is round it
## now, in turn, nearest the target first. Going round to it: see CIRCLE_STEP. Alone, he runs straight at it.
func _surround_goal() -> Vector3:
	var at := target.position
	if arena != null:
		var waypoint := arena.enemy_goal(position, at)
		if not waypoint.is_equal_approx(at):
			_on_spot = false
			return waypoint
	var pack: Array[Zombie] = []
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if e is Zombie and (e as Zombie).target == target:
			pack.append(e as Zombie)
	if pack.size() < 2:
		_on_spot = true
		return at
	pack.sort_custom(func(p: Zombie, q: Zombie) -> bool:
		return p.position.distance_squared_to(at) < q.position.distance_squared_to(at))
	var way := func(z: Zombie) -> float: return atan2(z.position.z - at.z, z.position.x - at.x)
	var base: float = way.call(pack[0])
	var step := TAU / pack.size()
	var free: Array[float] = []
	for k in pack.size():
		free.append(base + k * step)
	var mine := base
	for z in pack:
		var a: float = way.call(z)
		var best := 0
		for k in free.size():
			if absf(wrapf(free[k] - a, -PI, PI)) < absf(wrapf(free[best] - a, -PI, PI)):
				best = k
		if z == self:
			mine = free[best]
			break
		free.remove_at(best)
	var now: float = way.call(self)
	var off := wrapf(mine - now, -PI, PI)
	_on_spot = absf(off) <= ON_SPOT
	if absf(off) <= CIRCLE_STEP:
		return at + Vector3(cos(mine), 0.0, sin(mine)) * RING
	# (round, not through: a step round, at least as far out as the ring and a little)
	var r := maxf(Vector2(position.x - at.x, position.z - at.z).length(), RING + 0.8)
	var step_to := now + signf(off) * CIRCLE_STEP
	return at + Vector3(cos(step_to), 0.0, sin(step_to)) * r


## Keeps him BODY_GAP from every other zombie: each pushes away half of how much they overlap (the other the rest).
## Moved by root motion (standing up), its start moves with him.
func _keep_apart() -> void:
	var shift := Vector3.ZERO
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if e == self or not e is Zombie:
			continue
		var d := Vector3(position.x - (e as Zombie).position.x, 0.0, position.z - (e as Zombie).position.z)
		var dist := d.length()
		if dist >= BODY_GAP:
			continue
		var away := d / dist if dist > 1e-4 else Vector3(cos(get_instance_id() * 0.37), 0.0, sin(get_instance_id() * 0.37))
		shift += away * (BODY_GAP - dist) * 0.5
	if shift == Vector3.ZERO:
		return
	position += shift
	_root_from += shift


## Turns toward the target and moves forward; holds still once close.
func _chase(dt: float, speed: float, turn_rate: float, playback: float) -> void:
	if target == null:
		return
	if _distance() <= STOP_DIST:
		_anim.speed_scale = 0.0
		return
	_anim.speed_scale = playback
	_turn_to(_surround_goal(), dt, turn_rate)
	position += Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * speed * dt


## Down he goes (see SWIPE_END): the fall clip, fitted to FALL_TIME.
func _start_fall() -> void:
	_state = State.FALL
	_fall_t = 0.0
	_fall_lying = false
	_fall_from = _anim.current_animation_position
	_anim.speed_scale = 1.0
	_play("fall", _anim.get_animation("fall").length / FALL_TIME)


## His arms, early in the fall: from where the swipe would have them now, eased into the fall's (FALL_ARM_BLEND).
func _arms_into_fall() -> void:
	var attack_clip := _anim.get_animation("attack")
	var w := smoothstep(0.0, FALL_ARM_BLEND, _fall_t)
	var at := minf(_fall_from + _fall_t, attack_clip.length)
	for arm in _fall_arms:
		if arm.y < 0:
			continue
		var swipe := attack_clip.rotation_track_interpolate(arm.y, at)
		_skeleton.set_bone_pose_rotation(arm.x, swipe.slerp(_skeleton.get_bone_pose_rotation(arm.x), w))


func _start_stand() -> void:
	_state = State.STAND
	_anim.speed_scale = 1.0
	_play("stand_up", STAND_PLAYBACK)


## Plays a clip (blending in over `blend` s); a clip with root motion moves him from here,
## as he faces now.
func _play(clip: String, speed := 1.0, blend := BLEND) -> void:
	_root_clip = null
	if _root_tracks.has(clip):
		_root_clip = _anim.get_animation(clip)
		_root_track = _root_tracks[clip]
		_root_from = position
		_root_basis = Basis(Vector3.UP, rotation.y)
	_anim.play(clip, blend, speed)


## Moves him by the playing clip's root motion (standing up pulls his body back onto his
## feet).
func _follow_root(time: float) -> void:
	if _root_clip == null:
		return
	var root := _root_clip.position_track_interpolate(_root_track, time)
	position = _root_from + _root_basis * Vector3(root.x, 0.0, root.z)


## The middle of his chest in world space, this frame (the dash attack stabs here).
func chest_point() -> Vector3:
	if _chest_bone < 0:
		return global_position + Vector3(0.0, 1.2, 0.0)
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_chest_bone).origin


## His legs in the attack: the run clip's (at _run_t, going on as fast as he moves), laid over the attack's by how
## fast he moves (none standing: the attack's own legs).
func _run_legs(dt: float) -> void:
	var w := clampf(_attack_speed / RUN_SPEED, 0.0, 1.0)
	_run_t = fposmod(_run_t + dt * w * RUN_PLAYBACK, _run_clip.length)
	if w <= 0.001:
		return
	for leg in _legs:
		if leg.y >= 0:
			var q := _run_clip.rotation_track_interpolate(leg.y, _run_t)
			_skeleton.set_bone_pose_rotation(leg.x, _skeleton.get_bone_pose_rotation(leg.x).slerp(q, w))
		if leg.z >= 0:
			var v := _run_clip.position_track_interpolate(leg.z, _run_t)
			_skeleton.set_bone_pose_position(leg.x, _skeleton.get_bone_pose_position(leg.x).lerp(v, w))


## The swipe's hit: the player takes SWIPE_DAMAGE if he is in reach (SWIPE_REACH, SWIPE_CONE).
func _swipe() -> void:
	if not target is Wizard:
		return
	var to := Vector3(target.position.x - position.x, 0.0, target.position.z - position.z)
	var ahead := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	if to.length() <= SWIPE_REACH and (to.length() < 0.05 or ahead.angle_to(to) <= SWIPE_CONE):
		(target as Wizard).take_damage(SWIPE_DAMAGE, self)


## His state's name, for the flight recorder.
func state_name() -> String:
	return ["CRAWL", "STAND", "RUN", "ATTACK", "HIT", "FALL", "SPAWN"][_state]


## True when he stops the player's swing lunge (Wizard._enemy_ahead): once he stands, as
## the sword can hit him then.
func blocks_lunge() -> bool:
	return not _dead and _state != State.SPAWN and _state != State.CRAWL and _state != State.STAND and _state != State.FALL


## A sword hit: once he stands, a cutting blade that crosses his body makes him flinch.
## Each cut (a swing's glowing part) hits him once.
func _check_sword() -> void:
	var blade := PackedVector3Array()
	if target is Wizard:
		blade = (target as Wizard).sword_cut()
	if blade.is_empty():
		_blade_last = blade
		_cut_hit = false
		return
	var last := _blade_last if not _blade_last.is_empty() else blade
	_blade_last = blade
	if _cut_hit or _state == State.CRAWL or _state == State.STAND or _state == State.FALL or _hips_bone < 0:
		return
	var hips := _skeleton.global_transform * _skeleton.get_bone_global_pose(_hips_bone).origin
	var head := _skeleton.global_transform * _skeleton.get_bone_global_pose(_head_bone).origin
	var feet := Vector3(hips.x, global_position.y, hips.z)
	for k in BLADE_STEPS + 1:
		var f := float(k) / BLADE_STEPS
		var base := last[0].lerp(blade[0], f)
		var tip := last[1].lerp(blade[1], f)
		if _near(base, tip, hips, head, BODY_RADIUS) or _near(base, tip, feet, hips, LEGS_RADIUS):
			_cut_hit = true
			_start_hit()
			return


## A rock flying from a to b, `radius` in size: if it passes through his body (as a sword hit tests it), it is true
## (the rock bursts on him) and he takes ROCK_DAMAGE. Standing, he flinches (ROCK_HITSTOP, ROCK_HITSTUN); lying on
## the ground (crawling, getting up, fallen: the user's call that the boulder hits him there too), he only takes the
## blow, so the getting up plays on.
func rock_hit(a: Vector3, b: Vector3, radius: float) -> bool:
	if _dead or _state == State.SPAWN or _hips_bone < 0:
		return false
	var hips := _skeleton.global_transform * _skeleton.get_bone_global_pose(_hips_bone).origin
	var head := _skeleton.global_transform * _skeleton.get_bone_global_pose(_head_bone).origin
	var feet := Vector3(hips.x, global_position.y, hips.z)
	if not (_near(a, b, hips, head, BODY_RADIUS + radius) or _near(a, b, feet, hips, LEGS_RADIUS + radius)):
		return false
	_hitstop(ROCK_HITSTOP)
	if _hurt(ROCK_DAMAGE, b - a):
		return true
	if not lying():
		_react(1, ROCK_HITSTUN, false)
	return true


## True while he is on the ground: crawling out, getting up, or fallen.
func lying() -> bool:
	return _state == State.CRAWL or _state == State.STAND or _state == State.FALL


## How high a thrown thing must fly to strike him (the boulder's aim): his chest standing, his body on the ground.
func strike_height() -> float:
	if not lying() or _hips_bone < 0:
		return Rocks.HIT_HEIGHT
	var hips := _skeleton.global_transform * _skeleton.get_bone_global_pose(_hips_bone).origin
	var head := _skeleton.global_transform * _skeleton.get_bone_global_pose(_head_bone).origin
	return clampf((hips.y + head.y) * 0.5, 0.25, Rocks.HIT_HEIGHT)


## The sword special reaches him (from `from`, his place): once he stands, he takes `damage` (SPECIAL_DAMAGE, the
## wave's; SPECIAL_DASH_DAMAGE, its dash's) and is staggered (whatever he was doing, his attack too, cut short).
func special_hit(from: Vector3, damage: float = SPECIAL_DAMAGE) -> void:
	if _dead or _state == State.SPAWN or _state == State.CRAWL or _state == State.STAND or _state == State.FALL:
		return
	_hitstop(SPECIAL_HITSTOP)
	if target is Wizard:
		(target as Wizard).play_hit(1)
	if not _hurt(damage, position - from):
		_react(1, SPECIAL_HITSTUN, false)


## True when segment a..b comes within `radius` of segment c..d.
func _near(a: Vector3, b: Vector3, c: Vector3, d: Vector3, radius: float) -> bool:
	var p := Geometry3D.get_closest_points_between_segments(a, b, c, d)
	return p[0].distance_to(p[1]) <= radius


## A sword hit: the hitstop, and his reaction, from its struck pose.
func _start_hit() -> void:
	_hitstop((target as Wizard).sword_hitstop() if target is Wizard else 3)
	# each sword attack has its reaction (the user's picks): the combo's swing 1 the head
	# snap, 2 a muted head snap, 3 (the finisher) the double-over; the dash attack (-1) the
	# double-over too
	var swing := (target as Wizard).sword_swing() if target is Wizard else -1
	if target is Wizard:
		(target as Wizard).play_hit(swing)
	var dash := swing < 0 and target is Wizard
	var from := target.position if target != null else position - Vector3.FORWARD
	var damage: float = DASH_DAMAGE if swing < 0 else SWING_DAMAGE[clampi(swing, 0, 2)]
	if target is Wizard and (target as Wizard).abilities != null:
		damage = (target as Wizard).abilities.sword_damage(damage, self)
	var killed := _hurt(damage, position - from)
	if target is Wizard and (target as Wizard).abilities != null:
		(target as Wizard).abilities.weapon_hit(self)
	if killed or _dead:
		return
	_react(2 if swing < 0 else clampi(swing, 0, 2), (target as Wizard).sword_hitstun() if target is Wizard else 0.4, dash)


## An element's blow: `amount` from his health, and its status on him. Holy smites him (one sword at a time):
## SMITE_DAMAGE times `power` (the rank strength of what struck him) when it falls.
func element_hit(amount: float, element: StringName, power := 1.0) -> void:
	if _dead or _state == State.SPAWN:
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
	if blocks_lunge() and frozen_left <= 0.0:
		_react(1, 0.18, false)


## Chilled, without a blow (Winter Form's blizzard): as cold's element_hit (a wet foe freezes), but no damage and no
## flinch.
func chill() -> void:
	if _dead or _state == State.SPAWN:
		return
	chill_left = maxf(chill_left, 3.0)
	if wet_left > 0.0:
		frozen_left = maxf(frozen_left, 1.5)


## On fire, without a blow (Phoenix Form's dash): as fire's element_hit (it dries and thaws him), but no damage
## and no flinch.
func ignite() -> void:
	if _dead or _state == State.SPAWN:
		return
	burn_left = 3.0
	wet_left = 0.0
	chill_left = 0.0
	frozen_left = 0.0


## Wet, without a blow (Water Form's dash): as water's element_hit, but no damage and no flinch.
func soak() -> void:
	if _dead or _state == State.SPAWN:
		return
	wet_left = 5.0
	burn_left = 0.0


## Carried to `at` (Tidal Wave's front: the user's call), as far as the walls let him.
func carry_to(at: Vector3) -> void:
	if _dead: return
	var proposed := Vector3(at.x, position.y, at.z)
	var resolved := arena.constrain_enemy(position, proposed) if arena != null else proposed
	_root_from += resolved - position
	position = resolved


func push_away(from: Vector3, distance: float) -> void:
	if _dead: return
	var direction := (position - from).normalized()
	var proposed := position + direction * distance
	var resolved := arena.constrain_enemy(position, proposed) if arena != null else proposed
	_root_from += resolved - position
	position = resolved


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


## Smites him (holy damage does; Seraph Form's barrier does to whoever hits it): one sword at a time, falling after
## SMITE_TIME s for SMITE_DAMAGE times `power` (the rank strength of what smote him).
func smite(power := 1.0) -> void:
	if _dead or _state == State.SPAWN or _smite_left > 0.0:
		return
	_smite_left = SMITE_TIME
	_smite_damage = SMITE_DAMAGE * power
	_smite_sword()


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
	var head := global_position + Vector3.UP * 1.7
	if _head_bone >= 0:
		head = _skeleton.global_transform * _skeleton.get_bone_global_pose(_head_bone).origin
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


func _hurt(amount: float, push: Vector3) -> bool:
	if _dead:
		return true
	health = maxf(0.0, health - amount)
	if health > 0.0:
		return false
	_die(push)
	return true


## He bursts apart (BoneBurst: his body's own parts, or bones), flying on the way the blow went, and is gone.
func _die(push: Vector3) -> void:
	if _dead:
		return
	_dead = true
	remove_from_group(&"enemies")
	died.emit()
	var bones: Dictionary[String, int] = {}
	for bone_name: String in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftArm", "LeftForeArm", "LeftHand",
			"RightArm", "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]:
		var b := _find_bone(bone_name)
		if b >= 0:
			bones[bone_name] = b
	var flat := Vector3(push.x, 0.0, push.z)
	var way := flat.normalized() if flat.length() > 0.01 else Vector3.ZERO
	if _meshes.size() > 1:   # (his model is cut into parts: they fly apart, his own body)
		get_parent().add_child(BoneBurst.from_body(_skeleton, _meshes, way))
	else:
		get_parent().add_child(BoneBurst.new(_skeleton, bones, way))
	queue_free()


## His reaction to a hit, from its struck pose: reaction i (0 the head snap, 1 the muted head snap, 2 the
## double-over), stunned `stun` seconds; the reaction sped to end with the stun, or at its own speed (`own_speed`,
## cut where the stun ends).
func _react(i: int, stun: float, own_speed: bool) -> void:
	_state = State.HIT
	_anim.speed_scale = 1.0
	_stun_left = stun
	var clips: Array[String] = ["hit", "hit_light", "hit_2"]
	var impacts: Array[float] = [HIT_IMPACT, HIT_LIGHT_IMPACT, HIT_2_IMPACT]
	# the timing is fixed, the animation bends to fit it: the reaction plays from its struck
	# pose at the speed that ends it just as the hitstun ends
	var ends: Array[float] = [HIT_END, _anim.get_animation(clips[1]).length, _anim.get_animation(clips[2]).length]
	var rest := ends[i] - impacts[i]
	var speed := rest / maxf(_stun_left, 0.05)
	if own_speed:
		speed = 1.0  # (the dash attack's: at its own speed, cut where the hitstun ends; the user's call)
	_play(clips[i], speed, 0.0)
	_anim.seek(impacts[i], true)  # the struck pose, shown at once


## Freezes the whole game for `frames` frames.
func _hitstop(frames: int) -> void:
	freeze(frames)


## The hitstop itself, for anything the sword hits (the Shackled too): one freeze at a time, shared.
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


func _start_attack() -> void:
	# (running into it: the legs carry on from the run's stride, at its speed)
	if _state == State.RUN and _anim.current_animation == &"run":
		_run_t = _anim.current_animation_position
		_attack_speed = RUN_SPEED if _distance() > ATTACK_STOP else 0.0
	elif _state != State.ATTACK:  # (from an attack straight into the next: the legs carry on as they are)
		_run_t = 0.0
		_attack_speed = 0.0
	_state = State.ATTACK
	_swiped = false
	_anim.speed_scale = 1.0
	_play("attack")


func _on_clip_done(clip: StringName) -> void:
	if _state == State.SPAWN or _dead:
		return
	if not [&"stand_up", &"attack", &"hit", &"hit_light", &"hit_2"].has(clip):
		return
	if _root_clip != null:
		_follow_root(_root_clip.length)
		_root_clip = null
	_act()


## Back to fighting (after standing up, an attack, or the hitstun): attacks if the target
## is close, else runs at it; blends in from wherever his body is.
func _act() -> void:
	_surround_goal()  # (is he at his place round the target?)
	if _distance() <= ATTACK_RANGE and _on_spot:
		_start_attack()
	else:
		_state = State.RUN
		_play("run")
		if _attack_speed > 0.0:  # (running on out of an attack: in step)
			_anim.seek(_run_t, true)
