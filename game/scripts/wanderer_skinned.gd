class_name WandererSkinned
extends Node3D
## The wanderer as an imported, rigged and animated model, with the file's own walk and
## run clips: model H (wanderer_model_h.gd), the Meshy mesh rigged by Mixamo,
## assets/characters/wanderer_mixamo/wanderer_mixamo.glb, with the old model G's walk
## copied onto its skeleton in Blender, Mixamo's "Run Forward" as its run (a sprint) and
## Mixamo's idle for standing.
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
##    art/models/wanderer/scripts/heavy.py), it is the combo's first swing and plays on the
##    whole body here, over locomotion: a lunge moved by the clip's own root motion (see
##    heavy_tick). Clicked mid-sprint, its wind-up first plays on the upper body while the legs
##    run on, and the whole body goes over to it as the sprint's left foot plants.
## 2. The sword combo, if the model has "slash_1", "slash_2", ... clips (H: Mixamo's
##    "Sword And Shield Slash", split by art/models/wanderer/scripts/slash.py) and a sword
##    (add_sword): the playing swing's upper body (spine, neck, head, right arm) laid over
##    locomotion; the legs and the left arm stay locomotion's. See request_slash.
## 3. The fire arm: wizard.gd's cast pose (the quarterback hold while charging, the
##    overhand throw) laid over the clip on the left arm, and its body twist on the
##    spine; the right arm reaches toward the target for balance (not while swinging).
## 4. The sword hand's fist (fixed curls on the thumb and index chains).
## The poses are computed here rather than by an AnimationTree, so the hand is final
## when the caster reads it in the same frame (left_hand).
##
## He faces +Z; his left side (the fire arm) is +X.

const SHADER := preload("res://shaders/lit_actor_gltf.gdshader")

# ----- locomotion -----
const WALK_CLIP := &"walking"
const RUN_CLIP := &"running"
const CLIP_START := 1.0 / 24.0  # each loop's first key repeats its second: a cycle starts here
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

# ----- footsteps (the user's clip, art/audio/running-footsteps.mp3, cut into single steps: assets/audio/footsteps) -----
## A step plays as a foot lands: at these phases of the shared walk/run cycle (measured on the clips: the foot comes
## down), blended from the walk's to the run's with the run; and at the run-to-stop's brake step (STOP_LAND).
const STEP_WALK := Vector2(0.32, 0.82)   # (left, right)
const STEP_RUN := Vector2(0.28, 0.80)
const STEP_DB := Vector2(-34.0, -26.0)   # how loud: walking, running (dB; the user: halved three times from the first) ...
const STEP_DB_JITTER := 1.5              # ... give or take this much
const STEP_PITCH := 1.06                  # each up to this much higher or lower in pitch (no two alike)
const STEP_COUNT := 17

# ----- the sword's whoosh (the user's four Firefly clips, art/audio/sword-swing-N.wav, each trimmed to its swing) -----
## One whoosh per cut (cutting: a swing's strike), its loud part (WHOOSH_SPANS: seconds into the clip) laid over the
## cut, start to end: it plays at one steady speed for the whole swing, set as the cut begins by how long that cut
## lasts (a fast swing plays it faster and a little higher, a slow one slower and lower; steady, so its pitch never
## wobbles: the user heard the live steering's wobble as "so wrong"). Past the cut, its tail plays on.
## A test of them all (key J picks one, key K turns the steering off: each at its own speed). Each clip, and its loud
## part (s into it: its rise, peak and fall).
const WHOOSHES: Array[AudioStream] = [preload("res://assets/audio/sword/light_whoosh_full.ogg"),
	preload("res://assets/audio/sword/light_whoosh.ogg"),
	preload("res://assets/audio/sword/whoosh_3.ogg"),
	preload("res://assets/audio/sword/heavy_swing_3.ogg"),
	preload("res://assets/audio/sword/swing_1.ogg"), preload("res://assets/audio/sword/swing_2.ogg"),
	preload("res://assets/audio/sword/swing_3.ogg"), preload("res://assets/audio/sword/swing_4.ogg")]
const WHOOSH_SPANS: Array[Vector2] = [Vector2(0.04, 0.34), Vector2(0.04, 0.34), Vector2(0.04, 0.24), Vector2(0.04, 0.36), Vector2(0.03, 0.36), Vector2(0.03, 0.38),
	Vector2(0.04, 0.31), Vector2(0.03, 0.33)]
## ... and each one's peak (s into the clip): at its own speed, it is started so this lands mid-cut
const WHOOSH_PEAKS: Array[float] = [0.19, 0.19, 0.14, 0.18, 0.18, 0.15, 0.15, 0.15]
static var whoosh_pick := 0        # which one plays (key J; 0: the user's "minimalist light whoosh", made fuller: its
                                   # high hiss cut, its body (100-600 Hz) raised, its sub rumble cut; 1: as it was)
static var whoosh_steered := true  # its speed set by the swing's length (key K), or its own
## Set by the swing's length: a cut WHOOSH_REF s long plays it at its own speed; shorter ones faster (and higher),
## longer ones slower (the user: "the same sound every time" felt wrong), within WHOOSH_PITCH; its peak mid-cut.
const WHOOSH_REF := 0.19
## The steel layer (the user's "knife slice", art/audio/knife-slice.mp3, trimmed): played with every whoosh, at the
## same speed, its peak (SLICE_PEAK, s into it) at the same moment, a little quieter, so a slash is air and blade
## (the whoosh alone sounded "too airy"). Key O turns it on and off.
const SLICE := preload("res://assets/audio/sword/blade_slice.ogg")
const SLICE_PEAK := 0.13
const SLICE_DB := -27.0
static var slice_on := true
const WHOOSH_VARY := 0.03          # at its own speed, each swing a little higher or lower (no two alike)
const WHOOSH_DB := -26.5   # (the user could not hear the light whoosh at -34.5, under the music: up 8 dB)
const WHOOSH_PITCH := Vector2(0.75, 1.6)  # the most it slows or speeds up (more sounds squeaky, or dull)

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
# the right arm reaching toward the target (wizard.gd's BAL_R reaches out to the side
# for the sword; with an empty hand he points at the target): shoulder yaw, pitch, elbow
const BAL_YAW := 0.05
const BAL_PITCH := -1.2
const BAL_ELBOW := -0.3

# ----- sword combo -----
const SLASH_CLIP := "slash_%d"  # slash_1, slash_2, ...: each swing's last frame is the next one's first
const SLASH_IN := 0.08          # s: a swing takes over the upper body from locomotion ...
const SLASH_OUT := 0.1          # ... and gives it back when the combo stops
const SLASH_QUEUE_FROM := 0.0   # of a swing: a click from here on queues the next swing (earlier ones are dropped; 0: any
                                # click while it plays, as in Hades: the input is buffered)
const SLASH_GRACE := 0.25       # s after a swing ends: a click still goes on to the next swing; later, back to the first
                                # (the upper-body swings; a heavy combo goes on while its swing still plays)
