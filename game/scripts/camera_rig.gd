class_name CameraRig
extends Camera3D
## Top-down follow camera with a slight lead toward the aim point, screen shake,
## and the mouse -> floor aim ray.

const PITCH := deg_to_rad(56.0)
const DIST := 20.0
const FOV := 40.0        # vertical FOV on landscape screens
const MIN_ASPECT := 1.5  # narrower windows widen the FOV so the room still fits sideways

## Where the mouse ray hits the floor (y = 0).
var aim_point := Vector3(0, 0, 5)

var _offset := Vector3(0.0, sin(PITCH) * DIST, cos(PITCH) * DIST)
var _target := Vector3(0.0, 0.6, 0.0)
var _shake := 0.0


func _init() -> void:
	near = 0.5
	far = 90.0
	fov = FOV
	keep_aspect = Camera3D.KEEP_HEIGHT


func add_shake(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)


func _update_fov() -> void:
	var view := get_viewport().get_visible_rect().size
	if view.y <= 0.0:
		return
	var aspect := view.x / view.y
	var half_tan := tan(deg_to_rad(FOV) / 2.0) * maxf(1.0, MIN_ASPECT / aspect)
	fov = rad_to_deg(2.0 * atan(half_tan))


func tick(dt: float, time: float, player_pos: Vector3) -> void:
	_update_fov()
	# slight lead toward the aim point
	var dir := Vector3(aim_point.x - player_pos.x, 0.0, aim_point.z - player_pos.z)
	var lead := minf(dir.length(), 8.0) * 0.12
	if dir.length_squared() > 1e-6:
		dir = dir.normalized()
	var tx := clampf(player_pos.x + dir.x * lead, -3.5, 3.5)
	var tz := clampf(player_pos.z + dir.z * lead, -3.0, 3.0)
	_target.x = U.damp(_target.x, tx, 5.0, dt)
	_target.z = U.damp(_target.z, tz, 5.0, dt)
	_target.y = 0.6

	_shake = maxf(0.0, _shake - dt * 1.6)
	var s := _shake * _shake * 0.55
	var sh := Vector3(s * U.flicker(time * 3.1, 1.3), s * U.flicker(time * 2.9, 7.1), s * U.flicker(time * 3.3, 4.2))
	position = _target + _offset + sh
	look_at(_target + sh, Vector3.UP)


func update_aim(mouse: Vector2) -> void:
	var origin := project_ray_origin(mouse)
	var normal := project_ray_normal(mouse)
	if absf(normal.y) < 1e-6:
		return
	var t := -origin.y / normal.y
	if t >= 0.0:
		aim_point = origin + normal * t
