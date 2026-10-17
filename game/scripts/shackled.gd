class_name Shackled
extends Enemy
## The Shackled (models/shackled): a huge prisoner brute, "a heavier enemy". The Meshy model "Ironbound Colossus",
## rigged by Mixamo, built by models/shackled/scripts/build.py. Key 2 puts a new one in front of the player (see
## main.gd). He faces +Z, like the wanderer.
## He walks after `target` (Mixamo "Mutant Walking"). Close in, he punches (the user's calls: Mixamo "Right Hook", in
## three stages, PUNCH_DAMAGE; see PUNCH_HIT). Further off,
## he throws his chain (the user's design): a wind-up while he turns to aim, whirling the chain over his head like a
## lasso, still walking at him (the user's asks: see LASSO_LENGTH), then it whips out and flies straight and fast; if
## it catches the player, he yanks him all the way in, right in front of him, and punches. Out of its line is the only
## way out (the user's call: the hook is "kind of OP" for now, to be tested); Spirit Form alone lets it pass through.
## He has MAX_HEALTH (the user's call). Sword hits take it (as on a zombie: the same damage per swing, the same
## hitstop) and stagger him (the user's call, 2026-10-06: "he should be interrupted and hit"): whatever he was doing
## stops (a chain in the air vanishes, a punch never lands), and he plays his hit (Mixamo "Standing React Small From
## Left", see HIT_IMPACT) for the swing's hitstun, as a zombie does. The sword's element, spells, rocks and the sword
## special reach him as they reach a zombie (Enemy, the user's call, 2026-10-09).
## At 0 he bursts into his bones, as a zombie does.
## The walk, the hit and the punch are clips. The throw and the yank are placeholders (the user's call): they bend his
## right arm in code (_aim_arm), over the walk (held still, but for the wind-up).

enum State { WALK, THROW, CHAIN_OUT, CHAIN_BACK, PULL, PUNCH, HIT }

const SCENE := preload("res://assets/characters/shackled/shackled.glb")
const CHAIN_TEX := preload("res://assets/characters/shackled/shackled_shackled-chain-baked.png")
const SPAWN_DIST := 4.0  # metres in front of the player
## His height (the user's call to try: 2.4 m, 1.3 players; the model is MODEL_HEIGHT m as built).
const HEIGHT := 2.4
const MODEL_HEIGHT := 1.902
const SIZE := HEIGHT / MODEL_HEIGHT
## The walk's own speed at the model's size: 2.0780 m per 1.433 s loop (build.py prints it as STRIDE). Moving at the
## clip's own speed (times SIZE) keeps his feet from sliding.
const WALK_CLIP_SPEED := 1.4498
const WALK_SPEED := WALK_CLIP_SPEED * SIZE
const TURN := deg_to_rad(90.0)       # per second, walking: slow, he is heavy
const AIM_TURN := deg_to_rad(240.0)  # per second, winding up a throw or a punch
const BLEND := 0.14  # seconds: every move blends in over this fixed time
## How much further out than a zombie the player's swings stop at him (Wizard.LUNGE_STOP): he is bigger.
const BULK := 0.5

## His health (the user's call: 150, 2026-10-09), and what the player's sword takes from it (as from a zombie: the combo's swings
## 33, 25 and 50, the dash attack 40).
const MAX_HEALTH := 150.0
const SWING_DAMAGE: Array[float] = [33.0, 25.0, 50.0]
const DASH_DAMAGE := 40.0
## His body, for sword hits: a capsule from his hips to his head, and one from his hips down to the ground.
const BODY_RADIUS := 0.65
const LEGS_RADIUS := 0.4
## The hit (clip `hit`, 1.117 s): a sword hit jumps straight to its "struck" pose (HIT_IMPACT s in, the snap's fastest
## frame: build.py prints it), with no blend in, so he is already struck while the hitstop holds the game still (the
## one exception to "every move blends in": the snap is the point of a hit). The timing is fixed, the animation bends
## to fit it: it plays on to HIT_END (where his torso is back near its first pose; the rest is a slow settle the blend
## into his next move covers) at the speed that ends it just as the swing's hitstun does (Wizard.sword_hitstun). The
## dash attack's plays at its own speed instead, cut where the hitstun ends (the user's call: sped-up reactions look
## uncanny). A hit during it starts it again. Then he walks on, and may attack again after ATTACK_GRACE s more (the
## user's call, 2026-10-06: as a zombie, whose hitstun alone is the stun lock, the combo's next hit landing before it
## ends; the grace hides the one frame of attack wind-up that showed between a stun's end and that hit).
const HIT_IMPACT := 0.2
const HIT_END := 0.8
const ATTACK_GRACE := 0.1
const BLADE_STEPS := 4  # the blade is tested at this many places between last frame's and this frame's

