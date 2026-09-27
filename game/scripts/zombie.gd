class_name Zombie
extends Node3D
## The flower zombie (art/models/zombie): the Meshy model with its flowers painted off,
## rigged by Mixamo. For now he only crawls after `target` (Mixamo "Zombie Crawl", made by
## art/models/zombie/scripts/crawl.py). Key 1 puts him in front of the player (see
## main.gd). He faces +Z, like the wanderer.

const SCENE := preload("res://assets/characters/zombie/zombie_crawl.glb")
const SPAWN_DIST := 3.0  # meters in front of the player
## The crawl's own speed: 2.26 m per 5.13 s loop (crawl.py prints it as STRIDE).
## Moving at this speed keeps his hands from sliding on the ground.
const CRAWL_SPEED := 0.4406
const TURN_RATE := deg_to_rad(90.0)  # how fast he turns toward the target, per second
const STOP_DIST := 1.0  # he stops (and holds still) this close to the target

var target: Node3D

var _anim: AnimationPlayer


func _init() -> void:
	name = "Zombie"
	var body := SCENE.instantiate() as Node3D
	add_child(body)
	for n in body.find_children("*", "MeshInstance3D", true, false):
		WandererSkinned.setup_mesh(n as MeshInstance3D)
	_anim = body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_anim.get_animation("crawl").loop_mode = Animation.LOOP_LINEAR
	_anim.play("crawl")


## Stands him SPAWN_DIST in front of `from`, toward `toward` (the aim), facing back at `from`.
func place(from: Vector3, toward: Vector3) -> void:
	var dir := Vector3(toward.x - from.x, 0.0, toward.z - from.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3.BACK
	position = Vector3(from.x, 0.0, from.z) + dir.normalized() * SPAWN_DIST
	rotation.y = atan2(from.x - position.x, from.z - position.z)


func _process(dt: float) -> void:
	if target == null:
		return
	var to := Vector3(target.position.x - position.x, 0.0, target.position.z - position.z)
	if to.length() <= STOP_DIST:
		_anim.speed_scale = 0.0
		return
	_anim.speed_scale = 1.0
	var want := atan2(to.x, to.z)
	var turn := wrapf(want - rotation.y, -PI, PI)
	rotation.y += clampf(turn, -TURN_RATE * dt, TURN_RATE * dt)
	position += Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * CRAWL_SPEED * dt
