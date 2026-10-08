extends SceneTree
## Temp check (the pose tool freezes the Shackled in the frame he is in, key P): at moments in his walk, punch and hit,
## P freezes him there (his bones unchanged), a drag poses a part (a sketch), Ctrl+S saves it for Claude, R and Ctrl+Z
## undo it, and P puts him back as frozen and lets him go on. His punch's saved pose file is not touched.
##   godot --path game --fixed-fps 60 --resolution 1920x1080 -s res://tests/tmp_pose_freeze.gd -- --out=DIR

var out := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	_run.call_deferred()


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _key(code: Key, ctrl := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.ctrl_pressed = ctrl
	e.pressed = true
	Input.parse_input_event(e)
	var up := InputEventKey.new()
	up.keycode = code
	up.ctrl_pressed = ctrl
	up.pressed = false
	Input.parse_input_event(up)


func _button(at: Vector2, down: bool, shift := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	e.shift_pressed = shift
	Input.parse_input_event(e)


func _move(at: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	e.relative = rel
	Input.parse_input_event(e)


func _shot(tag: String) -> void:
	if out != "":
		root.get_texture().get_image().save_png(out + "/" + tag + ".png")


func _pose_of(sk: Skeleton3D) -> Array[Quaternion]:
	var q: Array[Quaternion] = []
	for b in sk.get_bone_count():
		q.append(sk.get_bone_pose_rotation(b))
	return q


func _diff(a: Array[Quaternion], b: Array[Quaternion]) -> float:
	var most := 0.0
	for i in mini(a.size(), b.size()):
		most = maxf(most, rad_to_deg(a[i].angle_to(b[i])))
	return most


func _run() -> void:
	var pose_file_before := FileAccess.get_file_as_string(Shackled.POSE_FILE)
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	change_scene_to_file("res://main.tscn")
	await _frames(6)
	var main := current_scene as Main
	main.ignore_focus_loss = true
	var w := main._wizard
	w.health = 100000.0
	var cf := -main._camera.global_transform.basis.z
	var fwd := Vector3(cf.x, 0.0, cf.z).normalized()
	var tool := main._pose_tool
	var names: PackedStringArray = ["walk", "punch hold", "punch swing", "walk again"]
	var dists: PackedFloat32Array = [4.0, 1.2, 1.2, 3.0]
	var waits: PackedInt32Array = [20, 30, 52, 7]
	for ci in names.size():
		var name := names[ci]
		for n in main._world.get_children():
			if n is Shackled:
				n.queue_free()
		await _frames(2)
		w.position = Vector3.ZERO
		var s := Shackled.new()
		s.target = w
		main._world.add_child(s)
		s.position = w.position + fwd * dists[ci]
		s.rotation.y = atan2(-fwd.x, -fwd.z)
		s._chain_ready = 99.0
		await _frames(waits[ci])
		var sk := s.skeleton()
		var before := _pose_of(sk)
		var state_before := s._state
		var t_before := s._anim.current_animation_position
		_key(KEY_P)
		await _frames(3)
		var after_open := _pose_of(sk)
		var t_open := s._anim.current_animation_position
		await _frames(30)   # (frozen: nothing moves)
		var still := _diff(after_open, _pose_of(sk))
		print("RESULT %-12s open: active %s, paused %s, frozen '%s', moved on opening %.2f deg, in 30 frames %.2f deg, clip time %.3f -> %.3f" % [
			name, tool.active, paused, tool._clip, _diff(before, after_open), still, t_before, t_open])
		_shot(name.replace(" ", "_") + "_1_frozen")
		_key(KEY_H)
		await _frames(2)
		_shot(name.replace(" ", "_") + "_1b_hidden")
		var hidden := not tool._title.visible and not tool._help.visible and not tool._shown
		_key(KEY_H)
		await _frames(2)
		print("RESULT %-12s H: hidden %s, back %s" % [name, hidden, tool._title.visible and tool._help.visible and tool._shown])
		# drag the right forearm's far end 120 px up
		var cam := tool._camera
		var fore := tool.PART_BONES.find("RightForeArm")
		var line := tool._ends_of(fore)
		var grab := (cam.unproject_position(line[0]) + cam.unproject_position(line[1])) / 2.0
		var c := cam.unproject_position(line[1])
		_move(grab, Vector2.ZERO)
		await _frames(1)
		_button(grab, true)
		await _frames(1)
		var to := c + Vector2(40.0, -120.0)
		for k in 12:
			_move(c.lerp(to, (k + 1) / 12.0), Vector2(40.0, -120.0) / 12.0)
			await _frames(1)
		_button(to, false)
		await _frames(2)
		var hand_px := cam.unproject_position(tool._ends_of(fore)[1])
		print("RESULT %-12s drag: posed %s, hand %.0f px from the mouse, moved %.1f deg from frozen" % [name,
			tool._sketch.keys(), hand_px.distance_to(to), _diff(after_open, _pose_of(sk))])
		_shot(name.replace(" ", "_") + "_2_sketch")
		_key(KEY_S, true)
		await _frames(4)
		print("RESULT %-12s save: note '%s', png %s, cfg %s" % [name, tool._note, FileAccess.file_exists(PoseTool.SKETCH_PNG),
			FileAccess.file_exists(PoseTool.SKETCH_CFG)])
		_key(KEY_Z, true)
		await _frames(2)
		print("RESULT %-12s undo: posed %s, %.2f deg from frozen" % [name, tool._sketch.keys(), _diff(after_open, _pose_of(sk))])
		_key(KEY_P)
		await _frames(2)
		var back := _diff(after_open, _pose_of(sk))
		await _frames(20)
		print("RESULT %-12s close: active %s, paused %s, state %s -> %s, clip time %.3f then %.3f (goes on), pose right after close %.2f deg from frozen" % [
			name, tool.active, paused, state_before, s._state, t_open, s._anim.current_animation_position, back])
	print("RESULT punch pose file untouched: %s" % [FileAccess.get_file_as_string(Shackled.POSE_FILE) == pose_file_before])
	quit()
