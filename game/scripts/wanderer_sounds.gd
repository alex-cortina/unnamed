class_name WandererSounds
extends Node
## The wanderer's own sounds (WandererSkinned's child): his footsteps, and the sword's whoosh with its steel layer.
## The body tells it when a foot lands (step) and how far through its cut the swing is (swing_tick).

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
## A test of them all (the F1 menu picks one, and can turn the steering off: each at its own speed). Each clip, and its loud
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
static var whoosh_pick := 0        # which one plays (0: 0: the user's "minimalist light whoosh", made fuller: its
                                   # the user's "minimalist light whoosh", made fuller: its high hiss cut, its body
                                   # (100-600 Hz) raised, its sub rumble cut; 1: as it was)
static var whoosh_steered := true  # its speed set by the swing's length, or its own
## Set by the swing's length: a cut WHOOSH_REF s long plays it at its own speed; shorter ones faster (and higher),
## longer ones slower (the user: "the same sound every time" felt wrong), within WHOOSH_PITCH; its peak mid-cut.
const WHOOSH_REF := 0.19
## The steel layer (the user's "knife slice", art/audio/knife-slice.mp3, trimmed): played with every whoosh, at the
## same speed, its peak (SLICE_PEAK, s into it) at the same moment, a little quieter, so a slash is air and blade
## (the whoosh alone sounded "too airy").
const SLICE := preload("res://assets/audio/sword/blade_slice.ogg")
const SLICE_PEAK := 0.13
const SLICE_DB := -27.0
static var slice_on := true
const WHOOSH_VARY := 0.03          # at its own speed, each swing a little higher or lower (no two alike)
const WHOOSH_DB := -26.5   # (the user could not hear the light whoosh at -34.5, under the music: up 8 dB)
const WHOOSH_PITCH := Vector2(0.75, 1.6)  # the most it slows or speeds up (more sounds squeaky, or dull)

var _step_player: AudioStreamPlayer
var _whoosh: AudioStreamPlayer
var _slice: AudioStreamPlayer
var _whoosh_from := -1.0   # the cut's progress when it began (-1: no cut)
var _whoosh_last := 0.0    # its progress a frame ago
var _whoosh_t := 0.0       # seconds since the cut began
var _whoosh_id := -1       # which attack: each one's cut ...
var _cut_seconds: Dictionary[int, float] = {}   # ... lasts this long (measured the last time it played: fixed timing)


func _init() -> void:
	name = "Sounds"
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


## One footstep, a little louder running than walking (`run`: 0 walking .. 1 running).
func step(run: float) -> void:
	_step_player.volume_db = lerpf(STEP_DB.x, STEP_DB.y, run)
	_step_player.play()


## Every frame: `p` how far through its cut the swing is (0..1; -1: not cutting), `attack` which attack cuts
## (each has its own timing), `guess` how long the cut lasts, worked out from its clip (used the first time).
## Starts the whoosh as a cut begins, at one steady speed for that swing: its loud part (WHOOSH_SPANS) over the cut's
## seconds.
func swing_tick(dt: float, p: float, attack: int, guess: float) -> void:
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
	_whoosh_id = attack
	var seconds: float = _cut_seconds.get(attack, guess)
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
