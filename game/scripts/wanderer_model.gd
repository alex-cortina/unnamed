class_name WandererModel
extends RefCounted
## The player's sword (build_sword). The body itself is model H (wanderer_model_h.gd). He faces +Z; his left side
## (the fire arm) is +X. Heights in meters.

const SWORD_SCENE := preload("res://assets/weapons/stormrend/stormrend.glb")


## The sword under `hand`: the Stormrend (art/models/sword/sword.py makes it from the Meshy model): grip's middle
## at the origin, the blade down local -Y (tip at -0.98), the cutting edge toward +X (the spiked spine toward -X),
## the blade's flat facing Z. Held by model H (WandererSkinned.add_sword).
static func build_sword(hand: Node3D) -> Node3D:
	var sword := Node3D.new()
	sword.rotation_order = EULER_ORDER_XYZ
	hand.add_child(sword)
	var model := SWORD_SCENE.instantiate() as Node3D
	sword.add_child(model)
	for n in model.find_children("*", "MeshInstance3D", true, false):
		WandererSkinned.setup_mesh(n as MeshInstance3D)
	return sword
