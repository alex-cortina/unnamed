class_name BoneBurst
extends Node3D
## A zombie's death (Zombie._die): his body comes apart into its bones, each where it was in him, flying out from his
## hips (and on, the way the killing blow went), tumbling, bouncing on the ground, then lying still; after LIE s they
## sink into the ground and are gone. The bones are simple shapes (placeholder art): a skull and jaw, ribs, spine
## pieces, the pelvis, the arms' and legs' long bones (a shaft, knobbed at both ends), and lumps for the hands and
## feet, each sized from his skeleton.
##
## Use: BoneBurst.new(skeleton, bones, push), added to the zombie's parent, before he is freed.
## A body cut into parts (the Bloomrot: BoneBurst.from_body) comes apart into those parts instead: his own model.

const BONE_HEX := 0xb3a88e  # (old, dirty bone: paler than the zombie, so the bones read on the ground)
const GRAVITY := 9.8
const OUT := Vector2(1.5, 3.2)   # metres per second out from his hips, a range
const UP := Vector2(1.5, 3.5)    # metres per second up, a range
const PUSH := 2.5                # metres per second on, the way the blow went
const SPIN := Vector2(4.0, 12.0) # radians per second they tumble, a range
const BOUNCE := 0.3              # of their speed down kept, bouncing up
const FRICTION := 0.55           # of their speed along the ground kept, each bounce
const LIE := 5.0                 # seconds they lie before sinking
const SINK_TIME := 1.2           # seconds they take to sink
const BODY_SPIN := Vector2(2.0, 6.0)  # radians per second a body part tumbles (big: slower than a bone)
## The bone each body part follows most (its name after "bloomrot_part_": models/bloomrot/scripts/clips.py PARTS).
const PART_BONE: Dictionary[String, String] = {"head": "Head", "chest": "Spine2", "hips": "Hips",
	"left_upper_arm": "LeftArm", "left_forearm": "LeftForeArm", "right_upper_arm": "RightArm",
	"right_forearm": "RightForeArm", "left_thigh": "LeftUpLeg", "left_shin": "LeftLeg", "right_thigh": "RightUpLeg",
	"right_shin": "RightLeg"}


class Piece:
	var node: Node3D
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	var low := 0.05   # how far below its middle its lowest point reaches (it lands on that)
	var resting := false


var _pieces: Array[Piece] = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _mat: ShaderMaterial
static var _geometry_cache: Dictionary[String, Geo.Data] = {}
static var _mesh_cache: Dictionary[int, ArrayMesh] = {}
static var _low_cache: Dictionary[int, float] = {}
static var _warmed := false


## Prepare reusable bone geometry before combat, not on the first killing blow.
static func warmup(skeleton: Skeleton3D) -> void:
	if _warmed:
		return
	var bones: Dictionary[String, int] = {}
	for i in skeleton.get_bone_count():
		var key := String(skeleton.get_bone_name(i)).trim_prefix("mixamorig:").trim_prefix("mixamorig_")
		bones[key] = i
	var preview := BoneBurst.new(skeleton, bones, Vector3.ZERO)
	preview.free()
	_warmed = true


static func _geometry(kind: String, length := 0.0, radius := 0.0) -> Geo.Data:
	# Ignore sub-millimetre pose rounding; bone dimensions don't change with animation.
	length = snappedf(length, 0.001)
	var key := "%s:%.3f:%.3f" % [kind, length, radius]
	if not _geometry_cache.has(key):
		var g: Geo.Data
		match kind:
			"skull": g = _skull()
			"jaw": g = _jaw()
			"rib": g = _rib(radius)
			"spine": g = _vertebrae(length)
			"pelvis": g = _pelvis()
			"long": g = _long_bone(length, radius)
			_: g = _lump(Vector3(0.05, 0.03, 0.08))
		_geometry_cache[key] = g
	return _geometry_cache[key]