## The punch (the user's calls, 2026-10-06: Mixamo "Right Hook"; slower than the placeholder's 0.68 s; three stages:
## the wind-up, a hold in it, the punch; "wind that punch back up and really hold it there"). He starts it when the
## player is within PUNCH_RANGE (the fist reaches about 1.1 m). Clip `punch` has the three stages (build.py makes them
## and prints their times): 1. the wind-up, to PUNCH_COCK: the fist drawn far back behind him at head height, his
## shoulders turned away; 2. the hold, to PUNCH_SWING: loaded, drawing a little further back, trembling; 3. the swing.
## The wind-up and the swing play at the clip's own speed; the hold stretches (or shrinks) so the fist is straight
## ahead of him (PUNCH_IMPACT) PUNCH_HIT s after he started (0.9 s: Claude's lean, to be tested); then the
## follow-through and the recovery play out. The same after a yank. He turns to aim through the wind-up and the hold;
## the swing is committed. The fist hurts only while it
## swings fast out ahead of him (clip time PUNCH_LIVE_FROM to PUNCH_LIVE_TO), only where it goes (if it passes within
## PLAYER_BODY + FIST_RADIUS of the player's middle, along the ground), and once. PLAYER_BODY is the player's body where
## the fist passes, at head height (measured: his shoulders are 0.24 m from his middle, his head 0.1 m); his collision
## radius (Wizard.RADIUS, 0.45 m, which spans his feet) let a fist that visibly missed him by 20 cm hit.
const PUNCH_RANGE := 1.3
const PUNCH_HIT := 0.9
const PUNCH_COCK := 0.3
const PUNCH_SWING := 0.733
const PUNCH_IMPACT := 0.9
const PUNCH_LIVE_FROM := 0.833
const PUNCH_LIVE_TO := 1.0
const FIST_RADIUS := 0.15
const PLAYER_BODY := 0.3
const PUNCH_DAMAGE := 50.0
## The pose tool's pose (PoseTool, key P; the user's ask, 2026-10-06: "so I can show you what I mean instead of trying
## to describe it"): body parts' turns (their local rotations) at the hold's end, saved in POSE_FILE. Every Shackled's
## punch uses it: laid over the clip as the change from the clip's own pose at the hold's end (so the clip's drawing
## back and trembling go on under it), blending in over the wind-up and held through the hold. His punching arm
## (PUNCH_ARM) lets go over the swing's first PUNCH_RELEASE s, so the hook flies; the rest of him (his other arm flared
## out: the user's call, 2026-10-06, "flared out more as he's punching") holds through the swing and eases back over
## his recovery, from the swing's end (PUNCH_LIVE_TO) to the clip's.
const POSE_FILE := "res://assets/characters/shackled/punch_pose.cfg"
const PUNCH_RELEASE := 0.1
const PUNCH_ARM: PackedStringArray = ["RightShoulder", "RightArm", "RightForeArm", "RightHand"]
static var punch_pose: Dictionary[String, Quaternion] = {}
static var pose_version := 0  # (raised on every change: each Shackled then works out its changes again)
static var _pose_read := false

## The chain (the user's design). He throws it when the player is CHAIN_MIN to CHAIN_MAX m away, at most every
## CHAIN_COOLDOWN s (the first CHAIN_FIRST s after he appears). Its wind-up (THROW_WINDUP s) turns him to aim; then the
## aim is locked: the chain flies straight at CHAIN_SPEED, aimed CHAIN_LEAD of the way to where the player is heading
## (his speed times its flight), out to CHAIN_MAX + CHAIN_OVER. It catches him if he is within CATCH_RADIUS of its head
## as it passes. Then it yanks him in at PULL_SPEED to PULL_STOP m in front of him (or for at most PULL_MAX s, if a wall
## is in the way: PULL_STOP is inside the punch's swing) and the punch follows. A miss comes back at CHAIN_BACK_SPEED.
const CHAIN_MIN := 3.5
const CHAIN_MAX := 10.0
const CHAIN_OVER := 1.0
const CHAIN_COOLDOWN := 4.0
const CHAIN_FIRST := 1.0
const THROW_WINDUP := 0.6
const CHAIN_SPEED := 26.0
const CHAIN_LEAD := 0.5
const CATCH_RADIUS := 0.9
const CHAIN_BACK_SPEED := 30.0
const CHAIN_WALL_STEP := 0.15   # m: the thrown chain is tested against the walls this often along its flight ...
const CHAIN_WALL_RADIUS := 0.1  # ... its head this big (a wall nearer than this stops it)
const PULL_SPEED := 14.0
const PULL_STOP := 1.0
const PULL_MAX := 1.2
## The lasso (the user's ask: "winding up the chain, kind of like a whip"): through the wind-up he whirls LASSO_LENGTH
## of chain over his head, LASSO_TURNS times round, faster and faster; its end trails up to LASSO_LAG behind his hand
## (a spiral). The last turn ends with his hand at his right, swinging the way he throws: the whirl whips straight on
## into the throw, the chain uncurling over LASSO_UNCURL s. His forearm circles with it, leaning LASSO_HAND out from
## straight up. The thrown chain's head comes down from his raised hand to CHAIN_HEIGHT (the player's chest) over its
## first CHAIN_DROP m.
const LASSO_LENGTH := 2.0
const LASSO_TURNS := 1.75
const LASSO_LAG := deg_to_rad(110.0)
const LASSO_UNCURL := 0.12
const LASSO_HAND := 0.35
const LASSO_ARM := Vector3(0.3, 0.95, 0.0)  # the upper arm, raised
const CHAIN_HEIGHT := 1.1
const CHAIN_DROP := 3.0
## Its links: his chest chain's (models/shackled/scripts/chain.py: 5.5 x 9.3 cm, wire 1.6 cm, one every 5.94 cm),
## at his size; coloured with the first link's tile of the chest chain's texture.
const LINK_WIDE := 0.055 * SIZE
const LINK_LONG := 0.093 * SIZE
const LINK_WIRE := 0.016 * SIZE
const LINK_PITCH := 0.0594 * SIZE

