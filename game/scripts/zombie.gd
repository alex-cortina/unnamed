class_name Zombie
extends Node3D
## The flower zombie (art/models/zombie): the Meshy model with its flowers painted off,
## rigged by Mixamo, clips made by art/models/zombie/scripts/clips.py. He crawls after
## `target` for CRAWL_TIME, stands up, then runs at it (Mixamo "Zombie Running"). Within
## ATTACK_RANGE he attacks (Mixamo "Zombie Attack"), again and again while the target
## stays close; if it gets away, he runs after it again. The player's sword makes him
## flinch once he is on his feet (Mixamo's two "Zombie Reaction Hit": `hit`, a head snap,
## `hit_light`, the same muted, and `hit_2`, a double-over; see _start_hit). Hits do not
## move him (no knockback); on the ground (crawling, standing up) he ignores it for now. Key 1 puts a new one in front of the player (see
## main.gd). He faces +Z, like the wanderer.

enum State { CRAWL, STAND, RUN, ATTACK, HIT }

const SCENE := preload("res://assets/characters/zombie/zombie_clips.glb")
const SPAWN_DIST := 3.0  # meters in front of the player
const BLEND := 0.14  # seconds: every clip change blends in over this fixed time
const STOP_DIST := 1.0  # the crawl stops (and holds still) this close to the target

## The crawl's own speed: 2.26 m per 5.13 s loop (clips.py prints it as STRIDE).
## Moving at a clip's own speed keeps his hands and feet from sliding.
const CRAWL_SPEED := 0.4406
const CRAWL_TURN := deg_to_rad(90.0)  # per second
const CRAWL_TIME := 2.0  # seconds of crawl before he stands (clips.py CRAWL_TIME)

## The stand-up plays this much faster than Mixamo's (2.35 s long there).
const STAND_PLAYBACK := 1.5

## The run's own speed: 2.92 m per 0.73 s loop (STRIDE in clips.py).
const RUN_SPEED := 3.9798
const RUN_TURN := deg_to_rad(180.0)  # per second

## The attack: 2.38 s, the swipe's hit at about 0.92 s (ATTACK in clips.py). He starts it
## this close to the target, and turns toward it only in the wind-up's first
## ATTACK_TRACK seconds; after that he is committed.
const ATTACK_RANGE := 1.0
const ATTACK_TRACK := 0.5
const ATTACK_TURN := deg_to_rad(180.0)  # per second

## His body, for sword hits: a capsule from his hips to his head, and one from his hips
## down to the ground (his legs), both from this frame's pose. Generous (his arms and
## chest reach out in front of that line): at 0.3 m, swings that went through his arms
## missed.
const BODY_RADIUS := 0.5
const LEGS_RADIUS := 0.3
## A hit jumps straight to its reaction's "struck" pose (the snap's fastest frame, IMPACT in
## clips.py), with no blend in: he is already struck while the hitstop holds the game
## still. (The one exception to "every move blends in": the snap is the point of a hit.)
const HIT_IMPACT := 0.267
## The head snap (swing 1's, with a short hitstun) ends here, not at its clip's end: by
## then he has mostly recovered (about 70%), and the rest is a slow settle that the blend
## into his next move covers. Less to play in the hitstun, so it plays slower (about
## 2.1 times, not 3.8).
const HIT_END := 1.1
const HIT_LIGHT_IMPACT := 0.233
const HIT_2_IMPACT := 0.317

## A sword hit freezes the whole game ("hitstop", so the hit feels heavy) for as many
## frames as the attack asks (Wizard.sword_hitstop). Counted in frames, not seconds, so
## every hit of one kind freezes exactly as long. Hits during a freeze do not add to it.

## A rock (Rocks, the player's right click) makes him flinch as a sword hit does: this many frames of hitstop,
## this hitstun (seconds), the muted head snap (`hit_light`), sped to end with it.
const ROCK_HITSTOP := 3
const ROCK_HITSTUN := 0.4

## The blade moves far in one frame at a swing's peak: test it at this many places between
## last frame's and this frame's, so it cannot pass through him unseen.
const BLADE_STEPS := 4

var target: Node3D

var _skeleton: Skeleton3D
var _hips_bone := -1
var _head_bone := -1
var _chest_bone := -1
var _blade_last := PackedVector3Array()  # the blade last frame, while it cuts
var _cut_hit := false  # this cut has hit him already (one hit per cut)
var _stun_left := 0.0  # seconds of hitstun left (Wizard.sword_hitstun), while in HIT
static var _stop_until := -1  # the process frame the hitstop ends on, or -1: none