# the sword is only out while he fights, like Zagreus's: it appears with the first click, stays
# SWORD_HOLD seconds after the last swing ends, then vanishes and he is unarmed again
const SWORD_HOLD := 1.25
const SWORD_STILL := 0.3  # below this much of locomotion's move (standing) for SWORD_STILL_T s, a sword no swing holds
const SWORD_STILL_T := 0.2  # vanishes (he carries it only while he moves)
const SWORD_APPEAR := 0.08      # s: it grows into the hand, with a flash of glow
const SWORD_VANISH := 0.35      # s: it fades away as a glowing afterimage
const SWORD_FLASH := 0.22       # s: the glow of its appearing lingers this long (it grows in faster)
const SWORD_FLASH_GLOW := 0.9   # opacity of the appearing flash, and of the vanishing afterimage
const SWORD_FADE_GLOW := 0.75
const SWORD_GLOW := Vector3(0.9, 0.3, 0.06)  # the dash afterimages' glow
const SWORD_GLOW_NODE := "SwordGlow"
## The bones a swing drives (the legs, hips and left arm stay locomotion's).
const SLASH_BONES: Array[String] = ["Spine", "Spine1", "Spine2", "Neck", "Head", "RightShoulder", "RightArm", "RightForeArm", "RightHand"]
## The sword hand's fist: these bones curl about the axes of the slash clip's own fist, by add_sword's angles.
const FIST_BONES: Array[String] = ["RightHandThumb1", "RightHandThumb2", "RightHandThumb3", "RightHandIndex1", "RightHandIndex2", "RightHandIndex3"]
## Carried between swings, held low and loose (an anime swordsman's): the arm hangs, and the blade points down, a
## little out and back (CARRY_STAND: out, down, back), trailing further behind him as he runs (CARRY_RUN), its tip
## CARRY_TIP_CLEAR above the floor at the lowest. The wrist bends at most CARRY_WRIST_MAX toward that; the loose fist
## lets the sword pivot the rest (at most CARRY_PIVOT_MAX), and turn about the blade to put its edge down and back
## (at most CARRY_ROLL_MAX).
const CARRY_STAND := Vector3(0.6, 0.75, 0.85)
const CARRY_RUN := Vector3(0.55, 0.55, 1.0)
const CARRY_TIP_CLEAR := 0.08
const CARRY_WRIST_MAX := deg_to_rad(60.0)
const CARRY_PIVOT_MAX := deg_to_rad(90.0)
const CARRY_ROLL_MAX := deg_to_rad(60.0)
## ... and the sword arm keeps only this much of locomotion's swing (the sprint's pump would raise the blade past his
## head): the rest goes toward the idle's hanging arm.
const CARRY_ARM_KEEP := 0.3
## ... held straight (the elbow as at rest), reaching this far back from hanging, and this far out to his side.
const CARRY_REACH_BACK := deg_to_rad(45.0)
const CARRY_REACH_OUT := deg_to_rad(28.0)
## The dash attack's wind-up (a coil before its thrust): the sword arm pulls back (the upper arm down, back and a
## little out; the forearm forward, the hand by the ribs), the blade level at the target; over WINDUP_IN s from the
## click, held, then let go over WINDUP_OUT (seconds after the click) as the thrust speeds up.
const WINDUP_UPPER := Vector3(0.3, 0.7, 0.85)  # out, down, back
const WINDUP_FORE := Vector3(0.05, -0.1, -0.95)  # out, down (up: negative), back (forward: negative)
const WINDUP_IN := 0.06
const WINDUP_OUT := Vector2(0.14, 0.22)
const WINDUP_WRIST_MAX := deg_to_rad(90.0)
## ... then its thrust, straight at the target: the arm reaching out ahead of him (a little down to the forearm,
## level from there), the blade level along the lunge; from THRUST_IN.x to .y s after the click it takes the arm
## over from the wind-up, holds (through the swing's held stance, heavy_freeze / heavy_hold), then lets go over
## THRUST_OUT (seconds into its clip, after the hold) as the clip's recovery brings the arm back down.
const THRUST_UPPER := Vector3(0.1, 0.2, -1.0)  # out, down, back (forward: negative)
const THRUST_FORE := Vector3(0.0, 0.05, -1.0)
const THRUST_IN := Vector2(0.1, 0.2)
const THRUST_OUT := Vector2(0.46, 0.86)
## ... the left arm with it: straight out behind him (a fencer's counterweight), out, down, back.
const THRUST_LEFT := Vector3(0.3, 0.45, 0.85)
const CARRY_MOVING := Vector2(0.15, 0.5)  # locomotion's move over which the carry pose comes in (none standing)
const ARM_FREE := 0.3  # s: after the sword has vanished, the arm comes back from holding it (the fist opens)
const GRIP_BLEND := 0.1  # s: the sword goes over between the swing's grip and the carry (either way) at least this long
const BLADE_BASE := -0.19  # the sword's local y (WandererModel.build_sword) where the trail starts (below the guard) ...
const BLADE_TIP := -0.97   # ... and ends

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


## One looping clip, sampled into local bone poses.
class Clip:
	var anim: Animation
	var start: float
	var length: float
	var tracks := PackedInt32Array()
	var bones := PackedInt32Array()
	var is_rot: Array[bool] = []
	var root_track := -1  # the rig node's own position: how far the clip moves him (run_stop)

	func _init(a: Animation, skeleton: Skeleton3D) -> void:
		anim = a
		start = CLIP_START
		length = a.length - CLIP_START
		for t in a.get_track_count():
			var type := a.track_get_type(t)
			if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D:
				continue
			if type == Animation.TYPE_POSITION_3D and a.track_get_path(t).get_subname_count() == 0:
				root_track = t
				continue
			var bone := skeleton.find_bone(String(a.track_get_path(t).get_concatenated_subnames()))
			if bone < 0:
				continue
			tracks.append(t)
			bones.append(bone)
			is_rot.append(type == Animation.TYPE_ROTATION_3D)

	## Writes the pose at `phase` (0..1 through one cycle) over the given arrays.
	func sample(phase: float, pos: Array[Vector3], rot: Array[Quaternion]) -> void:
		sample_at(fposmod(phase, 1.0) * length, pos, rot)

	## Writes the pose `time` seconds into the clip (clamped to its ends).
	func sample_at(time: float, pos: Array[Vector3], rot: Array[Quaternion]) -> void:
		var t := start + clampf(time, 0.0, length)
		for i in tracks.size():
			if is_rot[i]:
				rot[bones[i]] = anim.rotation_track_interpolate(tracks[i], t)
			else:
				pos[bones[i]] = anim.position_track_interpolate(tracks[i], t)

	## Where the clip has carried him `time` seconds in, in his own frame (x: his left, z: forward;
	## zero without a root track).
	func travel(time: float) -> Vector3:
		if root_track < 0:
			return Vector3.ZERO
		var t := start + clampf(time, 0.0, length)
		var d := anim.position_track_interpolate(root_track, t) - anim.position_track_interpolate(root_track, start)
		return Vector3(d.x, 0.0, d.z)


## Where the flame sits: his left wrist, moved every frame (the caster reads it).
var left_hand: Node3D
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

var _body: Node3D  # the glb instance; turns with the legs
var _skeleton: Skeleton3D
var _walk: Clip
var _run: Clip
var _idle: Clip  # null: he stands in the rest pose and breathes
var _stops: Array[Clip] = []  # run_stop and run_stop_right, or empty
var _walk_drop := WALK_DROP
var _run_drop := RUN_DROP
var _n := 0

var _rest_pos: Array[Vector3] = []
var _rest_rot: Array[Quaternion] = []
var _rest_global: Array[Transform3D] = []
var _hang: Array[Basis] = []  # each bone's rest basis turned so it points straight down (arms)
var _parent := PackedInt32Array()

# pose buffers
var _pos: Array[Vector3] = []
var _rot: Array[Quaternion] = []
var _pos_b: Array[Vector3] = []
var _rot_b: Array[Quaternion] = []
var _pos_c: Array[Vector3] = []
var _rot_c: Array[Quaternion] = []
var _global: Array[Transform3D] = []

var _hips := -1
var _spine: Array[int] = []
var _spine2 := -1
var _left: Array[int] = []   # shoulder, arm, forearm, hand
var _right: Array[int] = []
var _legs: Array[PackedInt32Array] = []  # left, right: thigh, shin, foot, toe
var _up := Vector3.UP        # skeleton space: straight up, and ...
var _to_left := Vector3.RIGHT  # ... toward his left, from the rest pose
var _fwd := Vector3.BACK     # ... and forward
var _thigh_axis: Array[Vector3] = []  # left, right: each thigh's own long axis (its local space)
var _hip_in := PackedFloat32Array([1.0, 1.0])   # which way (+1/-1) turns that leg's toes in, ...
var _foot_in := PackedFloat32Array([1.0, 1.0])  # ... fixed once from the rest pose

var _phase := 0.0
var _step_player: AudioStreamPlayer
var _balance_on := false   # the right arm out to balance the left's cast (_pose_right_arm)
var _whoosh: AudioStreamPlayer
var _slice: AudioStreamPlayer
var _whoosh_from := -1.0   # the cut's progress when it began (-1: no cut)
var _whoosh_last := 0.0    # its progress a frame ago
var _whoosh_t := 0.0       # seconds since the cut began
var _whoosh_id := -1       # which attack (the swing, or DASH_ID): each one's cut ...
var _cut_seconds: Dictionary[int, float] = {}   # ... lasts this long (measured the last time it played: fixed timing)
const DASH_ID := 99
## A foot just landed (its footstep played).
signal stepped
## The sword special's strike (its peak): its wave goes out now (wizard.gd).
signal special_struck
var _run_amount := 0.0
var _move := 0.0
var _leg_yaw := 0.0
var _backward := false
var _arm_w := 0.0
var _breath := 0.0
var _idle_phase := 0.0

