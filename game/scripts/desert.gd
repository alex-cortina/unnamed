class_name Desert
extends Stage
## Dev tool: a flat daylight desert for judging the player model in good light. Not a
## level. Key L swaps it with the prison yard, level 1 (see InspectCamera); the user arg --desert
## starts here. Sand to the horizon, a few rocks for scale, a warm afternoon sun that
## casts his shadow, and a soft blue sky light so his shaded side stays readable.
## He walks the same invisible square as in the room (Stage.HALF).

const TILE := 40.0 / 13.0  # world units per texture tile, as the room's floor
const FLOOR_SIZE := 240.0

# the sun: afternoon, low in the south-west, warm; THREE-style intensity (see Lights)
const SUN_HEX := 0xfff0dc
const SUN_INTENSITY := 4.2
const SUN_ELEVATION := deg_to_rad(38.0)
const SUN_AZIMUTH := deg_to_rad(-50.0)  # 0 = the sun behind the camera (+Z), negative = from the left

# the atmosphere (see Stage.set_atmosphere)
const HAZE_HEX := 0xd9d2c4       # pale warm haze on the horizon
const HAZE_DENSITY := 0.015
const SKY_HEX := 0x6c9ad4        # the sky straight up
const HEMI_SKY_HEX := 0xa9c4e6   # soft light from the blue sky ...
const HEMI_GROUND_HEX := 0xa3825c  # ... and warm light bounced off the sand
const HEMI_INTENSITY := 2.5

## Rocks as Vector4(x, z, size, seed). Inside the walkable square they block him.
const ROCKS: Array[Vector4] = [
	Vector4(-6.8, -1.2, 0.9, 1.0),
	Vector4(6.2, 3.8, 0.6, 2.0),
	Vector4(3.6, -6.8, 1.1, 3.0),
	Vector4(-6.4, 6.2, 0.5, 4.0),
	Vector4(13.0, -9.0, 2.4, 5.0),
	Vector4(-14.5, -5.0, 1.8, 6.0),
	Vector4(-11.0, 13.0, 3.0, 7.0),
	Vector4(15.5, 10.0, 1.4, 8.0),
	Vector4(1.0, -17.0, 3.4, 9.0),
	Vector4(34.0, -46.0, 9.0, 10.0),
	Vector4(-40.0, -38.0, 6.0, 11.0),
]


func _ready() -> void:
	Stage.set_atmosphere(HAZE_HEX, HAZE_DENSITY, SKY_HEX, HEMI_SKY_HEX, HEMI_GROUND_HEX, HEMI_INTENSITY)
	var sand := ProcTextures.sand()
	var floor_mat := Mats.lambert(Mats.LIT_ROOM, 0xffffff, sand, Vector2.ONE * (FLOOR_SIZE / TILE))
	add_child(Mats.mesh(Geo.floor_plane(FLOOR_SIZE, FLOOR_SIZE), floor_mat))
	var rock_mat := Mats.lambert(Mats.LIT_ROOM, 0xffffff, ProcTextures.desert_rock(), Vector2.ONE / TILE)
	for r in ROCKS:
		_add_rock(r, rock_mat)
	_add_sun()


func _add_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Mats.srgb(SUN_HEX)
	sun.light_energy = Lights.energy(SUN_INTENSITY)
	sun.light_specular = 0.0
	var toward_sun := Vector3(sin(SUN_AZIMUTH) * cos(SUN_ELEVATION), sin(SUN_ELEVATION), cos(SUN_AZIMUTH) * cos(SUN_ELEVATION))
	sun.basis = Basis.looking_at(-toward_sun, Vector3.UP)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 45.0
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.6
	add_child(sun)


## A low-poly rock: a lumpy, flat-shaded icosahedron sunk a little into the sand.
func _add_rock(r: Vector4, mat: ShaderMaterial) -> void:
	var size := r.z
	var seed_value := r.w
	var g := Geo.icosahedron()
	var squash := Vector3(1.0 + _hash(Vector3.ONE * seed_value) * 0.5, 0.55 + _hash(Vector3.UP * seed_value) * 0.35, 0.9)
	for i in g.pos.size():
		var p := g.pos[i]
		var key := p.snapped(Vector3.ONE * 0.001) + Vector3.ONE * seed_value
		p *= 0.8 + _hash(key) * 0.4
		p.y = maxf(p.y, -0.35)
		g.pos[i] = p * squash * size
	# flat normals, and UVs projected along each face's main axis (texels line up with the floor)
	var turn := Basis(Vector3.UP, seed_value * 1.7)
	for t in range(0, g.pos.size(), 3):
		var a := turn * g.pos[t]
		var b := turn * g.pos[t + 1]
		var c := turn * g.pos[t + 2]
		var n := (c - b).cross(a - b).normalized()
		for k in 3:
			var w := turn * g.pos[t + k] + Vector3(r.x, 0.0, r.y)
			g.pos[t + k] = turn * g.pos[t + k]
			g.nrm[t + k] = n
			if absf(n.y) > maxf(absf(n.x), absf(n.z)):
				g.uv[t + k] = Vector2(w.x, -w.z)
			elif absf(n.x) > absf(n.z):
				g.uv[t + k] = Vector2(w.z, w.y)
			else:
				g.uv[t + k] = Vector2(w.x, w.y)
	var mi := Mats.mesh(g, mat, true)
	mi.position = Vector3(r.x, 0.0, r.y)
	add_child(mi)
	var reach := size * squash.x * 0.8
	if absf(r.x) < HALF + reach and absf(r.y) < HALF + reach:
		obstacles.append(Rect2(r.x - reach, r.y - reach, reach * 2.0, reach * 2.0))


## Deterministic 0..1 noise from a point.
static func _hash(p: Vector3) -> float:
	var v := sin(p.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453
	return v - floorf(v)
