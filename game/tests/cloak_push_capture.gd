extends SceneTree
## Cloak push capture (dev tool): runs him toward a close camera and, at a few moments, pictures him with the cloak's
## limb push off and on (WandererCape.add_limb_push, LIMB_PUSH in lit.gdshaderinc), the same frozen pose each time.
##   godot --path game -s res://tests/cloak_push_capture.gd   (writes art/cloak-push/runK_off.png, runK_on.png)

func _initialize() -> void:
	_run.call_deferred()


func _cloak_mats(main: Main) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for n in main._wizard.find_children("cloak*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(s) as ShaderMaterial
			if m != null:
				out.append(m)
	return out


func _shot(path: String) -> void:
	for _i in 3:
		await process_frame
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(path)


func _run() -> void:
	Move.dry_run = true
	root.size = Vector2i(900, 900)
	StageSelect.kind = StageSelect.Kind.SQUARE_PRISON
	StageSelect.chosen = true
	change_scene_to_file("res://main.tscn")
	for _i in 5:
		await process_frame
	var main := current_scene as Main
	main.ignore_focus_loss = true
	for n in get_nodes_in_group(&"enemies"):
		(n as Node).queue_free()
	var mats := _cloak_mats(main)
	main._wizard.position = Vector3(0, 0, 4)
	await create_timer(0.5).timeout
	var cam := Camera3D.new()
	main._camera.get_parent().add_child(cam)   # (the game draws through its own viewport: a camera beside its own)
	Input.action_press(&"move_up")
	for k in 3:
		await create_timer(0.55 + k * 0.13).timeout
		paused = true
		var w := main._wizard
		var face := Vector3(sin(w.yaw), 0.0, cos(w.yaw))
		cam.fov = 28.0
		cam.look_at_from_position(w.global_position + face * 4.2 + Vector3.UP * 1.5, w.global_position + Vector3.UP * 1.05)
		cam.make_current()
		var keep: Array[int] = []
		for m in mats:
			keep.append(m.get_shader_parameter("limb_count"))
			m.set_shader_parameter("limb_count", 0)
		await _shot("res://../art/cloak-push/run%d_off.png" % k)
		for i in mats.size():
			mats[i].set_shader_parameter("limb_count", keep[i])
		await _shot("res://../art/cloak-push/run%d_on.png" % k)
		main._camera.make_current()
		paused = false
	Input.action_release(&"move_up")
	quit()
