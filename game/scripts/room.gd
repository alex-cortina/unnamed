class_name Room
extends Stage
## The 18 x 18 stone room: floor, walls, caps, pillars, torch pilasters, torches and mist.
##
## The Hades camera (CameraRig) looks in from the south-east, so the south and east walls
## face it. The south wall is always low; with that camera the east wall is cut down to
## the same low ledge, and its torch stands on an iron pole instead of a pilaster (the
## flame and its light stay put). The old camera (key C) sees the room as it was.

const WALL_H := 4.0
const LOW_H := 0.7  # the low near walls; their caps sit on top, 0.9 high

## Which camera a piece belongs to (see set_cutaway).
enum Part { ALWAYS, OLD_CAMERA, CUTAWAY }

var _fire: ParticlePool
var _wall_mat: ShaderMaterial
var _cap_mat: ShaderMaterial
var _iron_mat: ShaderMaterial
var _wood_mat: ShaderMaterial
var _torches: Array[Torch] = []
var _mists: Array[ShaderMaterial] = []
var _mist_drift: Array[Vector2] = []
var _mist_offset: Array[Vector2] = []
var _old_nodes: Array[Node3D] = []
var _cut_nodes: Array[Node3D] = []
var _solid: Array[Rect2] = []
var _old_solid: Array[Rect2] = []
var _cut_solid: Array[Rect2] = []


class Torch:
	var flame_pos: Vector3
	var light: OmniLight3D
	var glow: MeshInstance3D
	var seed_value: float
	var emit := 0.0
	var base := 10.0


func _init(fire: ParticlePool) -> void:
	_fire = fire


func _ready() -> void:
	Stage.reset_atmosphere()
	var wall_tex := ProcTextures.stone_wall()
	_wall_mat = Mats.lambert(Mats.LIT_ROOM, 0xffffff, wall_tex)
	_cap_mat = Mats.lambert(Mats.LIT_ROOM, 0x7a7570, wall_tex)
	_iron_mat = Mats.lambert(Mats.LIT_ACTOR, 0x2c2926)
	_wood_mat = Mats.lambert(Mats.LIT_ACTOR, 0x3b2a1c)
	_build()
	set_cutaway(not CameraRig.old_camera)


func set_cutaway(on: bool) -> void:
	for n in _old_nodes:
		n.visible = not on
	for n in _cut_nodes:
		n.visible = on
	# in place: the wizard holds this same array
	obstacles.clear()
	obstacles.append_array(_solid)
	obstacles.append_array(_cut_solid if on else _old_solid)


## Files a piece (and its collision box, if it has one) under the camera it belongs to.
func _register(node: Node3D, part: Part, solid: Rect2 = Rect2()) -> void:
	var has_solid := solid.has_area()
	match part:
		Part.ALWAYS:
			if has_solid:
				_solid.append(solid)
		Part.OLD_CAMERA:
			_old_nodes.append(node)
			if has_solid:
				_old_solid.append(solid)
		Part.CUTAWAY:
			_cut_nodes.append(node)
			if has_solid:
				_cut_solid.append(solid)


# Box whose UVs follow world space, so stone blocks line up across pieces.
func _world_box(w: float, h: float, d: float, center: Vector3, tile: float) -> Geo.Data:
	var g := Geo.box(w, h, d)
	for i in g.pos.size():
		var p := g.pos[i] + center
		var n := g.nrm[i]
		if absf(n.x) > 0.5:
			g.uv[i] = Vector2(p.z / tile, p.y / tile)
		elif absf(n.y) > 0.5:
			g.uv[i] = Vector2(p.x / tile, p.z / tile)
		else:
			g.uv[i] = Vector2(p.x / tile, p.y / tile)
	return g


func _block(w: float, h: float, d: float, x: float, y: float, z: float, mat: ShaderMaterial = null, collide: bool = false, cast: bool = false, part: Part = Part.ALWAYS) -> void:
	var center := Vector3(x, y, z)
	var mi := Mats.mesh(_world_box(w, h, d, center, 2.0), mat if mat != null else _wall_mat, cast)
	mi.position = center
	add_child(mi)
	_register(mi, part, Rect2(x - w / 2.0, z - d / 2.0, w, d) if collide else Rect2())


