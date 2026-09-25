extends RefCounted
## Wanderer, variant H: the same mesh as G, rigged by Mixamo's auto-rigger, with fixed
## cloth, hood and torso weights (assets/characters/wanderer_mixamo/wanderer_mixamo.glb,
## a copy of art/models/wanderer/wanderer-mixamo.glb). He stands in Mixamo's idle clip, walks
## with G's walk (copied onto this skeleton in Blender) and runs with Mixamo's "Run Forward",
## a sprint: moving at full speed always looks like sprinting, the walk only shows when slow
## (charging, speeding up). The clips are made by the scripts in art/models/wanderer/scripts.
## See wanderer_skinned.gd. He has no sword. Picked with the user arg --variant=h or key 8.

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


static func build(facing: Node3D) -> WandererModel.Rig:
	var body := WandererSkinned.new(SCENE, IDLE_CLIP, WALK_DROP, RUN_DROP)
	body.run_stride = RUN_STRIDE
	body.run_blend = RUN_BLEND
	body.toe_in_hip = TOE_IN_HIP
	body.toe_in_foot = TOE_IN_FOOT
	body.swing_tuck = SWING_TUCK
	body.add_face_void(FACE_VOID_OFFSET, FACE_VOID_RADII)
	facing.add_child(body)
	var rig := WandererModel.Rig.new()
	rig.skinned = body
	rig.left_hand = body.left_hand
	return rig
