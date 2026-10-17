class_name WallTest
extends Stage
## Dev tool: the wall experiment (the user's ask, 2026-10-11). Two ways of making the forest prison's walls, side by
## side, in room 1's night light, to judge from the game camera: Meshy's sculpted pieces (as room 1 has them), and
## walls built here in code at exact sizes, wearing one seamless painted stone texture (Voyager) and its bump map,
## with chunky cap stones on top. The question: does the code way look as good, with joints that always meet?
## Start it with the user arg --wall-test (StageSelect).
##   Back wall (z = -7), left: code-built, a tall wall; right: two Meshy wall sections, joined.
##   Left wall (x = -7), a code-built tall wall meeting the back one in a corner.
##   Front (z = +5): code-built low wall (left) and two Meshy low walls (right), joined.

const STONE := preload("res://assets/textures/forest-prison/wall_stone.png")
const STONE_NORMAL := preload("res://assets/textures/forest-prison/wall_stone_normal.png")
const FLOOR := preload("res://assets/textures/forest-prison/floor_checker.png")
const WALL_SECTION := preload("res://assets/props/forest-prison/wall_section.glb")
const LOW_WALL := preload("res://assets/props/forest-prison/low_wall.glb")
const LIT_ROOM_GLTF := preload("res://shaders/lit_room_gltf.gdshader")

const TILE := 2.0          # m the stone texture covers, each way (5 rows of 0.4 m)
const TALL := 3.95         # m, room 1's tall walls (to the caps' tops)
const LOW := 1.1           # m, its low walls
const THICK := 0.7         # m, its walls
const CAP := Vector3(1.0, 0.24, THICK + 0.14)  # a cap stone: long, high, deep (it overhangs both faces)

var _rng := RandomNumberGenerator.new()
var _stone: ShaderMaterial


func _ready() -> void:
	name = "WallTest"
	_rng.seed = 2026
	Stage.set_atmosphere(LowPolyPrison.NIGHT_FOG, LowPolyPrison.NIGHT_FOG_DENSITY, LowPolyPrison.NIGHT_SKY,
			LowPolyPrison.NIGHT_HEMI_SKY, LowPolyPrison.NIGHT_HEMI_GROUND, LowPolyPrison.NIGHT_HEMI)
	Stage.set_grade(LowPolyPrison.NIGHT_GRADE)
	_lights()
	_stone = ShaderMaterial.new()
	_stone.shader = LIT_ROOM_GLTF
	_stone.set_shader_parameter("use_map", true)
	_stone.set_shader_parameter("map", STONE)
	_stone.set_shader_parameter("use_normal_map", true)
	_stone.set_shader_parameter("normal_map", STONE_NORMAL)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(40, 40)
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	floor_node.material_override = Mats.lambert(Mats.LIT_ROOM, 0xffffff, FLOOR, Vector2.ONE * 10.0)
	add_child(floor_node)
	# code-built: the back wall's left half, the left wall (meeting it in the corner), the front low wall
	_code_wall(Vector3(-7.35, 0, -7.0), Vector3(0.0, 0, -7.0), TALL)
	_code_wall(Vector3(-7.0, 0, -7.35), Vector3(-7.0, 0, 2.0), TALL)
	_code_wall(Vector3(-7.35, 0, 5.0), Vector3(0.0, 0, 5.0), LOW)
	# Meshy: as room 1 places them (CellBlockBlockout), lined up by their stone, two of each
	for k in 2:
		_meshy(WALL_SECTION, Vector3(0.2 + 5.83 * (float(k) + 0.5), 0.003 * float(k), -7.0 + THICK * 0.5 - 0.06),
				Vector3(1.0, TALL / 3.4, 1.0))
		_meshy(LOW_WALL, Vector3(0.2 + 3.58 * (float(k) + 0.5), 0.003 * float(k), 5.0 + THICK * 0.5 - 0.06), Vector3.ONE)


