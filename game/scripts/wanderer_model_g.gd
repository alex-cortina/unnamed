extends RefCounted
## Wanderer, variant G: the rigged and animated model from Blender
## (assets/characters/wanderer/wanderer.glb, a copy of art/models/wanderer/wanderer-rigged.glb),
## skinned to a Mixamo skeleton, walking and running with the file's own clips. See
## wanderer_skinned.gd. He has no sword. Picked with the user arg --variant=g or key 7.


static func build(facing: Node3D) -> WandererModel.Rig:
	var body := WandererSkinned.new()
	facing.add_child(body)
	var rig := WandererModel.Rig.new()
	rig.skinned = body
	rig.left_hand = body.left_hand
	return rig
