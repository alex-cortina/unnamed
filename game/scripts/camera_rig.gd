class_name CameraRig
extends Camera3D
## Top-down follow camera with a slight lead toward the aim point, screen shake,
## and the mouse -> floor aim ray. Two looks, swapped with key C (see main.gd):
##  - Hades (the default): orthographic, turned 45 degrees so the room's walls and
##    floor tiles run diagonally, looking down at 38 degrees (a square floor tile reads
##    as a diamond about 0.62 as tall as it is wide). The camera sits to the south-east,
##    so the south and east walls face it; the stage cuts those down (Stage.set_cutaway).
##  - Old: the first perspective camera, straight from the south, 56 degrees down.

# the Hades camera
const ISO_PITCH := deg_to_rad(38.0)
const ISO_YAW := deg_to_rad(45.0)  # 0 = from the south; positive = from the south-east
const ISO_SIZE := 13.3             # metres of view top to bottom on landscape screens: the player (1.85 m) is 11% of
                                   # it, and the prison yard (Stage.WORLD_SCALE) fills a 16:9 screen side to side
const ISO_DIST := 20.0             # only clipping and fog care how far back it sits
## Screen-aligned follow limits (metres along the screen's right and up directions), about ISO_CENTER_UP: the whole
## yard is in view, framed as in its target picture (its back walls' tops at the top, the front walls at the bottom),
## so the camera only drifts a little after the player.
const ISO_REACH_RIGHT := 0.6
const ISO_REACH_UP := 3.15  # (the yard fills the screen's width; up and down it scrolls after the player)
const ISO_CENTER_UP := 2.4  # (the yard's middle this far below the view's: the back walls stand up, the front is low)
## Orthographic view depth grows faster across the screen than the old camera's did,
## so fog is measured on a gentler slope, pinned to the old camera's value (DIST) at the
## focus point: the player sits in the same fog as before, and the screen's top and
## bottom edges get about the same fog as the old view's.
const ISO_FOG_SLOPE := 0.6

# the old camera
const PITCH := deg_to_rad(56.0)
const DIST := 20.0
const FOV := 40.0        # vertical FOV on landscape screens

const MIN_ASPECT := 1.5  # narrower windows see more so the room still fits sideways
const NEAR := 0.5
const FAR := 90.0

## True: the old perspective camera (key C). Static, so it survives scene reloads
## (model and stage swaps).
static var old_camera := false
static var _fog_remap := Vector2.INF

## Where the mouse ray hits the floor (y = 0).
var aim_point := Vector3(0, 0, 5)

var limit_to_yard := true

var _target := Vector3(0.0, 0.6, 0.0)
var _shake := 0.0


func _init() -> void:
	keep_aspect = Camera3D.KEEP_HEIGHT
	_apply_projection()


func start_at(point: Vector3) -> void:
	_target = Vector3(point.x, 0.6, point.z)


func add_shake(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)


## A plain perspective close-up (the Tab inspect camera, the model viewer). Lasts until
## the next tick().
func close_up(eye: Vector3, look: Vector3, fov_degrees: float) -> void:
	set_perspective(fov_degrees, NEAR, FAR)
	_set_fog_remap(Vector2(1.0, 0.0))
	look_at_from_position(eye, look, Vector3.UP)


func _apply_projection() -> void:
	var widen := 1.0
	if is_inside_tree():
		var view := get_viewport().get_visible_rect().size
		if view.y > 0.0:
			widen = maxf(1.0, MIN_ASPECT / (view.x / view.y))
	if old_camera:
		set_perspective(rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV) / 2.0) * widen)), NEAR, FAR)
		_set_fog_remap(Vector2(1.0, 0.0))
	else:
		set_orthogonal(ISO_SIZE * widen, NEAR, FAR)
		_set_fog_remap(Vector2(ISO_FOG_SLOPE, DIST - ISO_DIST * ISO_FOG_SLOPE))


## Fog depth = view depth * x + y (see sketch_fog in shaders/common.gdshaderinc).
static func _set_fog_remap(depth_remap: Vector2) -> void:
	if depth_remap != _fog_remap:
		_fog_remap = depth_remap
		RenderingServer.global_shader_parameter_set(&"fog_depth_remap", depth_remap)


func tick(dt: float, time: float, player_pos: Vector3) -> void:
	_apply_projection()
	var pitch := PITCH if old_camera else ISO_PITCH
	var yaw := 0.0 if old_camera else ISO_YAW
	# toward the camera, flat on the floor
	var back := Vector3(sin(yaw), 0.0, cos(yaw))

	# slight lead toward the aim point
	var dir := Vector3(aim_point.x - player_pos.x, 0.0, aim_point.z - player_pos.z)
	var lead := minf(dir.length(), 8.0) * 0.12
	if dir.length_squared() > 1e-6:
		dir = dir.normalized()
	var want := Vector3(player_pos.x + dir.x * lead, 0.0, player_pos.z + dir.z * lead)
	if old_camera and limit_to_yard:
		want.x = clampf(want.x, -3.5, 3.5)
		want.z = clampf(want.z, -3.0, 3.0)
	elif limit_to_yard:
		# clamp along the screen's axes
		var right := Vector3(back.z, 0.0, -back.x)
		var r := clampf(want.dot(right), -ISO_REACH_RIGHT, ISO_REACH_RIGHT)
		var u := clampf(-want.dot(back), ISO_CENTER_UP - ISO_REACH_UP, ISO_CENTER_UP + ISO_REACH_UP)
		want = right * r - back * u
	_target.x = U.damp(_target.x, want.x, 5.0, dt)
	_target.z = U.damp(_target.z, want.z, 5.0, dt)
	_target.y = 0.6

	_shake = maxf(0.0, _shake - dt * 1.6)
	var s := _shake * _shake * 0.55
	var sh := Vector3(s * U.flicker(time * 3.1, 1.3), s * U.flicker(time * 2.9, 7.1), s * U.flicker(time * 3.3, 4.2))
	var offset := (back * cos(pitch) + Vector3.UP * sin(pitch)) * (DIST if old_camera else ISO_DIST)
	position = _target + offset + sh
	look_at(_target + sh, Vector3.UP)


func update_aim(mouse: Vector2) -> void:
	var origin := project_ray_origin(mouse)
	var normal := project_ray_normal(mouse)
	if absf(normal.y) < 1e-6:
		return
	var t := -origin.y / normal.y
	if t >= 0.0:
		aim_point = origin + normal * t
