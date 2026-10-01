class_name Stage
extends Node3D
## The place the player stands in: the prison run's rooms (low_poly_prison.gd), the opening cell block, the Ember
## Cloister, or the daylight desert test scene (desert.gd). StageSelect picks one; main.gd drives it through this API.

## Half the size of the walkable square; the player and thrown fireballs stay inside.
## The world's scale: level 1 is built at its target picture's measured size (the yard 11 m across) times this, so
## it fills a 16:9 screen with the player at 11% of its height; everything but the player and the creatures is this
## much bigger ("everything is just really giant", the user's call). See art/asset-bible.md.
const WORLD_SCALE := 1.5
const HALF := 5.5 * WORLD_SCALE  # (level 1's prison yard: 16.5 x 16.5 m)

## The global uniforms every lit shader reads (see shaders/common.gdshaderinc).
const ATMOSPHERE: Array[StringName] = [&"fog_srgb", &"fog_density", &"sky_srgb", &"hemi_sky", &"hemi_ground", &"grade_amount"]

## xz boxes the player collides with, as Rect2(min_x, min_z, size_x, size_z).
var obstacles: Array[Rect2] = []
## The player (set by main.gd): what the stage reacts to (the prison yard's grass bends around him).
var focus: Node3D


## World-space starting point; rooms without a special entrance start at the centre.
func player_spawn() -> Vector3:
	return Vector3.ZERO


## Physical floor bounds. The player and projectiles apply their own radius.
func movement_bounds() -> Rect2:
	return Rect2(-HALF, -HALF, HALF * 2.0, HALF * 2.0)


func constrain_player(_previous: Vector3, proposed: Vector3) -> Vector3:
	return proposed


func contains_projectile(point: Vector3, radius: float) -> bool:
	return movement_bounds().grow(-radius).has_point(Vector2(point.x, point.z))


func camera_yard_limited() -> bool:
	return true


## Per-frame update (torches, mist drift, ...).
func tick(_dt: float, _time: float) -> void:
	pass


## Called once all lights are final for the frame.
func update_lights() -> void:
	pass


## True with the Hades camera: cut down whatever stands between it and the play area
## (see CameraRig). False with the old camera.
func set_cutaway(_on: bool) -> void:
	pass


## Puts back the atmosphere declared in project.godot (the dungeon's night).
static func reset_atmosphere() -> void:
	for param in ATMOSPHERE:
		var entry: Dictionary = ProjectSettings.get_setting("shader_globals/" + param)
		RenderingServer.global_shader_parameter_set(param, entry["value"])


## Sets the atmosphere. Fog and sky colors are sRGB hex like Mats.srgb; the
## hemisphere light is sRGB hex times an intensity, like THREE.HemisphereLight.
static func set_atmosphere(fog_hex: int, fog_density: float, sky_hex: int, hemi_sky_hex: int, hemi_ground_hex: int, hemi_intensity: float) -> void:
	RenderingServer.global_shader_parameter_set(&"fog_srgb", _vec(Mats.srgb(fog_hex)))
	RenderingServer.global_shader_parameter_set(&"fog_density", fog_density)
	RenderingServer.global_shader_parameter_set(&"sky_srgb", _vec(Mats.srgb(sky_hex)))
	RenderingServer.global_shader_parameter_set(&"hemi_sky", _vec(U.lin(hemi_sky_hex)) * hemi_intensity)
	RenderingServer.global_shader_parameter_set(&"hemi_ground", _vec(U.lin(hemi_ground_hex)) * hemi_intensity)


static func _vec(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)
