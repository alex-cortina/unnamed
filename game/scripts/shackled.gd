class_name Shackled
extends Node3D
## The Shackled (art/models/shackled): a huge prisoner brute, "a heavier enemy". The Meshy model "Ironbound Colossus",
## rigged by Mixamo, built by art/models/shackled/scripts/build.py. For now he only walks after `target` (Mixamo
## "Mutant Walking"), so the user can judge his look and size next to the player: no attacks yet, and the player's
## hits pass through him (he is not in the "enemies" group). Key 2 puts a new one in front of the player (see
## main.gd). He faces +Z, like the wanderer.

const SCENE := preload("res://assets/characters/shackled/shackled.glb")
const SPAWN_DIST := 4.0  # metres in front of the player
## His height (the user's call to try: 2.4 m, 1.3 players; the model is MODEL_HEIGHT m as built).
const HEIGHT := 2.4
const MODEL_HEIGHT := 1.902
const SIZE := HEIGHT / MODEL_HEIGHT
## The walk's own speed at the model's size: 2.2951 m per 1.417 s loop (build.py prints it as STRIDE). Moving at the
## clip's own speed (times SIZE) keeps his feet from sliding.
const WALK_CLIP_SPEED := 1.6201
const WALK_SPEED := WALK_CLIP_SPEED * SIZE
const TURN := deg_to_rad(90.0)  # per second: slow, he is heavy
const STOP_DIST := 2.0  # he stops (and his walk holds still) this close to the target
const BLEND := 0.14  # seconds: every clip change blends in over this fixed time

var target: Node3D
var arena: LowPolyPrison
var _anim: AnimationPlayer


func _init() -> void:
	name = "Shackled"
	var body := SCENE.instantiate() as Node3D
	body.scale = Vector3.ONE * SIZE
	add_child(body)
	for n in body.find_children("*", "MeshInstance3D", true, false):
		WandererSkinned.setup_mesh(n as MeshInstance3D)
	_anim = body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_anim.get_animation("walk").loop_mode = Animation.LOOP_LINEAR
	_anim.play("walk", BLEND)


## Stands him SPAWN_DIST in front of `from`, toward `toward` (the aim), facing back at `from`.
func place(from: Vector3, toward: Vector3) -> void:
	var dir := Vector3(toward.x - from.x, 0.0, toward.z - from.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3.BACK
	position = Vector3(from.x, 0.0, from.z) + dir.normalized() * SPAWN_DIST
	rotation.y = atan2(from.x - position.x, from.z - position.z)


func _process(dt: float) -> void:
	if target == null or (target is Wizard and (target as Wizard).health <= 0.0):
		_anim.speed_scale = 0.0
		return
	var to := Vector3(target.position.x - position.x, 0.0, target.position.z - position.z)
	if to.length() <= STOP_DIST:
		_anim.speed_scale = 0.0
		return
	_anim.speed_scale = 1.0
	var turn := wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI)
	rotation.y = wrapf(rotation.y + clampf(turn, -TURN * dt, TURN * dt), -PI, PI)
	var previous := position
	position += Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * WALK_SPEED * dt
	if arena != null:
		position = arena.constrain_enemy(previous, position)