## `skeleton`: his; `bones`: its bones by name (Mixamo's, no prefix: "Head", "LeftArm", ...) to their index;
## `push`: the way the killing blow went (flat).
func _init(skeleton: Skeleton3D, bones: Dictionary[String, int], push: Vector3) -> void:
	name = "BoneBurst"
	_rng.randomize()
	_mat = Mats.lambert(Mats.LIT_ACTOR, BONE_HEX)
	var at := func(bone: String) -> Vector3:
		return skeleton.global_transform * skeleton.get_bone_global_pose(bones[bone]).origin if bones.has(bone) else Vector3.INF
	var hips: Vector3 = at.call("Hips")
	var head: Vector3 = at.call("Head")
	var chest: Vector3 = at.call("Spine2")
	var up := (head - hips).normalized() if head.is_finite() and hips.is_finite() else Vector3.UP
	# the skull and jaw
	if head.is_finite():
		_add(_geometry("skull"), head + up * 0.1, Basis.looking_at(-push if push.length() > 0.1 else Vector3.FORWARD, up), hips, push)
		_add(_geometry("jaw"), head + up * 0.02 + Vector3(0.0, -0.03, 0.0), Basis.looking_at(-push if push.length() > 0.1 else Vector3.FORWARD, up), hips, push)
	# the ribs round his chest, and the spine
	if chest.is_finite():
		for i in 4:
			var side := 1.0 if i % 2 == 0 else -1.0
			var y := -0.06 * floorf(i / 2.0)
			_add(_geometry("rib", 0.0, 0.13 - 0.015 * floorf(i / 2.0)), chest + up * y + Vector3(side * 0.03, 0.0, 0.0),
				Basis(Vector3.UP, side * PI / 2.0), hips, push)
	for pair: Array in [["Hips", "Spine"], ["Spine", "Spine1"], ["Spine1", "Spine2"], ["Spine2", "Neck"]]:
		var a: Vector3 = at.call(pair[0])
		var b: Vector3 = at.call(pair[1])
		if a.is_finite() and b.is_finite():
			_add(_geometry("spine", a.distance_to(b)), (a + b) / 2.0, _along(b - a), hips, push)
	# the pelvis
	if hips.is_finite():
		_add(_geometry("pelvis"), hips, Basis.looking_at(-push if push.length() > 0.1 else Vector3.FORWARD, up), hips, push)
	# the long bones: upper arms, forearms, thighs, shins
	for side: String in ["Left", "Right"]:
		for pair: Array in [["Arm", "ForeArm", 0.022], ["ForeArm", "Hand", 0.018], ["UpLeg", "Leg", 0.03], ["Leg", "Foot", 0.026]]:
			var a: Vector3 = at.call(side + pair[0])
			var b: Vector3 = at.call(side + pair[1])
			var thick: float = pair[2]
			if a.is_finite() and b.is_finite():
				_add(_geometry("long", a.distance_to(b), thick), (a + b) / 2.0, _along(b - a), hips, push)
		for end: String in ["Hand", "Foot"]:
			var p: Vector3 = at.call(side + end)
			if p.is_finite():
				_add(_geometry("end"), p, Basis(Vector3.UP, _rng.randf() * TAU), hips, push)


## The body's own parts (`meshes`, each skinned to `skeleton`; the user's ask, 2026-10-09: "Can we make the pieces
## from his model?"): each flies off as one piece, held in the pose he died in by its own copy of his skeleton, out
## from his hips and on along `push`, as the bones do.
static func from_body(skeleton: Skeleton3D, meshes: Array[MeshInstance3D], push: Vector3) -> BoneBurst:
	var no_bones: Dictionary[String, int] = {}
	var burst := BoneBurst.new(skeleton, no_bones, push)
	var hips_bone := _find(skeleton, "Hips")
	var hips := skeleton.global_transform * skeleton.get_bone_global_pose(hips_bone).origin if hips_bone >= 0 		else skeleton.global_position
	for mi in meshes:
		burst._add_part(skeleton, mi, hips, push)
	return burst


