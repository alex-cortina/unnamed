extends RefCounted
## The wanderer (the player's model): the Meshy "hooded wanderer", rigged by Mixamo's auto-rigger
## (assets/characters/wanderer_i/wanderer_i.glb, built by models/wanderer-i/scripts/build_clean.py).
## He stands in Mixamo's idle clip, walks, and runs with Mixamo's "Run Forward", a sprint: moving at
## full speed always looks like sprinting, the walk only shows when slow (charging, speeding up).
## He holds the placeholder sword in his right hand and swings it in a three-swing combo: first
## ActionForge's "Sword Heavy A" on the whole body (a spinning horizontal slash with a lunge,
## moved by its own root motion; the clip "slash_heavy"), then the second and third swings of
## Mixamo's "Sword And Shield Slash" on the upper body. See wanderer_skinned.gd.

const SCENE := preload("res://assets/characters/wanderer_i/wanderer_i.glb")
## The wanderer with his cloak as its own piece (the user's decision, 2026-10-16, CLAUDE.md: "The cloak is its own piece,
## made to work with any animation"): cut from the body (models/wanderer-i/scripts/cloak_split.py), hung from his chest
## on bone chains that swing and that his body pushes aside (cloak_rig.py, WandererCape), and shoulders made under it
## (shoulder_skin.py; their middle on "ShoulderPad" bones, turned half as far as the arm: WandererRig.pads). On trial:
## loaded only with the user arg --cloak or the project setting wanderer/cloak_trial on, till the user approves it.
const SCENE_CLOAK := "res://assets/characters/wanderer_i/wanderer_i_cloak.glb"


static func scene() -> PackedScene:
	if OS.get_cmdline_user_args().has("--cloak") or ProjectSettings.get_setting("wanderer/cloak_trial", false):
		return load(SCENE_CLOAK) as PackedScene
	return SCENE

## His arms swing this share of the walk and run clips' swing (his mantle hangs over the upper arms; see
## WandererSkinned.calm_arms).
const CALM_ARMS := 0.45
const CALM_ELBOWS := 1.2  # (and the forearms swing this much more: the user wanted "a little bit" more swing in the elbows)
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
const SWORD_GRIP := Vector3(0.022, 0.082, 0.020)  # (at the fist's middle along the hand, over its thumb side)
const SWORD_LEAN := 25.0
const SWORD_OUT := 10.0
## Between swings the sword turns in the fist to lean this far instead, so the blade hangs down
## beside him (not jutting forward) while he stands and runs; clear of his legs and the ground.
const SWORD_CARRY_LEAN := 60.0
const SWORD_CARRY_OUT := 25.0
## The fist around it, in degrees: thumb 1-3, index 1-3 (middle to little follow the index).
const FIST_CURL: Array[float] = [40.0, 45.0, 20.0, 45.0, 45.0, 45.0]
## Lightning Bolt's cast (quickcast.py's "cast_quick", the left arm only): its keys' storage (60 fps source at the
## blend's 24 fps), when its fist reaches out at its own pace (quickcast.py prints it: REACH), and when it reaches out
## in the game, seconds after the click (the zap leaves the hand then: ElementalAbilities._try_bolt).
const CAST_KEY_RATE := 60.0 / 24.0
const CAST_REACH := 0.25
const CAST_RELEASE := 0.25  # (the user's pick: the arm rises with a wind-up, then the strike is instant)
## Mixamo's caster stands turned, left shoulder forward, so on him the jab went 50 deg out to his left and 10 deg up
## (measured from the shoulder at full reach): the arm is turned at the shoulder this far (degrees: about his up, about
## his left) so the fist goes out along the aim.
const CAST_TURN := Vector2(-50.0, 10.0)
## The boulder throw's cast (the user's picture: "a high five, but higher", then a swipe forward): the open hand goes
## up over his head as the boulder rises (up BOULDER_REACHED s after the click), holds it there, trembling more and
## more, and swipes forward and down from Caster.ROCK_GATHER, landing at the boulder as it flies (Caster.ROCK_HOLD).
const BOULDER_REACHED := 0.35
## The swipe: from BOULDER_SWIPE.x before the launch to BOULDER_SWIPE.y after it, eased, so it is fastest about the
## launch and slows into its end (its follow-through; sped up all the way into the launch, it stopped dead: 18 m/s to 1
## in a frame).
const BOULDER_SWIPE := Vector2(0.1, 0.06)
## The boulder hangs at chest height (Caster.ROCK_UP 1.2 m, ROCK_AHEAD 1.05 m) and his shoulder is at 1.48 m: 16 deg
## down from it. The cast points this far down, so the palm faces the boulder, not over it.
const BOULDER_DOWN_DEG := 15.0
## The hold's hand, lower and nearer ("a little more chill": the user's pose, the pose tool, 2026-10-17, at 0.45 s): the
## wrist this far from his shoulder (m: up, ahead along the aim, out to his left), about his chin, and the elbow bent
## low and out (where it bends toward). Measured from his pose: the wrist up 0.12, ahead 0.25, out 0.41 from the
## shoulders' middle (the shoulder joint sits at 0.02, 0.01, 0.22); before, the hand stood over his head (up 0.23).
const BOULDER_HOLD_AT := Vector3(0.10, 0.31, 0.13)  # (set 0.24, 0.19 it landed 0.07 short and 0.06 out: the cast turns the arm)
const BOULDER_HOLD_ELBOW := Vector3(-0.09, 0.10, 0.28)
## The throw's end (the user's pose, 2026-10-15, the pose tool at 1.11 s: "at the end of the rock throw, can his wrist be
## down like this?"): the hand drops from bent back, palm out, to this, as the swipe goes through (BOULDER_SWIPE).
const BOULDER_END_HAND := Quaternion(-0.27045378, 0.3383222, -0.012649141, 0.90123963)
## Cold Bolt's toss (the user's call: "like he's tossing it, smooth and clean"): the open hand follows one smooth path
## (TOSS_PATH: s after the click; the wrist from the shoulder, up, ahead along the aim, out to his left): from his side
## up beside his ear, a little behind it, then a flick forward and out to the end of his reach. The bolt leaves it
## TOSS_RELEASE s after the click (ElementalAbilities._try_bolt), as it passes in front of him, the flick at its fastest.
## (the first key is replaced by wherever the hand is at the click; the rise gets the time, so the flick is the fastest;
## on the way up the hand swings out to his side, so the arm never folds tight: brushing past the shoulder folded the
## elbow 145 deg and the forearm flipped over)
const TOSS_PATH: Array[Vector4] = [Vector4(0.0, -0.43, 0.07, 0.12), Vector4(0.07, -0.15, 0.08, 0.28),
	Vector4(0.13, 0.12, -0.05, 0.22), Vector4(0.17, 0.14, -0.07, 0.2), Vector4(0.25, 0.07, 0.24, 0.1),
	Vector4(0.31, 0.0, 0.42, 0.03), Vector4(0.55, -0.02, 0.42, 0.03)]
