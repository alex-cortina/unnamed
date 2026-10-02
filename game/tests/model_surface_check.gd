extends SceneTree
## Inspect one GLB in isolation from ongoing gameplay edits. Eight waist views.

var world: Node3D
var camera: Camera3D
var body: Node3D
var frame := 0
var output := ""
var model_path := "res://assets/characters/wanderer_i/wanderer_i.glb"
var clip := "idle"
var clip_time := 1.25
var pending := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.substr(6)
		elif arg.begins_with("--model="):
			model_path = arg.substr(8)
		elif arg.begins_with("--clip="):
			clip = arg.substr(7)
		elif arg.begins_with("--time="):
			clip_time = arg.substr(7).to_float()
	world = Node3D.new()
	get_root().add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.22, 0.23, 0.25)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.6
	var environment := WorldEnvironment.new()
	environment.environment = env
	world.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -25, 0)
	light.light_energy = 1.8
	world.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.7
	world.add_child(fill)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.65
	camera.near = 0.05
	world.add_child(camera)
	camera.make_current()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var result := document.append_from_file(model_path, state)
	if result != OK:
		push_error("Cannot load model: %s" % result)
		quit(1)
		return
	body = document.generate_scene(state) as Node3D
	world.add_child(body)
	var player: AnimationPlayer
	for node in body.find_children("*", "AnimationPlayer", true, false):
		player = node as AnimationPlayer
	if player != null and player.has_animation(clip):
		player.play(clip)
		player.seek(clip_time, true)
		player.pause()
		print("SURFACE_POSE ", clip, " ", clip_time)
	elif player == null:
		var minimum := INF
		for node in body.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			var box := mesh.global_transform * mesh.get_aabb()
			minimum = minf(minimum, box.position.y)
		body.position.y -= minimum
	RenderingServer.frame_post_draw.connect(_after_draw)


func _process(_delta: float) -> bool:
	frame += 1
	var view := clampi((frame - 10) / 10, 0, 7)
	var angle := -float(view) * PI / 4.0
	var target := Vector3(-0.16, 1.03, 0.0)
	camera.look_at_from_position(target + Vector3(sin(angle) * 2, 0.06, cos(angle) * 2), target)
	if frame >= 10 and frame % 10 == 0:
		pending = "%s/%s_%03d.png" % [output, clip, view * 45]
	return false


func _after_draw() -> void:
	if pending != "":
		var result := get_root().get_texture().get_image().save_png(pending)
		print("SURFACE_SHOT ", pending, " ", result)
		pending = ""
	if frame >= 80:
		quit(0)