## The placeholder arm poses, as directions in his own frame (x: his right, y: up, z: ahead) for the upper arm and the
## forearm. The throwing arm is his right.
const THROW_OUT: Array[Vector3] = [Vector3(0.2, 0.15, 1.0), Vector3(0.05, 0.05, 1.0)]  # flung out at the player
const YANK: Array[Vector3] = [Vector3(0.7, -0.3, -0.6), Vector3(0.4, -0.1, 0.5)]       # hauled back to his hip

var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _bones: Dictionary[String, int] = {}
var _state := State.WALK
var _state_t := 0.0
var _chain_ready := CHAIN_FIRST
var _chain_from := Vector3.ZERO   # where the thrown chain started (his hand at the release)
var _chain_dir := Vector3.FORWARD
var _chain_out := 0.0             # metres of chain out
var _chain_head := Vector3.ZERO
var _chain_view: MultiMeshInstance3D
var _lasso_tip := Vector3.ZERO    # where the whirling chain's end was last (the throw uncurls from there)
var _punched := false
var _fist_last := Vector3.INF    # where the fist was last frame, in the punch
var _from_pull := false          # this punch follows a yank (the yank's arm pose fades out under it)
var posing := false  # the pose tool has him (PoseTool): his own _process waits
var _pose_delta: Dictionary[int, Quaternion] = {}  # bone -> the pose tool's change from the clip's hold-end pose
var _pose_punching: Dictionary[int, bool] = {}  # its bones in his punching arm (PUNCH_ARM: they let go at the swing)
var _pose_seen := -1  # the pose_version _pose_delta was worked out for
var _stun_left := 0.0  # seconds of hitstun left, in HIT
var _grace_left := 0.0  # seconds after a stun before he may attack (ATTACK_GRACE)
var _blade_last := PackedVector3Array()
var _cut_hit := false


func _init() -> void:
	name = "Shackled"
	health = MAX_HEALTH
	add_to_group(&"enemies")
	var body := SCENE.instantiate() as Node3D
	body.scale = Vector3.ONE * SIZE
	add_child(body)
	for n in body.find_children("*", "MeshInstance3D", true, false):
		WandererSkinned.setup_mesh(n as MeshInstance3D)
		_meshes.append(n as MeshInstance3D)
	_anim = body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	MovePlayer.on(_skeleton, "shackled", _move_clock)  # (the animation editor: his moves, and the user's changes)
	for bone_name: String in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "LeftArm",
			"LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand", "RightHandMiddle1",
			"LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]:
		for prefix: String in ["mixamorig:", "mixamorig_"]:
			var i := _skeleton.find_bone(prefix + bone_name)
			if i >= 0:
				_bones[bone_name] = i
	_anim.get_animation("walk").loop_mode = Animation.LOOP_LINEAR
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL  # (advanced in _process,
	# then the arms laid over it)
	_anim.play("walk", BLEND)
	_build_chain_view()
	if not _pose_read:
		_pose_read = true
		read_pose()


func _ready() -> void:
	BoneBurst.warmup(_skeleton)