const TOSS_RELEASE := 0.22  # (the flick at its fastest: measured)
## Cold Bolt's push (the user's picture, 2026-10-14: "a mini kamehameha", both hands fire it; "a bit slower and heavier,
## but just a little"). The charge (the user's pose, 2026-10-15: "his arms should be out more, like stretched", "and they
## should come together for the blast"): both arms rise out in front of him, about shoulder width apart, elbows out to
## the sides, palms facing each other (the bolt gathers between them), and stretch a little wider as it gathers; then
## the blast: the hands come together in front and thrust out along the aim, palms out, fingers up, the heels of the
## hands together. The bolt leaves PUSH_RELEASE s after the click, as the hands meet; then the push drives on (the user:
## "too much like a flick", "put some effort into it"): the arms reach out almost straight, the shoulders going with
## them (PUSH_REACH), and he holds it, leaning in, to PUSH_HOLD, then eases back (CAST_OUT).
## The wrists' paths: (s after the click; up, ahead along the aim, out to his left: m from the middle of his shoulders).
## (The hands keep well clear of his body's middle line, hips to chest: nearer than 0.23 m they sank into his robe and
## belt, the user's report, 2026-10-14.)
const PUSH_RELEASE := 0.3
const PUSH_HOLD := 0.62
const PUSH_LEFT: Array[Vector4] = [Vector4(0.0, -0.45, 0.05, 0.2), Vector4(0.16, -0.08, 0.38, 0.23),
	Vector4(0.23, -0.09, 0.37, 0.27), Vector4(0.26, -0.1, 0.37, 0.25), Vector4(PUSH_RELEASE, -0.11, 0.37, 0.03),
	Vector4(0.36, -0.1, 0.39, 0.03), Vector4(0.44, -0.09, 0.408, 0.03), Vector4(PUSH_HOLD, -0.1, 0.4, 0.03)]
