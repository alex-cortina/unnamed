extends SceneTree
## Debug only, not part of the game: renders wanderer variant A as a turnaround sheet
## (front, his right side, back) in even light, like the concept picture, and saves one
## PNG. Run:
##   godot --path game --script res://scripts/wanderer_a_studio.gd -- --out=C:/x.png [--view=sheet|upper|lower|feet]

const Model := preload("res://scripts/wanderer_model_a.gd")

var _frames := 0
var _out := ""


func _initialize() -> void:
	var mode := "sheet"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--view="):
			mode = arg.trim_prefix("--view=")
	root.size = Vector2i(1448, 1086)

	var container := SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(container)
	var view := SubViewport.new()
	view.use_hdr_2d = true
	view.msaa_3d = Viewport.MSAA_4X
	container.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	env.ambient_light_energy = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	view.add_child(we)

	var world := Node3D.new()
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.7
	sun.rotation = Vector3(-0.55, -0.45, 0.0)
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.7
	fill.rotation = Vector3(-0.3, PI + 0.6, 0.0)
	world.add_child(fill)
	var back := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	plane.orientation = PlaneMesh.FACE_Z
	back.mesh = plane
	back.material_override = Mats.lambert(Mats.LIT_ROOM, 0x8a8f98)
	back.position = Vector3(0, 0, -3)
	world.add_child(back)

	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var yaws: Array[float] = [0.0, -PI / 2.0, PI]
	var spacing := 1.05
	match mode:
		"sheet":
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 2.15
			cam.position = Vector3(0, 1.0, 6)
		"upper":
			yaws = [0.0]
			cam.fov = 30
			cam.look_at_from_position(Vector3(0, 1.45, 1.9), Vector3(0, 1.4, 0))
		"lower":
			yaws = [0.0]
			cam.fov = 30
			cam.look_at_from_position(Vector3(0, 0.6, 2.0), Vector3(0, 0.55, 0))
		"upback":
			yaws = [PI]
			cam.fov = 30
			cam.look_at_from_position(Vector3(0, 1.5, 2.1), Vector3(0, 1.3, 0))
		"feet":
			yaws = [0.35]
			cam.fov = 30
			cam.look_at_from_position(Vector3(0.3, 0.45, 1.3), Vector3(0, 0.12, 0))
		"side":
			yaws = [-PI / 2.0]
			cam.fov = 30
			cam.look_at_from_position(Vector3(0, 1.45, 1.9), Vector3(0, 1.4, 0))
		"pose":
			# a stride from the side, the charge hold from the front and the overhand throw
			# from behind, to check the cloth against the animated limbs
			yaws = [-PI / 2.0, 0.5, PI * 0.8]
			spacing = 1.25
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 2.15
			cam.position = Vector3(0, 1.0, 6)
		"back":
			yaws = [PI, PI * 0.75]
			spacing = 1.2
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 2.15
			cam.position = Vector3(0, 1.0, 6)
	# the resolve pass, as in main.gd
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = Mats.RESOLVE
	mat.render_priority = Mats.ORDER_RESOLVE
	var rq := MeshInstance3D.new()
	rq.mesh = quad
	rq.material_override = mat
	rq.extra_cull_margin = 16384.0
	rq.position = Vector3(0, 0, -1)
	cam.add_child(rq)

	for i in yaws.size():
		var holder := Node3D.new()
		holder.position = Vector3((i - (yaws.size() - 1) * 0.5) * spacing, 0, 0)
		world.add_child(holder)
		var facing := Node3D.new()
		facing.rotation.y = yaws[i]
		holder.add_child(facing)
		var rig: WandererModel.Rig = Model.build(facing)
		if mode == "pose":
			_pose(rig, i)
			continue
		# A-pose, as in the concept
		rig.left_shoulder.rotation.z = 0.28
		rig.right_shoulder.rotation.z = -0.28
		rig.sword.visible = false


## Poses like wizard.gd's: 0 mid-stride, 1 the charge hold, 2 the overhand throw.
func _pose(rig: WandererModel.Rig, which: int) -> void:
	match which:
		0:
			var axis := Vector3.LEFT
			for k in 2:
				var swing := 0.5 if k == 0 else -0.5
				var bend := 0.1 if k == 0 else 0.95
				var hip_b := Basis(axis, swing)
				var knee_b := Basis(Vector3.RIGHT, bend)
				rig.hips[k].basis = hip_b
				rig.knees[k].basis = knee_b
				rig.ankles[k].basis = (hip_b * knee_b).inverse()
			rig.left_shoulder.rotation = Vector3(-0.95, 0.4, 0.0)
			rig.right_shoulder.rotation = Vector3(-0.9, -0.45, 0.0)
			rig.cape_mat.set_shader_parameter("sway", Vector3(0.0, 0.04, -0.3))
			rig.tunic_mat.set_shader_parameter("sway", Vector3(0.0, 0.0, -0.08))
		1:
			rig.left_shoulder.rotation = Vector3(-1.45, 2.3, 0.0)
			rig.left_elbow.rotation.x = -1.6
			rig.right_shoulder.rotation = Vector3(-0.9, -0.45, 0.0)
		2:
			rig.left_shoulder.rotation = Vector3(-2.4, 1.0, 0.0)
			rig.left_elbow.rotation.x = -1.2
			rig.right_shoulder.rotation = Vector3(-0.9, -0.45, 0.0)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 5:
		root.get_texture().get_image().save_png(_out)
		return true
	return false
