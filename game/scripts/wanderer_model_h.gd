extends RefCounted
## Wanderer, variant H: the same mesh as G, rigged by Mixamo's auto-rigger, with fixed
## cloth, hood and torso weights (assets/characters/wanderer_mixamo/wanderer_mixamo.glb,
## a copy of art/models/wanderer/wanderer-mixamo.glb). He stands in Mixamo's idle clip and
## walks and runs with G's clips, copied onto this skeleton in Blender. See
## wanderer_skinned.gd. He has no sword. Picked with the user arg --variant=h or key 8.

const SCENE := preload("res://assets/characters/wanderer_mixamo/wanderer_mixamo.glb")
const IDLE_CLIP := &"idle"
# G's clips on this skeleton already reach the ground while walking, and run a little low
const WALK_DROP := 0.0
const RUN_DROP := -0.02


static func build(facing: Node3D) -> WandererModel.Rig:
	var body := WandererSkinned.new(SCENE, IDLE_CLIP, WALK_DROP, RUN_DROP)
	facing.add_child(body)
	var rig := WandererModel.Rig.new()
	rig.skinned = body
	rig.left_hand = body.left_hand
	return rig