## Stands him SPAWN_DIST in front of `from`, toward `toward` (the aim), facing back at `from`.
func place(from: Vector3, toward: Vector3) -> void:
	var dir := Vector3(toward.x - from.x, 0.0, toward.z - from.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3.BACK
	position = Vector3(from.x, 0.0, from.z) + dir.normalized() * SPAWN_DIST
	rotation.y = atan2(from.x - position.x, from.z - position.z)


## The move he is in, for the animation editor (MovePlayer): [its name, s into it] ("": none, he walks).
func _move_clock() -> Array:
	if _state == State.WALK:
		return ["", 0.0]
	var move_name: String = State.keys()[_state]
	return [move_name.to_lower(), _state_t]


func _process(dt: float) -> void:
	if _dead or posing:
		return
	if target == null or (target is Wizard and (target as Wizard).health <= 0.0):
		_let_go()
		_chain_view.visible = false
		return
	if not _tick_elements(dt):
		if not _dead and frozen_left > 0.0 and _state != State.WALK and _state != State.HIT:
			_let_go()  # (frozen: his throw, chain or punch is lost)
			_start(State.WALK)
			_anim.play("walk", BLEND, 1.0)
			_pose_arms()
			_show_chain()
		return
	if chill_left > 0.0:
		dt *= CHILL_SLOW
	var walking := (_state == State.WALK or _state == State.THROW) and _distance() > PUNCH_RANGE
	if _state == State.PUNCH and dt > 0.0:  # (the clip's time this frame ends on: see PUNCH_HIT)
		_anim.speed_scale = (_punch_clip_time(_state_t + dt) - _anim.current_animation_position) / dt
	_anim.advance(dt if walking or _state == State.HIT or _state == State.PUNCH else 0.0)
	if _state == State.PUNCH:
		_apply_punch_pose(_anim.current_animation_position)
	_check_sword()
	_state_t += dt
	_chain_ready -= dt
	_grace_left -= dt
	var previous := position
	match _state:
		State.WALK:
			var d := _distance()
			if _grace_left > 0.0:
				pass  # (just out of a stun: no attack yet; see ATTACK_GRACE)
			elif d <= PUNCH_RANGE:
				_start_punch(false)
			elif d >= CHAIN_MIN and d <= CHAIN_MAX and _chain_ready <= 0.0:
				_start(State.THROW)
				_chain_ready = CHAIN_COOLDOWN
			else:
				_turn_to(target.position, TURN, dt)
				position += _ahead() * WALK_SPEED * dt
		State.THROW:
			_turn_to(target.position, AIM_TURN, dt)
			if walking:
				position += _ahead() * WALK_SPEED * dt  # (the user's call: he keeps walking as he whirls it)
			if _state_t >= THROW_WINDUP:
				_release_chain()
		State.CHAIN_OUT:
			var was := _chain_head
			var from_out := _chain_out
			_chain_out = minf(_chain_out + CHAIN_SPEED * dt, CHAIN_MAX + CHAIN_OVER)
			var wall_at := _wall_along(from_out, _chain_out)
			if wall_at >= 0.0:
				_chain_out = wall_at
			_chain_head = _chain_at(_chain_out)
			if _catches(was, _chain_head):
				_start(State.PULL)
				var stop := position + _ahead() * PULL_STOP
				(target as Wizard).grab(stop, PULL_SPEED)
			elif wall_at >= 0.0:  # (it struck a wall: it bounces off and comes back, catching nothing behind it)
				_start(State.CHAIN_BACK)
				if target is Wizard and (target as Wizard).abilities != null:
					(target as Wizard).abilities.burst(_chain_head, &"earth", 8)
			elif _chain_out >= CHAIN_MAX + CHAIN_OVER:
				_start(State.CHAIN_BACK)
		State.CHAIN_BACK:
			_chain_out = maxf(0.0, _chain_out - CHAIN_BACK_SPEED * dt)
			_chain_head = _chain_at(_chain_out)
			if _chain_out <= 0.0:
				_start(State.WALK)
		State.PULL:
			_chain_head = target.position + Vector3.UP * 1.0
			var stop := position + _ahead() * PULL_STOP
			var there := Vector2(target.position.x - stop.x, target.position.z - stop.z).length() < 0.05
			if there or _state_t >= PULL_MAX or not (target as Wizard).grabbed():
				_let_go()
				_start_punch(true)
		State.PUNCH:
			var clip_t := _punch_clip_time(_state_t)
			if clip_t < PUNCH_SWING:
				_turn_to(target.position, AIM_TURN, dt)  # (through the wind-up and the hold; the swing is committed)
			var fist := _bone_point("RightHandMiddle1")
			if not _punched and clip_t >= PUNCH_LIVE_FROM and clip_t <= PUNCH_LIVE_TO and _fist_last.is_finite() \
					and _fist_hits(_fist_last, fist):
				_punched = true
				(target as Wizard).take_damage(PUNCH_DAMAGE, self)
			_fist_last = fist
			if clip_t >= _anim.get_animation("punch").length:
				_start(State.WALK)
				_anim.play("walk", BLEND, 1.0)
		State.HIT:
			_stun_left -= dt  # (frozen by the hitstop: it counts from the end of the freeze)
			if _stun_left <= 0.0:
				_start(State.WALK)
				_anim.play("walk", BLEND, 1.0)
				_grace_left = ATTACK_GRACE
	if arena != null:
		position = arena.constrain_enemy(previous, position)
	_pose_arms()
	_show_chain()


func _start(state: State) -> void:
	_state = state
	_state_t = 0.0
	_anim.speed_scale = 1.0


func _start_punch(from_pull: bool) -> void:
	_start(State.PUNCH)
	_punched = false
	_fist_last = Vector3.INF
	_from_pull = from_pull
	_anim.play("punch", BLEND, 1.0)


## The punch's clip time `t` s after it started (see PUNCH_HIT): its own speed, but for the hold (PUNCH_COCK to
## PUNCH_SWING), stretched to fit, so the fist is straight ahead of him (PUNCH_IMPACT) at PUNCH_HIT.
func _punch_clip_time(t: float) -> float:
	var swing_at := _swing_at()
	if t < PUNCH_COCK:
		return t
	if t < swing_at:
		return PUNCH_COCK + (PUNCH_SWING - PUNCH_COCK) * (t - PUNCH_COCK) / (swing_at - PUNCH_COCK)
	return PUNCH_SWING + (t - swing_at)


func _ahead() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y))