func _build() -> void:
	var h := HALF
	var floor_mat := Mats.lambert(Mats.LIT_ROOM, 0xffffff, ProcTextures.stone_floor(), Vector2(13, 13))  # ~3 units per tile
	add_child(Mats.mesh(Geo.floor_plane(40, 40), floor_mat))

	# outer walls (the near ones are low so the camera sees in; see the class notes)
	_block(2 * h + 2, WALL_H, 1, 0, WALL_H / 2, -h - 0.5)
	_block(1, WALL_H, 2 * h, h + 0.5, WALL_H / 2, 0, null, false, false, Part.OLD_CAMERA)
	_block(1, LOW_H, 2 * h, h + 0.5, LOW_H / 2, 0, null, false, false, Part.CUTAWAY)
	_block(1, WALL_H, 2 * h, -h - 0.5, WALL_H / 2, 0)
	_block(2 * h + 2, LOW_H, 1, 0, LOW_H / 2, h + 0.5)

	# wall caps
	_block(2 * h + 2.3, 0.25, 1.3, 0, WALL_H + 0.125, -h - 0.5, _cap_mat)
	_block(1.3, 0.25, 2 * h, h + 0.5, WALL_H + 0.125, 0, _cap_mat, false, false, Part.OLD_CAMERA)
	# stops short of the south cap, whose top is at the same height
	_block(1.3, 0.2, 2 * h - 0.15, h + 0.5, LOW_H + 0.1, -0.075, _cap_mat, false, false, Part.CUTAWAY)
	_block(1.3, 0.25, 2 * h, -h - 0.5, WALL_H + 0.125, 0, _cap_mat)
	_block(2 * h + 2.3, 0.2, 1.3, 0, LOW_H + 0.1, h + 0.5, _cap_mat)

	# corner pillars
	for sx: float in [-1.0, 1.0]:
		_block(1.3, WALL_H + 0.6, 1.3, sx * (h - 0.35), (WALL_H + 0.6) / 2, -(h - 0.35), null, true, true)
		_block(1.3, 1.3, 1.3, sx * (h - 0.35), 0.65, h - 0.35, null, true, true)

	# pilasters, each carrying a torch
	for x: float in [-3.5, 3.5]:
		_block(1.0, WALL_H, 0.5, x, WALL_H / 2, -h + 0.25, null, true, true)
		_add_torch(Vector3(x, 2.3, -h + 0.5), Vector3(0, 0, 1))
	for sx: float in [-1.0, 1.0]:
		var east := sx > 0.0  # a near wall: see the class notes
		_block(0.5, WALL_H, 1.0, sx * (h - 0.25), WALL_H / 2, 0.5, null, true, true, Part.OLD_CAMERA if east else Part.ALWAYS)
		_add_torch(Vector3(sx * (h - 0.5), 2.3, 0.5), Vector3(-sx, 0, 0), east)

	# low-lying mist layers (lit, so they glow near torches)
	var mist_tex := ProcTextures.mist()
	for i in 3:
		var m := ShaderMaterial.new()
		m.shader = Mats.MIST
		m.render_priority = Mats.ORDER_MIST
		m.set_shader_parameter("albedo", Mats.srgb(0x8e8898))
		m.set_shader_parameter("opacity", 0.26 - i * 0.06)
		m.set_shader_parameter("alpha_map", mist_tex)
		m.set_shader_parameter("map_repeat", Vector2.ONE * (1.4 + i * 0.5))
		var mist := Mats.mesh(Geo.floor_plane(2 * h, 2 * h), m)
		mist.position.y = 0.22 + i * 0.4
		add_child(mist)
		_mists.append(m)
		_mist_drift.append(Vector2(0.006 + i * 0.004, 0.003 - i * 0.004))
		_mist_offset.append(Vector2.ZERO)