## A wall from `a` to `b` (its middle line, on the floor), `height` tall to its caps' tops, THICK thick: its stone a
## box wearing the stone texture by the metre (so it never stretches and its rows run on round corners), and a row
## of chunky cap stones along its top, each a little different.
func _code_wall(a: Vector3, b: Vector3, height: float) -> void:
	var along := (b - a)
	var length := along.length()
	var dir := along / length
	var body_height := height - CAP.y
	var frame := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
	_add_box(Transform3D(frame, a.lerp(b, 0.5) + Vector3.UP * body_height * 0.5), Vector3(length, body_height, THICK),
			a.distance_to(Vector3.ZERO))
	var count := maxi(1, roundi(length / CAP.x))
	var each := length / float(count)
	for i in count:
		var size := Vector3(each - 0.03, CAP.y * _rng.randf_range(0.9, 1.1), CAP.z * _rng.randf_range(0.96, 1.04))
		var turn := Basis(Vector3.UP, _rng.randf_range(-0.03, 0.03)) * Basis(dir, _rng.randf_range(-0.02, 0.02))
		var at := a + dir * (each * (float(i) + 0.5)) + Vector3.UP * (body_height + size.y * 0.5 + _rng.randf_range(-0.01, 0.015))
		_add_box(Transform3D(turn * frame, at), size, float(i) * 1.37)


## A box (its local x along, y up, z across), every face mapped by the metre (TILE), `offset` sliding the texture
## along so neighbours do not repeat.
func _add_box(t: Transform3D, size: Vector3, offset: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	# each face: its normal, its two in-face axes (u along, v down) and their half sizes
	var faces: Array = [
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, -1, 0), h.x, h.y, h.z],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, -1, 0), h.x, h.y, h.z],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0), h.z, h.y, h.x],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0), h.z, h.y, h.x],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), h.x, h.z, h.y],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), h.x, h.z, h.y],
	]
	for f: Array in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var hu: float = f[3]
		var hv: float = f[4]
		var hn: float = f[5]
		var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
		for c in corners:
			var p := n * hn + u * (c.x * hu) + v * (c.y * hv)
			st.set_normal(t.basis * n)
			st.set_uv(Vector2((c.x * hu + hu + offset) / TILE, (c.y * hv + hv) / TILE))
			st.add_vertex(t * p)
	st.generate_tangents()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = _stone
	add_child(node)


func _meshy(scene: PackedScene, at: Vector3, scale_by: Vector3) -> void:
	var node := scene.instantiate() as Node3D
	node.position = at
	node.scale = scale_by
	add_child(node)
	_lit_like_the_room(node)


## As CellBlockBlockout._lit_like_the_room: Meshy's materials, lit as the room's.
func _lit_like_the_room(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for surface in mi.mesh.get_surface_count():
			var source := mi.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var lit := ShaderMaterial.new()
			lit.shader = LIT_ROOM_GLTF
			lit.set_shader_parameter("albedo", source.albedo_color)
			if source.albedo_texture != null:
				lit.set_shader_parameter("use_map", true)
				lit.set_shader_parameter("map", source.albedo_texture)
			if source.normal_enabled and source.normal_texture != null:
				lit.set_shader_parameter("use_normal_map", true)
				lit.set_shader_parameter("normal_map", source.normal_texture)
			mi.set_surface_override_material(surface, lit)
	for child in node.get_children():
		_lit_like_the_room(child)


## Room 1's night (LowPolyPrison's NIGHT_*): the moon, the rim, and two torches on the back wall.
func _lights() -> void:
	var moon := DirectionalLight3D.new()
	moon.light_color = Mats.srgb(LowPolyPrison.NIGHT_MOON)
	moon.light_energy = Lights.energy(LowPolyPrison.NIGHT_MOON_ENERGY)
	moon.light_specular = 0.0
	moon.basis = Basis.looking_at(Vector3(8, -11, 5).normalized(), Vector3.UP)
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 45.0
	moon.shadow_bias = 0.02
	moon.shadow_normal_bias = 0.1
	add_child(moon)
	var rim := DirectionalLight3D.new()
	rim.light_color = Mats.srgb(LowPolyPrison.NIGHT_RIM)
	rim.light_energy = Lights.energy(LowPolyPrison.NIGHT_RIM_ENERGY)
	rim.basis = Basis.looking_at(Vector3(-6, -6, 8).normalized(), Vector3.UP)
	add_child(rim)
	for x: float in [-3.5, 3.0]:
		var torch := Lights.omni(LowPolyPrison.NIGHT_TORCH, LowPolyPrison.NIGHT_TORCH_ENERGY, LowPolyPrison.NIGHT_TORCH_RANGE)
		torch.position = Vector3(x, 2.6, -6.2)
		add_child(torch)