## How far the target is along the ground.
func _distance() -> float:
	return Vector2(target.position.x - position.x, target.position.z - position.z).length()


## Turns toward `point` (at most turn_rate a second).
func _turn_to(point: Vector3, turn_rate: float, dt: float) -> void:
	var to := Vector3(point.x - position.x, 0.0, point.z - position.z)
	if to.length_squared() < 1e-6:
		return
	var turn := wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI)
	rotation.y = wrapf(rotation.y + clampf(turn, -turn_rate * dt, turn_rate * dt), -PI, PI)


func _bone_point(bone: String) -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[bone]).origin


## Where the thrown chain's head is with `out` metres of it out: along its line, down from his hand to CHAIN_HEIGHT.
func _chain_at(out: float) -> Vector3:
	var p := _chain_from + _chain_dir * out
	p.y = lerpf(_chain_from.y, CHAIN_HEIGHT, smoothstep(0.0, CHAIN_DROP, out))
	return p


## The lasso's turn now (radians; 0: at his right, growing toward ahead of him): it ends the wind-up at 0.
func _lasso_angle() -> float:
	var p := clampf(_state_t / THROW_WINDUP, 0.0, 1.0)
	return TAU * LASSO_TURNS * (pow(p, 1.5) - 1.0)


## A flat direction in the world for a turn `a` in his own frame (0: his right, a quarter turn: ahead).
func _round(a: float) -> Vector3:
	var own := global_transform.basis.orthonormalized()
	return -own.x * cos(a) + own.z * sin(a)


## The throw: the aim locks (CHAIN_LEAD ahead of where the player is heading), and the chain leaves his hand.
func _release_chain() -> void:
	_start(State.CHAIN_OUT)
	_chain_from = _bone_point("RightHand")
	var at := target.position
	if target is Wizard:
		var flight := Vector2(at.x - _chain_from.x, at.z - _chain_from.z).length() / CHAIN_SPEED
		at += (target as Wizard).vel * flight * CHAIN_LEAD
	var dir := Vector3(at.x - _chain_from.x, 0.0, at.z - _chain_from.z)
	_chain_dir = dir.normalized() if dir.length() > 0.01 else _ahead()
	_chain_out = 0.0
	_chain_head = _chain_from


## Where the thrown chain, going out from `a` to `b` metres along its line this frame, first strikes a wall (the
## arena's edge, or a block in it: LowPolyPrison.contains_projectile, as the boulder and spells use), in metres along
## its line; -1 if it does not (the user's ask, 2026-10-11: no hooking through walls; it bounces off).
func _wall_along(a: float, b: float) -> float:
	if arena == null:
		return -1.0
	var steps := maxi(1, int(ceilf((b - a) / CHAIN_WALL_STEP)))
	for i in range(1, steps + 1):
		var out := lerpf(a, b, float(i) / float(steps))
		if not arena.contains_projectile(_chain_at(out), CHAIN_WALL_RADIUS):
			return maxf(0.0, out - CHAIN_WALL_STEP * 0.5)
	return -1.0


## True when the chain's head, moving from a to b this frame, passes within CATCH_RADIUS of the player (along the
## ground), and nothing protects him (Spirit Form).
func _catches(a: Vector3, b: Vector3) -> bool:
	if not target is Wizard:
		return false
	var w := target as Wizard
	if w.abilities != null and w.abilities.spirit():
		return false
	var p := Geometry2D.get_closest_point_to_segment(Vector2(w.position.x, w.position.z), Vector2(a.x, a.z),
		Vector2(b.x, b.z))
	return p.distance_to(Vector2(w.position.x, w.position.z)) <= CATCH_RADIUS


func _let_go() -> void:
	if _state == State.PULL and target is Wizard:
		(target as Wizard).release()


## The punch's game time where the swing starts (see PUNCH_HIT).
func _swing_at() -> float:
	return PUNCH_HIT - (PUNCH_IMPACT - PUNCH_SWING)