enum Stop { NONE, WAIT, PLAY }
## Set by stop_tick while the run-to-stop moves him: the velocity to use this frame.
var stop_velocity := Vector3.ZERO
var _stop := Stop.NONE
var _stop_clip: Clip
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
var _slashes: Array[Clip] = []  # slash_1, slash_2, ... or empty (no combo)
var _slash_bones := PackedInt32Array()
var _slash_i := -1         # the swing playing (or last played)
var _slash_t := 0.0        # seconds into its clip (clip time: slash_key_rate times slower than real)
var _slash_on := false     # a swing is playing
var _slash_queued := false # the next swing starts where this one ends
var _slash_since := 0.0    # seconds since the last swing ended
var _slash_amount := 0.0   # 0..1, linear: how far the upper body has gone over to the swing ...
var _slash_w := 0.0        # ... and eased: the weight of the swing's pose
var _fist := PackedInt32Array()
var _fist_curl: Array[Quaternion] = []
var _hand_bone := -1
var _grip := Transform3D.IDENTITY   # the sword in the hand bone's space while swinging ...
var _carry := Transform3D.IDENTITY  # ... and between swings
var _sword: Node3D
var _sword_glow: Node3D           # a copy of the sword in the glow material: its flash and fade
var _carry_w := 1.0               # how much the arm carries the sword (no swing has it): the carry's arm and wrist
var _still_t := 0.0               # s he has stood still with the sword out and no swing
var _heavy_arm_s := 0.0           # how much the heavy swing has the sword arm, eased (GRIP_BLEND)
var _idle_arm: Array[Quaternion] = []  # the idle's first frame: the sword arm's shoulder, upper arm, forearm
var _sword_glow_mat: ShaderMaterial
var _sword_state := 0             # 0 away, 1 appearing, 2 held, 3 vanishing
var _sword_t := 0.0               # seconds in the state
var _armed := 0.0                 # 0..1: how much the fist is closed around it
var _flash := 99.0                # seconds since it appeared (its flash fades over SWORD_FLASH)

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
## One of the combo's heavy swings (whole body): its clip, and its timings (the heavy_* vars while it plays).
class HeavySwing:
	var clip: Clip
	var start := 0.0
	var free := 0.0
	var chain := 0.0
	var freeze := 0.0
	var hold := 0.0
	var strike := Vector2.ZERO
	var peak := 0.0
	var startup := 0.0
	var speed := 1.0              # how fast its clip plays (against its own pace) ...
	var recover := 0.0            # ... and after its held stance (0: as fast)
	var lunge := 0.0              # m it pushes him forward (on top of its clip's own steps) ...
	var lunge_t := Vector2.ZERO   # ... eased over these seconds into its clip


var _heavy_swings: Array[HeavySwing] = []  # add_heavy, then add_heavy_swing: the combo's first swings
var _heavy_next: Array[Clip] = []  # the slash_heavy_2, ... clips, for add_heavy_swing
var _dash_clip: Clip              # the dash attack's clip (DASH_CLIP), for add_dash_swing
var _special_clip: Clip           # the sword special's clip (SPECIAL_CLIP), for add_special_swing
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
var _heavy: Clip                  # null: no heavy swing (the combo starts with slash_1); the playing one's
var _heavy_grip := Transform3D.IDENTITY  # the sword in the hand bone's space during it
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
## ... and at which it stops (its stance held still) for heavy_hold real seconds, before its gather into the idle.
## Up to then a click still goes on to the combo's next swing, which starts at the same moment of its own clip
## (from heavy_chain up to heavy_freeze: the same pose). Later (in its gather) the combo starts over. 0: no next.
var heavy_freeze := 0.0
var heavy_hold := 0.0
## ... and how fast it plays after that (0: heavy_speed).
var heavy_recover_speed := 0.0
var _heavy_held := 0.0  # s it has held still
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
	for n in _body.find_children("*", "Skeleton3D", true, false):
		_skeleton = n as Skeleton3D
	var player: AnimationPlayer = null
	for n in _body.find_children("*", "AnimationPlayer", true, false):
		player = n as AnimationPlayer
	_walk = Clip.new(player.get_animation(WALK_CLIP), _skeleton)
	_run = Clip.new(player.get_animation(RUN_CLIP), _skeleton)
	if idle_clip != &"":
		_idle = Clip.new(player.get_animation(idle_clip), _skeleton)
	if player.has_animation(STOP_CLIP) and player.has_animation(STOP_CLIP_RIGHT):
		_stops = [Clip.new(player.get_animation(STOP_CLIP), _skeleton), Clip.new(player.get_animation(STOP_CLIP_RIGHT), _skeleton)]
	while player.has_animation(StringName(SLASH_CLIP % (_slashes.size() + 1))):
		_slashes.append(Clip.new(player.get_animation(StringName(SLASH_CLIP % (_slashes.size() + 1))), _skeleton))
	if player.has_animation(HEAVY_CLIP):
		_heavy = Clip.new(player.get_animation(HEAVY_CLIP), _skeleton)
		if player.has_animation(DASH_CLIP):
			_dash_clip = Clip.new(player.get_animation(DASH_CLIP), _skeleton)
		if player.has_animation(SPECIAL_CLIP):
			_special_clip = Clip.new(player.get_animation(SPECIAL_CLIP), _skeleton)
		while player.has_animation(StringName(HEAVY_NEXT % (_heavy_next.size() + 2))):
			_heavy_next.append(Clip.new(player.get_animation(StringName(HEAVY_NEXT % (_heavy_next.size() + 2))), _skeleton))
	player.queue_free()  # the clips are sampled by hand (see animate)

	for n in _skeleton.find_children("*", "MeshInstance3D", true, false):
		setup_mesh(n as MeshInstance3D)

	_n = _skeleton.get_bone_count()
	for i in _n:
		var rest := _skeleton.get_bone_rest(i)
		_rest_pos.append(rest.origin)
		_rest_rot.append(rest.basis.get_rotation_quaternion())
		_rest_global.append(_skeleton.get_bone_global_rest(i))
		var g := _rest_global[i].basis.orthonormalized()
		_hang.append(Basis(Quaternion(g.y.normalized(), Vector3.DOWN)) * g)
		_parent.append(_skeleton.get_bone_parent(i))
	_pos = _rest_pos.duplicate()
	_rot = _rest_rot.duplicate()
	_pos_b = _rest_pos.duplicate()
	_rot_b = _rest_rot.duplicate()
	_from_pos = _rest_pos.duplicate()
	_from_rot = _rest_rot.duplicate()
	_heavy_out_pos = _rest_pos.duplicate()
	_heavy_out_rot = _rest_rot.duplicate()
	_pos_c = _rest_pos.duplicate()
	_rot_c = _rest_rot.duplicate()
	_global = _rest_global.duplicate()

	_hips = _bone("Hips")
	_spine = [_bone("Spine"), _bone("Spine1"), _bone("Spine2")]
	_spine2 = _spine[2]
	_left = [_bone("LeftShoulder"), _bone("LeftArm"), _bone("LeftForeArm"), _bone("LeftHand")]
	_right = [_bone("RightShoulder"), _bone("RightArm"), _bone("RightForeArm"), _bone("RightHand")]
	for side: String in ["Left", "Right"]:
		_legs.append(PackedInt32Array([_bone(side + "UpLeg"), _bone(side + "Leg"), _bone(side + "Foot"), _bone(side + "ToeBase")]))
	_up = (_rest_global[_bone("Head")].origin - _rest_global[_hips].origin).normalized()
	var across := _rest_global[_legs[0][0]].origin - _rest_global[_legs[1][0]].origin
	_to_left = (across - _up * across.dot(_up)).normalized()
	_fwd = _to_left.cross(_up).normalized()
	_back_leg.resize(_n)
	for i in _n:
		var b := i
		while b >= 0 and b != _legs[1][0]:
			b = _parent[b]
		_back_leg[i] = 1 if b >= 0 else 0
	for side in 2:
		var leg := _legs[side]
		var inward := -_to_left if side == 0 else _to_left
		var toe_rest := _rest_global[leg[3]].origin - _rest_global[leg[2]].origin
		_thigh_axis.append(_rest_pos[leg[1]].normalized())
		var thigh_world := (_rest_global[leg[0]].basis * _thigh_axis[side]).normalized()
		_hip_in[side] = 1.0 if (Basis(thigh_world, 0.1) * toe_rest).dot(inward) > toe_rest.dot(inward) else -1.0
		_foot_in[side] = 1.0 if (Basis(_up, 0.1) * toe_rest).dot(inward) > toe_rest.dot(inward) else -1.0

	var steps := AudioStreamRandomizer.new()   # (a random step each time, never the one just played)
	steps.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	steps.random_pitch = STEP_PITCH
	steps.random_volume_offset_db = STEP_DB_JITTER
	for i in STEP_COUNT:
		steps.add_stream(i, load("res://assets/audio/footsteps/step_%02d.ogg" % i) as AudioStream)
	_whoosh = AudioStreamPlayer.new()
	_whoosh.stream = WHOOSHES[whoosh_pick]
	_whoosh.volume_db = WHOOSH_DB
	add_child(_whoosh)
	_slice = AudioStreamPlayer.new()
	_slice.stream = SLICE
	_slice.volume_db = SLICE_DB
	add_child(_slice)
	_step_player = AudioStreamPlayer.new()
	_step_player.stream = steps
	_step_player.max_polyphony = 3
	add_child(_step_player)

	left_hand = Node3D.new()
	left_hand.name = "LeftHand"
	left_hand.top_level = true
	add_child(left_hand)
	if not _slashes.is_empty():
		for b in SLASH_BONES:
			_slash_bones.append(_bone(b))


