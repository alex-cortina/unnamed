class_name WandererSkinned
extends Node3D
## The wanderer as an imported, rigged and animated model, with the file's own walk and
## run clips: the wanderer (wanderer_model_h.gd), the Meshy mesh rigged by Mixamo,
## assets/characters/wanderer_i/wanderer_i.glb, with Mixamo's "Run Forward" as its run (a sprint)
## and Mixamo's idle for standing.
## A Mixamo skeleton (its bone names).
##
## Every frame wizard.gd calls animate(), which poses the skeleton by hand, in order:
## 1. Locomotion: the walk and run clips, played in step with his real ground speed
##    (both at one shared phase, so the feet stay in step while they blend), eased
##    into standing when he stops (the idle clip if the model has one, else a calm
##    rest pose with a slow breath). The legs turn toward the way he moves
##    (backward: the walk plays in reverse), the spine turns the chest back to the aim.
##    Letting go of the keys while running plays the model's run-to-stop clip, if it has
##    one (H: Mixamo's "Run To Stop", "run_stop", braking on the left foot, and its mirror
##    "run_stop_right"; see stop_tick).
##    If the model has a "slash_heavy" clip (H: ActionForge's "Sword Heavy A", retargeted by
##    models/wanderer/scripts/heavy.py), it is the combo's first swing and plays on the
##    whole body here, over locomotion: a lunge moved by the clip's own root motion (see
##    heavy_tick). Clicked mid-sprint, its wind-up first plays on the upper body while the legs
##    run on, and the whole body goes over to it as the sprint's left foot plants.
## 2. The sword combo, if the model has "slash_1", "slash_2", ... clips (H: Mixamo's
##    "Sword And Shield Slash", split by models/wanderer/scripts/slash.py) and a sword
##    (add_sword): the playing swing's upper body (spine, neck, head, right arm) laid over
##    locomotion; the legs and the left arm stay locomotion's. See request_slash.
## 3. The fire arm: wizard.gd's cast pose (the quarterback hold while charging, the
##    overhand throw) laid over the clip on the left arm, and its body twist on the
##    spine; the right arm reaches toward the target for balance (not while swinging).
## 4. The sword hand's fist (fixed curls on the thumb and index chains).
## The poses are computed here rather than by an AnimationTree, so the hand is final
## when the caster reads it in the same frame (left_hand).
##
## Its parts: WandererRig (the skeleton and this frame's pose, shared), AnimClip (one clip, sampled by hand),
## HeavySwing (one whole-body swing's timings), WandererSword (the sword: its coming and going, the carry pose, the
## dash attack's arm) and WandererSounds (footsteps and the sword's whoosh). This file keeps locomotion, the
## run-to-stop, the fire arm, and the swings' timing (the combo, the heavy swings, the dash attack, the special).
##
## He faces +Z; his left side (the fire arm) is +X.

const SHADER := preload("res://shaders/lit_actor_gltf.gdshader")
const CLOAK_SHADER := preload("res://shaders/lit_cloak_gltf.gdshader")  # (a "cloak" mesh: kept off the limbs)

# ----- locomotion -----
const WALK_CLIP := &"walking"
const RUN_CLIP := &"running"
const WALK_SPEED := 1.45        # m/s: how fast the walk clip's feet pass under him at 1x
const RUN_SPEED := 4.5          # (G's run; a model with another run sets run_stride)
const WALK_DROP := 0.028        # G's clips hold the feet a little above the ground: lower him
const RUN_DROP := 0.012         # (a model built with other drops passes its own to _init)
const ANIM_SPEED_MAX := 6.5     # a dash does not spin the legs any faster than this
const STAND_BELOW := 0.9        # m/s: below this he eases toward standing
const LEG_TURN_MAX := deg_to_rad(90.0)  # the legs turn this far toward the way he moves ...
const CHEST_TURN_MAX := deg_to_rad(60.0)  # ... and the chest turns back toward the aim this far
const BACK_ENTER := deg_to_rad(105.0)   # moving further round than this from the aim: walk backward
const BACK_LEAVE := deg_to_rad(80.0)
const SPINE_SHARE: Array[float] = [0.3, 0.65, 1.0]  # of the body turn, reached by Spine, Spine1, Spine2
const BREATH_RATE := 1.7        # radians per second
const ARM_BLEND_RATE := 11.0    # how fast the cast pose takes over the left arm (and lets go)

# ----- run to stop -----
const STOP_CLIP := &"run_stop"              # starts at run phase STOP_ENTRY: the right foot pushing off, the left swinging through
const STOP_CLIP_RIGHT := &"run_stop_right"  # the same mirrored (braking on the right foot): half a cycle later
const STOP_ENTRY := 0.925       # (mstop.py prints it: ENTRY)
const STOP_SPEED := 5.2         # m/s: the running speed the clip was made for (Wizard.MOVE_SPEED)
const STOP_MIN_SPEED := 3.8     # letting go of the keys faster than this plays it; slower just eases to standing
const STOP_WAIT := 0.47         # of a cycle: before an entry, keep running to it ...
const STOP_SKIP := 0.03         # ... after one, start the clip that far in (only a little: its brake step comes at once)
const STOP_IN := 0.06           # seconds: the blend into the clip (smooth, and done before its brake step lands) ...
const STOP_LAND := 0.1          # ... at this many seconds into the clip (mstop.py: TIMING, brake step)
const STOP_OUT := 0.15          # seconds: the clip ends holding the idle's first frame still; it eases into the idle clip there
const STOP_CANCEL_RATE := 14.0  # new input: back to locomotion (about 0.15 s)

# ----- arms -----
const WRIST_COCK := -0.5        # the fire hand bends back (palm up under the flame) in the hold
# (the right arm, charging: _pose_right_arm's BAL_UPPER and BAL_FORE)

# ----- sword combo -----
const SLASH_CLIP := "slash_%d"  # slash_1, slash_2, ...: each swing's last frame is the next one's first
const SLASH_IN := 0.08          # s: a swing takes over the upper body from locomotion ...
const SLASH_OUT := 0.1          # ... and gives it back when the combo stops
const SLASH_QUEUE_FROM := 0.0   # of a swing: a click from here on queues the next swing (earlier ones are dropped; 0: any
                                # click while it plays, as in Hades: the input is buffered)
const SLASH_GRACE := 0.25       # s after a swing ends: a click still goes on to the next swing; later, back to the first
                                # (the upper-body swings; a heavy combo goes on while its swing still plays)
## The bones a swing drives (the legs, hips and left arm stay locomotion's).
const SLASH_BONES: Array[String] = ["Spine", "Spine1", "Spine2", "Neck", "Head", "RightShoulder", "RightArm", "RightForeArm", "RightHand"]
const GRIP_BLEND := 0.1  # s: the sword goes over between the swing's grip and the carry (either way) at least this long

# ----- the heavy first swing (whole body, with a lunge) -----
const HEAVY_CLIP := &"slash_heavy"  # ends in the idle's first frame, held still for its last moment
const HEAVY_IN := 0.09          # s: the whole body goes over to it from locomotion (and his speed to the clip's) ...
const HEAVY_IN_MOVING := 0.14   # ... or this long when he was moving (from the pose he had at the click, held)
const HEAVY_MOVING := 1.0       # m/s: faster than this at the click, he was moving
const HEAVY_CHAIN_IN := 0.08    # s: a heavy swing going on from the one before blends in from that one's pose
const HEAVY_NEXT := "slash_heavy_%d"  # the combo's next heavy swings: slash_heavy_2, slash_heavy_3, ...
const SPECIAL_CLIP := &"slash_special"  # the sword special (key Q): see add_special_swing
const DASH_CLIP := &"slash_dash"  # the dash attack (a click during a dodge or just after): see add_dash_swing
const COMBO_KEEP := 1.0         # s after moving cut a swing short: a click still goes on with the combo
const HEAVY_OUT := 0.12         # s of the clip's end: it eases into the idle clip there
const HEAVY_CANCEL_RATE := 14.0 # cut short (move input after heavy_free, a dash): back to locomotion (about 0.15 s)
const HEAVY_AIM_RATE := 30.0    # the facing settles onto the locked lunge direction

# ----- the heavy swing from a sprint: he winds up on the run (see heavy_tick) -----
const RUN_LAND_LEFT := 0.28     # run phase: the sprint's left foot lands (the clip's plant is its left foot too)
const RUN_CONTACT := Vector2(-0.02, 0.19)  # of a cycle around each landing (left, and right half a cycle on): a foot is down
const HEAVY_RUN_MIN := 3.8      # m/s: clicked running forward faster than this, the wind-up plays on the run ...
const HEAVY_RUN_AIM := deg_to_rad(100.0)  # ... if the aim is no further round than this from the way he runs
const HEAVY_SKIP := 0.12        # s (clip): to meet the sprint's left step, the wind-up may start this far in; else it
                                # waits for the next step, starting slowly (or after a short wait)
const HEAVY_UPPER_IN := 0.08    # s: the wind-up takes over the upper body
const HEAVY_HAND := 0.16        # s before the plant: the whole body (legs too) goes over to the clip
const HEAVY_SLOW := 0.1         # s before the plant: his speed goes over to the clip's (in the air, the last moment
                                # before the foot lands) ...
const HEAVY_KEEP := 0.12        # ... all but this much of his running speed over the clip's ...
const HEAVY_BRAKE := 0.08       # ... which is braked away over these seconds after the plant (the braking foot skids a little)
const HEAVY_STEER := 9.0        # rad/s: his run turns toward the lunge while both feet are off the ground
const HEAVY_REACH_LIFT := 0.4   # see _tick_locomotion: the front foot's height over the floor per metre it is short of its plant
const HEAVY_UNLEAN := Vector2(0.17, 0.05)  # s before the plant: his running lean goes, between these (see heavy_blend)


## Where the flame sits: his left wrist, moved every frame (the caster reads it).
var left_hand: Node3D
var _palm_local := Vector3.ZERO  # (left_palm: the way the left palm faces, in the hand bone's own frame)
## Metres he covers in one cycle of the run clip (its planted foot stays put); 0: RUN_SPEED
## times the clip's length (G's run). A model sets these after new().
var run_stride := 0.0
## Ground speeds (m/s) between which the walk hands over to the run: below x only the walk
## plays, above y only the run.
var run_blend := Vector2(WALK_SPEED, RUN_SPEED)
## Turns the feet forward while running (the run clip lands toe-out), in degrees (x: left
## leg, y: right leg): the thigh rolls in about its own line, then the foot turns in about
## the vertical through the ankle (so heel and toes keep their height). Added live on top of
## the blended pose, fading with the run; the clips themselves are untouched.
var toe_in_hip := Vector2.ZERO
var toe_in_foot := Vector2.ZERO
const FACE_VOID := "FaceVoid"
const HIPS_TO_HEAD := 0.622  # metres from the hips bone to the head bone on the 1.85 m wanderer
const KNEE_FADE := Vector2(20.0, 45.0)  # degrees of knee bend: the thigh twist is full below x, gone above y
const TUCK_BEND := Vector2(45.0, 120.0)  # degrees of knee bend over which swing_tuck comes in
## Degrees (x: left leg, y: right leg) the thigh turns outward when the knee is bent deep in the
## run's swing, which tucks a foot that flicks out sideways back under him.
var swing_tuck := Vector2.ZERO
## Calm arms (a body whose mantle hangs over the upper arms, wanderer I): while he walks, runs or stops, both arms'
## collarbones and upper arms swing only this share of the clip's swing, the rest toward the idle's hanging arm (as the
## sword arm's carry does). 1: the clips as they are. Measured 2026-10-02 on the run: the arms' full swing took them
## through the mantle (up to 460 points of an upper arm per frame, 19 cm deep); at 0.4 about as much as standing still.
var calm_arms := 1.0
## ... and the forearms' swing about the idle's, times this (so the run keeps its drive in the elbows; 1: as the clip).
var calm_elbows := 1.0
## Running, the hands close a little (a body with finger bones, wanderer I; 0: off, 1: RUN_FIST_DEG): each finger bone
## curls toward the palm by its angle there, as much as he runs. Its index bones bend all four fingers.
var run_fist := 0.0
const RUN_FIST_BONES: Array[String] = ["HandIndex1", "HandIndex2", "HandIndex3", "HandThumb2", "HandThumb3"]
const RUN_FIST_DEG: Array[float] = [15.0, 15.0, 8.0, 6.0, 6.0]
var _fist_bones := PackedInt32Array()
var _fist_axes: Array[Vector3] = []   # each one's curl axis, in its own rest frame
var _fist_deg := PackedFloat32Array()
var _fist_left: Array[bool] = []  # (each of _fist_bones: on the left hand)
var _calm_ref: Array[Quaternion] = []  # the idle's first frame: left shoulder, upper arm, forearm, right ones

var _body: Node3D  # the glb instance; turns with the legs
var rig: WandererRig  # the skeleton, its rest pose, this frame's pose (wanderer_rig.gd)
var _walk: AnimClip
var _run: AnimClip
var _idle: AnimClip  # null: he stands in the rest pose and breathes
var _stops: Array[AnimClip] = []  # run_stop and run_stop_right, or empty
var _walk_drop := WALK_DROP
var _run_drop := RUN_DROP

var _thigh_axis: Array[Vector3] = []  # left, right: each thigh's own long axis (its local space)
var _hip_in := PackedFloat32Array([1.0, 1.0])   # which way (+1/-1) turns that leg's toes in, ...
var _foot_in := PackedFloat32Array([1.0, 1.0])  # ... fixed once from the rest pose

var _phase := 0.0
var _balance_on := false   # the right arm out to balance the left's cast (_pose_right_arm)
var _cloth: ClothCape  # the back cape's real cloth, or null (ClothCape)
var _sounds: WandererSounds  # his footsteps and the sword's whoosh
const DASH_ID := 99   # the dash attack's id for the whoosh (the combo's swings: their index)
## A foot just landed (its footstep played).
signal stepped
## The sword special's strike (its peak): its wave goes out now (wizard.gd).
signal special_struck
var _run_amount := 0.0
var _move := 0.0
var _leg_yaw := 0.0
var _backward := false
var _arm_w := 0.0
var _left_fingers := PackedInt32Array()  # (_open_left_hand)
var _breath := 0.0
var _idle_phase := 0.0

enum Stop { NONE, WAIT, PLAY }
## Set by stop_tick while the run-to-stop moves him: the velocity to use this frame.
var stop_velocity := Vector3.ZERO
var _stop := Stop.NONE
var _stop_clip: AnimClip
var _stop_t := 0.0      # seconds into _stop_clip
var _stop_in := 0.0     # seconds since _stop_clip started
var _stop_in_len := STOP_IN  # how long its blend in takes (shorter when it starts late)
var _stop_entry := 0.0  # WAIT: the run phase to reach before the clip starts
var _stop_w := 0.0      # how much of the pose the clip has
var _stop_dir := Vector3.ZERO  # world: the way he was running
var _stop_scale := 1.0  # his speed over STOP_SPEED: the clip's steps are scaled by it
var _had_input := false  # move keys held at the last stop_tick

## The combo's speed: 1 plays the swings at the pace of the source clip (a model sets it).
var slash_speed := 1.0
## The slash clips' keys are stored this many times slower than the source clip ran (slash.py:
## one key per source frame, at the blend's 24 fps). A model sets it.
var slash_key_rate := 1.0
var _slashes: Array[AnimClip] = []  # slash_1, slash_2, ... or empty (no combo)
var _slash_bones := PackedInt32Array()
var _w: Wizard  # (his: for the editor's move_clock)
var _slash_i := -1         # the swing playing (or last played)
var _slash_t := 0.0        # seconds into its clip (clip time: slash_key_rate times slower than real)
var _slash_on := false     # a swing is playing
var _slash_queued := false # the next swing starts where this one ends
var _slash_since := 0.0    # seconds since the last swing ended
var _slash_amount := 0.0   # 0..1, linear: how far the upper body has gone over to the swing ...
var _slash_w := 0.0        # ... and eased: the weight of the swing's pose
var _sword: WandererSword        # the sword in his hand, or null (add_sword)
var _heavy_arm_s := 0.0           # how much the heavy swing has the sword arm, eased (GRIP_BLEND)