const PUSH_RIGHT: Array[Vector4] = [Vector4(0.0, -0.45, 0.05, -0.2), Vector4(0.16, -0.08, 0.38, -0.23),
	Vector4(0.23, -0.09, 0.37, -0.27), Vector4(0.26, -0.1, 0.37, -0.25), Vector4(PUSH_RELEASE, -0.11, 0.37, -0.03),
	Vector4(0.36, -0.1, 0.39, -0.03), Vector4(0.44, -0.09, 0.408, -0.03), Vector4(PUSH_HOLD, -0.1, 0.4, -0.03)]
## The shoulders reach forward this far (degrees, each collarbone turned toward the aim), from the push's start to its
## full stretch.
const PUSH_REACH := Vector3(0.25, 0.44, 14.0)
## Lightning Rod's recall (the user's design, 2026-10-11: he reaches his arm out and force-grabs the sword): the open
## hand thrusts out along the aim by LightningRod.RECALL_REACH and holds there, palm out, until the sword is in his hand
## (RECALL_HOLD), then eases back.
const RECALL_HOLD := LightningRod.RECALL_REACH + LightningRod.RECALL_FLIGHT + 0.05
## Maelstrom's swipe ends pointing this far down (degrees: at the whirlpool on the ground ahead).
const MAELSTROM_DOWN_DEG := 25.0
## The heavy first swing (heavy.py's "slash_heavy"): how fast it plays against the source clip's own
## pace, and its keys' storage (heavy.py samples it at 60 fps, stored at the blend's 24 fps: 2.5 times slower).
const HEAVY_SPEED := 1.0
const HEAVY_KEY_RATE := 60.0 / 24.0
## Seconds into it (at its own pace; the strike peaks at 0.4, the lunge lands at 0.5, he recovers
## from 0.53 and stands in the idle at 0.85): from HEAVY_FREE new move input cuts it short, from
## HEAVY_CHAIN a queued second swing starts, as the strike settles (swing 2's clip holds the same combo there, so
## it starts in the same pose).
const HEAVY_FREE := 0.55
const HEAVY_CHAIN := 0.533
## ... and its gather's start (heavy.py --gather 23), where it holds still HEAVY_HOLD seconds: up to the end of
## that, a click still goes on to swing 2 (which starts at the same moment of its own clip: the same pose). Then he
## gathers into the idle, and the combo starts over.
const HEAVY_FREEZE := 0.733
const HEAVY_HOLD := 0.3
## ... and the strike, between which its trail glows (the sweep across his front and round to his left).
const HEAVY_STRIKE := Vector2(0.3, 0.56)
## ... and its strike's peak (heavy.py's STRIKE), which comes HEAVY_STARTUP after the click, standing or
## running: the wind-up plays faster to get there (the combo's opener: a little heavier than Hades).
const HEAVY_PEAK := 0.4
const HEAVY_STARTUP := 0.3
## ... and the wind-up's front (left) foot landing: for the wind-up on the run, timed to the sprint's left
## step (see wanderer_skinned.gd heavy_tick). Not used now: from a run it blends in as from standing, so
## the timing stays the same (kept to go back to).
const HEAVY_PLANT := 0.33
## ... and its back (right) foot just lifted off to come through (from a sprint, that leg is there from the start).
const HEAVY_BACK_LIFT := 0.367
## Swings 2 and 3 of the combo: ActionForge's "Sword Heavy Combo", its second and third swings, on the whole
## body. Each clip (heavy.py "slash_heavy_2", "slash_heavy_3") holds the combo from its start, so its feet and
## hips are solved as the swings' before it are, and ends in its own gather into the idle; it starts playing
## where the swing before chains (HEAVY_n_START: seconds into its clip at its own pace, as all these). Per swing:
## free (move input cuts it short), chain (a queued next swing starts: its gather's start; the last: its end, and
## swing 1 starts from the idle), freeze and hold (its gather's start, where it holds still that many real seconds:
## up to then a click still goes on to the next swing), strike (the trail), peak (the hand's fastest); and the real seconds from its
## start to its peak (0: its own pace). Swing 2's own 0.63 holds swing 1's lunge first: it plays faster, 0.4.
const HEAVY_2_START := 0.533
const HEAVY_2_FREE := 1.333
const HEAVY_2_CHAIN := 1.633
const HEAVY_2_FREEZE := 1.633
const HEAVY_2_HOLD := 0.3
const HEAVY_2_STRIKE := Vector2(1.1, 1.25)
const HEAVY_2_PEAK := 1.167
const HEAVY_2_STARTUP := 0.4
const HEAVY_3_START := 1.633
const HEAVY_3_FREE := 1.983
const HEAVY_3_CHAIN := 2.433
const HEAVY_3_FREEZE := 0.0  # (the last: no next swing goes on from it)
const HEAVY_3_HOLD := 0.0
const HEAVY_3_STRIKE := Vector2(1.72, 1.92)
const HEAVY_3_PEAK := 1.817
const HEAVY_3_STARTUP := 0.4  # (its own is 0.18: slowed, the finisher's wind-up is heavy)
## The dash attack (a click during a dodge): Mixamo's "Upward Thrust" on this character: a big step into a lunge,
## thrusting up and forward (heavy.py "slash_dash", from its step to full reach, then a gather into the idle; its
## raised guard hand calmed as swing 1's). It plays along the dodge, which carries him the rest of its way.
## Seconds into its clip: move input cuts it short from DASH_FREE; the trail glows over DASH_STRIKE; full reach at
## DASH_PEAK, at DASH_SPEED times its own pace: 0.3 s after the click (the wind-up, WandererSword.WINDUP_*, coils
## first).
## The sword special (key Q; heavy.py on ActionForge's "Sword Dash", in place: a deep crouch and a wide slash, its
## hand fastest at 0.333 s, held low, then up): seconds into its clip at its own pace. Move input (or another Q) cuts
## it short from SPECIAL_FREE; the trail glows over SPECIAL_STRIKE; its wave goes out at SPECIAL_PEAK.
const SPECIAL_FREE := 0.6
const SPECIAL_STRIKE := Vector2(0.2, 0.43)
const SPECIAL_PEAK := 0.333
const SPECIAL_SPEED := 1.0
## ... and its dash forward (the user's calls): SPECIAL_LUNGE m, eased over SPECIAL_LUNGE_T (its crouch, before the
## slash), straight through enemies (it does not stop at them, as the other sword attacks' lunges do)
const SPECIAL_LUNGE := 4.0
const SPECIAL_LUNGE_T := Vector2(0.02, 0.3)
const DASH_FREE := 0.6
const DASH_STRIKE := Vector2(0.28, 0.44)  # (up to full reach: not over the hold)
const DASH_PEAK := 0.45
const DASH_STARTUP := 0.0
const DASH_SPEED := 1.5
## ... held at full reach DASH_HOLD s, then back to standing at DASH_RECOVER times its clip's pace (slower).
const DASH_HOLD := 0.1
const DASH_RECOVER := 0.55
## ... and its lunge: DASH_LUNGE m further forward (on top of the dodge and its own step), eased over DASH_LUNGE_T.
const DASH_LUNGE := 0.6
const DASH_LUNGE_T := Vector2(0.05, 0.45)
## The sword's lean in the fist during it (see SWORD_LEAN, SWORD_OUT): turned toward the palm,
## so the blade sweeps level (not tipped down into the floor) through its horizontal strike.
const HEAVY_GRIP_LEAN := 25.0
const HEAVY_GRIP_OUT := -30.0