static func _find(skeleton: Skeleton3D, bone_name: String) -> int:
	for prefix: String in ["mixamorig_", "mixamorig:"]:
		var b := skeleton.find_bone(prefix + bone_name)
		if b >= 0:
			return b
	return -1


## Body part `mi` as one piece: a copy of `skeleton` holds it in the pose it is in now.
func _add_part(skeleton: Skeleton3D, mi: MeshInstance3D, hips: Vector3, push: Vector3) -> void:
	var held := Skeleton3D.new()
	for b in skeleton.get_bone_count():
		held.add_bone(skeleton.get_bone_name(b))
	for b in skeleton.get_bone_count():
		held.set_bone_parent(b, skeleton.get_bone_parent(b))
		held.set_bone_rest(b, skeleton.get_bone_rest(b))
		held.set_bone_pose_position(b, skeleton.get_bone_pose_position(b))
		held.set_bone_pose_rotation(b, skeleton.get_bone_pose_rotation(b))
		held.set_bone_pose_scale(b, skeleton.get_bone_pose_scale(b))
	# its middle, where he is now: its rest middle, moved as the bone it follows most has moved from its rest
	var part := String(mi.name).trim_prefix("bloomrot_part_")
	var follows: String = PART_BONE.get(part, "Hips")
	var b := _find(skeleton, follows)
	var box := mi.get_aabb()
	var moved := skeleton.get_bone_global_pose(b) * skeleton.get_bone_global_rest(b).affine_inverse() if b >= 0 		else Transform3D.IDENTITY
	var at := skeleton.global_transform * moved * (mi.transform * box.get_center())
	var p := Piece.new()
	p.node = Node3D.new()
	p.node.name = "Part_" + part
	p.node.position = at
	add_child(p.node)
	held.transform = p.node.transform.affine_inverse() * skeleton.global_transform
	p.node.add_child(held)
	var local := mi.transform
	mi.get_parent().remove_child(mi)
	held.add_child(mi)
	mi.transform = local
	mi.skeleton = NodePath("..")
	var out := Vector3(at.x - hips.x, 0.0, at.z - hips.z)
	out = out.normalized() if out.length() > 0.02 else U.random_unit() * Vector3(1.0, 0.0, 1.0)
	p.vel = out.normalized() * _rng.randf_range(OUT.x, OUT.y) + Vector3.UP * _rng.randf_range(UP.x, UP.y) + push * PUSH
	p.spin = U.random_unit() * _rng.randf_range(BODY_SPIN.x, BODY_SPIN.y)
	var size := box.size * skeleton.global_basis.get_scale()
	p.low = maxf(0.04, minf(size.x, minf(size.y, size.z)) * 0.35)
	_pieces.append(p)


func _process(dt: float) -> void:
	_t += dt
	if _t >= LIE + SINK_TIME:
		queue_free()
		return
	var sink := smoothstep(LIE, LIE + SINK_TIME, _t) * 0.3
	for p in _pieces:
		if not p.resting:
			p.vel.y -= GRAVITY * dt
			p.node.position += p.vel * dt
			p.node.rotate(p.spin.normalized(), p.spin.length() * dt)
			if p.node.position.y - p.low <= 0.0:
				p.node.position.y = p.low
				if absf(p.vel.y) < 1.0:
					p.resting = true  # (it lies where it fell)
				p.vel = Vector3(p.vel.x * FRICTION, -p.vel.y * BOUNCE, p.vel.z * FRICTION)
				p.spin *= 0.5
		if sink > 0.0:
			p.node.position.y = p.low - sink


