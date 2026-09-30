extends SceneTree
# A guide for a backdrop piece: the game's own view (16:9, the game camera, the player at AT), with everything outside
# the yard (the backdrop, the trees, the outside ground) taken away and the empty space flat magenta. No haze, no grade.
# AT: "x,z" in world metres. OUT: where.
var main: Node
var frame := 0


func _initialize() -> void:
	InspectCamera.stage_kind = InspectCamera.StageKind.PRISON
	InspectCamera.stage_chosen = true
	InspectCamera.blockout = true
	Blockout.guide = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)


func _process(_delta: float) -> bool:
	frame += 1
	var got: Variant = main.get("_wizard")
	if not got is Wizard:
		return frame > 400
	var wiz: Wizard = got
	var at := OS.get_environment("AT").split(",")
	wiz.position = Vector3(float(at[0]), 0, float(at[1]))
	RenderingServer.global_shader_parameter_set(&"grade_amount", 0.0)
	RenderingServer.global_shader_parameter_set(&"fog_density", 0.0)
	RenderingServer.global_shader_parameter_set(&"fog_srgb", Vector3(1, 0, 1))
	RenderingServer.global_shader_parameter_set(&"sky_srgb", Vector3(1, 0, 1))
	wiz.visible = false
	for e in get_root().find_children("*", "WorldEnvironment", true, false):
		var env := (e as WorldEnvironment).environment
		env.glow_enabled = false
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.sdfgi_enabled = false
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	for c in get_root().find_children("*", "Camera3D", true, false):
		var ce := (c as Camera3D).environment
		if ce != null:
			ce.glow_enabled = false
	for n in get_root().find_children("*", "Blockout", true, false):
		for c in n.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = false
		if frame == 5:   # (our pieces as flat grey shapes: the walls dark, the ground light)
			var wall := StandardMaterial3D.new()
			wall.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			wall.albedo_color = Color(0.22, 0.22, 0.22)
			var ground := wall.duplicate() as StandardMaterial3D
			ground.albedo_color = Color(0.55, 0.55, 0.55)
			for m in n.find_children("*", "MeshInstance3D", true, false):
				var mi := m as MeshInstance3D
				mi.material_override = ground if mi.get_aabb().size.y * mi.global_transform.basis.get_scale().y < 0.15 else wall
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	if frame == 10:
		RenderingServer.frame_pre_draw.connect(_fix_cam)
	if frame == 199:
		var gc := get_root().find_children("*", "Camera3D", true, false)[0] as Camera3D
		print("GUIDE ", gc.global_transform, " size ", gc.size, " vp ", gc.get_viewport().get_visible_rect().size)
	if frame == 200:
		get_root().get_texture().get_image().save_png(OS.get_environment("OUT"))
		return true
	return false


## The game's camera, held fixed and wider (every scroll spot, and wide windows, in one picture), just before drawing.
func _fix_cam() -> void:
	var gc := get_root().find_children("*", "Camera3D", true, false)[0] as Camera3D
	gc.size = float(OS.get_environment("SIZE"))
	var b := Blockout.GUIDE_CAM.basis
	gc.global_transform = Transform3D(b, Vector3(9.449, 12.91323, 9.449) + b.x * float(OS.get_environment("CX")) + b.y * float(OS.get_environment("CY")))
	RenderingServer.camera_set_transform(gc.get_camera_rid(), gc.global_transform)
