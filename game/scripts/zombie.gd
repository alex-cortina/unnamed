class_name Zombie
extends Node3D
## The flower zombie (art/models/zombie), for now only a look: the Meshy model with its
## flowers painted off, not rigged yet, standing still. Key 1 puts him in front of the
## player (see main.gd). He faces +Z, like the wanderer.

const SCENE := preload("res://assets/characters/zombie/zombie.glb")
const SPAWN_DIST := 3.0  # meters in front of the player


func _init() -> void:
	name = "Zombie"
	var body := SCENE.instantiate() as Node3D
	add_child(body)
	for n in body.find_children("*", "MeshInstance3D", true, false):
		WandererSkinned.setup_mesh(n as MeshInstance3D)


## Stands him SPAWN_DIST in front of `from`, toward `toward` (the aim), facing back at `from`.
func place(from: Vector3, toward: Vector3) -> void:
	var dir := Vector3(toward.x - from.x, 0.0, toward.z - from.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3.BACK
	position = Vector3(from.x, 0.0, from.z) + dir.normalized() * SPAWN_DIST
	rotation.y = atan2(from.x - position.x, from.z - position.z)