var _anim: AnimationPlayer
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
	_anim = body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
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
	_anim.play("crawl")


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
			if _distance() <= ATTACK_RANGE:
				_start_attack()
			else:
				_chase(dt, RUN_SPEED, RUN_TURN, 1.0)
		State.ATTACK:
			if _anim.current_animation_position < ATTACK_TRACK:
				_turn_to_target(dt, ATTACK_TURN)
		State.HIT:
			_stun_left -= dt  # (frozen by the hitstop: it counts from the end of the freeze)
			if _stun_left <= 0.0:
				_act()


## How far the target is along the ground (far away when there is none).
func _distance() -> float:
	if target == null:
		return INF
	return Vector2(target.position.x - position.x, target.position.z - position.z).length()


func _turn_to_target(dt: float, turn_rate: float) -> void:
	if target == null:
		return
	var to := Vector3(target.position.x - position.x, 0.0, target.position.z - position.z)
	var turn := wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI)
	rotation.y = wrapf(rotation.y + clampf(turn, -turn_rate * dt, turn_rate * dt), -PI, PI)


## Turns toward the target and moves forward; holds still once close.
func _chase(dt: float, speed: float, turn_rate: float, playback: float) -> void:
	if target == null:
		return
	if _distance() <= STOP_DIST:
		_anim.speed_scale = 0.0
		return
	_anim.speed_scale = playback
	_turn_to_target(dt, turn_rate)
	position += Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * speed * dt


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


## His state's name, for the flight recorder.
func state_name() -> String:
	return ["CRAWL", "STAND", "RUN", "ATTACK", "HIT"][_state]


## True when he stops the player's swing lunge (Wizard._enemy_ahead): once he stands, as
## the sword can hit him then.
func blocks_lunge() -> bool:
	return _state != State.CRAWL and _state != State.STAND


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
	if _cut_hit or _state == State.CRAWL or _state == State.STAND or _hips_bone < 0:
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


## A rock flying from a to b, `radius` in size: once he stands, if it passes through his body (as a sword hit
## tests it), he flinches (ROCK_HITSTOP, ROCK_HITSTUN) and it is true (the rock bursts on him).
func rock_hit(a: Vector3, b: Vector3, radius: float) -> bool:
	if _state == State.CRAWL or _state == State.STAND or _hips_bone < 0:
		return false
	var hips := _skeleton.global_transform * _skeleton.get_bone_global_pose(_hips_bone).origin
	var head := _skeleton.global_transform * _skeleton.get_bone_global_pose(_head_bone).origin
	var feet := Vector3(hips.x, global_position.y, hips.z)
	if not (_near(a, b, hips, head, BODY_RADIUS + radius) or _near(a, b, feet, hips, LEGS_RADIUS + radius)):
		return false
	_hitstop(ROCK_HITSTOP)
	_react(1, ROCK_HITSTUN, false)
	return true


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
	var dash := swing < 0 and target is Wizard
	_react(2 if swing < 0 else clampi(swing, 0, 2), (target as Wizard).sword_hitstun() if target is Wizard else 0.4, dash)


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
	if _stop_until >= 0:
		return
	Engine.time_scale = 0.0
	_stop_until = Engine.get_process_frames() + frames
	var tree := get_tree()
	if not tree.process_frame.is_connected(_tick_hitstop):
		tree.process_frame.connect(_tick_hitstop)


## Every frame (SceneTree.process_frame): ends the hitstop on its frame.
static func _tick_hitstop() -> void:
	if _stop_until >= 0 and Engine.get_process_frames() >= _stop_until:
		_stop_until = -1
		Engine.time_scale = 1.0


func _start_attack() -> void:
	_state = State.ATTACK
	_anim.speed_scale = 1.0
	_play("attack")


func _on_clip_done(clip: StringName) -> void:
	if not [&"stand_up", &"attack", &"hit", &"hit_light", &"hit_2"].has(clip):
		return
	if _root_clip != null:
		_follow_root(_root_clip.length)
		_root_clip = null
	_act()


## Back to fighting (after standing up, an attack, or the hitstun): attacks if the target
## is close, else runs at it; blends in from wherever his body is.
func _act() -> void:
	if _distance() <= ATTACK_RANGE:
		_start_attack()
	else:
		_state = State.RUN
		_play("run")
