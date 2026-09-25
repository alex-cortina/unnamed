extends RefCounted
## Wanderer, variant F: model E with the shapes edited by hand in Blender. Model E is
## built as usual (its joints, materials, textures and cloth motion), then each part
## takes its shape from art/models/wanderer/wanderer.glb (see wanderer_glb.gd and that
## folder's README.md). Without the file it is model E. Picked with the user arg
## --variant=f or key 6.

const E := preload("res://scripts/wanderer_model_e.gd")


static func build(facing: Node3D) -> WandererModel.Rig:
	var rig := E.build(facing)
	WandererGlb.apply_shapes(facing)
	return rig
