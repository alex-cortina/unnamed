class_name Zombie
extends Enemy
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
## His sounds (audio/zombie-*.md; the user's picks, 2026-10-10): a snarl as each attack starts (one of four, at
## random, never the same twice in a row), a grunt when the sword hits him, a wet splat when he bursts. Quiet to start
## (Claude's first guesses run loud). Shared by all zombies: at most VOICES of each at once, so a crowd does not roar.
const ATTACK_SOUNDS: Array[AudioStream] = [preload("res://assets/audio/zombie/attack_1.ogg"),
		preload("res://assets/audio/zombie/attack_2.ogg"), preload("res://assets/audio/zombie/attack_3.ogg"),
		preload("res://assets/audio/zombie/attack_4.ogg")]
const ATTACK_DB := -24.0
const HIT_SOUND := preload("res://assets/audio/zombie/hit.ogg")
const HIT_DB := -26.0
const DEATH_SOUND := preload("res://assets/audio/zombie/death.ogg")
const DEATH_DB := -22.0
const VOICES := 3
static var _voices: Dictionary[StringName, AudioStreamPlayer] = {}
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


## His health (the user's call: 100), and what each hit takes from it (the user's calls: the combo's swings 33, 25
## and 50, the dash attack 40; a boulder 100). At 0 he dies: he bursts into his bones (BoneBurst).
const MAX_HEALTH := 100.0
const SWING_DAMAGE: Array[float] = [33.0, 25.0, 50.0]
const DASH_DAMAGE := 40.0


## The blade moves far in one frame at a swing's peak: test it at this many places between
## last frame's and this frame's, so it cannot pass through him unseen.
const BLADE_STEPS := 4

var _spawn_left := 0.0

var _skeleton: Skeleton3D
var _hips_bone := -1
var _head_bone := -1
var _chest_bone := -1
var _blade_last := PackedVector3Array()  # the blade last frame, while it cuts
var _cut_hit := false  # this cut has hit him already (one hit per cut)
var _swiped := false  # this attack's swipe has come (it hits once)
var _fall_t := 0.0     # seconds since he began to fall
var _fall_lying := false  # he is down: easing into the stand-up's first pose
var _fall_from := 0.0     # the attack clip's time he began to fall at
var _fall_arms: Array[Vector2i] = []  # FALL_ARMS: bone, and its rotation track in the attack clip (-1: none)
var _on_spot := true   # he is round the target where his place is (see _surround_goal): he may swipe
var _stun_left := 0.0  # seconds of hitstun left (Wizard.sword_hitstun), while in HIT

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
	health = MAX_HEALTH
	add_to_group(&"enemies")
	var body := SCENE.instantiate() as Node3D
	add_child(body)
	for n in body.find_children("*", "MeshInstance3D", true, false):
		WandererSkinned.setup_mesh(n as MeshInstance3D)
		_meshes.append(n as MeshInstance3D)
	_anim =body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	MovePlayer.on(_skeleton, "bloomrot", _move_clock)  # (the animation editor: its moves, and the user's changes)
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


## The move it is in, for the animation editor (MovePlayer): [its name, s into it] ("": none, it crawls or runs).
func _move_clock() -> Array:
	match _state:
		State.ATTACK:
			return ["attack", _anim.current_animation_position]
		State.FALL:
			return ["fall", _fall_t]
		State.HIT:
			return ["hit", -1.0]
		State.STAND:
			return ["stand_up", _anim.current_animation_position]
		State.SPAWN:
			return ["rise", _anim.current_animation_position]
	return ["", 0.0]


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
		dt *= CHILL_SLOW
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


## True while he is on the ground: crawling out, getting up, or fallen.
func lying() -> bool:
	return _state == State.CRAWL or _state == State.STAND or _state == State.FALL


func max_health() -> float:
	return MAX_HEALTH


func spawning() -> bool:
	return _state == State.SPAWN


func hips_point() -> Vector3:
	if _hips_bone < 0:
		return super()
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_hips_bone).origin


func head_point() -> Vector3:
	if _head_bone < 0:
		return super()
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_head_bone).origin


func body_radius() -> float:
	return BODY_RADIUS


func legs_radius() -> float:
	return LEGS_RADIUS


## A short stagger (an element's blow, a boulder, the special): the muted head snap (`hit_light`), sped to end with
## the stun.
func _flinch(stun: float) -> void:
	_react(1, stun, false)


## (his root motion's start moves with him)
func _shifted(by: Vector3) -> void:
	_root_from += by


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
	_sound(&"hit")
	var killed := _hurt(damage, position - from)
	if target is Wizard and (target as Wizard).abilities != null:
		(target as Wizard).abilities.weapon_hit(self)
	if killed or _dead:
		return
	_react(2 if swing < 0 else clampi(swing, 0, 2), (target as Wizard).sword_hitstun() if target is Wizard else 0.4, dash)


## He bursts apart (BoneBurst: his body's own parts, or bones), flying on the way the blow went, and is gone.
func _die(push: Vector3) -> void:
	if _dead:
		return
	_mark_dead()
	_sound(&"death")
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
	freeze(frames)  # (Enemy.freeze)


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
	_sound(&"attack")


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


## Plays one of his sounds (`kind`: attack, hit, death) on the zombies' shared player for it (made the first time,
## in the scene: it outlives him).
func _sound(kind: StringName) -> void:
	var player: AudioStreamPlayer = null
	if _voices.has(kind) and is_instance_valid(_voices[kind]):
		player = _voices[kind]
	if player == null:
		player = AudioStreamPlayer.new()
		player.max_polyphony = VOICES
		match kind:
			&"attack":
				var pick := AudioStreamRandomizer.new()
				pick.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
				pick.random_pitch = 1.05
				for stream in ATTACK_SOUNDS:
					pick.add_stream(-1, stream)
				player.stream = pick
				player.volume_db = ATTACK_DB
			&"hit":
				player.stream = HIT_SOUND
				player.volume_db = HIT_DB
			_:
				player.stream = DEATH_SOUND
				player.volume_db = DEATH_DB
		var scene := get_tree().current_scene
		(scene if scene != null else get_tree().root).add_child(player)
		_voices[kind] = player
	player.play()