## The pose tool's pose (see POSE_FILE) on the clip at clip time `clip_t`.
func _apply_punch_pose(clip_t: float) -> void:
	if _pose_seen != pose_version:
		_refresh_pose()
	if _pose_delta.is_empty():
		return
	var w_in := smoothstep(0.0, PUNCH_COCK, clip_t)
	var w_arm := w_in if clip_t <= PUNCH_SWING else 1.0 - smoothstep(PUNCH_SWING, PUNCH_SWING + PUNCH_RELEASE, clip_t)
	var w_rest := w_in if clip_t <= PUNCH_LIVE_TO \
		else 1.0 - smoothstep(PUNCH_LIVE_TO, _anim.get_animation("punch").length, clip_t)
	for b: int in _pose_delta:
		var w := w_arm if _pose_punching.has(b) else w_rest
		_skeleton.set_bone_pose_rotation(b, _skeleton.get_bone_pose_rotation(b) * Quaternion.IDENTITY.slerp(_pose_delta[b], w))


## The pose tool's pose as changes from the clip's own pose at the hold's end.
func _refresh_pose() -> void:
	_pose_seen = pose_version
	_pose_delta.clear()
	_pose_punching.clear()
	var clip := _anim.get_animation("punch")
	for bone_name: String in punch_pose:
		var b := _skeleton.find_bone(bone_name)
		if b < 0:
			continue
		var own := _skeleton.get_bone_rest(b).basis.get_rotation_quaternion()
		for t in clip.get_track_count():
			if clip.track_get_type(t) == Animation.TYPE_ROTATION_3D \
					and clip.track_get_path(t).get_concatenated_subnames() == bone_name:
				own = clip.rotation_track_interpolate(t, PUNCH_SWING - 1.0 / 60.0)
		_pose_delta[b] = own.inverse() * punch_pose[bone_name]
		if bone_name.trim_prefix("mixamorig_").trim_prefix("mixamorig:") in PUNCH_ARM:
			_pose_punching[b] = true


## Reads the pose tool's pose from POSE_FILE (none: the clip's own).
static func read_pose() -> void:
	punch_pose.clear()
	pose_version += 1
	var file := ConfigFile.new()
	if file.load(POSE_FILE) != OK or not file.has_section("bones"):
		return
	for bone_name in file.get_section_keys("bones"):
		var q: Quaternion = file.get_value("bones", bone_name, Quaternion.IDENTITY)
		punch_pose[bone_name] = q


## Saves the pose tool's pose to POSE_FILE.
static func save_pose() -> Error:
	var file := ConfigFile.new()
	for bone_name: String in punch_pose:
		file.set_value("bones", bone_name, punch_pose[bone_name])
	return file.save(POSE_FILE)


func begin_posing() -> void:
	posing = true
	process_mode = Node.PROCESS_MODE_ALWAYS  # (the game is paused round him)
	_let_go()
	_chain_view.visible = false
	show_hold()


func end_posing() -> void:
	posing = false
	process_mode = Node.PROCESS_MODE_INHERIT
	_start(State.WALK)
	_anim.play("walk", BLEND, 1.0)


## Him at the hold's end, with the pose tool's pose: what the user poses.
func show_hold() -> void:
	_show_clip(PUNCH_SWING - 1.0 / 60.0)


## Him in the punch, `t` s after it started (its wind-up, its hold, its swing), with the pose tool's pose.
func show_punch_at(t: float) -> void:
	_show_clip(_punch_clip_time(t))


## The punch's whole length in his time.
func punch_length() -> float:
	return _swing_at() + _anim.get_animation("punch").length - PUNCH_SWING


func _show_clip(clip_t: float) -> void:
	if _anim.current_animation != "punch":
		_anim.play("punch", 0.0, 1.0)
	_anim.speed_scale = 1.0
	_anim.seek(clip_t, true)
	_apply_punch_pose(clip_t)


## True when the fist, moving from a to b this frame, passes within PLAYER_BODY + FIST_RADIUS of the player's middle
## (along the ground).
func _fist_hits(a: Vector3, b: Vector3) -> bool:
	if not target is Wizard:
		return false
	var at := Vector2(target.position.x, target.position.z)
	var p := Geometry2D.get_closest_point_to_segment(at, Vector2(a.x, a.z), Vector2(b.x, b.z))
	return p.distance_to(at) <= PLAYER_BODY + FIST_RADIUS


# =====================================================================
# The sword on him
# =====================================================================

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
	if _cut_hit:
		return
	var hips := _bone_point("Hips")
	var head := _bone_point("Head")
	var feet := Vector3(hips.x, global_position.y, hips.z)
	for k in BLADE_STEPS + 1:
		var f := float(k) / BLADE_STEPS
		var base := last[0].lerp(blade[0], f)
		var tip := last[1].lerp(blade[1], f)
		if _near(base, tip, hips, head, BODY_RADIUS) or _near(base, tip, feet, hips, LEGS_RADIUS):
			_cut_hit = true
			_sword_hit()
			return