## Builds him under `facing` (the node that turns with his aim).
static func build(facing: Node3D) -> WandererSkinned:
	var body := WandererSkinned.new(scene(), IDLE_CLIP, WALK_DROP, RUN_DROP)
	body.run_stride = RUN_STRIDE
	body.run_blend = RUN_BLEND
	body.toe_in_hip = TOE_IN_HIP
	body.toe_in_foot = TOE_IN_FOOT
	body.swing_tuck = SWING_TUCK
	body.calm_arms = CALM_ARMS
	body.calm_elbows = CALM_ELBOWS
	body.run_fist = 1.0   # (the hands close a little while he runs: the user's call)
	body.add_face_void(FACE_VOID_OFFSET, FACE_VOID_RADII)
	body.slash_speed = SLASH_SPEED
	body.slash_key_rate = SLASH_KEY_RATE
	body.add_sword(sword_grip(SWORD_LEAN, SWORD_OUT), sword_grip(SWORD_CARRY_LEAN, SWORD_CARRY_OUT), PackedFloat32Array(FIST_CURL))
	body.cast_key_rate = CAST_KEY_RATE
	body.casts = casts()
	body.cast_turn = CAST_TURN
	body.heavy_speed = HEAVY_SPEED
	body.heavy_key_rate = HEAVY_KEY_RATE
	body.heavy_free = HEAVY_FREE
	body.heavy_chain = HEAVY_CHAIN
	body.heavy_freeze = HEAVY_FREEZE
	body.heavy_hold = HEAVY_HOLD
	body.heavy_strike = HEAVY_STRIKE
	body.heavy_peak = HEAVY_PEAK
	body.heavy_startup = HEAVY_STARTUP
	body.add_heavy(sword_grip(HEAVY_GRIP_LEAN, HEAVY_GRIP_OUT))
	body.add_heavy_swing(HEAVY_2_START, HEAVY_2_FREE, HEAVY_2_CHAIN, HEAVY_2_FREEZE, HEAVY_2_HOLD, HEAVY_2_STRIKE, HEAVY_2_PEAK, HEAVY_2_STARTUP)
	body.add_heavy_swing(HEAVY_3_START, HEAVY_3_FREE, HEAVY_3_CHAIN, HEAVY_3_FREEZE, HEAVY_3_HOLD, HEAVY_3_STRIKE, HEAVY_3_PEAK, HEAVY_3_STARTUP)
	body.add_dash_swing(DASH_FREE, DASH_STRIKE, DASH_PEAK, DASH_STARTUP, DASH_LUNGE, DASH_LUNGE_T, DASH_SPEED, DASH_HOLD, DASH_RECOVER)
	body.add_special_swing(SPECIAL_FREE, SPECIAL_STRIKE, SPECIAL_PEAK, SPECIAL_SPEED, SPECIAL_LUNGE, SPECIAL_LUNGE_T)
	facing.add_child(body)
	return body