## One bone piece, its middle at `at`, turned `turn`: flying out from `hips` and on along `push`.
func _add(g: Geo.Data, at: Vector3, turn: Basis, hips: Vector3, push: Vector3) -> void:
	var p := Piece.new()
	var id := g.get_instance_id()
	if not _mesh_cache.has(id):
		_mesh_cache[id] = g.to_mesh()
		var low := INF
		for v in g.pos:
			low = minf(low, v.length())
		_low_cache[id] = maxf(0.015, low)
	var bone := MeshInstance3D.new()
	bone.mesh = _mesh_cache[id]
	bone.material_override = _mat
	bone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	bone.transform = Transform3D(turn, at)
	p.node = bone
	add_child(p.node)
	var out := Vector3(at.x - hips.x, 0.0, at.z - hips.z)
	out = out.normalized() if out.length() > 0.02 else U.random_unit() * Vector3(1.0, 0.0, 1.0)
	p.vel = out.normalized() * _rng.randf_range(OUT.x, OUT.y) + Vector3.UP * _rng.randf_range(UP.x, UP.y) + push * PUSH
	p.spin = U.random_unit() * _rng.randf_range(SPIN.x, SPIN.y)
	p.low = _low_cache[id]
	_pieces.append(p)


## A basis whose y axis runs along `d`.
static func _along(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))


## A long bone `length` long: a thin shaft, a knob at one end, two side by side at the other.
static func _long_bone(length: float, r: float) -> Geo.Data:
	var g := Geo.cylinder(r * 0.8, r, length * 0.8, 6)
	g.merge(_lump(Vector3(r, r, r) * 1.8).transformed(Transform3D(Basis.IDENTITY, Vector3.UP * length * 0.42)))
	for side: float in [-1.0, 1.0]:
		g.merge(_lump(Vector3(r, r, r) * 1.4).transformed(Transform3D(Basis.IDENTITY, Vector3(side * r * 1.1, -length * 0.42, 0.0))))
	return g


## A skull: a rounded cranium, the face a little forward and lower (it looks along -z).
static func _skull() -> Geo.Data:
	var g := _lump(Vector3(0.1, 0.1, 0.12))
	g.merge(_lump(Vector3(0.075, 0.07, 0.06)).transformed(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.05, -0.07))))
	return g


static func _jaw() -> Geo.Data:
	return _lump(Vector3(0.065, 0.025, 0.05)).transformed(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.09, -0.06)))


## A rib: a thin arc `r` across, round the chest's side (in its x-z plane).
static func _rib(r: float) -> Geo.Data:
	var g := Geo.Data.new()
	var n := 6
	for k in n:
		var a0 := -PI * 0.45 + PI * 0.9 * k / n
		var a1 := -PI * 0.45 + PI * 0.9 * (k + 1) / n
		var p0 := Vector3(sin(a0), 0.0, cos(a0) - 0.5) * r
		var p1 := Vector3(sin(a1), 0.0, cos(a1) - 0.5) * r
		g.merge(Geo.cylinder(0.009, 0.009, p0.distance_to(p1) + 0.01, 4).transformed(Transform3D(_along(p1 - p0), (p0 + p1) / 2.0)))
	return g


## A piece of spine `length` long: a few chunky vertebrae stacked.
static func _vertebrae(length: float) -> Geo.Data:
	var g := Geo.Data.new()
	var n := maxi(2, roundi(length / 0.06))
	for k in n:
		var y := -length / 2.0 + length * (k + 0.5) / n
		g.merge(Geo.cylinder(0.028, 0.028, length / n * 0.7, 6).transformed(Transform3D(Basis.IDENTITY, Vector3.UP * y)))
		g.merge(_lump(Vector3(0.015, 0.012, 0.03)).transformed(Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.035))))
	return g


## The pelvis: a wide, shallow bowl, its two wings out to the sides.
static func _pelvis() -> Geo.Data:
	var g := _lump(Vector3(0.07, 0.06, 0.06))
	for side: float in [-1.0, 1.0]:
		g.merge(_lump(Vector3(0.07, 0.07, 0.035)).transformed(Transform3D(Basis(Vector3.FORWARD, side * 0.4), Vector3(side * 0.08, 0.03, 0.0))))
	return g


## A lump `size` across (half), a little faceted.
static func _lump(size: Vector3) -> Geo.Data:
	var g := Geo.icosahedron()
	for i in g.pos.size():
		g.pos[i] = g.pos[i].normalized() * size
		g.nrm[i] = (g.pos[i] / (size * size)).normalized()
	return g
