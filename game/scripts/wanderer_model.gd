class_name WandererModel
extends RefCounted
## What the player's model hands to wizard.gd (Rig), and his sword.
## The body itself is model H (wanderer_model_h.gd). He faces +Z; his left side
## (the fire arm) is +X. Heights in meters.

const SWORD_ARM_LEN := 0.58                 # sword arm (kept straight): shoulder to grip
const SWORD_SCENE := preload("res://assets/weapons/stormrend/stormrend.glb")


class Rig:
	var pelvis: Node3D
	var twist: Node3D
	var hips: Array[Node3D] = []    # left, right
	var knees: Array[Node3D] = []
	var ankles: Array[Node3D] = []
	var left_shoulder: Node3D
	var left_elbow: Node3D
	var left_hand: Node3D
	var right_shoulder: Node3D
	var sword: Node3D
	var cape_mat: ShaderMaterial
	var tunic_mat: ShaderMaterial
	## Set instead of the joints above by a skinned model (model H): an imported,
	## animated skeleton that poses itself from the player's state (only left_hand is
	## set with it). wizard.gd drives one or the other.
	var skinned: WandererSkinned


static func _add(parent: Node3D, data: Geo.Data, mat: Material, pos: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi := Mats.mesh(data, mat, shadow)
	mi.position = pos
	parent.add_child(mi)
	return mi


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