## The heavy swing's pace: 1 plays it at the source clip's own speed (a model sets these).
var heavy_speed := 1.0
## Its keys are stored this many times slower than the source ran (heavy.py: KEY_RATE).
var heavy_key_rate := 1.0
## Seconds into it (at its own pace) from which new move input cuts its tail short ...
var heavy_free := 0.0
## ... and from which a queued next swing starts (laid over its recovery, which goes on in the legs).
var heavy_chain := 0.0
## Seconds into it (at its own pace) between which the blade cuts (its trail glows): not its wind-up
## or its recovery, whose body turns also swing the blade fast.
var heavy_strike := Vector2.ZERO
## Set by heavy_tick while the clip moves him: his velocity this frame.
var heavy_velocity := Vector3.ZERO
## ... of which its forward push (a swing's lunge, see add_dash_swing), alone: added on top of a dodge's own speed.
var heavy_lunge_velocity := Vector3.ZERO
var _heavy_lunge := 0.0
var _heavy_lunge_t := Vector2.ZERO
## The world yaw he lunges and faces along (the aim at the click), while heavy_holds_aim().
var heavy_yaw := 0.0
var _heavy_swings: Array[HeavySwing] = []  # add_heavy, then add_heavy_swing: the combo's first swings
var _heavy_next: Array[AnimClip] = []  # the slash_heavy_2, ... clips, for add_heavy_swing
var _dash_clip: AnimClip              # the dash attack's clip (DASH_CLIP), for add_dash_swing
var _special_clip: AnimClip           # the sword special's clip (SPECIAL_CLIP), for add_special_swing
var _special_i := -1              # its place in _heavy_swings, or -1: none
var _special_struck := false      # its strike (its peak) has come, this time it plays
var _dash_i := -1                 # the dash attack's place in _heavy_swings (after the combo's), or -1: none
var _heavy_chained := false  # it went on from the heavy swing before: blending in from that one's pose
var _heavy_goes_on := false  # the pending swing goes on with the combo (else it starts it over)
## Set by wizard.gd while he dodges (the combo's windows wait).
var dodging := false
## True from a dodge's start until DASH_ATTACK_GRACE after it (wizard.gd): a click then
## gives the dash attack, not the combo (a click at the very end of a dodge still counts).
var dash_window := false
var _kept := -1          # the combo's swing a dodge cut short (the next one may still follow), or -1
var _kept_since := 0.0   # s since that dodge ended
var _heavy_out_pos: Array[Vector3] = []  # the heavy swing's pose this frame (what the next one blends in from)
var _heavy_out_rot: Array[Quaternion] = []
var _heavy: AnimClip                  # null: no heavy swing (the combo starts with slash_1); the playing one's
var _heavy_first := false         # add_heavy: the combo's first swing is the heavy one
var _heavy_pending := false       # a click asked for it; heavy_tick starts it
var _heavy_on := false            # the clip plays (and its root motion moves him)
var _heavy_t := 0.0               # clip time (heavy_key_rate times slower than real)
var _heavy_in := 0.0              # seconds since it started
var _heavy_w := 0.0               # how much of the pose it has
var _heavy_entry := Vector3.ZERO  # his velocity when it started (eased into the clip's)
var _heavy_hips_yaw := 0.0        # its hips' turn about the vertical (skeleton space), this frame
var _heavy_in_len := HEAVY_IN     # s: this one's blend in (HEAVY_IN, or HEAVY_IN_MOVING)
var _from_pos: Array[Vector3] = []  # locomotion's last pose before it (held while it blends in)
var _from_rot: Array[Quaternion] = []
## Real seconds from the click to its strike (heavy_peak): the wind-up plays faster to get there, easing into
## the clip's own pace by the strike (0: at its own pace). The same standing or moving.
var heavy_startup := 0.0
## Seconds into it (at its own pace) at which the strike peaks (the hand's fastest).
var heavy_peak := 0.0
## ... and at which it starts playing (a combo's later swing: its clip holds the swings before it, so its feet
## and hips are solved as theirs are, and it starts where the one before chains).
var heavy_start := 0.0
## ... and at which its gather into the idle starts. For heavy_hold real seconds from there a click still goes on to
## the combo's next swing, which starts at the same moment of its own clip (from heavy_chain up to heavy_freeze: the
## same pose). Later the combo starts over. 0: no next.
## A combo swing does not stop there (it did, heavy_hold s: the user saw a single swing pause, 2026-10-04): the gather
## plays slower, starting at half its even pace, so that it ends when it ended before (see heavy_tick). A click in
## the window blends in from where the gather is by then (HEAVY_IN_MOVING). The dash attack (heavy_recover_speed set)
## still holds still at its full reach.
var heavy_freeze := 0.0
var heavy_hold := 0.0
## ... and how fast it plays after that (0: heavy_speed).
var heavy_recover_speed := 0.0
var _heavy_held := 0.0  # s since it came to that stance
## Seconds into it (at its own pace) at which its front (left) foot lands, before the strike: clicked
## mid-sprint, the whole body goes over to it there (a model sets it; 0: always as from standing).
var heavy_plant := 0.0
## ... and at which its back (right) foot has lifted off, to come through into the lunge.
var heavy_back_lift := 0.0
var _heavy_run := false           # it started from a sprint: the wind-up plays on the upper body while he runs
var _heavy_u := 0.0               # how much of the upper body the wind-up has, before the plant
var _back_leg := PackedByteArray()  # 1 for the bones of the right leg (the clip's back leg)
var _run_tau := 0.0               # seconds since it started
var _run_d := 0.0                 # ... when the plant comes (the sprint's left foot lands then)
var _run_wait := 0.0              # ... when the wind-up starts
var _run_a := 0.0                 # the wind-up's ease into the clip's own pace (see _run_clip_time)
var _run_speed := 0.0             # m/s: his running speed at the click
var _run_cycle := 1.0             # seconds per run cycle at that speed
var _run_dir := Vector3.ZERO      # world: the way he runs (turning toward heavy_yaw)


## `scene`: the glb (with the clips "walking" and "running"); `idle_clip`: its standing
## clip, or empty for the rest pose; the drops lower his hips while walking / running.
func _init(scene: PackedScene, idle_clip: StringName = &"", walk_drop: float = WALK_DROP, run_drop: float = RUN_DROP) -> void:
	name = "WandererSkinned"
	_walk_drop = walk_drop
	_run_drop = run_drop
	_body = scene.instantiate() as Node3D
	add_child(_body)
	var skeleton: Skeleton3D = null
	for n in _body.find_children("*", "Skeleton3D", true, false):
		skeleton = n as Skeleton3D
	rig = WandererRig.new(skeleton, _body.scene_file_path)
	MovePlayer.on(skeleton, "wanderer", move_clock)  # (the animation editor: his moves, and the user's changes to them)
	var player: AnimationPlayer = null
	for n in _body.find_children("*", "AnimationPlayer", true, false):
		player = n as AnimationPlayer
	_walk = AnimClip.new(player.get_animation(WALK_CLIP), rig.skeleton)
	_run = AnimClip.new(player.get_animation(RUN_CLIP), rig.skeleton)
	if idle_clip != &"":
		_idle = AnimClip.new(player.get_animation(idle_clip), rig.skeleton)
	if player.has_animation(STOP_CLIP) and player.has_animation(STOP_CLIP_RIGHT):
		_stops = [AnimClip.new(player.get_animation(STOP_CLIP), rig.skeleton), AnimClip.new(player.get_animation(STOP_CLIP_RIGHT), rig.skeleton)]
	while player.has_animation(StringName(SLASH_CLIP % (_slashes.size() + 1))):
		_slashes.append(AnimClip.new(player.get_animation(StringName(SLASH_CLIP % (_slashes.size() + 1))), rig.skeleton))
	if player.has_animation(HEAVY_CLIP):
		_heavy = AnimClip.new(player.get_animation(HEAVY_CLIP), rig.skeleton)
		if player.has_animation(DASH_CLIP):
			_dash_clip = AnimClip.new(player.get_animation(DASH_CLIP), rig.skeleton)
		if player.has_animation(SPECIAL_CLIP):
			_special_clip = AnimClip.new(player.get_animation(SPECIAL_CLIP), rig.skeleton)
		while player.has_animation(StringName(HEAVY_NEXT % (_heavy_next.size() + 2))):
			_heavy_next.append(AnimClip.new(player.get_animation(StringName(HEAVY_NEXT % (_heavy_next.size() + 2))), rig.skeleton))
	if player.has_animation(CAST_CLIP):
		_cast_clip = AnimClip.new(player.get_animation(CAST_CLIP), rig.skeleton)
		_cast_knuckle = rig.find("LeftHandIndex1")
		# its rotations of the left collarbone and the bones under it only (the export fills the other bones' tracks with
		# the rest pose; the bones keep their own lengths)
		for i in _cast_clip.bones.size():
			var bone := _cast_clip.bones[i]
			var up := bone
			while up >= 0 and up != rig.left[0]:
				up = rig.parent[up]
			if up >= 0 and _cast_clip.is_rot[i] and not _cast_bones.has(bone):
				_cast_bones.append(bone)
				_cast_last.append(rig.rest_rot[bone])
	player.queue_free()  # the clips are sampled by hand (see animate)

	for n in rig.skeleton.find_children("*", "MeshInstance3D", true, false):
		setup_mesh(n as MeshInstance3D)
	WandererCape.add(rig)  # (cloth physics, on a body with cape chains)
	_cloth = ClothCape.make(rig)  # (real cloth for the cape's chains: ClothCape.CHAINS; the springs skip them)
	WandererCape.add_limb_push(rig)  # (the cloak drawn off his limbs, on a body with a "cloak" mesh)

	_from_pos = rig.rest_pos.duplicate()
	_from_rot = rig.rest_rot.duplicate()
	_heavy_out_pos = rig.rest_pos.duplicate()
	_heavy_out_rot = rig.rest_rot.duplicate()

	_back_leg.resize(rig.n)
	for i in rig.n:
		var b := i
		while b >= 0 and b != rig.legs[1][0]:
			b = rig.parent[b]
		_back_leg[i] = 1 if b >= 0 else 0
	for side in 2:
		var leg := rig.legs[side]
		var inward := -rig.to_left if side == 0 else rig.to_left
		var toe_rest := rig.rest_global[leg[3]].origin - rig.rest_global[leg[2]].origin
		_thigh_axis.append(rig.rest_pos[leg[1]].normalized())
		var thigh_world := (rig.rest_global[leg[0]].basis * _thigh_axis[side]).normalized()
		_hip_in[side] = 1.0 if (Basis(thigh_world, 0.1) * toe_rest).dot(inward) > toe_rest.dot(inward) else -1.0
		_foot_in[side] = 1.0 if (Basis(rig.up, 0.1) * toe_rest).dot(inward) > toe_rest.dot(inward) else -1.0

	_sounds = WandererSounds.new()
	add_child(_sounds)

	left_hand = Node3D.new()
	left_hand.name = "LeftHand"
	left_hand.top_level = true
	add_child(left_hand)
	if not _slashes.is_empty():
		for b in SLASH_BONES:
			_slash_bones.append(rig.bone(b))