## A wall torch. With `standing`, the Hades camera gets it on an iron pole instead (its
## wall is cut down), with the flame in the same place.
func _add_torch(pos: Vector3, normal: Vector3, standing: bool = false) -> void:
	var g := Node3D.new()
	g.transform = Transform3D(Basis.looking_at(normal, Vector3.UP, true), pos)
	add_child(g)
	if standing:
		_register(g, Part.OLD_CAMERA)
		_add_torch_stand(g.transform * Vector3(0, 0.33, 0.37))

	var plate := Mats.mesh(Geo.box(0.2, 0.32, 0.05), _iron_mat)
	plate.position.z = 0.025
	var arm := Mats.mesh(Geo.box(0.06, 0.06, 0.32), _iron_mat)
	arm.position = Vector3(0, -0.06, 0.17)
	var stick := Mats.mesh(Geo.cylinder(0.045, 0.03, 0.5, 6), _wood_mat)
	stick.position = Vector3(0, 0.08, 0.3)
	stick.rotation.x = 0.3
	var cup := Mats.mesh(Geo.cylinder(0.1, 0.06, 0.12, 6), _iron_mat)
	cup.position = Vector3(0, 0.33, 0.37)
	cup.rotation.x = 0.3
	for part: Node3D in [plate, arm, stick, cup]:
		g.add_child(part)

	var t := Torch.new()
	t.flame_pos = g.transform * Vector3(0, 0.42, 0.4)
	t.light = Lights.omni(0xff9a52, 10.0, 10.0)
	t.light.position = t.flame_pos + normal * 0.3
	add_child(t.light)
	t.glow = Mats.glow_sprite(0xff7424, 0.55)
	t.glow.position = t.flame_pos
	add_child(t.glow)
	t.seed_value = randf() * 100.0
	_torches.append(t)


## An iron pole on a small foot, carrying the torch's cup at `cup_pos`.
func _add_torch_stand(cup_pos: Vector3) -> void:
	var stand := Node3D.new()
	stand.position = Vector3(cup_pos.x, 0.0, cup_pos.z)
	add_child(stand)
	var pole_h := cup_pos.y - 0.05
	var pole := Mats.mesh(Geo.cylinder(0.035, 0.045, pole_h, 6), _iron_mat, true)
	pole.position.y = pole_h / 2.0
	var foot := Mats.mesh(Geo.box(0.3, 0.06, 0.3), _iron_mat)
	foot.position.y = 0.03
	var cup := Mats.mesh(Geo.cylinder(0.1, 0.06, 0.12, 6), _iron_mat)
	cup.position.y = cup_pos.y
	for part: Node3D in [pole, foot, cup]:
		stand.add_child(part)
	_register(stand, Part.CUTAWAY, Rect2(cup_pos.x - 0.15, cup_pos.z - 0.15, 0.3, 0.3))


func tick(dt: float, time: float) -> void:
	for t in _torches:
		var f := U.flicker(time, t.seed_value)
		t.light.light_energy = Lights.energy(t.base * (1.0 + f * 0.16))
		t.glow.scale = Vector3.ONE * (1.3 + f * 0.12)
		t.emit += 34.0 * dt
		while t.emit >= 1.0:
			t.emit -= 1.0
			var p := t.flame_pos
			p.x += U.rand(-0.05, 0.05)
			p.z += U.rand(-0.05, 0.05)
			var v := Vector3(U.rand(-0.12, 0.12), U.rand(0.8, 1.2), U.rand(-0.12, 0.12))
			_fire.spawn(p, v, U.rand(0.35, 0.6), U.rand(0.26, 0.36), 0.06, ParticlePool.Ramp.FIRE, 0.5, 1.0, 0.8)
			if randf() < 0.04:
				v = Vector3(U.rand(-0.4, 0.4), U.rand(1.2, 2.2), U.rand(-0.4, 0.4))
				_fire.spawn(p, v, U.rand(0.8, 1.5), 0.05, 0.02, ParticlePool.Ramp.EMBER, -0.5, 0.6, 0.8)
	for i in _mists.size():
		_mist_offset[i] += _mist_drift[i] * dt
		# the sketch's offset is in Three's v-up UV space; the shader works in that space too
		_mists[i].set_shader_parameter("map_offset", _mist_offset[i])


## Called once all lights are final for the frame: the mist lights itself.
func update_lights() -> void:
	for m in _mists:
		Lights.write_to(m)