## The casts (WandererSkinned.CastMove): Lightning Bolt's jab and the boulder throw's hold and push.
static func casts() -> Dictionary[StringName, WandererSkinned.CastMove]:
	var bolt := WandererSkinned.CastMove.new()
	bolt.clip = [Vector3(0.0, 0.0, 0.0), Vector3(CAST_RELEASE, CAST_REACH, 0.0)]
	# he coils back in the wind-up, turns and leans into the jab as the fist reaches out, and settles back
	bolt.body = [Vector3(0.0, 0.0, 0.0), Vector3(0.15, 0.12, -0.03), Vector3(CAST_RELEASE, -0.22, 0.08),
		Vector3(0.42, -0.12, 0.04), Vector3(0.7, 0.0, 0.0)]
	bolt.palm = Vector2(0.14, CAST_RELEASE - 0.01)
	bolt.kick = Vector3(CAST_RELEASE, CAST_RELEASE + 0.05, CAST_RELEASE + 0.21)
	bolt.kick_deg = 8.0
	var rock := WandererSkinned.CastMove.new()
	var hold := Caster.ROCK_HOLD
	# under the raised hand the clip waits at its full reach, the swipe's end (then its short hold plays on)
	rock.clip = [Vector3(0.0, CAST_REACH, 0.0), Vector3(hold + BOULDER_SWIPE.y, CAST_REACH, 0.0)]
	rock.high = Vector4(0.0, BOULDER_REACHED, hold - BOULDER_SWIPE.x, hold + BOULDER_SWIPE.y)
	# (only the arm moves: no chest turn, no lean, no stance; the user's call)
	rock.palm = Vector2(0.05, BOULDER_REACHED - 0.05)
	rock.down_deg = BOULDER_DOWN_DEG
	rock.high_at = BOULDER_HOLD_AT
	rock.elbow_to = BOULDER_HOLD_ELBOW
	rock.end_hand = BOULDER_END_HAND
	rock.end_hand_at = Vector2(hold - BOULDER_SWIPE.x, hold + BOULDER_SWIPE.y)
	# Maelstrom (water's special spell): the open hand rises as he casts, then swipes down at the spot as it opens
	var pool := WandererSkinned.CastMove.new()
	var open := Maelstrom.CAST
	pool.clip = [Vector3(0.0, CAST_REACH, 0.0), Vector3(open + 0.08, CAST_REACH, 0.0)]
	pool.high = Vector4(0.0, 0.4, open - 0.1, open + 0.08)
	pool.palm = Vector2(0.05, 0.35)
	pool.down_deg = MAELSTROM_DOWN_DEG
	# Cold Bolt's toss: one smooth path for the hand (TOSS_PATH; mixing the clip with a raised hand made it loop), the
	# fingers turning from up to ahead with the flick; the chest coils a little and turns into it
	var toss := WandererSkinned.CastMove.new()
	toss.clip = [Vector3(0.0, CAST_REACH, 0.0), Vector3(0.55, CAST_REACH, 0.0)]  # (its length: the clip only shapes the hand)
	toss.path = TOSS_PATH
	toss.point = Vector2(0.19, 0.3)
	toss.palm_face = 0.0  # (a tossing hand: no palm turned to face ahead; turning it flipped the hand at the top)
	toss.elbow_to = Vector3(-0.4, -0.05, 0.25)  # (down and out, as a throw's: out to his side, where the hand passes on the
	                                             # way up, the elbow had no side to bend to and swung round)
	toss.palm = Vector2(0.0, 0.1)
	toss.body = [Vector3(0.0, 0.0, 0.0), Vector3(0.15, 0.1, -0.02), Vector3(TOSS_RELEASE, -0.16, 0.06),
		Vector3(0.45, -0.08, 0.03), Vector3(0.7, 0.0, 0.0)]
	var recall := WandererSkinned.CastMove.new()
	recall.clip = [Vector3(0.0, 0.0, 0.0), Vector3(LightningRod.RECALL_REACH, CAST_REACH, 1.0),
		Vector3(RECALL_HOLD, CAST_REACH, 0.0)]
	recall.palm = Vector2(0.02, RECALL_HOLD)
	# he leans into the reach, and is pulled back a little as the sword lands in his hand
	recall.body = [Vector3(0.0, 0.0, 0.0), Vector3(LightningRod.RECALL_REACH, -0.12, 0.08),
		Vector3(RECALL_HOLD - 0.05, -0.1, 0.06), Vector3(RECALL_HOLD + 0.05, 0.02, -0.05),
		Vector3(RECALL_HOLD + 0.3, 0.0, 0.0)]
	# Cold Bolt's push: both arms (PushMove); his chest stays square to the aim, opening a little as the arms stretch
	# out, then leaning into the blast
	var push := WandererSkinned.CastMove.new()
	push.clip = toss.clip
	push.hold = PUSH_HOLD
	push.push = WandererSkinned.PushMove.new()
	var p := push.push
	p.left = PUSH_LEFT
	p.right = PUSH_RIGHT
	p.turn = Vector2(0.25, PUSH_RELEASE)
	p.spread = Vector2(0.25, PUSH_RELEASE + 0.03)
	p.reach = PUSH_REACH
	# (up, ahead, out to his left) charging: fingers ahead and a little in, palms facing each other, a little up
	p.cup_fingers = [Vector3(0.15, 0.95, -0.2), Vector3(0.15, 0.95, 0.2)]
	p.cup_palm = [Vector3(0.4, 0.0, -0.9), Vector3(0.4, 0.0, 0.9)]
	# pushing: palms ahead, fingers up, ahead and out (each to its own side; straight up bent the wrists back hard)
	p.push_fingers = [Vector3(0.75, 0.4, 0.4), Vector3(0.75, 0.4, -0.4)]
	p.push_palm = [Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.0, 0.0)]
	# the elbows: charging, out to the sides and a little down (the user's pose); pushing, down and out
	p.cup_pole = [Vector3(-0.2, 0.0, 0.35), Vector3(-0.2, 0.0, -0.35)]
	p.push_pole = [Vector3(-0.35, 0.1, 0.3), Vector3(-0.35, 0.1, -0.3)]
	# (his shoulders face the aim square: turned a little, his stance stands right shoulder forward; charging he opens
	# his chest, leaning back a little, then leans on into the blast as the arms reach out, and holds the lean)
	push.body = [Vector3(0.0, 0.0, 0.0), Vector3(0.16, -0.03, -0.04), Vector3(0.24, -0.03, -0.06),
		Vector3(PUSH_RELEASE + 0.01, -0.03, 0.14), Vector3(0.44, -0.04, 0.2), Vector3(PUSH_HOLD, -0.04, 0.17),
		Vector3(PUSH_HOLD + 0.25, 0.0, 0.0)]
	return {&"lightning": bolt, &"boulder": rock, &"maelstrom": pool, &"toss": toss, &"recall": recall, &"push": push}


## The sword's place in the hand bone's space: its -Y (the blade) along the hand's -Z, its X
## (the edges) toward the fingers, then leaned `lean_deg` toward the fingers and `out_deg`
## toward the back of the hand (see SWORD_LEAN, SWORD_OUT).
static func sword_grip(lean_deg: float, out_deg: float) -> Transform3D:
	var through := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))
	var lean := Basis(Vector3.UP, deg_to_rad(out_deg)) * Basis(Vector3.RIGHT, deg_to_rad(lean_deg))
	return Transform3D(lean * through, SWORD_GRIP)