## Mixamo bone names; the glTF importer turns "mixamorig:Hips" into "mixamorig_Hips".
func _bone(short: String) -> int:
	for prefix: String in ["mixamorig_", "mixamorig:", ""]:
		var i := _skeleton.find_bone(prefix + short)
		if i >= 0:
			return i
	push_error("%s: no bone named %s" % [_body.scene_file_path, short])
	return 0


## The model's material, as the project's lit actor material (see GLTF in
## lit.gdshaderinc): lit by the scene's lights, hemisphere and fog like everything else.
## Also used for other imported models (zombie.gd).
static func setup_mesh(mi: MeshInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for s in mi.mesh.get_surface_count():
		var m := ShaderMaterial.new()
		m.shader = SHADER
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
func animate(dt: float, w: Wizard) -> void:
	_tick_locomotion(dt, w)
	_tick_slash(dt)
	_tick_whoosh(dt)
	_compute_globals()
	_toe_in()
	var cp := w.cast_pose
	var arm_on := w.caster.charging or w.caster.rock_holding or w.caster.throw_t >= 0.0
	_balance_on = w.caster.charging  # (the right arm's balancing pose only for the charged fireball: the boulder throw
	                                 # leaves it down, as the walk has it; the user's call)
	_arm_w = U.damp(_arm_w, 1.0 if arm_on else 0.0, ARM_BLEND_RATE, dt)
	_turn_spine(cp)
	_compute_globals()
	_pose_left_arm(cp)
	_pose_right_arm(cp)
	if _armed > 0.001:
		for k in _fist.size():
			_rot[_fist[k]] = _rot[_fist[k]].slerp(_rest_rot[_fist[k]] * _fist_curl[k], _armed).normalized()
	_compute_globals()
	if _carry_arm():
		_compute_globals()
		_carry_reach()
		_compute_globals()
	if _carry_wrist():
		_compute_globals()
	if _dash_windup(dt):  # (after the carry, which may still be fading out as it starts: the dash attack's arm wins)
		_compute_globals()
	for i in _n:
		_skeleton.set_bone_pose_position(i, _pos[i])
		_skeleton.set_bone_pose_rotation(i, _rot[i])
	left_hand.global_position = _skeleton.global_transform * _global[_left[3]].origin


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
		var plants := STEP_WALK.lerp(STEP_RUN, _run_amount)
		for side in 2:
			if _passed(was, _phase, plants[side]):
				_footstep()
	_breath += dt * BREATH_RATE
	if _idle != null:
		_idle_phase = fposmod(_idle_phase + dt / _idle.length, 1.0)

	# walk, blended toward run
	for i in _n:
		_pos[i] = _rest_pos[i]
		_rot[i] = _rest_rot[i]
		_pos_b[i] = _rest_pos[i]
		_rot_b[i] = _rest_rot[i]
	_walk.sample(_phase, _pos, _rot)
	if _run_amount > 0.001:
		_run.sample(_phase, _pos_b, _rot_b)
		for i in _n:
			_pos[i] = _pos[i].lerp(_pos_b[i], _run_amount)
			_rot[i] = _rot[i].slerp(_rot_b[i], _run_amount)
	_pos[_hips].y -= lerpf(_walk_drop, _run_drop, _run_amount)
	# ... and toward standing (the rest pose, breathing) when slow
	if _move < 0.999:
		_stand_pose()
		for i in _n:
			_pos[i] = _pos_b[i].lerp(_pos[i], _move)
			_rot[i] = _rot_b[i].slerp(_rot[i], _move)
	# ... and toward the run-to-stop clip while it plays (and while it lets go)
	if _stop == Stop.PLAY:
		var fade := clampf((_stop_clip.length - _stop_t) / STOP_OUT, 0.0, 1.0)
		_stop_w = smoothstep(0.0, _stop_in_len, _stop_in) * fade * fade * (3.0 - 2.0 * fade)
	else:
		_stop_w = U.damp(_stop_w, 0.0, STOP_CANCEL_RATE, dt)
	if _stop_w > 0.001 and _stop_clip != null:
		for i in _n:
			_pos_c[i] = _rest_pos[i]
			_rot_c[i] = _rest_rot[i]
		_stop_clip.sample_at(_stop_t, _pos_c, _rot_c)
		for i in _n:
			_pos[i] = _pos[i].lerp(_pos_c[i], _stop_w)
			_rot[i] = _rot[i].slerp(_rot_c[i], _stop_w)
	# ... and toward the heavy swing, on the whole body (in the aim's frame: the legs turn to it as it comes in).
	# From a sprint, its wind-up first plays on the upper body alone (as swings 2 and 3 do) while the legs run
	# on; the whole body goes over to it just before its plant, as the sprint's same foot lands.
	if _heavy == null:
		return
	if not _heavy_on:
		for i in _n:  # (kept: the pose it blends in from)
			_from_pos[i] = _pos[i]
			_from_rot[i] = _rot[i]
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
	for i in _n:
		_pos_c[i] = _rest_pos[i]
		_rot_c[i] = _rest_rot[i]
	_heavy.sample_at(_heavy_t, _pos_c, _rot_c)
	if _heavy_run and _heavy_t < heavy_back_lift * heavy_key_rate:
		# from the run, the back (right) leg does not stand behind him as in the clip's wind-up (it was off the
		# ground, running): it is already where the clip lifts it to come through
		for i in _n:
			_pos_b[i] = _rest_pos[i]
			_rot_b[i] = _rest_rot[i]
		_heavy.sample_at(heavy_back_lift * heavy_key_rate, _pos_b, _rot_b)
		for i in _n:
			if _back_leg[i]:
				_pos_c[i] = _pos_b[i]
				_rot_c[i] = _rot_b[i]
	var hips_fwd := (_rot_c[_hips] * _rest_rot[_hips].inverse()) * _fwd
	hips_fwd -= _up * hips_fwd.dot(_up)
	_heavy_hips_yaw = _fwd.signed_angle_to(hips_fwd, _up) if hips_fwd.length_squared() > 1e-6 else 0.0
	if _heavy_u > 0.001:
		# the upper body only: the lowest spine bone takes the clip's hips turn and undoes the run's own (its lean,
		# bob and sway), so the upper body stands as it does in the swing from a standstill and does not jump
		# at the hand-over. The left arm goes over too: left running, it pumps on the wound-up body and then
		# jumps to the clip's at the plant
		var spine_q := _rot[_hips].inverse() * _rot_c[_hips] * _rot_c[_spine[0]]
		for b in _slash_bones:
			_rot[b] = _rot[b].slerp(spine_q if b == _spine[0] else _rot_c[b], _heavy_u).normalized()
		for b in _left:
			_rot[b] = _rot[b].slerp(_rot_c[b], _heavy_u).normalized()
	if _heavy_w <= 0.001:
		return
	if held:
		# it blends in from the pose he had at the click, held still (a running stride does not go on under it)
		for i in _n:
			_pos[i] = _from_pos[i]
			_rot[i] = _from_rot[i]
	var mw := mix if held else _heavy_w
	for i in _n:
		_pos[i] = _pos[i].lerp(_pos_c[i], mw)
		_rot[i] = _rot[i].slerp(_rot_c[i], mw)
	for i in _n:  # (the pose shown, the heavy swing in it: what the next one blends in from)
		_heavy_out_pos[i] = _pos[i]
		_heavy_out_rot[i] = _rot[i]
	if _heavy_w < 0.999:
		# half way between its low lunge and straighter legs, the blend can sink the feet into the
		# floor: lift the hips so the lowest toe stays at its standing height. From the run, the hips drop
		# into the lunge as the front foot reaches out for its plant: that foot must not land before it, so
		# it stays at least as high as the clip holds it there, and higher while it is still short of the
		# clip's place for it (by HEAVY_REACH_LIFT of the way it still has to go)
		_compute_globals()
		var floor_h := _rest_global[_legs[0][3]].origin.dot(_up)
		var sink := 0.0
		for side in 2:
			var need := floor_h
			if side == 0 and run_on:
				var clip_toe := _toe_origin(_legs[0], _pos_c, _rot_c)
				var gap := _global[_legs[0][3]].origin - clip_toe
				gap -= _up * gap.dot(_up)
				need = maxf(need, clip_toe.dot(_up) + HEAVY_REACH_LIFT * gap.length())
			sink = maxf(sink, need - _global[_legs[side][3]].origin.dot(_up))
		if sink > 0.0:
			_pos[_hips] += _up * sink  # (the hips are the root bone: skeleton space)


## Where a leg's toe bone is (skeleton space) in a pose (`leg`: thigh, shin, foot, toe; the thigh a
## child of the hips, the root bone).
func _toe_origin(leg: PackedInt32Array, pos: Array[Vector3], rot: Array[Quaternion]) -> Vector3:
	var t := Transform3D(Basis(rot[_hips]), pos[_hips])
	for b in leg:
		t = t * Transform3D(Basis(rot[b]), pos[b])
	return t.origin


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
	_step_player.volume_db = lerpf(STEP_DB.x, STEP_DB.y, _run_amount)
	_step_player.play()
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
	for i in _n:
		_pos_b[i] = _rest_pos[i]
		_rot_b[i] = _rest_rot[i]
	if _idle != null:
		_idle.sample(_idle_phase, _pos_b, _rot_b)
		return
	var breath := sin(_breath) * 0.012
	var chest := _spine[1]
	_rot_b[chest] = _rot_b[chest] * Quaternion(Vector3.RIGHT, breath)


## Turns the feet forward while running (see toe_in_hip / toe_in_foot): each thigh twists
## about its own long axis, then each foot turns about the vertical through the ankle. The
## direction of each turn is fixed once from the rest pose, so it never flips mid-stride.
## Needs fresh globals; leaves them fresh.
func _toe_in() -> void:
	var k := _run_amount * _move * (1.0 - _stop_w) * (1.0 - _heavy_w)
	if k <= 0.001 or (toe_in_hip == Vector2.ZERO and toe_in_foot == Vector2.ZERO):
		return
	for side in 2:
		var leg := _legs[side]
		var hip_deg := toe_in_hip.x if side == 0 else toe_in_hip.y
		var foot_deg := toe_in_foot.x if side == 0 else toe_in_foot.y
		var tuck_deg := swing_tuck.x if side == 0 else swing_tuck.y
		if hip_deg != 0.0 or tuck_deg != 0.0:
			# only while the leg is fairly straight: twisting a bent leg's thigh swings the
			# foot out sideways (the swing's flail), so it fades out as the knee bends
			var thigh := _global[leg[1]].origin - _global[leg[0]].origin
			var shin := _global[leg[2]].origin - _global[leg[1]].origin
			var bend := rad_to_deg(thigh.angle_to(shin))
			var straight := 1.0 - smoothstep(KNEE_FADE.x, KNEE_FADE.y, bend)
			var tuck := smoothstep(TUCK_BEND.x, TUCK_BEND.y, bend)
			var twist := deg_to_rad(hip_deg) * straight - deg_to_rad(tuck_deg) * tuck
			_rot[leg[0]] = _rot[leg[0]] * Quaternion(_thigh_axis[side], _hip_in[side] * twist * k)
			_compute_globals()
		if foot_deg != 0.0:
			var foot := leg[2]
			var turned := Basis(_up, _foot_in[side] * deg_to_rad(foot_deg) * k) * _global[foot].basis
			_rot[foot] = (_global[_parent[foot]].basis.inverse() * turned).get_rotation_quaternion()
			_compute_globals()


## Local poses -> skeleton-space transforms (parents come before children).
func _compute_globals() -> void:
	for i in _n:
		var local := Transform3D(Basis(_rot[i]), _pos[i])
		var p := _parent[i]
		_global[i] = local if p < 0 else _global[p] * local


## The chest faces the aim again after the legs turned (spread down the spine), plus
## the cast pose's body twist, lean and roll. A swing laid over the heavy swing's recovery
## also undoes that clip's hips turn (it spins him round), so the chest swings at the aim.
func _turn_spine(cp: PackedFloat32Array) -> void:
	var tw := Basis.from_euler(Vector3(cp[Wizard.P.LEAN], cp[Wizard.P.TWIST], cp[Wizard.P.ROLL]), EULER_ORDER_XYZ)
	var back := clampf(_body_yaw(), -CHEST_TURN_MAX, CHEST_TURN_MAX) + _heavy_hips_yaw * _heavy_w * _slash_w
	var turn := (Basis(Vector3.UP, -back) * tw).get_rotation_quaternion()
	var prev := Quaternion.IDENTITY
	for k in _spine.size():
		var b := _spine[k]
		var d := Quaternion.IDENTITY.slerp(turn, SPINE_SHARE[k])
		# new global = d * global; new local = (prev * parent)^-1 * d * global
		var parent_q := _global[_parent[b]].basis.get_rotation_quaternion()
		var own_q := _global[b].basis.get_rotation_quaternion()
		_rot[b] = ((prev * parent_q).inverse() * d * own_q).normalized()
		prev = d


## The upper body's turn from its rest pose to now (clip, legs and twist included).
## How much of the carry pose shows: all while he moves, none standing (the arm hangs at his side as the sword goes).
func _carry_moving() -> float:
	return smoothstep(CARRY_MOVING.x, CARRY_MOVING.y, _move)


## Carried (the sword out, no swing has the arm; a cast leaves it be: it throws with the left): the sword arm swings
## less (CARRY_ARM_KEEP of locomotion's), nearer the idle's hanging arm. True if it moved.
func _carry_arm() -> bool:
	var w := _armed * _carry_w * _carry_moving() * (1.0 - CARRY_ARM_KEEP)
	if _sword == null or _idle == null or w <= 0.001:
		return false
	if _idle_arm.is_empty():
		for i in _n:
			_pos_b[i] = _rest_pos[i]
			_rot_b[i] = _rest_rot[i]
		_idle.sample_at(0.0, _pos_b, _rot_b)
		for k in 3:
			_idle_arm.append(_rot_b[_right[k]])
	for k in 3:
		var b := _right[k]
		_rot[b] = _rot[b].slerp(_idle_arm[k], w).normalized()
	return true


## When the dash attack ends (say, into the combo's swing 1), its arm pose (laid over the
## clip) fades out over DASH_ARM_OUT s instead of dropping in one frame: the arm eases into
## what comes next. The arms' last dash pose, and how much of it still shows.
const DASH_ARM_OUT := 0.14
var _dash_arm_rot: Array[Quaternion] = []  # (in _dash_arm_bones' order)
var _dash_arm_w := 0.0


func _dash_arm_bones() -> Array[int]:
	return [_right[1], _right[2], _hand_bone, _left[1], _left[2], _left[3]]


## After the dash attack: its last arm pose, fading out (DASH_ARM_OUT). True if it moved.
func _dash_arm_fade(dt: float) -> bool:
	if _dash_arm_w <= 0.0:
		return false
	_dash_arm_w = maxf(0.0, _dash_arm_w - dt / DASH_ARM_OUT)
	var w := smoothstep(0.0, 1.0, _dash_arm_w)
	var bones := _dash_arm_bones()
	for k in mini(bones.size(), _dash_arm_rot.size()):
		_rot[bones[k]] = _rot[bones[k]].slerp(_dash_arm_rot[k], w).normalized()
	return true


## Where the dash attack stabs, in world space, while dash_aim_on (wizard.gd sets it when the
## dash attack has locked onto an enemy: its chest). Off: the thrust goes level along the lunge.
var dash_aim := Vector3.ZERO
var dash_aim_on := false


## The dash attack's arm (see WINDUP_UPPER, THRUST_UPPER): coiled back, then thrust straight out at the target, the
## blade level along the lunge, or, locked on (dash_aim_on), the arm and blade aimed into dash_aim. True if it moved.
func _dash_windup(dt: float) -> bool:
	if not (_heavy_on and _dash_i >= 0 and _slash_i == _dash_i):
		return _dash_arm_fade(dt)
	var tau := _heavy_in
	var clip_t := _heavy_t / heavy_key_rate
	var release := 1.0 - smoothstep(THRUST_OUT.x, THRUST_OUT.y, clip_t)
	var coil := smoothstep(0.0, WINDUP_IN, tau) * (1.0 - smoothstep(WINDUP_OUT.x, WINDUP_OUT.y, tau))
	var thrust := smoothstep(THRUST_IN.x, THRUST_IN.y, tau) * release
	var w := maxf(coil, thrust)
	if w <= 0.001:
		return false
	var share := thrust / maxf(coil + thrust, 1e-6)  # (how much of the pose is the thrust's, against the coil's)
	var fwd := _fwd  # (the stab's way: the body faces it; the fighting stance turns his chest aside)
	var arm := _right[1]
	var fore := _right[2]
	var aim_l := Vector3.ZERO
	if dash_aim_on:  # locked on: the stab's way is from the shoulder into the target (tipped up or down to it)
		aim_l = _skeleton.global_transform.affine_inverse() * dash_aim
		var to := aim_l - _global[arm].origin
		if to.length() > 0.05:
			fwd = to.normalized()
	var out := fwd.cross(_up).normalized()
	var up_t := (out * WINDUP_UPPER.x - _up * WINDUP_UPPER.y - fwd * WINDUP_UPPER.z).normalized().slerp(
		(out * THRUST_UPPER.x - _up * THRUST_UPPER.y - fwd * THRUST_UPPER.z).normalized(), share)
	var fore_t := (out * WINDUP_FORE.x - _up * WINDUP_FORE.y - fwd * WINDUP_FORE.z).normalized().slerp(
		(out * THRUST_FORE.x - _up * THRUST_FORE.y - fwd * THRUST_FORE.z).normalized(), share)
	var targets: Array[Vector3] = [up_t, fore_t]
	var bones: Array[int] = [arm, fore]
	var ends: Array[int] = [fore, _hand_bone]
	for k in 2:
		var b := bones[k]
		var cur := (_global[ends[k]].origin - _global[b].origin).normalized()
		var q := Quaternion.IDENTITY.slerp(Quaternion(cur, targets[k]), w)
		var parent_g := _global[_skeleton.get_bone_parent(b)].basis.orthonormalized()
		_rot[b] = (parent_g.inverse() * (Basis(q) * _global[b].basis.orthonormalized())).get_rotation_quaternion().normalized()
		_compute_globals()
	# the blade level at the target
	var hand_g := _global[_hand_bone].basis.orthonormalized()
	var blade := (hand_g * _sword.transform.basis.orthonormalized() * Vector3.DOWN).normalized()
	var blade_to := fwd
	if dash_aim_on:  # the blade from the hand into the target
		var to_h := aim_l - _global[_hand_bone].origin
		if to_h.length() > 0.05:
			blade_to = to_h.normalized()
	var qb := Quaternion(blade, blade_to)
	if qb.get_angle() > WINDUP_WRIST_MAX:
		qb = Quaternion(qb.get_axis().normalized(), WINDUP_WRIST_MAX)
	var wb := smoothstep(0.0, 0.05, tau) * release  # (at the target at once)
	qb = Quaternion.IDENTITY.slerp(qb, maxf(w, wb))
	var hand_parent := _global[_skeleton.get_bone_parent(_hand_bone)].basis.orthonormalized()
	_rot[_hand_bone] = (hand_parent.inverse() * (Basis(qb) * hand_g)).get_rotation_quaternion().normalized()
	_compute_globals()
	# the left arm straight out behind him (not over a fire cast, which has that arm)
	var wl := thrust * (1.0 - _arm_w)
	if wl > 0.001:
		var back := (-out * THRUST_LEFT.x - _up * THRUST_LEFT.y - fwd * THRUST_LEFT.z).normalized()
		_rot[_left[2]] = _rot[_left[2]].slerp(_rest_rot[_left[2]], wl).normalized()  # (the elbow straight ...
		_rot[_left[3]] = _rot[_left[3]].slerp(_rest_rot[_left[3]], wl).normalized()  # ... and the wrist: the hand in line)
		_compute_globals()
		var la := _left[1]
		var cur := (_global[_left[2]].origin - _global[la].origin).normalized()
		var q := Quaternion.IDENTITY.slerp(Quaternion(cur, back), wl)
		var parent_g := _global[_skeleton.get_bone_parent(la)].basis.orthonormalized()
		_rot[la] = (parent_g.inverse() * (Basis(q) * _global[la].basis.orthonormalized())).get_rotation_quaternion().normalized()
	_dash_arm_rot.clear()
	for b in _dash_arm_bones():
		_dash_arm_rot.append(_rot[b])
	_dash_arm_w = 1.0
	return true


## Carried: the sword arm straight (the elbow as at rest) and reaching back from hanging (CARRY_REACH_BACK, _OUT).
func _carry_reach() -> void:
	var w := _armed * _carry_w * _carry_moving()
	if w <= 0.001:
		return
	var arm := _right[1]
	var fore := _right[2]
	_rot[fore] = _rot[fore].slerp(_rest_rot[fore], w).normalized()
	var fwd := _chest_frame() * _fwd
	fwd = (fwd - _up * fwd.dot(_up)).normalized()
	var out := fwd.cross(_up).normalized()
	var want := (-_up * cos(CARRY_REACH_BACK) - fwd * sin(CARRY_REACH_BACK)).normalized()
	want = (want * cos(CARRY_REACH_OUT) + out * sin(CARRY_REACH_OUT)).normalized()
	var cur := (_global[fore].origin - _global[arm].origin).normalized()
	var q := Quaternion.IDENTITY.slerp(Quaternion(cur, want), w)
	var parent_g := _global[_skeleton.get_bone_parent(arm)].basis.orthonormalized()
	_rot[arm] = (parent_g.inverse() * (Basis(q) * _global[arm].basis.orthonormalized())).get_rotation_quaternion().normalized()


## Carried: the blade hangs low and loose (see CARRY_STAND): the wrist bends toward it, then the sword pivots in
## the fist the rest of the way and turns its edge down and back. True if the hand bent.
func _carry_wrist() -> bool:
	var w := _armed * _carry_w * _carry_moving()
	if _sword == null or w <= 0.001:
		return false
	var hand_t := _global[_hand_bone]
	var hand_g := hand_t.basis.orthonormalized()
	var sword_b := _sword.transform.basis.orthonormalized()
	var blade := (hand_g * sword_b * Vector3.DOWN).normalized()
	# where it should point: out (his right), down, back, in his chest's frame; running, further back
	var fwd := _chest_frame() * _fwd
	fwd = (fwd - _up * fwd.dot(_up)).normalized()
	var out := fwd.cross(_up).normalized()
	var mix := CARRY_STAND.lerp(CARRY_RUN, clampf(_run_amount, 0.0, 1.0))
	var want := (out * mix.x - _up * mix.y - fwd * mix.z).normalized()
	# ... with its tip clear of the floor
	var grip := hand_t * _sword.transform.origin
	var floor_y := _rest_global[_legs[0][3]].origin.dot(_up) + CARRY_TIP_CLEAR
	var reach := -BLADE_TIP
	var lowest := (floor_y - grip.dot(_up)) / reach  # the most the blade may point down (as its up component)
	if want.dot(_up) < lowest and lowest > -1.0:
		var flat := want - _up * want.dot(_up)
		var h := sqrt(maxf(0.0, 1.0 - lowest * lowest))
		want = (flat.normalized() * h + _up * lowest).normalized() if flat.length_squared() > 1e-8 else want
	# the wrist, as far as it bends
	var q := Quaternion(blade, want)
	if q.get_angle() > CARRY_WRIST_MAX:
		q = Quaternion(q.get_axis().normalized(), CARRY_WRIST_MAX)
	q = Quaternion.IDENTITY.slerp(q, w)
	var hand_new := Basis(q) * hand_g
	var parent_g := _global[_skeleton.get_bone_parent(_hand_bone)].basis.orthonormalized()
	_rot[_hand_bone] = (parent_g.inverse() * hand_new).get_rotation_quaternion().normalized()
	# the loose fist: the sword pivots the rest of the way, then turns its edge down and back
	var blade2 := (hand_new * sword_b * Vector3.DOWN).normalized()
	var p := Quaternion(blade2, want)
	if p.get_angle() > CARRY_PIVOT_MAX:
		p = Quaternion(p.get_axis().normalized(), CARRY_PIVOT_MAX)
	var along := (Basis(p) * blade2).normalized()
	var edge := (Basis(p) * hand_new * sword_b * Vector3.RIGHT).normalized()
	var edge_want := -_up - fwd
	edge_want -= along * edge_want.dot(along)
	if edge_want.length_squared() > 1e-6:
		var roll := clampf(edge.signed_angle_to(edge_want.normalized(), along), -CARRY_ROLL_MAX, CARRY_ROLL_MAX)
		p = Quaternion(along, roll) * p
	p = Quaternion.IDENTITY.slerp(p, w)
	var in_hand := hand_new.inverse() * Basis(p) * hand_new  # (the pivot, in the hand's own frame)
	_sword.transform = Transform3D(in_hand * _sword.transform.basis, _sword.transform.origin)
	_sword_glow.transform = _sword.transform.scaled_local(Vector3.ONE * 1.04)  # (its halo, carried too)
	return true


func _chest_frame() -> Basis:
	return _global[_spine2].basis.orthonormalized() * _rest_global[_spine2].basis.orthonormalized().inverse()


## The fire arm in wizard.gd's pose: the shoulder turned by (pitch, yaw), the elbow
## bent, the wrist bent back as the elbow cocks, all from the arm hanging straight
## down; laid over the clip by the charge / throw blend.
func _pose_left_arm(cp: PackedFloat32Array) -> void:
	if _arm_w <= 0.001:
		return
	var chest := _chest_frame()
	var sh := chest * Basis.from_euler(Vector3(cp[Wizard.P.PITCH], cp[Wizard.P.YAW], 0.0), EULER_ORDER_YXZ)
	var elbow := sh * Basis(Vector3.RIGHT, cp[Wizard.P.ELBOW])
	var cock := clampf(cp[Wizard.P.ELBOW] / Wizard.COCK_L[Wizard.P.ELBOW], 0.0, 1.0)
	var wrist := elbow * Basis(Vector3.RIGHT, WRIST_COCK * cock)
	_override_chain(_left, [sh * _hang[_left[1]], elbow * _hang[_left[2]], wrist * _hang[_left[3]]], _arm_w)


## The right arm reaches toward the target while charging / throwing (the pose's BAL); not while it holds the sword
## (it keeps the sword where it is: carried, or hanging at his side).
func _pose_right_arm(cp: PackedFloat32Array) -> void:
	if not _balance_on:
		return
	var bal := cp[Wizard.P.BAL] * _arm_w * (1.0 - maxf(_slash_w, _heavy_arm_w())) * (1.0 - _armed)
	if bal <= 0.001:
		return
	var chest := _chest_frame()
	var sh := chest * Basis.from_euler(Vector3(BAL_PITCH, BAL_YAW, 0.0), EULER_ORDER_YXZ)
	var elbow := sh * Basis(Vector3.RIGHT, BAL_ELBOW)
	_override_chain(_right, [sh * _hang[_right[1]], elbow * _hang[_right[2]], elbow * _hang[_right[3]]], clampf(bal, 0.0, 1.0))


## Blends an arm (upper arm, forearm, hand) toward target skeleton-space bases.
## chain[0] is the shoulder (collarbone), which keeps the clip's pose.
func _override_chain(chain: Array[int], targets: Array[Basis], weight: float) -> void:
	var parent_basis := _global[chain[0]].basis
	for k in 3:
		var b := chain[k + 1]
		var target := targets[k].orthonormalized()
		var local_target := (parent_basis.orthonormalized().inverse() * target).get_rotation_quaternion()
		_rot[b] = _rot[b].slerp(local_target, weight).normalized()
		parent_basis = target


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
	_hand_bone = _right[3]
	_grip = grip
	_carry = carry
	var attach := BoneAttachment3D.new()
	attach.name = "Sword"
	_skeleton.add_child(attach)
	attach.bone_name = _skeleton.get_bone_name(_hand_bone)  # (set once it knows its skeleton)
	_sword = WandererModel.build_sword(attach)
	_sword.name = "Blade"
	_sword.transform = carry
	_sword.visible = false
	_sword_glow_mat = Mats.additive(SWORD_GLOW, 0.0)
	_sword_glow = WandererModel.build_sword(attach)
	_sword_glow.name = SWORD_GLOW_NODE
	for n in _sword_glow.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.material_override = _sword_glow_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sword_glow.visible = false
	# the fist: each finger bone turns from its rest about the axis the clip's fist turns it
	for i in _n:
		_pos_c[i] = _rest_pos[i]
		_rot_c[i] = _rest_rot[i]
	_slashes[0].sample_at(0.0, _pos_c, _rot_c)
	for k in FIST_BONES.size():
		var b := _bone(FIST_BONES[k])
		var q := (_rest_rot[b].inverse() * _rot_c[b]).normalized()
		var axis := q.get_axis() if q.w >= 0.0 else -q.get_axis()
		_fist.append(b)
		_fist_curl.append(Quaternion(axis.normalized(), deg_to_rad(fist_deg[k])))


func has_sword() -> bool:
	return _sword != null


## Makes the "slash_heavy" clip the combo's first swing (in place of slash_1), with the sword at
## `grip` in the hand bone's space while it has the body (see add_sword). Needs the clip and a sword.
func add_heavy(grip: Transform3D) -> void:
	if _heavy == null or _sword == null:
		push_error("%s: no %s clip or no sword for a heavy swing" % [_body.scene_file_path, HEAVY_CLIP])
		return
	_heavy_grip = grip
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
	if _sword_state == 0 or _sword_state == 3:
		_sword_state = 1  # draw it: it appears with the special
		_sword_t = 0.0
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
	if _sword_state == 0 or _sword_state == 3:
		_sword_state = 1  # draw it: it appears with this click's swing
		_sword_t = 0.0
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
		go_on = _slash_i >= 0 and _slash_i != _dash_i and _slash_i != _special_i and _heavy_on and heavy_freeze > 0.0 and _heavy_t <= heavy_freeze * heavy_key_rate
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


## Starts the whoosh as a cut begins, at one steady speed for that swing: its loud part (WHOOSH_SPANS) over the cut's
## seconds (_cut_seconds_ahead).
func _tick_whoosh(dt: float) -> void:
	var p := cut_progress()
	var new_cut := p >= 0.0 and (_whoosh_from < 0.0 or p < _whoosh_last - 0.2)   # (this one began, or the next swing's)
	if _whoosh_from >= 0.0 and (p < 0.0 or new_cut):   # (a cut ended: how long it lasted, for next time)
		_cut_seconds[_whoosh_id] = _whoosh_t
	if p < 0.0:
		_whoosh_from = -1.0
		return
	_whoosh_t += dt
	_whoosh_last = p
	if not new_cut:
		return
	_whoosh_from = p
	_whoosh_t = 0.0
	_whoosh_id = DASH_ID if dash_swing() else _slash_i
	var seconds := _cut_seconds_ahead()
	_whoosh.stream = WHOOSHES[whoosh_pick]
	if whoosh_steered:
		var speed := clampf(WHOOSH_REF / seconds, WHOOSH_PITCH.x, WHOOSH_PITCH.y) if seconds > 0.0 else 1.0
		_whoosh.pitch_scale = speed * randf_range(1.0 - WHOOSH_VARY, 1.0 + WHOOSH_VARY)
		_whoosh.play(maxf(0.0, WHOOSH_PEAKS[whoosh_pick] - seconds * 0.5 * speed))   # (its peak mid-cut, at this speed)
		if slice_on:
			_slice.pitch_scale = _whoosh.pitch_scale
			_slice.play(maxf(0.0, SLICE_PEAK - seconds * 0.5 * speed))
	else:   # (its own speed: its peak mid-cut)
		_whoosh.pitch_scale = randf_range(1.0 - WHOOSH_VARY, 1.0 + WHOOSH_VARY)
		_whoosh.play(maxf(0.0, WHOOSH_PEAKS[whoosh_pick] - seconds * 0.5))
		if slice_on:
			_slice.pitch_scale = _whoosh.pitch_scale
			_slice.play(maxf(0.0, SLICE_PEAK - seconds * 0.5))


## How long the cut now beginning will last, in seconds: as long as it did last time (its timing is fixed); the first
## time, worked out from its clip (a swing: the rest of its clip at its speed; the heavy swing: its strike at its pace).
func _cut_seconds_ahead() -> float:
	if _cut_seconds.has(_whoosh_id):
		return _cut_seconds[_whoosh_id]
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
## With heavy_plant set (off for model H, which uses the blend above), clicked mid-sprint (running forward,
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
			for i in _n:
				_from_pos[i] = _heavy_out_pos[i]
				_from_rot[i] = _heavy_out_rot[i]
		# where it starts: going on from the swing before, at the same moment of the combo (its clips hold the same
		# poses there), no earlier than that one's chain, no later than its held stance
		var at := clampf(_heavy_t / heavy_key_rate, heavy_chain, heavy_freeze)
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
		if _heavy_chained:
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
	if heavy_hold > 0.0 and t > fz and _heavy_held < heavy_hold:  # its stance held still
		if _heavy_t >= fz:
			_heavy_held += dt
		t = fz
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
	var playing := _heavy_on and (_slash_on or (heavy_freeze > 0.0 and _heavy_t <= heavy_freeze * heavy_key_rate))
	if _heavy_first and playing and _slash_i >= 0 and _slash_i + 1 < _heavy_swings.size():
		_kept = _slash_i
		_kept_since = 0.0


## Ends the heavy swing early (move input after heavy_free, a dash): the pose blends back to
## locomotion. (If it was still the combo's playing swing, _tick_slash ends that swing.)
func cancel_heavy() -> void:
	_heavy_pending = false
	_heavy_on = false


## The sword comes and goes: appearing (a quick grow and a flash of glow), held while he fights
## and for SWORD_HOLD seconds after the last swing, then vanishing (it fades as a glowing
## afterimage) so he runs and stands unarmed again. The fist closes and opens with it.
func _tick_sword_state(dt: float) -> void:
	_sword_t += dt
	_flash += dt
	var glow := 0.0
	var grow := 1.0
	if _flash < SWORD_FLASH and (_sword_state == 1 or _sword_state == 2):
		var f := _flash / SWORD_FLASH
		glow = SWORD_FLASH_GLOW * (1.0 - f) * (1.0 - f)
	match _sword_state:
		1:
			if _sword_t <= dt:
				_flash = 0.0
				glow = SWORD_FLASH_GLOW
			var k := minf(_sword_t / SWORD_APPEAR, 1.0)
			_sword.visible = true
			grow = lerpf(0.55, 1.0, U.ease_out_cubic(k))
			if k >= 1.0:
				_sword_state = 2
				_sword_t = 0.0
		2:
			_still_t = _still_t + dt if _move < SWORD_STILL else 0.0
			# the dash attack's thrust done (its arm coming back) and no move key held: it goes at once, standing
			var dash_done := _heavy_on and _dash_i >= 0 and _slash_i == _dash_i and not _had_input 				and _heavy_t / heavy_key_rate >= THRUST_OUT.x
			if (_slash_on or _heavy_on) and not dash_done:
				_sword_t = 0.0  # the hold counts from the last swing's end
				_still_t = 0.0
			elif _sword_t >= SWORD_HOLD or _still_t >= SWORD_STILL_T or dash_done:  # (standing still, it goes: he carries it only moving)
				_sword_state = 3
				_sword_t = 0.0
		3:
			var k := minf(_sword_t / SWORD_VANISH, 1.0)
			_sword.visible = false
			grow = lerpf(1.0, 1.2, U.ease_out_cubic(k))
			glow = SWORD_FADE_GLOW * (1.0 - k) * (1.0 - k)
			if k >= 1.0:
				_sword_state = 0
	# the fist and the carry pose hold while the sword is out and while it vanishes (its glowing afterimage still in
	# the hand); once it is gone the arm comes back (ARM_FREE)
	var holding := _sword_state == 1 or _sword_state == 2 or _sword_state == 3
	_armed = move_toward(_armed, 1.0 if holding else 0.0, dt / (0.12 if holding else ARM_FREE))
	_sword.scale = Vector3.ONE * grow
	_sword_glow.transform = _sword.transform.scaled_local(Vector3.ONE * (grow * 1.04))  # a hair bigger: a halo
	_sword_glow.visible = glow > 0.001
	_sword_glow_mat.set_shader_parameter("opacity", glow)


## True while the sword is in his hand (for the trail and the afterimages).
func sword_out() -> bool:
	return _sword != null and _sword.visible


## The sword's blade, where the trail runs, in world space: [base, tip] (from this frame's pose).
func blade_points() -> PackedVector3Array:
	var t := _skeleton.global_transform * _global[_hand_bone] * _sword.transform
	return PackedVector3Array([t * Vector3(0.0, BLADE_BASE, 0.0), t * Vector3(0.0, BLADE_TIP, 0.0)])


## Plays the combo and lays the playing swing's upper body over locomotion (in _rot). The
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
	var arm := maxf(_slash_w, heavy_arm)
	var grip := _grip
	if arm > 0.001:
		grip = _grip.interpolate_with(_heavy_grip, heavy_arm * (1.0 - _slash_w) / arm)
	_sword.transform = grip  # (in the fist as a hand holds it; carried, the wrist and the loose fist point it: _carry_wrist)
	_carry_w = 1.0 - arm
	_tick_sword_state(dt)
	if _slash_w <= 0.001 or _slash_i < 0:
		return
	var clip := _slashes[_slash_i]
	for i in _n:
		_pos_c[i] = _rest_pos[i]
		_rot_c[i] = _rest_rot[i]
	clip.sample_at(_slash_t, _pos_c, _rot_c)
	_rot_c[_spine[0]] = _rest_rot[_hips].inverse() * _rot_c[_hips] * _rot_c[_spine[0]]
	for b in _slash_bones:
		_rot[b] = _rot[b].slerp(_rot_c[b], _slash_w).normalized()


# =====================================================================
# Dash afterimages
# =====================================================================

## Fills the inside of the hood with darkness: a pitch-black shape on the head bone that no
## light reaches (Mats.VOID), so the face is a void from every angle. `offset` (from the head
## bone, in metres: x toward his left, y up, z forward) and `radii` place an ellipsoid just
## behind the hood's opening. Measured on a 1.85 m model; scales with the model's size.
func add_face_void(offset: Vector3, radii: Vector3) -> void:
	var head := _bone("Head")
	var fwd := Vector3.ZERO
	for leg in _legs:
		fwd += _rest_global[leg[3]].origin - _rest_global[leg[2]].origin
	fwd = (fwd - _up * fwd.dot(_up)).normalized()
	var size := (_rest_global[head].origin - _rest_global[_hips].origin).length() / HIPS_TO_HEAD
	var center := _rest_global[head].origin + (_to_left * offset.x + _up * offset.y + fwd * offset.z) * size
	var shape := Basis(_to_left * radii.x, _up * radii.y, fwd * radii.z) * size
	var attach := BoneAttachment3D.new()
	attach.name = FACE_VOID
	_skeleton.add_child(attach)
	attach.bone_name = _skeleton.get_bone_name(head)  # (set once it knows its skeleton)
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
	mi.transform = _rest_global[head].affine_inverse() * Transform3D(shape, center)
	attach.add_child(mi)


## A copy of the skeleton and its skinned mesh in `material`, for an afterimage.
func make_ghost(material: Material) -> Skeleton3D:
	var ghost := _skeleton.duplicate() as Skeleton3D
	var void_copy := ghost.get_node_or_null(NodePath(FACE_VOID))
	if void_copy != null:
		ghost.remove_child(void_copy)
		void_copy.free()  # afterimages glow as one silhouette: no void
	for glow in ghost.find_children(SWORD_GLOW_NODE, "", true, false):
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
	for i in _n:
		ghost.set_bone_pose_position(i, _pos[i])
		ghost.set_bone_pose_rotation(i, _rot[i])
	root.global_transform = _skeleton.global_transform
	if _sword != null:
		var copy := ghost.get_node_or_null(NodePath("Sword/" + String(_sword.name)))
		if copy is Node3D:
			var sword_copy := copy as Node3D
			sword_copy.transform = _sword.transform
			sword_copy.visible = _sword.visible
