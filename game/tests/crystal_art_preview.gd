extends SceneTree
## Native-camera visual inspection of imported pickup dimensions and material fitting.
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _capture(filename: String) -> void:
	for _i in 8: await process_frame
	RenderingServer.force_draw()
	_check(root.get_texture().get_image().save_png("res://../art/models/element-crystals/" + filename + ".png") == OK, "Capture failed")

func _run() -> void:
	root.size = Vector2i(1600, 1000)
	PrisonRun.begin()
	InspectCamera.stage_kind = InspectCamera.StageKind.SQUARE_PRISON
	InspectCamera.stage_chosen = true
	_check(change_scene_to_file("res://main.tscn") == OK, "Scene failed")
	for _i in 20: await process_frame
	var main := current_scene as Main
	main.ignore_focus_loss = true
	main.demo_input_only = true
	main.set_process(false)
	main._encounter.set_process(false)
	for enemy in get_nodes_in_group(&"enemies"): enemy.queue_free()
	await _capture("earth-in-cell")
	main._wizard.position = Vector3(3.3, 0, 2.7)
	main._camera.look_at_from_position(Vector3(8, 9, 8), Vector3(0, .7, 0), Vector3.UP)
	main._camera.set_orthogonal(9.4, CameraRig.NEAR, CameraRig.FAR)
	var gems: Array[EarthCrystal] = []
	var index := 0
	for element: StringName in EarthCrystal.ART_COLORS:
		var gem := EarthCrystal.new()
		gem.element = element
		# Lay the rows along camera screen axes.
		var across := (float(index % 5) - 2.0) * 1.45
		var depth := (floorf(float(index) / 5.0) - .5) * 2.25
		gem.position = Vector3(across + depth, 0, -across + depth) * .7071
		main._world.add_child(gem)
		gem.set_process(false)
		gems.append(gem)
		_check(is_instance_valid(gem._gem), "Missing Gem for " + element)
		_check(absf(gem._gem_height - 1.02) < .01, "Wrong scale/pivot for " + element)
		_check(gem.find_child("Pedestal*", true, false) == null, "Old base survived for " + element)
		_check(gem._satellites.size() >= 2, "Missing floating fragments for " + element)
		var mineral := gem._gem.get_node_or_null("Mineral") as MeshInstance3D
		_check(mineral != null, "Missing Meshy mineral for " + element)
		if mineral != null:
			var source := mineral.mesh.surface_get_material(0) as StandardMaterial3D
			_check(source != null and source.albedo_texture != null, "Missing Meshy texture for " + element)
		for i in gem._satellites.size():
			_check(gem._gem.get_node_or_null("Shard_" + str(i)) != null, "Missing named shard for " + element)
		for step: float in [0.016, 0.1, 1.0, 10.0]:
			gem._process(step)
			_check(absf(gem._gem.position.y - gem._gem_height) <= .036, "Hover drifted for " + element)
			for i in gem._satellites.size():
				_check(gem._satellites[i].position.distance_to(gem._satellite_positions[i]) <= .026, "Fragment drifted for " + element)
		gem._time = 0.0
		gem._process(0.0)
		index += 1
	await _capture("family-in-game")
	for gem in gems: gem.hide()
	main._wizard.position = Vector3(2, 0, 0)
	for gem in gems:
		gem.show()
		gem.position = Vector3.ZERO
		main._camera.look_at_from_position(Vector3(3, 2.4, 3), Vector3(0, .83, 0), Vector3.UP)
		main._camera.set_orthogonal(2.2, CameraRig.NEAR, CameraRig.FAR)
		await _capture(String(gem.element) + "-detail")
		gem.hide()
	print("CRYSTAL_ART: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(failures)