## The model's material, as the project's lit actor material (see GLTF in
## lit.gdshaderinc): lit by the scene's lights, hemisphere and fog like everything else.
## Also used for other imported models (zombie.gd).
static func setup_mesh(mi: MeshInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for s in mi.mesh.get_surface_count():
		var m := ShaderMaterial.new()
		m.shader = CLOAK_SHADER if mi.name.begins_with("cloak") else SHADER
		var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
		if src != null:
			m.set_shader_parameter("albedo", src.albedo_color)
			if src.albedo_texture != null:
				m.set_shader_parameter("use_map", true)
				m.set_shader_parameter("map", src.albedo_texture)
			if src.normal_enabled and src.normal_texture != null:
				m.set_shader_parameter("use_normal_map", true)
				m.set_shader_parameter("normal_map", src.normal_texture)
		mi.set_surface_override_material(s, m)


# =====================================================================
# Animation
# =====================================================================

## Poses him for this frame from the player's state (wizard.gd calls it after the
## cast pose is updated), then moves left_hand to the wrist.
## The move he is in, for the animation editor (MovePlayer): [its name, s into it]. A cast by its kind and its own
## clock; a sword swing by its place in the combo and its clip's time; a dodge; the run's stop. Walking and running
## (the user's ask, 2026-10-16: "it should even show when I'm in a running animation") are one stride each, its time
## the stride's phase, so a change rides on every stride; standing, the idle's breath.
func move_clock() -> Array:
	if casting():
		return ["cast_" + String(cast_kind), _cast_t]
	if _heavy_on:
		return ["swing_%d" % _slash_i, _heavy_t / heavy_key_rate]
	if _slash_on:
		return ["swing_%d" % _slash_i, _slash_t / slash_key_rate]
	if _w != null and _w.caster.charging:  # (the fireball: held over his head, then thrown)
		return ["fireball_charge", -1.0]
	if _w != null and _w.caster.throw_t >= 0.0:
		return ["fireball_throw", _w.caster.throw_t]
	if _w != null and _w.dodging():
		return ["dodge", -1.0]
	if _stop == Stop.PLAY and _stop_clip != null:
		return ["run_stop", _stop_t]
	if _move > 0.3:
		var running := _run_amount >= 0.5 and _run != null
		var clip := _run if running else _walk
		var stride := clip.length if clip != null else 1.0
		if _backward:  # (the phase runs back: its time counts the other way, so it still goes forward)
			return ["walk_back", (1.0 - _phase) * stride]
		return ["run" if running else "walk", _phase * stride]
	if _idle != null:
		return ["idle", _idle_phase * _idle.length]
	return ["", 0.0]


func animate(dt: float, w: Wizard) -> void:
	_w = w
	_yaw = w.yaw
	_tick_locomotion(dt, w)
	_tick_slash(dt)
	var cut := cut_progress()
	_sounds.swing_tick(dt, cut, DASH_ID if dash_swing() else _slash_i, _cut_seconds_guess() if cut >= 0.0 else 0.0)
	rig.compute_globals()
	_toe_in()
	var cp := w.cast_pose
	var arm_on := w.caster.charging or w.caster.throw_t >= 0.0
	_balance_on = w.caster.charging  # (the right arm's balancing pose only for the charged fireball: the boulder throw
	                                 # leaves it down, as the walk has it; the user's call)
	_arm_w = U.damp(_arm_w, 1.0 if arm_on else 0.0, ARM_BLEND_RATE, dt)
	var body := _cast_body(_cast_t + dt)
	if body != Vector2.ZERO:
		cp = cp.duplicate()
		cp[Wizard.P.TWIST] += body.x
		cp[Wizard.P.LEAN] += body.y
	_turn_spine(cp)
	rig.compute_globals()
	_pose_left_arm(cp)
	_cast_palm = 0.0
	_cast_hand = 0.0
	_pose_cast(dt)
	if _w != null and _w.caster.throw_t >= 0.0:  # (the fire throw's push: the hand opens flat as it drives ahead)
		var tt := _w.caster.throw_t
		var flat := smoothstep(0.0, Wizard.THROW_RELEASE, tt) * (1.0 - smoothstep(Wizard.THROW_FOLLOW, Wizard.THROW_END, tt))
		_cast_hand = maxf(_cast_hand, flat)
		_cast_palm = maxf(_cast_palm, flat)
		_push_palm(smoothstep(0.03, Wizard.PUSH_TIME, tt) * (1.0 - smoothstep(Wizard.THROW_FOLLOW, Wizard.THROW_END, tt)))
	_open_left_hand(_cast_hand)  # (relaxed, never the clip's fist, all through the cast ...)
	_spread_left_hand(_cast_palm)  # (... then flat as the palm opens)
	_pose_right_arm(cp)
	if _sword != null:
		_sword.pose_fist()
	_run_clench()
	rig.compute_globals()
	if _sword != null:
		_sword.pose_carry(_run_amount)
		# (after the carry, which may still be fading out as it starts: the dash attack's arm wins)
		_sword.dash_arm(dt, _heavy_on and _dash_i >= 0 and _slash_i == _dash_i, _heavy_in, _heavy_t / heavy_key_rate,
			_arm_w, dash_aim_on, dash_aim)
	_pose_push()  # (both arms, over the sword's carry and fist)
	rig.swing_cape(dt)
	rig.swing_flaps(dt)
	rig.apply()
	if _cloth != null:
		_cloth.step(dt)  # (after the pose: the cape's chains turned to run through the cloth)
	left_hand.global_position = rig.skeleton.global_transform * rig.global[rig.left[3]].origin


func _tick_locomotion(dt: float, w: Wizard) -> void:
	var local_vel := Basis(Vector3.UP, w.yaw).inverse() * Vector3(w.vel.x, 0.0, w.vel.z)
	var speed := local_vel.length()

	# which way the legs walk: toward the movement, or backward away from it (while
	# stopping: the way he was running, so the planted feet stay put)
	var leg_target := 0.0
	var stopping := _stop != Stop.NONE
	var run_on := _heavy_on and _heavy_run and _run_tau < _run_d  # winding up on the run: the legs sprint on
	if run_on:
		speed = _run_speed
		_backward = false
		var run_local := Basis(Vector3.UP, w.yaw).inverse() * _run_dir
		_leg_yaw = atan2(run_local.x, run_local.z)  # (exactly the way he runs, while the facing turns to the aim)
	elif _heavy_on:
		speed = 0.0  # the heavy swing moves him on its own clip: under it, locomotion stands, facing the aim
	if not run_on and (speed > 0.3 or stopping):
		var dir := Basis(Vector3.UP, w.yaw).inverse() * _stop_dir if stopping else local_vel
		var ang := atan2(dir.x, dir.z)
		if not stopping:
			if _backward and absf(ang) < BACK_LEAVE:
				_backward = false
			elif not _backward and absf(ang) > BACK_ENTER:
				_backward = true
		if _backward:
			ang = wrapf(ang + PI, -PI, PI)
		leg_target = clampf(ang, -LEG_TURN_MAX, LEG_TURN_MAX)
	if not run_on:
		_leg_yaw = U.angle_damp(_leg_yaw, leg_target, 9.0, dt)
	_body.rotation.y = _body_yaw()

	# walk <-> run by speed; the shared phase advances by ground covered / stride
	var s := minf(speed, ANIM_SPEED_MAX)
	_run_amount = U.damp(_run_amount, clampf((s - run_blend.x) / (run_blend.y - run_blend.x), 0.0, 1.0), 10.0, dt)
	var stride := lerpf(WALK_SPEED * _walk.length, _run_cycle_length(), _run_amount)
	var was := _phase
	if run_on:
		_phase = fposmod(_phase + dt / _run_cycle, 1.0)  # (on the schedule heavy_tick set: the left foot lands at the plant)
	else:
		_phase = fposmod(_phase + (-1.0 if _backward else 1.0) * s / stride * dt, 1.0)
	# (under a playing run-to-stop he is standing: its end hands over to the idle, and its own
	# steps must not show the walk)
	_move = U.damp(_move, 0.0 if _stop == Stop.PLAY else clampf(s / STAND_BELOW, 0.0, 1.0), 10.0, dt)
	if _stop != Stop.PLAY and _move > 0.3:   # (the run-to-stop plays its own brake step)
		var plants := WandererSounds.STEP_WALK.lerp(WandererSounds.STEP_RUN, _run_amount)
		for side in 2:
			if _passed(was, _phase, plants[side]):
				_footstep()
	_breath += dt * BREATH_RATE
	if _idle != null:
		_idle_phase = fposmod(_idle_phase + dt / _idle.length, 1.0)

	# walk, blended toward run
	for i in rig.n:
		rig.pos[i] = rig.rest_pos[i]
		rig.rot[i] = rig.rest_rot[i]
		rig.pos_b[i] = rig.rest_pos[i]
		rig.rot_b[i] = rig.rest_rot[i]
	_walk.sample(_phase, rig.pos, rig.rot)
	if _run_amount > 0.001:
		_run.sample(_phase, rig.pos_b, rig.rot_b)
		for i in rig.n:
			rig.pos[i] = rig.pos[i].lerp(rig.pos_b[i], _run_amount)
			rig.rot[i] = rig.rot[i].slerp(rig.rot_b[i], _run_amount)
	rig.pos[rig.hips].y -= lerpf(_walk_drop, _run_drop, _run_amount)
	# ... and toward standing (the rest pose, breathing) when slow
	if _move < 0.999:
		_stand_pose()
		for i in rig.n:
			rig.pos[i] = rig.pos_b[i].lerp(rig.pos[i], _move)
			rig.rot[i] = rig.rot_b[i].slerp(rig.rot[i], _move)
	# ... and toward the run-to-stop clip while it plays (and while it lets go)
	if _stop == Stop.PLAY:
		var fade := clampf((_stop_clip.length - _stop_t) / STOP_OUT, 0.0, 1.0)
		_stop_w = smoothstep(0.0, _stop_in_len, _stop_in) * fade * fade * (3.0 - 2.0 * fade)
	else:
		_stop_w = U.damp(_stop_w, 0.0, STOP_CANCEL_RATE, dt)
	if _stop_w > 0.001 and _stop_clip != null:
		rig.to_rest(rig.pos_c, rig.rot_c)
		_stop_clip.sample_at(_stop_t, rig.pos_c, rig.rot_c)
		for i in rig.n:
			rig.pos[i] = rig.pos[i].lerp(rig.pos_c[i], _stop_w)
			rig.rot[i] = rig.rot[i].slerp(rig.rot_c[i], _stop_w)
	_calm_arms()
	# ... and toward the heavy swing, on the whole body (in the aim's frame: the legs turn to it as it comes in).
	# From a sprint, its wind-up first plays on the upper body alone (as swings 2 and 3 do) while the legs run
	# on; the whole body goes over to it just before its plant, as the sprint's same foot lands.
	if _heavy == null:
		return
	if not _heavy_on:
		for i in rig.n:  # (kept: the pose it blends in from)
			_from_pos[i] = rig.pos[i]
			_from_rot[i] = rig.rot[i]
	var held := false  # blending in from the held pose
	var mix := 0.0     # ... by this much (else from locomotion's, by _heavy_w)
	if _heavy_on:
		var fade := clampf((_heavy.length - _heavy_t) / (HEAVY_OUT * heavy_key_rate * _heavy_pace()), 0.0, 1.0)
		var take := smoothstep(0.0, _heavy_in_len, _heavy_in)
		held = not _heavy_run and take < 1.0
		_heavy_u = 0.0
		if _heavy_run:
			take = smoothstep(_run_d - HEAVY_HAND, _run_d, _run_tau)
			if run_on:
				_heavy_u = smoothstep(_run_wait, _run_wait + HEAVY_UPPER_IN, _run_tau)
		var out := fade * fade * (3.0 - 2.0 * fade)
		_heavy_w = out if _heavy_chained else take * out
		mix = take * out
	else:
		_heavy_w = U.damp(_heavy_w, 0.0, HEAVY_CANCEL_RATE, dt)
		_heavy_u = U.damp(_heavy_u, 0.0, HEAVY_CANCEL_RATE, dt)
	_body.rotation.y = _body_yaw()
	if _heavy_w <= 0.001 and _heavy_u <= 0.001:
		return
	rig.to_rest(rig.pos_c, rig.rot_c)
	_heavy.sample_at(_heavy_t, rig.pos_c, rig.rot_c)
	if _heavy_run and _heavy_t < heavy_back_lift * heavy_key_rate:
		# from the run, the back (right) leg does not stand behind him as in the clip's wind-up (it was off the
		# ground, running): it is already where the clip lifts it to come through
		rig.to_rest(rig.pos_b, rig.rot_b)
		_heavy.sample_at(heavy_back_lift * heavy_key_rate, rig.pos_b, rig.rot_b)
		for i in rig.n:
			if _back_leg[i]:
				rig.pos_c[i] = rig.pos_b[i]
				rig.rot_c[i] = rig.rot_b[i]
	var hips_fwd := (rig.rot_c[rig.hips] * rig.rest_rot[rig.hips].inverse()) * rig.fwd
	hips_fwd -= rig.up * hips_fwd.dot(rig.up)
	_heavy_hips_yaw = rig.fwd.signed_angle_to(hips_fwd, rig.up) if hips_fwd.length_squared() > 1e-6 else 0.0
	if _heavy_u > 0.001:
		# the upper body only: the lowest spine bone takes the clip's hips turn and undoes the run's own (its lean,
		# bob and sway), so the upper body stands as it does in the swing from a standstill and does not jump
		# at the hand-over. The left arm goes over too: left running, it pumps on the wound-up body and then
		# jumps to the clip's at the plant
		var spine_q := rig.rot[rig.hips].inverse() * rig.rot_c[rig.hips] * rig.rot_c[rig.spine[0]]
		for b in _slash_bones:
			rig.rot[b] = rig.rot[b].slerp(spine_q if b == rig.spine[0] else rig.rot_c[b], _heavy_u).normalized()
		for b in rig.left:
			rig.rot[b] = rig.rot[b].slerp(rig.rot_c[b], _heavy_u).normalized()
	if _heavy_w <= 0.001:
		return
	if held:
		# it blends in from the pose he had at the click, held still (a running stride does not go on under it)
		for i in rig.n:
			rig.pos[i] = _from_pos[i]
			rig.rot[i] = _from_rot[i]
	var mw := mix if held else _heavy_w
	for i in rig.n:
		rig.pos[i] = rig.pos[i].lerp(rig.pos_c[i], mw)
		rig.rot[i] = rig.rot[i].slerp(rig.rot_c[i], mw)
	for i in rig.n:  # (the pose shown, the heavy swing in it: what the next one blends in from)
		_heavy_out_pos[i] = rig.pos[i]
		_heavy_out_rot[i] = rig.rot[i]
	if _heavy_w < 0.999:
		# half way between its low lunge and straighter legs, the blend can sink the feet into the
		# floor: lift the hips so the lowest toe stays at its standing height. From the run, the hips drop
		# into the lunge as the front foot reaches out for its plant: that foot must not land before it, so
		# it stays at least as high as the clip holds it there, and higher while it is still short of the
		# clip's place for it (by HEAVY_REACH_LIFT of the way it still has to go)
		rig.compute_globals()
		var floor_h := rig.rest_global[rig.legs[0][3]].origin.dot(rig.up)
		var sink := 0.0
		for side in 2:
			var need := floor_h
			if side == 0 and run_on:
				var clip_toe := rig.toe_origin(rig.legs[0], rig.pos_c, rig.rot_c)
				var gap := rig.global[rig.legs[0][3]].origin - clip_toe
				gap -= rig.up * gap.dot(rig.up)
				need = maxf(need, clip_toe.dot(rig.up) + HEAVY_REACH_LIFT * gap.length())
			sink = maxf(sink, need - rig.global[rig.legs[side][3]].origin.dot(rig.up))
		if sink > 0.0:
			rig.pos[rig.hips] += rig.up * sink  # (the hips are the root bone: skeleton space)


## The legs' turn toward the way he moves (the body node's yaw); none under the heavy swing.
func _body_yaw() -> float:
	return _leg_yaw * (1.0 - _heavy_w)


## The run-to-stop. wizard.gd calls this before it moves him; while it returns true,
## stop_velocity is his velocity. Letting go of the keys while running starts it: the
## clip whose entry (a foot pushing off, the other swinging through to brake) comes next
## (run_stop brakes on the left foot, run_stop_right on the right). Up to STOP_WAIT of a
## cycle before that entry he keeps running to it; up to STOP_SKIP after it the clip starts
## that far in (the two add up to half a cycle, one step). From then on the clip's own
## travel moves him (forward and sideways, in the frame of the way he ran), so his planted
## feet stay put (scaled by how fast he was running). Any move input hands him back to
## locomotion.
func stop_tick(dt: float, w: Wizard, has_input: bool) -> bool:
	if _stops.is_empty():
		return false
	var released := _had_input and not has_input
	_had_input = has_input
	if has_input:
		cancel_stop()
		return false
	if _stop == Stop.NONE:
		var planar := Vector3(w.vel.x, 0.0, w.vel.z)
		var speed := planar.length()
		if not released or speed < STOP_MIN_SPEED or _backward or _run_amount < 0.6:
			return false  # (a dash let go of with no keys held ends as before)
		_stop_dir = planar / speed
		_stop_scale = speed / STOP_SPEED
		var k := 0
		var d := wrapf(_phase - STOP_ENTRY, -0.5, 0.5)
		if d < -STOP_WAIT or d >= STOP_SKIP:
			k = 1
			d = wrapf(_phase - STOP_ENTRY - 0.5, -0.5, 0.5)
		_stop_clip = _stops[k]
		_stop_entry = fposmod(STOP_ENTRY + 0.5 * k, 1.0)
		_stop = Stop.WAIT
	var cycle := _run_cycle_length() / (STOP_SPEED * _stop_scale)
	if _stop == Stop.WAIT:
		var ahead := wrapf(_stop_entry - _phase, -0.5, 0.5)
		if ahead > 0.0:
			stop_velocity = _stop_dir * (STOP_SPEED * _stop_scale)
			return true
		_stop = Stop.PLAY
		_stop_t = -ahead * cycle
		_stop_in = 0.0
		_stop_in_len = clampf(STOP_LAND - _stop_t, 0.03, STOP_IN)
		if _idle != null:  # the clip ends in the idle's first frame: the idle clip gets there just then
			_idle_phase = fposmod(-(_stop_clip.length - _stop_t) / _idle.length, 1.0)
	var t := minf(_stop_t + dt, _stop_clip.length)
	if _stop_t < STOP_LAND and t >= STOP_LAND:
		_footstep()   # (the brake step)
	var step := (_stop_clip.travel(t) - _stop_clip.travel(_stop_t)) * _stop_scale
	_stop_t = t
	_stop_in += dt
	var along := Basis(Vector3.UP, atan2(_stop_dir.x, _stop_dir.z))  # his frame while stopping
	stop_velocity = along * (step / dt) if dt > 0.0 else Vector3.ZERO
	if _stop_t >= _stop_clip.length:
		_stop = Stop.NONE
	return true


## True if the cycle's phase went past `at` going from `from` to `to` (either way round: he may walk backward).
static func _passed(from: float, to: float, at: float) -> bool:
	var d := wrapf(to - from, -0.5, 0.5)
	if d > 0.0:
		return fposmod(at - from, 1.0) > 0.0 and fposmod(at - from, 1.0) <= d
	if d < 0.0:
		return fposmod(from - at, 1.0) > 0.0 and fposmod(from - at, 1.0) <= -d
	return false


## One footstep, a little louder running than walking.
func _footstep() -> void:
	_sounds.step(_run_amount)
	stepped.emit()


## Metres per cycle of the run clip.
func _run_cycle_length() -> float:
	return run_stride if run_stride > 0.0 else RUN_SPEED * _run.length


## Ends the run-to-stop early (new input, a dash): the pose blends back to locomotion.
func cancel_stop() -> void:
	_stop = Stop.NONE


## How much of his pose the run-to-stop has (0..1): its clip leans him on its own.
func stop_blend() -> float:
	return _stop_w


## The standing pose into the b buffers: the idle clip, or the rest pose with a slow
## breath in the chest.
func _stand_pose() -> void:
	rig.to_rest(rig.pos_b, rig.rot_b)
	if _idle != null:
		_idle.sample(_idle_phase, rig.pos_b, rig.rot_b)
		return
	var breath := sin(_breath) * 0.012
	var chest := rig.spine[1]
	rig.rot_b[chest] = rig.rot_b[chest] * Quaternion(Vector3.RIGHT, breath)


## Calm arms (see calm_arms, calm_elbows): the walk, run and stop clips' collarbones and upper arms, moved the rest of
## the way to the idle's first frame, and the forearms' swing scaled, as much as he is moving or stopping (standing, the
## idle's own arms are left alone).
func _calm_arms() -> void:
	var moving := maxf(_move, _stop_w)
	var w := (1.0 - calm_arms) * moving
	var elbows := 1.0 + (calm_elbows - 1.0) * moving
	if (w <= 0.001 and absf(elbows - 1.0) <= 0.001) or _idle == null:
		return
	var bones: Array[int] = [rig.left[0], rig.left[1], rig.left[2], rig.right[0], rig.right[1], rig.right[2]]
	if _calm_ref.is_empty():
		rig.to_rest(rig.pos_c, rig.rot_c)
		_idle.sample_at(0.0, rig.pos_c, rig.rot_c)
		for b in bones:
			_calm_ref.append(rig.rot_c[b])
	for k in bones.size():
		var b := bones[k]
		if k % 3 == 2:   # (a forearm: its turn away from the idle's, scaled)
			var d := _calm_ref[k].inverse() * rig.rot[b]
			if d.get_angle() > 1e-4:   # (the axis normalised again: get_axis can come back a hair off unit length)
				rig.rot[b] = (_calm_ref[k] * Quaternion(d.get_axis().normalized(), d.get_angle() * elbows)).normalized()
		else:
			rig.rot[b] = rig.rot[b].slerp(_calm_ref[k], w).normalized()


## The left palm as it is drawn, in world space (read it after the skeleton's update: the move changes are in it):
## [its middle (halfway from the wrist to the index finger's first joint: this body has no middle-finger bones), the
## way it faces (out of the palm; at rest it faces his middle, where the fingers curl: seen on the model, 2026-10-17)].
func left_palm() -> PackedVector3Array:
	var sk := rig.skeleton
	var hand := rig.left[3]
	var index := rig.find("LeftHandIndex1")
	if index < 0:
		return PackedVector3Array()
	if _palm_local == Vector3.ZERO:
		_palm_local = rig.rest_global[hand].basis.orthonormalized().inverse() * -rig.to_left
	var g := sk.global_transform
	var h := sk.get_bone_global_pose(hand)
	var mid := (g * h.origin).lerp(g * sk.get_bone_global_pose(index).origin, 0.5)
	return PackedVector3Array([mid, (g.basis * h.basis.orthonormalized() * _palm_local).normalized()])


## The fire throw's push: the left palm turns to face the way he pushes (ahead of his chest), the fingers up, `w` of
## the way. (At rest the palm faces his middle, as _spread_left_hand has it; a bone's long axis, to the fingers, is Y.)
func _push_palm(w: float) -> void:
	if w <= 0.001:
		return
	rig.compute_globals()
	var hand := rig.left[3]
	var now := rig.global[hand].basis.orthonormalized()
	var palm_local := rig.rest_global[hand].basis.orthonormalized().inverse() * -rig.to_left
	var palm := now * palm_local
	var fingers := now * Vector3.UP
	var chest := rig.chest_frame()
	var ahead := (chest * rig.to_left.cross(rig.up)).normalized()
	var up := chest * rig.up
	up = (up - ahead * up.dot(ahead)).normalized()
	fingers = (fingers - palm * fingers.dot(palm)).normalized()
	var from := Basis(palm, fingers, palm.cross(fingers))
	var to := Basis(ahead, up, ahead.cross(up))
	rig.turn_bone(hand, Quaternion.IDENTITY.slerp((to * from.inverse()).get_rotation_quaternion(), w))


## The left hand opens flat (each finger bone turned back toward its rest pose, the open hand), `w` of the way.
func _open_left_hand(w: float) -> void:
	if w <= 0.001:
		return
	if _left_fingers.is_empty():
		for i in rig.n:
			var nm := rig.skeleton.get_bone_name(i)
			if nm.contains("LeftHand") and not nm.ends_with("LeftHand"):
				_left_fingers.append(i)
	for b in _left_fingers:
		rig.rot[b] = rig.rot[b].slerp(rig.rest_rot[b], w).normalized()


## The cast's open palm (CAST_SPREAD_DEG): the left index finger and thumb turn back about their curl axes (as in
## _run_clench, the other way), `w` of the way.
func _spread_left_hand(w: float) -> void:
	if w <= 0.001:
		return
	if _spread_bones.is_empty():
		var palm := -rig.to_left
		for k in RUN_FIST_BONES.size():
			var nm := RUN_FIST_BONES[k]
			var b := rig.find("Left" + nm)
			var tip := rig.find("Left" + nm.left(-1) + str(nm.right(1).to_int() + 1))
			if b < 0 or tip < 0:
				continue
			var d := (rig.rest_global[tip].origin - rig.rest_global[b].origin).normalized()
			var n := (palm - d * palm.dot(d)).normalized()
			_spread_bones.append(b)
			_spread_axes.append((rig.rest_global[b].basis.orthonormalized().inverse() * d.cross(n)).normalized())
			_spread_deg.append(CAST_SPREAD_DEG[k])
	for k in _spread_bones.size():
		var b := _spread_bones[k]
		rig.rot[b] = (rig.rot[b] * Quaternion(_spread_axes[k], deg_to_rad(_spread_deg[k]) * w)).normalized()


## The running clench (see run_fist): each finger bone turns about its curl axis (across the finger, the finger turning
## toward the palm, which faces his middle at rest), on top of its pose.
func _run_clench() -> void:
	var w := run_fist * _run_amount * _move
	if w <= 0.001:
		return
	if _fist_bones.is_empty():
		for side: String in ["Left", "Right"]:
			var palm := -rig.to_left if side == "Left" else rig.to_left
			for k in RUN_FIST_BONES.size():
				var nm := RUN_FIST_BONES[k]
				var b := rig.find(side + nm)
				var tip := rig.find(side + nm.left(-1) + str(nm.right(1).to_int() + 1))
				if b < 0 or tip < 0:
					continue
				var d := (rig.rest_global[tip].origin - rig.rest_global[b].origin).normalized()
				var n := (palm - d * palm.dot(d)).normalized()
				_fist_bones.append(b)
				_fist_left.append(side == "Left")
				_fist_axes.append((rig.rest_global[b].basis.orthonormalized().inverse() * d.cross(n)).normalized())
				_fist_deg.append(RUN_FIST_DEG[k])
	for k in _fist_bones.size():
		var b := _fist_bones[k]
		var wk := w * (1.0 - _cast_palm) if _fist_left[k] else w  # (the cast's open palm wins over the clench)
		rig.rot[b] = (rig.rot[b] * Quaternion(_fist_axes[k], deg_to_rad(_fist_deg[k]) * wk)).normalized()


## Turns the feet forward while running (see toe_in_hip / toe_in_foot): each thigh twists
## about its own long axis, then each foot turns about the vertical through the ankle. The
## direction of each turn is fixed once from the rest pose, so it never flips mid-stride.
## Needs fresh globals; leaves them fresh.
func _toe_in() -> void:
	var k := _run_amount * _move * (1.0 - _stop_w) * (1.0 - _heavy_w)
	if k <= 0.001 or (toe_in_hip == Vector2.ZERO and toe_in_foot == Vector2.ZERO):
		return
	for side in 2:
		var leg := rig.legs[side]
		var hip_deg := toe_in_hip.x if side == 0 else toe_in_hip.y
		var foot_deg := toe_in_foot.x if side == 0 else toe_in_foot.y
		var tuck_deg := swing_tuck.x if side == 0 else swing_tuck.y
		if hip_deg != 0.0 or tuck_deg != 0.0:
			# only while the leg is fairly straight: twisting a bent leg's thigh swings the
			# foot out sideways (the swing's flail), so it fades out as the knee bends
			var thigh := rig.global[leg[1]].origin - rig.global[leg[0]].origin
			var shin := rig.global[leg[2]].origin - rig.global[leg[1]].origin
			var bend := rad_to_deg(thigh.angle_to(shin))
			var straight := 1.0 - smoothstep(KNEE_FADE.x, KNEE_FADE.y, bend)
			var tuck := smoothstep(TUCK_BEND.x, TUCK_BEND.y, bend)
			var twist := deg_to_rad(hip_deg) * straight - deg_to_rad(tuck_deg) * tuck
			rig.rot[leg[0]] = rig.rot[leg[0]] * Quaternion(_thigh_axis[side], _hip_in[side] * twist * k)
			rig.compute_globals()
		if foot_deg != 0.0:
			var foot := leg[2]
			var turned := Basis(rig.up, _foot_in[side] * deg_to_rad(foot_deg) * k) * rig.global[foot].basis
			rig.rot[foot] = (rig.global[rig.parent[foot]].basis.inverse() * turned).get_rotation_quaternion()
			rig.compute_globals()


## The chest faces the aim again after the legs turned (spread down the spine), plus
## the cast pose's body twist, lean and roll. A swing laid over the heavy swing's recovery
## also undoes that clip's hips turn (it spins him round), so the chest swings at the aim.
func _turn_spine(cp: PackedFloat32Array) -> void:
	var tw := Basis.from_euler(Vector3(cp[Wizard.P.LEAN], cp[Wizard.P.TWIST], cp[Wizard.P.ROLL]), EULER_ORDER_XYZ)
	var back := clampf(_body_yaw(), -CHEST_TURN_MAX, CHEST_TURN_MAX) + _heavy_hips_yaw * _heavy_w * _slash_w
	var turn := (Basis(Vector3.UP, -back) * tw).get_rotation_quaternion()
	var prev := Quaternion.IDENTITY
	for k in rig.spine.size():
		var b := rig.spine[k]
		var d := Quaternion.IDENTITY.slerp(turn, SPINE_SHARE[k])
		# new global = d * global; new local = (prev * parent)^-1 * d * global
		var parent_q := rig.global[rig.parent[b]].basis.get_rotation_quaternion()
		var own_q := rig.global[b].basis.get_rotation_quaternion()
		rig.rot[b] = ((prev * parent_q).inverse() * d * own_q).normalized()
		prev = d


## Where the dash attack stabs, in world space, while dash_aim_on (wizard.gd sets it when the
## dash attack has locked onto an enemy: its chest). Off: the thrust goes level along the lunge.
var dash_aim := Vector3.ZERO
var dash_aim_on := false


## The fire arm in wizard.gd's pose: the shoulder turned by (pitch, yaw), the elbow
## bent, the wrist bent back as the elbow cocks, all from the arm hanging straight
## down; laid over the clip by the charge / throw blend.
func _pose_left_arm(cp: PackedFloat32Array) -> void:
	if _arm_w <= 0.001:
		return
	var chest := rig.chest_frame()
	var sh := chest * Basis.from_euler(Vector3(cp[Wizard.P.PITCH], cp[Wizard.P.YAW], 0.0), EULER_ORDER_YXZ)
	var elbow := sh * Basis(Vector3.RIGHT, cp[Wizard.P.ELBOW])
	var cock := clampf(cp[Wizard.P.ELBOW] / Wizard.COCK_L[Wizard.P.ELBOW], 0.0, 1.0)
	var wrist := elbow * Basis(Vector3.RIGHT, WRIST_COCK * cock)
	rig.override_chain(rig.left, [sh * rig.hang[rig.left[1]], elbow * rig.hang[rig.left[2]], wrist * rig.hang[rig.left[3]]], _arm_w)


## The right arm while he charges the fireball (the pose's BAL): the user's pose (the pose tool, 2026-10-16: "for the
## fireball throw animation, could the right arm be posed like how it is in what I just saved"): forward at his chest,
## the elbow bent, the fist ahead. Its upper arm's and forearm's turns as the pose tool saved them, off the skeleton
## (the forearm there carries its share of the hand's twist: taken off here, the rig puts it back). It replaced a
## reach toward the target. Not while it holds the sword (it keeps the sword where it
## is: carried, or hanging at his side).
## (re-expressed for the raised shoulder joints, 2026-10-16: the arm's rest turned 10 deg; the same look: the upper
## arm's * old rest^-1 * new rest, the forearm's new rest^-1 * old rest * it; saved as posed: 0.3926, 0.3093, -0.2285,
## 0.8355 and 0.1971, -0.0605, -0.5833, 0.7857)
const BAL_UPPER := Quaternion(0.45836169, 0.34393775, -0.21687458, 0.79030180)
const BAL_FORE := Quaternion(0.18437701, -0.14624123, -0.56985116, 0.78732979)


func _pose_right_arm(cp: PackedFloat32Array) -> void:
	if not _balance_on:
		return
	var bal := cp[Wizard.P.BAL] * _arm_w * (1.0 - maxf(_slash_w, _heavy_arm_w())) * (1.0 - (_sword.armed if _sword != null else 0.0))
	if bal <= 0.001:
		return
	var w := clampf(bal, 0.0, 1.0)
	rig.rot[rig.right[1]] = rig.rot[rig.right[1]].slerp(BAL_UPPER, w).normalized()
	var fore := BAL_FORE * rig.hand_twist(rig.right[3]).inverse()
	rig.rot[rig.right[2]] = rig.rot[rig.right[2]].slerp(fore, w).normalized()


# =====================================================================
# Casts (Lightning Bolt, the boulder throw)
# =====================================================================

## The left arm's casts (the user's pick: Mixamo's quick cast, the left arm only; quickcast.py makes "cast_quick").
## A cast lays the clip over everything else on the left arm (its collarbone, arm, forearm, hand, fingers), so he can
## cast while he walks, runs or swings the sword. It blends in from wherever the arm is (the pose at the click, held)
## over CAST_IN, and its CastMove sets when each part comes: the same every click. The arm is turned to the aim (the
## clip's body stands turned; running sways his chest), the chest joins in, the hand opens flat, palm out (the user's
## calls: only the arm moving looked stiff; the fist read as a punch), and after the clip's end it eases back to what
## the body is doing (CAST_OUT).
const CAST_CLIP := &"cast_quick"
const CAST_IN := 0.14   # s: from wherever the arm was to the clip (the game's one blend time)
const CAST_PATH_IN := 0.08  # s: a CastMove.path takes the arm over from where it was
const CAST_OUT := 0.25  # s: after the clip's end (its hold), back to the body's own arm
const CAST_WRIST := 0.8  # how far the hand lines up with the forearm (the clip's wrist bends 21 deg: the fist drooped)
## The open palm: the hand opens flat and bends back this far, so the palm (down in the clip's jab) faces out ahead,
## fingers up ...
const CAST_PALM_DEG := 65.0
## ... and the fingers straighten past the relaxed hand (it curls 42 deg at rest): degrees each of these bones turns
## back (against RUN_FIST_BONES' curl: index 1-3, thumb 2-3; the other fingers follow the index)
const CAST_SPREAD_DEG: Array[float] = [-25.0, -20.0, -15.0, -12.0, -10.0]
## The raised hand (the boulder's hold, the user's picture: "a high five", then "a little lower than a high five"): the
## wrist this far from the shoulder (m: up, ahead along the aim, out to his left), the palm about his chin, the elbow
## bent (the arm is 0.46 m to the wrist) and out to his left; the palm faces ahead, fingers up. It holds still (the
## user's call: no shake).
const CAST_HIGH := Vector3(0.2, 0.18, 0.12)
const CAST_FORE_SHARE := 0.5  # of the palm's turn made by the forearm (the rest by the wrist: 82 deg there pinched it)


## One cast's timing, all in seconds after the click (ModelH sets them: casts).
class CastMove:
	## (s, s into the clip at its own pace, ease): where in the clip the arm is, from key to key (ease 0: straight,
	## 1: eased in and out, 2: speeding up into the key). After the last key the clip plays on at its own pace to its end.
	var clip: Array[Vector3] = []
	## (s, twist, lean): the chest's twist (radians; positive pulls the casting shoulder back) and lean (positive:
	## forward), eased from key to key.
	var body: Array[Vector3] = []
	var palm := Vector2.ZERO     # the hand opens, palm out, between these
	var kick := Vector3.ZERO     # the arm kicks up: from, at its highest, settled again ...
	var kick_deg := 0.0          # ... this far (degrees)
	var down_deg := 0.0          # the whole cast points this far down (degrees: at the boulder, below his shoulder)
	## the hand goes up (CAST_HIGH) from x to y, and swipes forward and down out of it from z to w (eased: fastest in
	## the middle, slowing into its end, its follow-through; none: all 0)
	var high := Vector4.ZERO
	var high_at := CAST_HIGH  # where the raised hand goes (m from the shoulder: up, ahead along the aim, out to his left)
	## or the hand follows a path: (s, up, ahead, out) for the wrist from the shoulder, through each key on one smooth
	## curve (held at the last); while it plays the clip only shapes the hand
	var path: Array[Vector4] = []
	var point := Vector2.ZERO  # ... and its fingers turn from up to along the aim from x to y s (the toss's flick)
	var palm_face := 1.0       # how far the raised hand's palm turns to face ahead (all of it twisted the wrist)
	var elbow_to := Vector3(0.0, 0.1, 0.4)  # where the raised arm's elbow bends toward (m from the shoulder: up, ahead, out)
	## or both hands push (PushMove: Cold Bolt), and the clip is not used: the cast ends `hold` s after the click
	var push: PushMove = null
	var hold := -1.0
	## the hand ends in this pose (its rotation as the pose tool saves it, off the skeleton), eased in from x to y s, out
	## with the cast (none: both 0)
	var end_hand := Quaternion.IDENTITY
	var end_hand_at := Vector2.ZERO


## Both hands at once (Cold Bolt's push, _pose_push): each wrist follows its own path, (s, up, ahead, out to his left)
## from the middle of his shoulders, through each key on one smooth curve (the first key is where the hand was at the
## click). Each hand turns from cupped to pushing (palm ahead) from `turn.x` to `turn.y` s, and each elbow bends
## toward its pole (m from its shoulder: up, ahead, out to his left), the cupped one's to the pushing one's then too.
class PushMove:
	var left: Array[Vector4] = []
	var right: Array[Vector4] = []
	var turn := Vector2.ZERO
	## cupped: each hand's fingers and palm (up, ahead, out to his left) ...
	var cup_fingers: Array[Vector3] = []   # left, right
	var cup_palm: Array[Vector3] = []
	## ... and pushing
	var push_fingers: Array[Vector3] = []
	var push_palm: Array[Vector3] = []
	var cup_pole: Array[Vector3] = []
	var push_pole: Array[Vector3] = []
	var spread := Vector2.ZERO  # the fingers straighten, as the palms push out, between these s
	var reach := Vector3.ZERO   # the shoulders reach forward (each collarbone turned toward the aim): from x to y s, z deg


var casts: Dictionary[StringName, CastMove] = {}
var cast_key_rate := 1.0  # the clip's keys are stored this many times slower than it plays (see quickcast.py)
var cast_turn := Vector2.ZERO  # degrees: the whole arm turned at the shoulder (x: about his up, y: about his left), see
                               # ModelH.CAST_TURN
var _cast_clip: AnimClip
var _cast: CastMove
var cast_kind := &""      # the cast playing (or last played): one of casts
var _cast_t := -1.0       # s since the click, -1: not casting
var _cast_cut := -1.0     # cut short (cancel_cast) this many s after the click: it eases back from there; -1: not cut
var _cast_bones := PackedInt32Array()
var _cast_from: Array[Quaternion] = []  # the left arm at the click (held while the clip blends in)
var _cast_last: Array[Quaternion] = []  # the left arm as last shown
var _cast_knuckle := -1  # the index finger's root (the hand's line, for CAST_WRIST)
var _wrist_rel := Vector3(-0.43, 0.07, 0.12)  # the wrist last shown, from the shoulder (up, ahead, out: a path's terms)
var _path_start := Vector3.ZERO  # ... at the click: where a CastMove.path starts (no blend: it starts where the hand is)
var _cast_palm := 0.0    # how open the hand is now (CAST_PALM_DEG)
var _cast_hand := 0.0    # how much the cast has the hand now (its fingers relaxed: the clip's fist never shows)
var _ahead := Vector3.ZERO  # skeleton space: the way he faces (his toes at rest), flat
var _palm_sign := 0.0       # which way (index root - wrist) x (thumb root - wrist) points from the palm (+1/-1)
var _spread_bones := PackedInt32Array()  # (_spread_left_hand)
var _spread_axes: Array[Vector3] = []
var _spread_deg := PackedFloat32Array()


## A cast starts (`kind`: one of casts; again, from wherever the arm is, if it was still casting).
func cast(kind: StringName) -> void:
	if _cast_clip == null or not casts.has(kind):
		return
	_push_w0 = _push_weight()  # (a push going on from the last: no blend in from nothing)
	cast_kind = kind
	_cast = casts[kind]
	_cast_from = _cast_last.duplicate()
	_path_start = _wrist_rel
	_push_start = _push_hands.duplicate()
	_cast_t = 0.0
	_cast_cut = -1.0


## The cast stops where it is and the arm eases back (a dodge cut the boulder throw short).
func cancel_cast() -> void:
	if _cast_t >= 0.0 and _cast_cut < 0.0:
		_cast_cut = _cast_t


func casting() -> bool:
	return _cast_t >= 0.0


## Where the arm is in the clip (s at its own pace), `t` s after the click (CastMove.clip).
func _cast_clip_time(t: float) -> float:
	var keys := _cast.clip
	var last := keys[keys.size() - 1]
	if t >= last.x:
		return last.y + (t - last.x)
	for k in keys.size() - 1:
		var a := keys[k]
		var b := keys[k + 1]
		if t < b.x:
			var u := (t - a.x) / (b.x - a.x)
			if b.z == 1.0:
				u = smoothstep(0.0, 1.0, u)
			elif b.z == 2.0:
				u = u * u
			return lerpf(a.y, b.y, u)
	return last.y


## s after the click when the cast's clip ends (then CAST_OUT back), or when it was cut short.
func _cast_end() -> float:
	if _cast_cut >= 0.0:
		return _cast_cut
	if _cast.hold >= 0.0:
		return _cast.hold
	var last := _cast.clip[_cast.clip.size() - 1]
	return last.x + _cast_clip.length / cast_key_rate - last.y


## Skeleton space: the way he faces at rest (his toes), flat.
func _facing() -> Vector3:
	if _ahead == Vector3.ZERO:
		var toe := rig.rest_global[rig.legs[0][3]].origin - rig.rest_global[rig.legs[0][2]].origin
		_ahead = (toe - rig.up * toe.dot(rig.up)).normalized()
	return _ahead


## Where the hand is on a CastMove.path `t` s after the click (up, ahead, out from the shoulder): a Catmull-Rom curve
## through its keys (smooth through each), held at the first before it and the last after it.
func _cast_path(keys: Array[Vector4], t: float) -> Vector3:
	var n := keys.size()
	if t <= keys[0].x:
		return Vector3(keys[0].y, keys[0].z, keys[0].w)
	if t >= keys[n - 1].x:
		return Vector3(keys[n - 1].y, keys[n - 1].z, keys[n - 1].w)
	var i := 0
	while keys[i + 1].x < t:
		i += 1
	var p0 := keys[maxi(i - 1, 0)]
	var p1 := keys[i]
	var p2 := keys[i + 1]
	var p3 := keys[mini(i + 2, n - 1)]
	var u := (t - p1.x) / (p2.x - p1.x)
	var a := Vector3(p0.y, p0.z, p0.w)
	var b := Vector3(p1.y, p1.z, p1.w)
	var c := Vector3(p2.y, p2.z, p2.w)
	var d := Vector3(p3.y, p3.z, p3.w)
	return 0.5 * ((2.0 * b) + (-a + c) * u + (2.0 * a - 5.0 * b + 4.0 * c - d) * u * u + (-a + 3.0 * b - 3.0 * c + d) * u * u * u)


## How far up the raised hand is (CastMove.high) `t` s after the click: eased up, eased down (the swipe: fastest in
## its middle, slowing into its end); eased out with the cast (held where it was when cut short).
func _cast_high(t: float) -> float:
	var v := _cast.high
	if v.y <= 0.0:
		return 0.0
	var tc := minf(t, _cast_cut) if _cast_cut >= 0.0 else t
	return (smoothstep(v.x, v.y, tc) - smoothstep(v.z, v.w, tc)) * (1.0 - smoothstep(0.0, CAST_OUT, t - _cast_end()))


## The raised hand (CAST_HIGH), `h` of the way: the arm reaches the wrist up over his head (the elbow out to his left),
## the hand straight up from the forearm, palm turned to face ahead. `aim`: his facing (skeleton space, flat). Needs
## fresh globals; leaves them fresh.
func _pose_high(h: float, aim: Vector3, at: Vector3, point := 0.0, hand_w := -1.0) -> void:
	var hw := h if hand_w < 0.0 else hand_w  # (the hand's own turn: eased in on a path, which starts where the hand is)
	# (his left of the aim: which way round is fixed from the rest pose; checked against the turned skeleton it flipped
	# when walking sideways turned his legs near 90 deg from the aim, and the hand went across his body)
	var left := rig.up.cross(aim).normalized()
	if rig.up.cross(_facing()).dot(rig.to_left) < 0.0:
		left = -left
	var sh := rig.global[rig.left[1]].origin
	var wrist := sh + rig.up * at.x + aim * at.y + left * at.z
	var e := _cast.elbow_to
	rig.two_bone(rig.left[1], rig.left[2], rig.left[3], wrist, sh + rig.up * e.x + aim * e.y + left * e.z, h)
	var hand := rig.left[3]
	# (the fingers: straight up; on a path, along the forearm, a straight wrist: up was opposite the hanging hand at the
	# start, and the turn there flipped from frame to frame)
	var fingers_to := rig.up
	if not _cast.path.is_empty():
		fingers_to = (rig.global[hand].origin - rig.global[rig.left[2]].origin).normalized()
	rig.aim_bone(hand, _cast_knuckle, fingers_to.slerp(aim, point).normalized(), hw)
	rig.compute_globals()
	# the palm turned to face ahead: CAST_FORE_SHARE of the turn by the forearm (about its own line, as a real arm turns
	# the palm), the rest by the hand (about the fingers' line); all of it at the wrist pinched the skin there
	var turn := _palm_turn(aim) * (1.0 - point) * _cast.palm_face  # (the fingers along the aim: no palm to face it)
	if turn != 0.0:
		var fore := (rig.global[hand].origin - rig.global[rig.left[2]].origin).normalized()
		rig.turn_bone(rig.left[2], Quaternion(fore, turn * CAST_FORE_SHARE * hw))
		rig.compute_globals()
		turn = _palm_turn(aim) * (1.0 - point) * _cast.palm_face
		var fingers := (rig.global[_cast_knuckle].origin - rig.global[hand].origin).normalized()
		rig.turn_bone(hand, Quaternion(fingers, turn * hw))
		rig.compute_globals()


## The left hand's turn about the fingers' line (radians) that faces its palm along `aim`; 0 when it cannot tell.
## Needs fresh globals.
func _palm_turn(aim: Vector3) -> float:
	var hand := rig.left[3]
	var w0 := rig.global[hand].origin
	var fingers := (rig.global[_cast_knuckle].origin - w0).normalized()
	var thumb := rig.global[rig.find("LeftHandThumb1")].origin
	if _palm_sign == 0.0:
		var rf := rig.rest_global[_cast_knuckle].origin - rig.rest_global[hand].origin
		var rt := rig.rest_global[rig.find("LeftHandThumb1")].origin - rig.rest_global[hand].origin
		_palm_sign = 1.0 if rf.cross(rt).dot(-rig.to_left) > 0.0 else -1.0  # (at rest the palm faces his thigh)
	var palm := ((rig.global[_cast_knuckle].origin - w0).cross(thumb - w0) * _palm_sign)
	palm -= fingers * palm.dot(fingers)
	var want := aim - fingers * aim.dot(fingers)
	if palm.length() < 1e-3 or want.length() < 1e-3:
		return 0.0
	return palm.normalized().signed_angle_to(want.normalized(), fingers)


## The chest's twist and lean from the cast now (CastMove.body), `t` s after the click; none under the whole-body swings.
func _cast_body(t: float) -> Vector2:
	if _cast_t < 0.0:
		return Vector2.ZERO
	var tc := minf(t, _cast_cut) if _cast_cut >= 0.0 else t
	var v := Vector2.ZERO
	var keys := _cast.body
	for k in keys.size() - 1:
		var a := keys[k]
		var b := keys[k + 1]
		if tc >= a.x and tc < b.x:
			var u := smoothstep(a.x, b.x, tc)
			v = Vector2(lerpf(a.y, b.y, u), lerpf(a.z, b.z, u))
	return v * (1.0 - _heavy_w) * (1.0 - smoothstep(0.0, CAST_OUT, t - _cast_end()))


func _pose_cast(dt: float) -> void:
	if _cast_t >= 0.0:
		_cast_t += dt
		var past := _cast_t - _cast_end()  # s after the clip's end (or the cut)
		if past >= CAST_OUT:
			_cast_t = -1.0
		else:
			var t := minf(_cast_t, _cast_cut) if _cast_cut >= 0.0 else _cast_t  # (cut short: held where it was)
			if _cast.push != null:  # (both arms: _pose_push, after the sword's; here only the left hand's fingers)
				_cast_hand = _push_weight()
				_cast_palm = smoothstep(_cast.push.spread.x, _cast.push.spread.y, t) * _cast_hand
				return
			_cast_clip.sample_at(_cast_clip_time(t) * cast_key_rate, rig.pos_c, rig.rot_c)
			var w_in := smoothstep(0.0, CAST_IN, _cast_t)
			var w := 1.0 - smoothstep(0.0, CAST_OUT, past)
			for k in _cast_bones.size():
				var b := _cast_bones[k]
				var clip := _cast_from[k].slerp(rig.rot_c[b], w_in)
				rig.rot[b] = rig.rot[b].slerp(clip, w).normalized()
			# the arm as if his chest stood upright facing the aim (running, it sways and leans: the cast still goes at
			# the aim), then turned at the shoulder by cast_turn (the clip's body stands turned, left shoulder forward).
			# Under the whole-body sword swings (they spin him round) the arm goes with his chest instead.
			rig.compute_globals()
			var chest := rig.chest_frame()
			var aim := Basis(Vector3.UP, -_body_yaw())  # (upright, facing the aim: see _turn_spine)
			var fix := chest.slerp(aim, 1.0 - _heavy_w) * chest.inverse()
			var frame := fix * chest
			var m := _cast
			var kick := m.kick_deg * (smoothstep(m.kick.x, m.kick.y, t) - smoothstep(m.kick.y, m.kick.z, t))
			# (cast_turn.y: positive turns the arm down, so the kick up is taken off it)
			var turn := Basis((frame * rig.to_left).normalized(), deg_to_rad(cast_turn.y + m.down_deg - kick)) \
				* Basis((frame * rig.up).normalized(), deg_to_rad(cast_turn.x)) * fix
			var cw := w_in * w
			var upper := rig.left[1]
			var g := Basis(Quaternion.IDENTITY.slerp(turn.get_rotation_quaternion(), cw)) * rig.global[upper].basis.orthonormalized()
			rig.rot[upper] = (rig.global[rig.parent[upper]].basis.orthonormalized().inverse() * g).get_rotation_quaternion()
			# the hand lined up with the forearm (a straight wrist), then opened, bent back palm out
			rig.compute_globals()
			var hand := rig.left[3]
			var fore := (rig.global[hand].origin - rig.global[rig.left[2]].origin).normalized()
			var palm := smoothstep(m.palm.x, m.palm.y, t) * w
			var bend := (fore.cross(rig.up)).normalized()
			var reach := Basis(bend, deg_to_rad(CAST_PALM_DEG) * palm) * fore  # (fingers bent up from the forearm's line)
			rig.aim_bone(hand, _cast_knuckle, reach, lerpf(CAST_WRIST * cw, 1.0, palm))
			var h := _cast_high(_cast_t) * cw
			if not m.path.is_empty():  # (its first key is where the hand was at the click: full weight from the start)
				# the arm starts from the pose it had last frame, so each frame's turn toward the path is small (from the clip's
				# arm, straight ahead, the turn to the hand by his ear was near half a turn, and its roll flipped)
				for b: int in [rig.left[1], rig.left[2], rig.left[3]]:
					rig.rot[b] = _cast_last[_cast_bones.find(b)]
				rig.compute_globals()
				var keys: Array[Vector4] = m.path.duplicate()
				keys[0] = Vector4(m.path[0].x, _path_start.x, _path_start.y, _path_start.z)
				# (eased in over CAST_PATH_IN from the arm as it was: at full weight at once, a walking arm's forearm turned 49 deg
				# in a frame)
				var pw := w * smoothstep(0.0, CAST_PATH_IN, _cast_t)
				_pose_high(pw, (aim * _facing()).normalized(), _cast_path(keys, t), smoothstep(m.point.x, m.point.y, t), cw)
			elif h > 0.001:
				rig.compute_globals()
				_pose_high(h, (aim * _facing()).normalized(), m.high_at)
			if m.end_hand_at != Vector2.ZERO:
				var ew := smoothstep(m.end_hand_at.x, m.end_hand_at.y, t) * w
				var hb := rig.left[3]
				rig.rot[hb] = rig.rot[hb].slerp(rig.hand_twist(hb) * m.end_hand, ew).normalized()
			_cast_palm = palm
			_cast_hand = cw
	_note_left_arm()


## The left arm as last shown (_cast_last), and its wrist from the shoulder (_wrist_rel): the next cast starts there.
func _note_left_arm() -> void:
	for k in _cast_bones.size():
		_cast_last[k] = rig.rot[_cast_bones[k]]
	# the wrist from the shoulder, in a path's terms (up, ahead along the aim, out to his left): a path starts there
	rig.compute_globals()
	var ahead := (Basis(Vector3.UP, -_body_yaw()) * _facing()).normalized()
	var side := rig.up.cross(ahead).normalized()
	if rig.up.cross(_facing()).dot(rig.to_left) < 0.0:
		side = -side
	var rel := rig.global[rig.left[3]].origin - rig.global[rig.left[1]].origin
	_wrist_rel = Vector3(rel.dot(rig.up), rel.dot(ahead), rel.dot(side))


# =====================================================================
# Both hands: Cold Bolt's push
# =====================================================================

## The push (CastMove.push) takes both arms from wherever they were over PUSH_IN (they start where they are, so the
## blend is short), and gives them back over CAST_OUT after its hold. It is laid over everything, the sword's carry and
## fist too (the sword goes as it starts: Cold Bolt puts it away), so it is posed last.
const PUSH_IN := 0.06
const PUSH_FORE_SHARE := 0.5  # of each palm's turn made by the forearm (as CAST_FORE_SHARE)

var palms := Vector3.ZERO  # world: between his palms (Cold Bolt's bolt gathers and leaves here)
var _yaw := 0.0  # his facing (Wizard.yaw), this frame
var _push_hands: Array[Vector3] = [Vector3(-0.45, 0.05, 0.2), Vector3(-0.45, 0.05, -0.2)]  # the wrists as last shown
var _push_start: Array[Vector3] = []  # ... at the click (each path's first key)
var _push_w0 := 0.0  # how much the push had the arms at the click (a push going on from the last one)
var _right_fingers := PackedInt32Array()
var _palm_signs: Array[float] = [0.0, 0.0]


## How much the push has the arms now (0 when no push plays).
func _push_weight() -> float:
	if _cast_t < 0.0 or _cast.push == null:
		return 0.0
	var w_in := lerpf(_push_w0, 1.0, smoothstep(0.0, PUSH_IN, _cast_t))
	return w_in * (1.0 - smoothstep(0.0, CAST_OUT, _cast_t - _cast_end()))


## The push's frame now (skeleton space): the middle of his shoulders, and up, ahead along his facing (Wizard.yaw:
## the aim), out to his left. (Not _facing: his toes turn out 16 deg at rest, and the push went that far off the aim.)
func _push_frame() -> Array[Vector3]:
	var world := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var ahead := rig.skeleton.global_basis.orthonormalized().inverse() * world
	ahead = (ahead - rig.up * ahead.dot(rig.up)).normalized()
	var side := rig.up.cross(ahead).normalized()
	if rig.up.cross(_facing()).dot(rig.to_left) < 0.0:
		side = -side
	var mid := (rig.global[rig.left[1]].origin + rig.global[rig.right[1]].origin) * 0.5
	return [mid, rig.up, ahead, side]


## Both arms (see PushMove). Needs fresh globals; leaves them fresh.
func _pose_push() -> void:
	rig.compute_globals()
	var w := _push_weight()
	if w > 0.001:
		var m := _cast.push
		var t := minf(_cast_t, _cast_cut) if _cast_cut >= 0.0 else _cast_t
		var s := smoothstep(m.turn.x, m.turn.y, t)
		# the shoulders reach forward with the push (first: the arms' frame is the shoulders' middle)
		var pr := deg_to_rad(m.reach.z) * smoothstep(m.reach.x, m.reach.y, t) * w
		if pr > 0.0:
			var ahead := _push_frame()[2]
			for side in 2:
				var arm := rig.left if side == 0 else rig.right
				var out := (rig.global[arm[1]].origin - rig.global[arm[0]].origin).normalized()
				var axis := out.cross(ahead)
				if axis.length() > 1e-3:
					rig.turn_bone(arm[0], Quaternion(axis.normalized(), pr))
			rig.compute_globals()
		var f := _push_frame()
		for side in 2:
			var arm := rig.left if side == 0 else rig.right
			var keys: Array[Vector4] = (m.left if side == 0 else m.right).duplicate()
			keys[0] = Vector4(keys[0].x, _push_start[side].x, _push_start[side].y, _push_start[side].z)
			var at := _cast_path(keys, t)
			var sh := rig.global[arm[1]].origin
			var pole := m.cup_pole[side].lerp(m.push_pole[side], s)
			rig.two_bone(arm[1], arm[2], arm[3], f[0] + f[1] * at.x + f[2] * at.y + f[3] * at.z,
				sh + f[1] * pole.x + f[2] * pole.y + f[3] * pole.z, w)
			var fingers := m.cup_fingers[side].slerp(m.push_fingers[side], s)
			var palm := m.cup_palm[side].slerp(m.push_palm[side], s)
			_push_hand(side, f[1] * fingers.x + f[2] * fingers.y + f[3] * fingers.z,
				f[1] * palm.x + f[2] * palm.y + f[3] * palm.z, w)
		var spread := smoothstep(m.spread.x, m.spread.y, t) * w
		_open_right_hand(w)
		_open_left_hand(w)  # (from the relaxed hand again: the run's clench and _pose_cast's spread gone)
		rig.compute_globals()
		for side in 2:
			_flatten_hand(side, spread)
		rig.compute_globals()
		_note_left_arm()
	# the wrists as shown (a push starts there) and the point between the palms
	var fr := _push_frame()
	for side in 2:
		var rel := rig.global[(rig.left if side == 0 else rig.right)[3]].origin - fr[0]
		_push_hands[side] = Vector3(rel.dot(fr[1]), rel.dot(fr[2]), rel.dot(fr[3]))
	var mid := Vector3.ZERO
	for side in 2:  # (each palm: between the wrist and the index finger's root)
		var hand := (rig.left if side == 0 else rig.right)[3]
		var b := rig.find(("Left" if side == 0 else "Right") + "HandIndex1")
		mid += (rig.global[hand].origin + rig.global[b if b >= 0 else hand].origin) * 0.25
	palms = rig.skeleton.global_transform * mid


## A hand turned so its fingers point along `fingers` and its palm faces `palm` (skeleton space), `w` of the way; the
## palm's turn about the fingers' line made PUSH_FORE_SHARE by the forearm. `side`: 0 left, 1 right.
func _push_hand(side: int, fingers: Vector3, palm: Vector3, w: float) -> void:
	var arm := rig.left if side == 0 else rig.right
	var pre := "Left" if side == 0 else "Right"
	var hand := arm[3]
	var knuckle := rig.find(pre + "HandIndex1")
	var thumb := rig.find(pre + "HandThumb1")
	if knuckle < 0 or thumb < 0:
		return
	if _palm_signs[side] == 0.0:
		var rf := rig.rest_global[knuckle].origin - rig.rest_global[hand].origin
		var rt := rig.rest_global[thumb].origin - rig.rest_global[hand].origin
		var inward := -rig.to_left if side == 0 else rig.to_left  # (at rest each palm faces his thigh)
		_palm_signs[side] = 1.0 if rf.cross(rt).dot(inward) > 0.0 else -1.0
	rig.aim_bone(hand, knuckle, fingers.normalized(), w)
	rig.compute_globals()
	for k in 2:
		var w0 := rig.global[hand].origin
		var fl := (rig.global[knuckle].origin - w0).normalized()
		var now := (rig.global[knuckle].origin - w0).cross(rig.global[thumb].origin - w0) * _palm_signs[side]
		now -= fl * now.dot(fl)
		var want := palm - fl * palm.dot(fl)
		if now.length() < 1e-3 or want.length() < 1e-3:
			return
		var turn := now.normalized().signed_angle_to(want.normalized(), fl) * w
		if k == 0:
			var fore := (w0 - rig.global[arm[2]].origin).normalized()
			rig.turn_bone(arm[2], Quaternion(fore, turn * PUSH_FORE_SHARE))
		else:
			rig.turn_bone(hand, Quaternion(fl, turn))
		rig.compute_globals()


## The pushing hand flat, `w` of the way: the finger and thumb bones straightened (each along the line before it: the
## index along the hand, from the wrist to its root; the thumb's first bone keeps its turn). Needs fresh globals; leaves
## them fresh.
func _flatten_hand(side: int, w: float) -> void:
	if w <= 0.001:
		return
	var pre := "Left" if side == 0 else "Right"
	var hand := (rig.left if side == 0 else rig.right)[3]
	for chain: Array in [["Index", hand], ["Thumb", rig.find(pre + "HandThumb1")]]:
		var prev: int = chain[1]
		for k: int in [1, 2, 3]:
			var b := rig.find(pre + "Hand" + str(chain[0]) + str(k))
			var tip := rig.find(pre + "Hand" + str(chain[0]) + str(k + 1))
			if b < 0 or tip < 0 or prev < 0 or (chain[0] == "Thumb" and k == 1):
				prev = b
				continue
			var line := (rig.global[b].origin - rig.global[prev].origin).normalized()
			rig.aim_bone(b, tip, line, w)
			rig.compute_globals()
			prev = b


## The right hand opens (its fingers back to their rest: the sword's fist and the run's clench gone), `w` of the way.
func _open_right_hand(w: float) -> void:
	if _right_fingers.is_empty():
		for i in rig.n:
			var nm := rig.skeleton.get_bone_name(i)
			if nm.contains("RightHand") and not nm.ends_with("RightHand"):
				_right_fingers.append(i)
	for b in _right_fingers:
		rig.rot[b] = rig.rot[b].slerp(rig.rest_rot[b], w).normalized()


# =====================================================================
# Sword combo
# =====================================================================

## Puts the sword (WandererModel.build_sword) in the right hand: `grip` places it in the hand
## bone's space while he swings (its origin in the fist, its -Y along the blade), `carry`
## between swings (turned in the fist so the blade hangs down out of the way; the sword turns
## from one to the other as the swing takes over the arm). `fist_deg`: the curl of each of
## FIST_BONES in degrees, about the axes of the slash clip's own fist. Needs slash clips.
func add_sword(grip: Transform3D, carry: Transform3D, fist_deg: PackedFloat32Array) -> void:
	if _slashes.is_empty():
		push_error("%s: no %s clips for a sword" % [_body.scene_file_path, SLASH_CLIP % 1])
		return
	_sword = WandererSword.new(rig, grip, carry, fist_deg, _slashes[0], _idle)


func has_sword() -> bool:
	return _sword != null


## Makes the "slash_heavy" clip the combo's first swing (in place of slash_1), with the sword at
## `grip` in the hand bone's space while it has the body (see add_sword). Needs the clip and a sword.
func add_heavy(grip: Transform3D) -> void:
	if _heavy == null or _sword == null:
		push_error("%s: no %s clip or no sword for a heavy swing" % [_body.scene_file_path, HEAVY_CLIP])
		return
	_sword.heavy_grip = grip
	_heavy_first = true
	var first := HeavySwing.new()
	first.clip = _heavy
	first.free = heavy_free
	first.chain = heavy_chain
	first.freeze = heavy_freeze
	first.hold = heavy_hold
	first.strike = heavy_strike
	first.peak = heavy_peak
	first.startup = heavy_startup
	first.speed = heavy_speed
	_heavy_swings = [first]


## Adds the combo's next heavy swing (the next slash_heavy_N clip, going on from the one before: it starts,
## `start` seconds into its clip, in that one's pose at its `chain`), in place of the slash_N swing on the upper
## body. Its timings are as the heavy_* vars (seconds into its clip at its own pace); `startup` real seconds from
## its start to its strike (`peak`), or 0: at its own pace. After add_heavy.
func add_heavy_swing(start: float, free: float, chain: float, freeze: float, hold: float, strike: Vector2, peak: float, startup: float) -> void:
	var i := _heavy_swings.size() - 1
	if not _heavy_first or i >= _heavy_next.size():
		push_error("%s: no %s clip (or no add_heavy before)" % [_body.scene_file_path, HEAVY_NEXT % (i + 2)])
		return
	var swing := HeavySwing.new()
	swing.clip = _heavy_next[i]
	swing.start = start
	swing.free = free
	swing.chain = chain
	swing.freeze = freeze
	swing.hold = hold
	swing.strike = strike
	swing.peak = peak
	swing.startup = startup
	swing.speed = _heavy_swings[0].speed
	_heavy_swings.append(swing)


## Adds the dash attack (the DASH_CLIP clip, on the whole body, like the heavy swings): a click during a dodge gives
## it instead of the combo; it plays along the dodge, which carries him the rest of its way (wizard.gd,
## dash_attack_active). After it the combo starts over. Timings as add_heavy_swing's, in seconds into
## its clip; `startup` real seconds from the click to its hit (`peak`, or 0: at its pace); `speed` its pace against
## its clip's own; `lunge` m it pushes him forward over `lunge_t` (seconds into its clip); held at full reach `hold`
## s, then recovering at `recover` times its clip's pace. After the combo's swings.
func add_dash_swing(free: float, strike: Vector2, peak: float, startup: float, lunge: float, lunge_t: Vector2, speed: float,
		hold: float, recover: float) -> void:
	if _dash_clip == null or not _heavy_first:
		push_error("%s: no %s clip (or no add_heavy before)" % [_body.scene_file_path, DASH_CLIP])
		return
	var swing := HeavySwing.new()
	swing.clip = _dash_clip
	swing.free = free
	swing.chain = peak  # once the stab is in (full reach), a click goes on into the combo's swing 1 (the user's call)
	swing.strike = strike
	swing.peak = peak
	swing.startup = startup
	swing.lunge = lunge
	swing.lunge_t = lunge_t
	swing.speed = speed
	if hold > 0.0:
		swing.freeze = peak  # (held at full reach for `hold` s, then its recovery at `recover` times its clip's pace)
	swing.hold = hold
	swing.recover = recover
	_dash_i = _heavy_swings.size()
	_heavy_swings.append(swing)


## Adds the sword special (the SPECIAL_CLIP clip, on the whole body, like the heavy swings; key Q, request_special):
## a dash forward into a crouched wide slash. Timings as add_heavy_swing's, in seconds into its clip. After it the combo starts
## over (a click once it is free goes on into swing 1). After the combo's swings.
func add_special_swing(free: float, strike: Vector2, peak: float, speed: float, lunge: float, lunge_t: Vector2) -> void:
	if _special_clip == null or not _heavy_first:
		push_error("%s: no %s clip (or no add_heavy before)" % [_body.scene_file_path, SPECIAL_CLIP])
		return
	var swing := HeavySwing.new()
	swing.clip = _special_clip
	swing.free = free
	swing.chain = free
	swing.strike = strike
	swing.peak = peak
	swing.speed = speed
	swing.lunge = lunge   # (a dash forward: `lunge` m over `lunge_t`, seconds into its clip)
	swing.lunge_t = lunge_t
	_special_i = _heavy_swings.size()
	_heavy_swings.append(swing)


## The sword special (key Q): plays now, from whatever he is doing (it cuts a swing short, as the dash attack does);
## not while it plays already, until it is free. True if it started.
func request_special() -> bool:
	if _sword == null or _special_i < 0:
		return false
	if _slash_on and _slash_i == _special_i and _heavy_t / heavy_key_rate < heavy_free:
		return false
	_sword.draw()  # (it appears with the special)
	if _heavy_on:
		cancel_heavy()
	_slash_i = _special_i
	_slash_t = 0.0
	_slash_on = true
	_slash_queued = false
	_heavy_pending = true
	_heavy_goes_on = false
	_special_struck = false
	_kept = -1
	return true


## True while the sword special dashes him forward (its lunge, before its strike).
func special_dashing() -> bool:
	return special_swing() and _heavy_on and not _special_struck and _heavy_t / heavy_key_rate <= _heavy_lunge_t.y


## True while the swing playing is the sword special.
func special_swing() -> bool:
	return _special_i >= 0 and _slash_i == _special_i


## The swing playing (or last played): 0, 1, 2 the combo's, in order; -1 none. The dash
## attack is dash_swing().
func swing_index() -> int:
	return _slash_i


## True while a sword swing plays (the combo's, the heavy one, the dash attack, the special), or waits to start.
func swinging() -> bool:
	return _slash_on or _heavy_on or _heavy_pending


## True while the swing playing is the dash attack.
func dash_swing() -> bool:
	return _dash_i >= 0 and _slash_i == _dash_i


## True while a dash attack waits to start or plays (wizard.gd plays it along the dodge, which carries him on).
func dash_attack_active() -> bool:
	return _dash_i >= 0 and _slash_i == _dash_i and (_heavy_pending or _heavy_on)


## Makes swing `i` of the combo the playing heavy swing (its clip and timings in the heavy_* vars).
func _use_heavy(i: int) -> void:
	var swing := _heavy_swings[i]
	_heavy = swing.clip
	heavy_start = swing.start
	heavy_free = swing.free
	heavy_chain = swing.chain
	heavy_freeze = swing.freeze
	heavy_hold = swing.hold
	heavy_strike = swing.strike
	heavy_peak = swing.peak
	heavy_startup = swing.startup
	heavy_speed = swing.speed
	heavy_recover_speed = swing.recover
	_heavy_lunge = swing.lunge
	_heavy_lunge_t = swing.lunge_t


## A click: starts a swing, or queues the next one. While a swing plays, a click from
## SLASH_QUEUE_FROM of it on queues the next swing, which starts right where this one ends
## (the clips are cut so each ends in the next one's first frame; the last leads back to
## the first). Not queued, the upper body eases back to locomotion when the swing ends; a
## click within SLASH_GRACE of that still goes on to the next swing, later ones start over.
## With heavy swings (add_heavy, add_heavy_swing), each ends for the combo at its heavy_chain (its
## held stance and gather go on in the whole body, under the next swing if one comes). A click until its
## heavy_freeze and its hold (its stance held still) still goes on to the next swing; later, the combo starts
## over. Cut short by moving, it keeps its place a while (_keep_combo); by a dodge, it starts over.
## A queued next swing is not cut short by moving.
func request_slash() -> void:
	if _sword == null:
		return
	_sword.draw()  # (it appears with this click's swing)
	if _dash_i >= 0 and (dodging or dash_window) and not (_slash_on and _slash_i == _dash_i):
		_slash_i = _dash_i  # (dodging, or just after: the dash attack, not the combo)
		_slash_t = 0.0
		_slash_on = true
		_slash_queued = false
		_heavy_pending = true
		_heavy_goes_on = false
		_kept = -1
		return
	if _slash_on:
		var at := _heavy_t / heavy_key_rate - heavy_start if _slash_heavy() else _slash_t
		var length := heavy_chain - heavy_start if _slash_heavy() else _slashes[_slash_i].length
		if at >= SLASH_QUEUE_FROM * length:
			_slash_queued = true
		return
	# the combo goes on only from a swing still playing (a heavy one: into its gather, so the next starts in the
	# pose it was cut to go on from); cut short by moving, or played out, it starts over
	var go_on := _slash_i >= 0 and _slash_since <= SLASH_GRACE
	if _heavy_first:
		go_on = _slash_i >= 0 and _slash_i != _dash_i and _slash_i != _special_i and _heavy_on and _heavy_window()
		if _kept >= 0:  # a dodge cut the combo short: it goes on from there
			go_on = true
			_slash_i = _kept
		_kept = -1
	_heavy_goes_on = go_on
	_slash_i = (0 if _slash_i == _dash_i or _slash_i == _special_i else (_slash_i + 1) % _slashes.size()) if go_on else 0  # (after the dash attack or the special: swing 1)
	_slash_t = 0.0
	_slash_on = true
	_slash_queued = false
	if _slash_heavy():
		_heavy_pending = true


## True while the combo's playing swing is the heavy one.
func _slash_heavy() -> bool:
	return _heavy_first and _slash_i >= 0 and _slash_i < _heavy_swings.size()


## How far through its cut the swing is (0 at the start of the strike, 1 at its end), on the same clock as cutting;
## -1 when not cutting.
func cut_progress() -> float:
	if not cutting():
		return -1.0
	if _slash_on and not _slash_heavy():
		return _slash_t / _slashes[_slash_i].length
	return inverse_lerp(heavy_strike.x, heavy_strike.y, _heavy_t / heavy_key_rate)


## How long the cut now going on lasts, in seconds, worked out from its clip (a swing: the rest of its clip at its
## speed; the heavy swing: its strike at its pace). The whoosh uses it the first time each attack cuts; after that,
## how long it really lasted (its timing is fixed).
func _cut_seconds_guess() -> float:
	if _slash_on and not _slash_heavy():
		return (_slashes[_slash_i].length - _slash_t) / (slash_key_rate * slash_speed)
	return (heavy_strike.y - heavy_strike.x) / maxf(_heavy_pace(), 0.01)


## True while the blade cuts, for its trail: a swing that fully has the upper body, or the heavy
## swing's strike (heavy_strike) while it has the whole body. Not while blending into or out of a
## swing: that sweep is not a cut.
func cutting() -> bool:
	if _slash_on and not _slash_heavy() and _slash_w > 0.995:
		return true
	var t := _heavy_t / heavy_key_rate
	return _heavy_on and _heavy_arm_w() > 0.995 and _slash_w < 0.005 and t >= heavy_strike.x and t <= heavy_strike.y


## How much of the sword arm the heavy swing has: its whole-body blend, or from a sprint its wind-up on the
## upper body before that.
func _heavy_arm_w() -> float:
	return maxf(_heavy_w, _heavy_u)


## How much of his pose the heavy swing has (0..1): its clip leans him on its own. From a sprint his
## running lean goes a little ahead of that, while both feet are off the ground before the plant (the
## lean tips him about his feet: undone on a planted foot, it would move it).
func heavy_blend() -> float:
	if _heavy_on and _heavy_run:
		return maxf(_heavy_w, smoothstep(_run_d - HEAVY_UNLEAN.x, _run_d - HEAVY_UNLEAN.y, _run_tau))
	return _heavy_w


## True while the heavy swing holds his facing on its lunge direction (heavy_yaw).
func heavy_holds_aim() -> bool:
	return _heavy_on


## The heavy swing. wizard.gd calls this before it moves him; while it returns true,
## heavy_velocity is his velocity. The click that starts it locks the way he lunges and faces
## (`aim_yaw`, the aim at that moment); from then on the clip's own travel moves him (so its
## planted feet stay put), eased in from his own velocity as the pose blends in. Move input
## does nothing until heavy_free; after that it cuts the swing short (locomotion and wizard.gd's
## movement take over again). Played out, it ends in the idle.
## Its wind-up is timed so the strike comes heavy_startup after the click, standing or moving. Clicked
## while moving, the pose blends in over HEAVY_IN_MOVING from the one he had at the click, held.
## With heavy_plant set (off for the wanderer, who uses the blend above), clicked mid-sprint (running forward,
## the aim within HEAVY_RUN_AIM of the way he runs) he keeps running instead: the clip's wind-up plays on his upper body while his legs sprint on at his
## speed, the run turning toward the lunge while both feet are off the ground. The clip's front
## foot plants on the left (heavy_plant): the wind-up is timed so that comes just as the sprint's
## left foot lands (it starts up to HEAVY_SKIP in, or waits for the next step, easing into the
## clip's pace), and over the HEAVY_HAND before it the whole body goes over to the clip. His speed
## goes over to the clip's with it, all but HEAVY_KEEP of it, which the planted foot brakes away
## over HEAVY_BRAKE. From there on it plays as from standing.
func heavy_tick(dt: float, aim_yaw: float, vel: Vector3, has_input: bool) -> bool:
	if not _heavy_first:
		return false
	if _heavy_pending:
		_heavy_pending = false
		# going on from the heavy swing before (still playing): blend in from its pose, quickly. Starting the combo
		# over while one still plays (in its gather): from its pose too, as from moving
		_heavy_chained = _heavy_goes_on and _heavy_on and _heavy_w > 0.5
		var over_heavy := _heavy_w > 0.001  # (playing, or still fading out after a cut)
		if over_heavy:
			for i in rig.n:
				_from_pos[i] = _heavy_out_pos[i]
				_from_rot[i] = _heavy_out_rot[i]
		# where it starts: going on from the swing before, at the same moment of the combo (its clips hold the same
		# poses there), no earlier than that one's chain, no later than its held stance
		var at := clampf(_heavy_t / heavy_key_rate, heavy_chain, heavy_freeze)
		var in_gather := heavy_freeze > 0.0 and _heavy_t > heavy_freeze * heavy_key_rate + 0.01  # (not the pose the next starts in)
		var i := _slash_i if _slash_heavy() else 0
		_use_heavy(i)
		_kept = -1
		if _heavy_chained:
			heavy_start = maxf(heavy_start, at)
		elif _heavy_goes_on and i > 0:
			# going on with the combo, but not from the swing before (after a dodge): from its held stance, blended
			heavy_start = maxf(heavy_start, _heavy_swings[i - 1].freeze)
		_heavy_on = true
		_heavy_held = 0.0
		_heavy_t = heavy_start * heavy_key_rate
		_heavy_in = 0.0
		_heavy_entry = Vector3(vel.x, 0.0, vel.z)
		heavy_yaw = aim_yaw  # (each swing of the combo turns to the aim at its start, as in Hades: he pivots on the spot)
		_heavy_run = false
		var speed := _heavy_entry.length()
		_heavy_in_len = HEAVY_IN_MOVING if speed > HEAVY_MOVING or over_heavy else HEAVY_IN
		if _heavy_chained and not in_gather:
			_heavy_in_len = HEAVY_CHAIN_IN
		if heavy_plant > 0.0 and not _heavy_chained and speed >= HEAVY_RUN_MIN and _run_amount >= 0.6 and not _backward and _stop != Stop.PLAY \
				and _heavy_entry.angle_to(Vector3(sin(aim_yaw), 0.0, cos(aim_yaw))) <= HEAVY_RUN_AIM:
			_start_run(_heavy_entry / speed, speed)
		cancel_stop()
		if _idle != null:  # the clip ends in the idle's first frame: the idle clip gets there just then
			var left := (_heavy.length / heavy_key_rate - heavy_start) / heavy_speed + heavy_hold
			if heavy_recover_speed > 0.0 and heavy_freeze > 0.0:
				left = (heavy_freeze - heavy_start) / heavy_speed + heavy_hold + (_heavy.length / heavy_key_rate - heavy_freeze) / heavy_recover_speed
			if _heavy_warped():
				left = heavy_startup + (_heavy.length / heavy_key_rate - heavy_peak) / heavy_speed + heavy_hold
			if _heavy_run:
				left = _run_d + (_heavy.length / heavy_key_rate - heavy_plant) / heavy_speed
			_idle_phase = fposmod(-left / _idle.length, 1.0)
	if not _heavy_on:
		return false
	_had_input = has_input  # (keeps stop_tick's key release fresh)
	if has_input and _heavy_t >= heavy_free * heavy_key_rate and not _slash_queued:  # (a queued next swing wins)
		_keep_combo()  # (moving cuts it short, but the combo keeps its place)
		cancel_heavy()
		return false
	var t := minf(_heavy_t + dt * heavy_key_rate * _heavy_pace(), _heavy.length)
	if _heavy_warped():
		t = minf(_warped_clip_time(_heavy_in + dt) * heavy_key_rate, _heavy.length)
	if _heavy_run:
		_run_tau += dt
		t = minf(_run_clip_time(_run_tau) * heavy_key_rate, _heavy.length)
	var fz := heavy_freeze * heavy_key_rate
	if heavy_hold > 0.0 and t > fz and heavy_recover_speed > 0.0 and _heavy_held < heavy_hold:  # the dash attack: held still
		if _heavy_t >= fz:
			_heavy_held += dt
		t = fz
	elif heavy_hold > 0.0 and t > fz and heavy_recover_speed <= 0.0:  # a combo swing: its gather, slowed over the hold's time too
		if _heavy_t >= fz:
			_heavy_held += dt
		var rest := _heavy.length - fz
		var u := clampf(_heavy_held / (rest / heavy_key_rate / heavy_speed + heavy_hold), 0.0, 1.0)
		t = fz + rest * (0.5 * u + 0.5 * u * u)
	var step := _heavy.travel(t) - _heavy.travel(_heavy_t)
	var lunge_step := _heavy_lunge * (smoothstep(_heavy_lunge_t.x * heavy_key_rate, _heavy_lunge_t.y * heavy_key_rate, t)
		- smoothstep(_heavy_lunge_t.x * heavy_key_rate, _heavy_lunge_t.y * heavy_key_rate, _heavy_t)) if _heavy_lunge > 0.0 else 0.0
	if special_swing() and not _special_struck and t >= heavy_peak * heavy_key_rate:
		_special_struck = true
		special_struck.emit()
	_heavy_t = t
	_heavy_in += dt
	var clip_vel := Basis(Vector3.UP, heavy_yaw) * (step / dt) if dt > 0.0 else Vector3.ZERO
	if _heavy_run:
		heavy_velocity = _run_velocity(dt, clip_vel)
	else:
		heavy_velocity = _heavy_entry.lerp(clip_vel, smoothstep(0.0, _heavy_in_len, _heavy_in))
	heavy_lunge_velocity = Basis(Vector3.UP, heavy_yaw) * Vector3(0.0, 0.0, lunge_step / dt) if dt > 0.0 else Vector3.ZERO
	heavy_velocity += heavy_lunge_velocity
	if _heavy_t >= _heavy.length:
		_heavy_on = false
	return true


## True while a click still goes on to the combo's next swing: up to its gather's start, and heavy_hold s from there.
func _heavy_window() -> bool:
	if heavy_freeze <= 0.0:
		return false
	if heavy_hold <= 0.0 or heavy_recover_speed > 0.0:
		return _heavy_t <= heavy_freeze * heavy_key_rate
	return _heavy_held < heavy_hold


## How fast the heavy swing's clip plays now: heavy_speed, or after its held stance heavy_recover_speed (if set).
func _heavy_pace() -> float:
	if heavy_recover_speed > 0.0 and heavy_freeze > 0.0 and _heavy_t >= heavy_freeze * heavy_key_rate:
		return heavy_recover_speed
	return heavy_speed


## True while its wind-up is timed to heavy_startup (not the wind-up on the run, which keeps its own timing).
func _heavy_warped() -> bool:
	return heavy_startup > 0.0 and heavy_peak > 0.0 and not _heavy_run


## Seconds into the heavy clip (at its own pace) `tau` real seconds after the click: its strike (heavy_peak)
## at heavy_startup, the wind-up's pace easing (linearly: faster than its own; else slow, speeding up) into the
## clip's own there; after it, its own.
func _warped_clip_time(tau: float) -> float:
	var t0 := heavy_startup
	if tau >= t0:
		return heavy_peak + (tau - t0) * heavy_speed
	var span := heavy_peak - heavy_start
	var a := 2.0 * span / t0 - heavy_speed  # the pace at the click
	if a < 0.0:
		# slower than its own (a heavier wind-up): it starts slow and speeds up into the strike, reaching its own
		# pace there
		return heavy_start + span * pow(tau / t0, heavy_speed * t0 / span)
	return heavy_start + a * tau + (heavy_speed - a) * tau * tau / (2.0 * t0)


## Plans the heavy swing's wind-up on the run (see heavy_tick): `dir` the way he runs, at `speed`.
## The plant comes as the sprint's left foot next lands (or the one after, if the wind-up would have
## to start more than HEAVY_SKIP in). Up to heavy_plant before it the wind-up plays at the clip's own
## pace (started that far short of its start: skipped in); further off it starts at once and slower,
## easing into the clip's pace by the plant (from standing still, at twice heavy_plant), and beyond
## that it waits, running.
func _start_run(dir: Vector3, speed: float) -> void:
	_heavy_run = true
	_run_dir = dir
	_run_speed = speed
	_run_cycle = _run_cycle_length() / speed
	_run_tau = 0.0
	var plant := heavy_plant / heavy_speed  # seconds of the clip's own playing before its plant
	var d := fposmod(RUN_LAND_LEFT - _phase, 1.0) * _run_cycle
	if d < plant - HEAVY_SKIP / heavy_speed:
		d += _run_cycle
	_run_d = d
	_run_wait = maxf(0.0, d - 2.0 * plant)
	var span := d - _run_wait
	_run_a = (heavy_plant - heavy_speed * span) / (span * span) if span > plant else 0.0


## Seconds into the heavy clip (at its own pace) `tau` seconds after a click on the run: at the
## clip's own pace from the plant on; before it, eased so it gets there at that pace (see _start_run).
func _run_clip_time(tau: float) -> float:
	var left := _run_d - maxf(tau, _run_wait)  # seconds to the plant
	var c := heavy_plant - heavy_speed * left
	if left > 0.0:
		c -= _run_a * left * left
	return maxf(c, 0.0)


## His velocity while the heavy swing started on the run: his running speed, turning toward the lunge
## (heavy_yaw) while no foot is down (and by the plant at the latest), going over to the clip's own
## (`clip_vel`) with the hand-over, all but HEAVY_KEEP of it, which brakes away over HEAVY_BRAKE after.
func _run_velocity(dt: float, clip_vel: Vector3) -> Vector3:
	var left := _run_d - _run_tau
	var ang := _run_dir.signed_angle_to(Vector3(sin(heavy_yaw), 0.0, cos(heavy_yaw)), Vector3.UP)
	var rate := HEAVY_STEER * _run_airborne()
	if left <= 0.0:
		rate = INF
	elif left < HEAVY_HAND:
		rate = maxf(rate, absf(ang) / left)
	_run_dir = _run_dir.rotated(Vector3.UP, clampf(ang, -rate * dt, rate * dt))
	var k := (1.0 - HEAVY_KEEP) * smoothstep(_run_d - HEAVY_SLOW, _run_d, _run_tau)
	if left <= 0.0:
		k = lerpf(1.0 - HEAVY_KEEP, 1.0, minf(-left / HEAVY_BRAKE, 1.0))
	return (_run_dir * _run_speed).lerp(clip_vel, k)


## 1 while both of the sprint's feet are off the ground (from its phase), else 0.
func _run_airborne() -> float:
	for k in 2:
		var d := wrapf(_phase - RUN_LAND_LEFT - 0.5 * k, -0.5, 0.5)
		if d >= RUN_CONTACT.x and d <= RUN_CONTACT.y:
			return 0.0
	return 1.0


## One line of its state, for the flight recorder (FlightRecorder): the combo, the playing heavy swing, the stop.
func debug_state() -> String:
	return "swing %d%s%s t %.3f start %.3f in %.3f w %.2f%s%s%s kept %d%s | stop %d w %.2f" % [
		_slash_i + 1, " on" if _heavy_on else " off", " chained" if _heavy_on and _heavy_chained else "",
		_heavy_t / heavy_key_rate, heavy_start, _heavy_in, _heavy_w, " pending" if _heavy_pending else "",
		" queued" if _slash_queued else "", " slash_on" if _slash_on else "", _kept, " dodging" if dodging else "",
		_stop, _stop_w]


## A dodge (wizard.gd): ends the heavy swing early; the combo starts over after it (a click during the dodge gives
## the dash attack: add_dash_swing, and so does a swing clicked for but not started yet).
func dodge() -> void:
	var pending := _heavy_pending
	cancel_heavy()
	if pending and _dash_i >= 0:
		# a swing clicked for but not started yet (the same moment as the dodge): it becomes the dash attack
		_slash_i = _dash_i
		_slash_t = 0.0
		_slash_on = true
		_slash_queued = false
		_heavy_pending = true
		_heavy_goes_on = false
		return
	_heavy_pending = pending
	if not pending:
		_slash_i = -1  # (the combo starts over)
		_slash_on = false
		_slash_queued = false
		_slash_since = 99.0


## The swing about to be cut short by moving: if it was still playing (up to the end of its held
## stance) and has a next one, a click up to COMBO_KEEP after still goes
## on to that next one, blending in from wherever the body is.
func _keep_combo() -> void:
	var playing := _heavy_on and (_slash_on or _heavy_window())
	if _heavy_first and playing and _slash_i >= 0 and _slash_i + 1 < _heavy_swings.size():
		_kept = _slash_i
		_kept_since = 0.0


## Ends the heavy swing early (move input after heavy_free, a dash): the pose blends back to
## locomotion. (If it was still the combo's playing swing, _tick_slash ends that swing.)
func cancel_heavy() -> void:
	_heavy_pending = false
	_heavy_on = false


## True while the sword is in his hand (for the trail and the afterimages).
func sword_out() -> bool:
	return _sword != null and _sword.out()


## The sword's blade, where the trail runs, in world space: [base, tip] (from this frame's pose).
func blade_points() -> PackedVector3Array:
	return _sword.blade_points()


## The sword vanishes now if it is out (WandererSword.put_away).
func put_sword_away() -> void:
	if _sword != null:
		_sword.put_away()


## The sword appears in his hand (WandererSword.draw), as a swing would draw it.
func draw_sword() -> void:
	if _sword != null:
		_sword.draw()


## A blade's enchantment laid over the sword (WandererSword.overlay), if he has one; null takes it off.
func sword_overlay(material: Material) -> void:
	if _sword != null:
		_sword.overlay(material)


## The sword in world space (WandererSword.blade_world). Needs a sword.
func blade_world() -> Transform3D:
	return _sword.blade_world()


## Plays the combo and lays the playing swing's upper body over locomotion (in rig.rot). The
## clip's hips turn (from their rest) goes into the lowest spine bone, so the chest turns and
## leans as in the clip while the legs and hips stay locomotion's.
func _tick_slash(dt: float) -> void:
	if _sword == null:
		return
	if _slash_on and _slash_heavy():
		# the heavy swing plays on its own clock (heavy_tick); for the combo it ends at heavy_chain,
		# or when it is cut short
		if not _heavy_pending and (not _heavy_on or _heavy_t >= heavy_chain * heavy_key_rate):
			if _slash_queued:
				_slash_queued = false
				var from_dash := _slash_i == _dash_i or _slash_i == _special_i
				_slash_i = 0 if from_dash else (_slash_i + 1) % _slashes.size()
				_slash_t = 0.0
				if _slash_heavy():
					_heavy_pending = true
					# (the combo's swings chain pose to pose; after the dash attack, swing 1 does
					# not start from its pose: it blends in from wherever the body is)
					_heavy_goes_on = not from_dash
			else:
				_slash_on = false
				_slash_since = 0.0
	elif _slash_on:
		_slash_t += dt * slash_key_rate * slash_speed
		var length := _slashes[_slash_i].length
		if _slash_t >= length:
			if _slash_queued:
				_slash_queued = false
				_slash_t -= length
				_slash_i = (_slash_i + 1) % _slashes.size()
				if _slash_heavy():
					_slash_t = 0.0
					_heavy_pending = true
			else:
				_slash_t = length
				_slash_on = false
				_slash_since = 0.0
	else:
		_slash_since += dt
	if _kept >= 0 and not dodging:
		_kept_since += dt
		if _kept_since > COMBO_KEEP:
			_kept = -1
	var upper := _slash_on and not _slash_heavy()  # (the heavy swing has the whole body, in _tick_locomotion)
	_slash_amount = move_toward(_slash_amount, 1.0 if upper else 0.0, dt / (SLASH_IN if upper else SLASH_OUT))
	_slash_w = smoothstep(0.0, 1.0, _slash_amount)
	# the sword: in the grip while a swing has the arm (the heavy swing's own grip while it has it alone,
	# easing to the carry through its recovery)
	var heavy_arm := 0.0
	if _heavy_first:
		# the arm goes over to the carry over its gather: from its held stance (heavy_freeze: up to then the combo's next
		# swing may still start, in the swing's grip), or with no next swing, from heavy_free
		var fade_from := heavy_freeze if heavy_freeze > 0.0 else heavy_free
		heavy_arm = _heavy_arm_w() * (1.0 - smoothstep(fade_from * heavy_key_rate, _heavy.length, _heavy_t))
	# (eased: a swing starting over the one before's recovery takes the grip back from the carry smoothly, not in
	# one frame)
	_heavy_arm_s = move_toward(_heavy_arm_s, heavy_arm, dt / GRIP_BLEND)
	heavy_arm = _heavy_arm_s
	# the dash attack's thrust done (its arm coming back) and no move key held: the sword goes at once, standing
	var dash_done := _heavy_on and _dash_i >= 0 and _slash_i == _dash_i and not _had_input \
		and _heavy_t / heavy_key_rate >= WandererSword.THRUST_OUT.x
	_sword.tick(dt, _slash_w, heavy_arm, _slash_on or _heavy_on, dash_done, _move, _had_input)
	if _slash_w <= 0.001 or _slash_i < 0:
		return
	var clip := _slashes[_slash_i]
	rig.to_rest(rig.pos_c, rig.rot_c)
	clip.sample_at(_slash_t, rig.pos_c, rig.rot_c)
	rig.rot_c[rig.spine[0]] = rig.rest_rot[rig.hips].inverse() * rig.rot_c[rig.hips] * rig.rot_c[rig.spine[0]]
	for b in _slash_bones:
		rig.rot[b] = rig.rot[b].slerp(rig.rot_c[b], _slash_w).normalized()


# =====================================================================
# Dash afterimages
# =====================================================================

## Fills the inside of the hood with darkness: a pitch-black shape on the head bone that no
## light reaches (Mats.VOID), so the face is a void from every angle. `offset` (from the head
## bone, in metres: x toward his left, y up, z forward) and `radii` place an ellipsoid just
## behind the hood's opening. Measured on a 1.85 m model; scales with the model's size.
func add_face_void(offset: Vector3, radii: Vector3) -> void:
	var head := rig.bone("Head")
	var fwd := Vector3.ZERO
	for leg in rig.legs:
		fwd += rig.rest_global[leg[3]].origin - rig.rest_global[leg[2]].origin
	fwd = (fwd - rig.up * fwd.dot(rig.up)).normalized()
	var size := (rig.rest_global[head].origin - rig.rest_global[rig.hips].origin).length() / HIPS_TO_HEAD
	var center := rig.rest_global[head].origin + (rig.to_left * offset.x + rig.up * offset.y + fwd * offset.z) * size
	var shape := Basis(rig.to_left * radii.x, rig.up * radii.y, fwd * radii.z) * size
	var attach := BoneAttachment3D.new()
	attach.name = FACE_VOID
	rig.skeleton.add_child(attach)
	attach.bone_name = rig.skeleton.get_bone_name(head)  # (set once it knows its skeleton)
	var mat := ShaderMaterial.new()
	mat.shader = Mats.VOID
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = sphere
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the attachment follows the head bone's pose: place the shape in the bone's own space
	mi.transform = rig.rest_global[head].affine_inverse() * Transform3D(shape, center)
	attach.add_child(mi)


## A copy of the skeleton and its skinned mesh in `material`, for an afterimage.
func make_ghost(material: Material) -> Skeleton3D:
	var ghost := rig.skeleton.duplicate() as Skeleton3D
	for phys in ghost.find_children("*", "SpringBoneSimulator3D", false, false):
		ghost.remove_child(phys)
		phys.free()  # (an afterimage holds still: no cloth physics)
	var void_copy := ghost.get_node_or_null(NodePath(FACE_VOID))
	if void_copy != null:
		ghost.remove_child(void_copy)
		void_copy.free()  # afterimages glow as one silhouette: no void
	for glow in ghost.find_children(WandererSword.GLOW_NODE, "", true, false):
		glow.get_parent().remove_child(glow)
		glow.free()
	for n in ghost.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.get_surface_override_material_count():
			mi.set_surface_override_material(s, null)
	return ghost


## Freezes a ghost (from make_ghost, under the top-level `root`) in the current pose.
func pose_ghost(ghost: Skeleton3D, root: Node3D) -> void:
	for i in rig.n:
		ghost.set_bone_pose_position(i, rig.pos[i])
		ghost.set_bone_pose_rotation(i, rig.rot[i])
	root.global_transform = rig.skeleton.global_transform
	if _sword != null:
		_sword.pose_ghost(ghost)
