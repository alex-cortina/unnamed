extends RefCounted
## Wanderer, variant D: model A with model B's two capes, whole: B's shapes, B's painted
## cloth (torn hems cut into the alpha) and B's colors. Everything else is model A.
## The capes are refitted to A's body (fit()): A's hood ends higher and its shoulders
## are rounder, so the shoulder cape starts higher at the neck, under the hood's cowl,
## and arches over A's shoulders. They move like A's cloth (A's ClothDriver): the
## shoulder cape turns with the shoulders, the long cape sways and keeps off the legs.
## Picked with the user arg --variant=d.

const A := preload("res://scripts/wanderer_model_a.gd")
const CLOTH_SHADER := preload("res://shaders/wanderer_d_cloth.gdshader")

# The shoulder cape's profiles on A's body, as WandererModelB.MANTLE_SIDE: (radius,
# height) from the neck seam down, over the shoulder at the side, down the chest in
# front, down the back behind. The seam sits under the hood's cowl; over the shoulder
# the cloth clears A's shoulder ball by about 2 cm.
const MANTLE_SIDE: Array[Vector2] = [Vector2(0.1, 1.577), Vector2(0.17, 1.568), Vector2(0.235, 1.556), Vector2(0.29, 1.548),
	Vector2(0.335, 1.512), Vector2(0.365, 1.455), Vector2(0.383, 1.36), Vector2(0.396, 1.24), Vector2(0.408, 1.1)]
const MANTLE_FRONT: Array[Vector2] = [Vector2(0.098, 1.572), Vector2(0.122, 1.548), Vector2(0.148, 1.495), Vector2(0.168, 1.42),
	Vector2(0.183, 1.33), Vector2(0.196, 1.22), Vector2(0.206, 1.1), Vector2(0.214, 0.98), Vector2(0.22, 0.87)]
const MANTLE_BACK: Array[Vector2] = [Vector2(0.118, 1.577), Vector2(0.155, 1.56), Vector2(0.183, 1.515), Vector2(0.203, 1.44),
	Vector2(0.218, 1.35), Vector2(0.23, 1.25), Vector2(0.24, 1.13), Vector2(0.248, 1.0), Vector2(0.254, 0.9)]
const MANTLE_LEN := 0.06  # the seam starts higher than on B, so every column is longer
const KNOT := Vector3(0.0, 1.5, 0.118)


static func build(facing: Node3D) -> WandererModel.Rig:
	return A.build(facing, _capes)


## B's capes, fitted to A's body (variant E wears the same shapes).
static func fit() -> WandererModelB.CapeFit:
	var f := WandererModelB.CapeFit.new()
	f.mantle_side = MANTLE_SIDE
	f.mantle_front = MANTLE_FRONT
	f.mantle_back = MANTLE_BACK
	f.mantle_len = MANTLE_LEN
	f.knot = KNOT
	return f


## How much a long-cape vertex is pushed off the legs (as A's long cape).
static func cape_weight(p: Vector3) -> Color:
	return Color(0.0, 0.0, A._ramp(0.95, 0.72, p.y), 1.0)


## How much a shoulder-cape vertex turns with each shoulder (as A's mantle): nothing at
## the neck, most over the upper arm.
static func mantle_weight(p: Vector3) -> Color:
	var w := A._ramp(0.16, 0.33, absf(p.x)) * A._ramp(1.56, 1.38, p.y) * 0.75
	return Color(w if p.x > 0.0 else 0.0, w if p.x < 0.0 else 0.0, 0.0, 1.0)


static func _capes(tw: Node3D, stand: Vector3) -> A.Capes:
	var f := fit()
	var capes := WandererModelB.cape_meshes(f)
	var out := A.Capes.new()
	out.cape_mat = _cloth_mat(capes.map)
	out.cape_mesh = A._add(tw, _weighted(capes.cape, cape_weight), out.cape_mat, stand)
	var mantle_mat := _cloth_mat(capes.map)
	A._add(tw, _weighted(capes.mantle, mantle_weight), mantle_mat, stand)
	out.shoulder_mats = [mantle_mat]
	var cord := Mats.mesh(WandererModelB.neck_cord(f), Mats.lambert(Mats.LIT_ACTOR, 0xffffff, WandererTexB.neck_cord()), true)
	cord.position = stand
	tw.add_child(cord)
	return out


static func _weighted(g: Geo.Data, weight: Callable) -> A.Part:
	var part := A.Part.new()
	part.data = g
	for p in g.pos:
		var c: Color = weight.call(p)
		part.weight.append(c)
	return part


static func _cloth_mat(map: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CLOTH_SHADER
	m.set_shader_parameter("use_map", true)
	m.set_shader_parameter("map", map)
	m.set_shader_parameter("backside", 1.0)  # B's cloth looks the same from inside
	return m