## A sword hit: the hitstop, the damage, the sword's element (ElementalAbilities.weapon_hit) and the stagger, as on a
## zombie.
func _sword_hit() -> void:
	var w := target as Wizard
	freeze(w.sword_hitstop())
	var swing := w.sword_swing()
	w.play_hit(swing)
	var damage: float = DASH_DAMAGE if swing < 0 else SWING_DAMAGE[clampi(swing, 0, 2)]
	if w.abilities != null:
		damage = w.abilities.sword_damage(damage, self)
	var killed := _hurt(damage, position - w.position)
	if w.abilities != null:
		w.abilities.weapon_hit(self)
	if killed or _dead:
		return
	_react(w.sword_hitstun(), swing < 0)


## Staggered (see HIT_IMPACT): whatever he was doing stops, and his hit plays for `stun` seconds.
func _react(stun: float, own_speed: bool) -> void:
	_let_go()
	_start(State.HIT)
	_stun_left = stun
	var speed := 1.0 if own_speed else (HIT_END - HIT_IMPACT) / maxf(stun, 0.05)
	_anim.play("hit", 0.0, speed)
	_anim.seek(HIT_IMPACT, true)  # the struck pose, shown at once


func max_health() -> float:
	return MAX_HEALTH


func state_name() -> String:
	return State.keys()[_state]


func chest_point() -> Vector3:
	return _bone_point("Spine2")


func hips_point() -> Vector3:
	return _bone_point("Hips")


func head_point() -> Vector3:
	return _bone_point("Head")


func body_radius() -> float:
	return BODY_RADIUS


func legs_radius() -> float:
	return LEGS_RADIUS


## A short stagger (an element's blow, a boulder, the special): his hit, sped to end with the stun.
func _flinch(stun: float) -> void:
	_react(stun, false)


## He bursts into his bones (BoneBurst), flying on the way the blow went, and is gone.
func _die(push: Vector3) -> void:
	if _dead:
		return
	_let_go()
	_mark_dead()
	var flat := Vector3(push.x, 0.0, push.z)
	get_parent().add_child(BoneBurst.new(_skeleton, _bones, flat.normalized() if flat.length() > 0.01 else Vector3.ZERO))
	queue_free()


# =====================================================================
# Placeholder arms
# =====================================================================

## The right arm's poses for the throw and the yank, laid over the walk (held still while he attacks), blended in over
## BLEND.
func _pose_arms() -> void:
	match _state:
		State.THROW:
			var a := _lasso_angle()
			_aim_arm("Right", LASSO_ARM, Vector3(LASSO_HAND * cos(a), 1.0, LASSO_HAND * sin(a)),
				smoothstep(0.0, BLEND, _state_t))
		State.CHAIN_OUT:
			var k := smoothstep(0.0, 0.08, _state_t)
			_aim_arm("Right", _mix(LASSO_ARM, THROW_OUT[0], k), _mix(Vector3(LASSO_HAND, 1.0, 0.0), THROW_OUT[1], k), 1.0)
		State.CHAIN_BACK:
			_aim_arm("Right", THROW_OUT[0], THROW_OUT[1], 1.0 - smoothstep(0.0, 0.3, _state_t))
		State.PULL:
			var k := smoothstep(0.0, BLEND, _state_t)
			_aim_arm("Right", _mix(THROW_OUT[0], YANK[0], k), _mix(THROW_OUT[1], YANK[1], k), 1.0)
		State.PUNCH:
			if _from_pull:  # (the yank's arm fades out as the punch blends in)
				_aim_arm("Right", YANK[0], YANK[1], 1.0 - smoothstep(0.0, BLEND, _state_t))


func _mix(a: Vector3, b: Vector3, k: float) -> Vector3:
	return a.lerp(b, k).normalized()


