extends RefCounted
## Wanderer, variant H: the same mesh as G, rigged by Mixamo's auto-rigger, with fixed
## cloth, hood and torso weights (assets/characters/wanderer_mixamo/wanderer_mixamo.glb,
## a copy of art/models/wanderer/wanderer-mixamo.glb). He stands in Mixamo's idle clip, walks
## with G's walk (copied onto this skeleton in Blender) and runs with Mixamo's "Run Forward",
## a sprint: moving at full speed always looks like sprinting, the walk only shows when slow
## (charging, speeding up). The clips are made by the scripts in art/models/wanderer/scripts.
## He holds the placeholder sword in his right hand and swings it in a three-swing combo: first
## ActionForge's "Sword Heavy A" on the whole body (a spinning horizontal slash with a lunge,
## moved by its own root motion; the clip "slash_heavy"), then the second and third swings of
## Mixamo's "Sword And Shield Slash" on the upper body. See wanderer_skinned.gd. Picked with the
## user arg --variant=h or key 8.

const SCENE := preload("res://assets/characters/wanderer_mixamo/wanderer_mixamo.glb")
const IDLE_CLIP := &"idle"
# the walk (G's) and the run (this rig's own) already reach the ground
const WALK_DROP := 0.0
const RUN_DROP := 0.0
## The sprint's stride: metres per cycle, from the root motion in Mixamo's file (sprint.py
## prints it). Its natural pace is 3.4 m/s; at the game's 5.2 it plays about 1.5x as fast.
const RUN_STRIDE := 3.0795
## Only the walk below 1.8 m/s (the slow walk while charging is 1.66), only the sprint above 3.
const RUN_BLEND := Vector2(1.8, 3.0)
## The sprint lands toe-out (about 16 deg left, 30 right): turn the feet forward, live, while
## running, to about 7 deg (degrees, x: left leg, y: right leg; see wanderer_skinned.gd).
const TOE_IN_HIP := Vector2(0.0, 13.0)
const TOE_IN_FOOT := Vector2(9.0, 8.0)
## The sprint's right heel kick flicks that foot out to the side (16 cm vs the left's 12):
## tuck it back in while the knee is bent deep (degrees; see wanderer_skinned.gd swing_tuck).
const SWING_TUCK := Vector2(0.0, 12.0)
## The face is a void of darkness inside the hood, like the concept (wanderer_skinned.gd
## add_face_void): from the head bone, metres (x his left, y up, z forward), and the radii.
const FACE_VOID_OFFSET := Vector3(0.0, 0.03, 0.0)
const FACE_VOID_RADII := Vector3(0.115, 0.13, 0.11)  # fills the opening down to the knot; larger pokes past the hood
## The sword combo (Mixamo's "Sword And Shield Slash", cut into slash_1..3 by slash.py): how fast
## it plays, against the source clip's own pace.
const SLASH_SPEED := 1.6
## slash.py stores one key per source frame (60 fps) at the blend's 24 fps: 2.5 times slower.
const SLASH_KEY_RATE := 60.0 / 24.0
## The sword in the right hand (the hand bone's space: x toward the palm, y along the fingers, z
## toward the little finger). It goes through the fist along -z (the thumb side) and leans
## SWORD_LEAN degrees toward the fingers and SWORD_OUT toward the back of the hand: in line
## with a real grip, and it keeps the blade out of his hood and body (measured over the idle,
## sprint, stops and swings).
const SWORD_GRIP := Vector3(0.035, 0.08, 0.025)
const SWORD_LEAN := 25.0
const SWORD_OUT := 10.0
## Between swings the sword turns in the fist to lean this far instead, so the blade hangs down
## beside him (not jutting forward) while he stands and runs; clear of his legs and the ground.
const SWORD_CARRY_LEAN := 60.0
const SWORD_CARRY_OUT := 25.0
## The fist around it, in degrees: thumb 1-3, index 1-3 (middle to little follow the index).
const FIST_CURL: Array[float] = [40.0, 45.0, 20.0, 45.0, 45.0, 45.0]
## The heavy first swing (heavy.py's "slash_heavy"): how fast it plays against the source clip's own
## pace, and its keys' storage (heavy.py samples it at 60 fps, stored at the blend's 24 fps: 2.5 times slower).
const HEAVY_SPEED := 1.0
const HEAVY_KEY_RATE := 60.0 / 24.0
## Seconds into it (at its own pace; the strike peaks at 0.4, the lunge lands at 0.5, he recovers
## from 0.53 and stands in the idle at 0.85): from HEAVY_FREE new move input cuts it short, from
## HEAVY_CHAIN a queued second swing starts (over the recovery, which goes on in the legs).
const HEAVY_FREE := 0.55
const HEAVY_CHAIN := 0.6
## ... and the strike, between which its trail glows (the sweep across his front and round to his left).
const HEAVY_STRIKE := Vector2(0.3, 0.56)
## ... and its strike's peak (heavy.py's STRIKE), which comes HEAVY_STARTUP after the click, standing or
## running: the wind-up plays faster to get there (the combo's opener: a little heavier than Hades).
const HEAVY_PEAK := 0.383
const HEAVY_STARTUP := 0.3
## ... and the wind-up's front (left) foot landing: for the wind-up on the run, timed to the sprint's left
## step (see wanderer_skinned.gd heavy_tick). Not used now: from a run it blends in as from standing, so
## the timing stays the same (kept to go back to).
const HEAVY_PLANT := 0.33
## ... and its back (right) foot just lifted off to come through (from a sprint, that leg is there from the start).
const HEAVY_BACK_LIFT := 0.367
## The sword's lean in the fist during it (see SWORD_LEAN, SWORD_OUT): turned toward the palm,
## so the blade sweeps level (not tipped down into the floor) through its horizontal strike.
const HEAVY_GRIP_LEAN := 25.0
const HEAVY_GRIP_OUT := -30.0