## Turns the upper arm and the forearm on `side` to point along `upper` and `fore` (directions in his own frame: x his
## right, y up, z ahead), `weight` of the way from the walk's pose.
func _aim_arm(side: String, upper: Vector3, fore: Vector3, weight: float) -> void:
	if weight <= 0.001:
		return
	var to_skel := _skeleton.global_transform.basis.inverse()
	var own := global_transform.basis.orthonormalized()
	var right := to_skel * -own.x  # (facing +Z, his right hand is on -X)
	var up := to_skel * own.y
	var ahead := to_skel * own.z
	var arm := _bones[side + "Arm"]
	var forearm := _bones[side + "ForeArm"]
	var hand := _bones[side + "Hand"]
	var parent_g := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(arm))
	var arm_local := _skeleton.get_bone_pose(arm)
	var arm_g := parent_g * arm_local
	var fore_local := _skeleton.get_bone_pose(forearm)
	var hand_local := _skeleton.get_bone_pose(hand)
	# the upper arm
	var arm_dir := (arm_g * fore_local.origin - arm_g.origin).normalized()
	var arm_new := Basis(Quaternion(arm_dir, (right * upper.x + up * upper.y + ahead * upper.z).normalized())) * arm_g.basis
	var arm_rot := (parent_g.basis.orthonormalized().inverse() * arm_new.orthonormalized()).get_rotation_quaternion()
	arm_rot = arm_local.basis.get_rotation_quaternion().slerp(arm_rot, weight)
	_skeleton.set_bone_pose_rotation(arm, arm_rot)
	# the forearm, under the upper arm's new pose
	var arm_g2 := parent_g * Transform3D(Basis(arm_rot), arm_local.origin)
	var fore_g := arm_g2 * fore_local
	var fore_dir := (fore_g * hand_local.origin - fore_g.origin).normalized()
	var fore_new := Basis(Quaternion(fore_dir, (right * fore.x + up * fore.y + ahead * fore.z).normalized())) * fore_g.basis
	var fore_rot := (arm_g2.basis.orthonormalized().inverse() * fore_new.orthonormalized()).get_rotation_quaternion()
	fore_rot = fore_local.basis.get_rotation_quaternion().slerp(fore_rot, weight)
	_skeleton.set_bone_pose_rotation(forearm, fore_rot)


# =====================================================================
# The thrown chain
# =====================================================================

func _build_chain_view() -> void:
	var link := TorusMesh.new()
	link.outer_radius = LINK_WIDE / 2.0
	link.inner_radius = LINK_WIDE / 2.0 - LINK_WIRE
	link.rings = 16
	link.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = CHAIN_TEX
	mat.uv1_scale = Vector3(0.24, 0.115, 1.0)   # (the first link's tile: chain.py TILES, the tile's own margins)
	mat.uv1_offset = Vector3(0.005, 0.005, 0.0)
	mat.roughness = 0.9
	link.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = link
	mm.instance_count = int(ceil((CHAIN_MAX + CHAIN_OVER + 2.0) / LINK_PITCH))
	mm.visible_instance_count = 0
	_chain_view = MultiMeshInstance3D.new()
	_chain_view.multimesh = mm
	_chain_view.top_level = true
	_chain_view.visible = false
	add_child(_chain_view)


## The chain, from his right hand: whirling over his head in the wind-up (a spiral: see LASSO_LENGTH), uncurling from
## there as it is thrown, then straight to its head. Links along it, each turned 90 degrees from the one before.
func _show_chain() -> void:
	_chain_view.visible = _state != State.WALK and _state != State.PUNCH and _state != State.HIT
	if not _chain_view.visible:
		return
	_chain_view.global_transform = Transform3D.IDENTITY
	var hand := _bone_point("RightHand")
	var line := PackedVector3Array()
	if _state == State.THROW:
		var p := clampf(_state_t / THROW_WINDUP, 0.0, 1.0)
		var length := LASSO_LENGTH * smoothstep(0.0, 0.2, _state_t)
		var a := _lasso_angle()
		var lag := LASSO_LAG * (0.3 + 0.7 * p)
		for i in 25:
			var f := i / 24.0
			line.append(hand + _round(a - lag * f) * (length * f) + Vector3.UP * (0.12 * f))
		_lasso_tip = line[24]
	elif _state == State.CHAIN_OUT and _state_t < LASSO_UNCURL:
		var k := smoothstep(0.0, LASSO_UNCURL, _state_t)
		var bend := _lasso_tip.lerp((hand + _chain_head) / 2.0, k)
		for i in 17:
			var f := i / 16.0
			line.append(hand.lerp(bend, f).lerp(bend.lerp(_chain_head, f), f))
	else:
		line.append(hand)
		line.append(_chain_head)
	var mm := _chain_view.multimesh
	var n := 0
	var carry := LINK_PITCH * 0.5   # metres along the next piece to the next link's middle
	for j in line.size() - 1:
		var span := line[j + 1] - line[j]
		var length := span.length()
		if length < 0.0001:
			continue
		var along := span / length
		var side := along.cross(Vector3.UP)
		if side.length() < 0.01:
			side = Vector3.RIGHT
		side = side.normalized()
		var up := side.cross(along).normalized()
		while carry <= length and n < mm.instance_count:
			var normal := up if n % 2 == 0 else side
			var across := along.cross(normal).normalized()
			# the torus lies in its XZ plane: X along the chain (stretched to a link's length), Y its axis
			var b := Basis(along * (LINK_LONG / LINK_WIDE), normal, across)
			mm.set_instance_transform(n, Transform3D(b, line[j] + along * carry))
			n += 1
			carry += LINK_PITCH
		carry -= length
	mm.visible_instance_count = n