static func build(facing: Node3D) -> WandererModel.Rig:
	var body := WandererSkinned.new(SCENE, IDLE_CLIP, WALK_DROP, RUN_DROP)
	body.run_stride = RUN_STRIDE
	body.run_blend = RUN_BLEND
	body.toe_in_hip = TOE_IN_HIP
	body.toe_in_foot = TOE_IN_FOOT
	body.swing_tuck = SWING_TUCK
	body.add_face_void(FACE_VOID_OFFSET, FACE_VOID_RADII)
	body.slash_speed = SLASH_SPEED
	body.slash_key_rate = SLASH_KEY_RATE
	body.add_sword(sword_grip(SWORD_LEAN, SWORD_OUT), sword_grip(SWORD_CARRY_LEAN, SWORD_CARRY_OUT), PackedFloat32Array(FIST_CURL))
	body.heavy_speed = HEAVY_SPEED
	body.heavy_key_rate = HEAVY_KEY_RATE
	body.heavy_free = HEAVY_FREE
	body.heavy_chain = HEAVY_CHAIN
	body.heavy_strike = HEAVY_STRIKE
	body.heavy_peak = HEAVY_PEAK
	body.heavy_startup = HEAVY_STARTUP
	body.add_heavy(sword_grip(HEAVY_GRIP_LEAN, HEAVY_GRIP_OUT))
	facing.add_child(body)
	var rig := WandererModel.Rig.new()
	rig.skinned = body
	rig.left_hand = body.left_hand
	return rig


## The sword's place in the hand bone's space: its -Y (the blade) along the hand's -Z, its X
## (the edges) toward the fingers, then leaned `lean_deg` toward the fingers and `out_deg`
## toward the back of the hand (see SWORD_LEAN, SWORD_OUT).
static func sword_grip(lean_deg: float, out_deg: float) -> Transform3D:
	var through := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))
	var lean := Basis(Vector3.UP, deg_to_rad(out_deg)) * Basis(Vector3.RIGHT, deg_to_rad(lean_deg))
	return Transform3D(lean * through, SWORD_GRIP)
