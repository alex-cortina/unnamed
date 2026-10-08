extends SceneTree
## Temp look (the new Shackled model, 2026-10-08): him next to the player, from the game camera and close up from the
## front and the side, standing in the walk, the punch's hold and impact, and the hit.
##   godot --path game --resolution 1920x1080 -s res://tests/tmp_shackled_look.gd -- --out=DIR

var out := ""
var main: Main


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	_run.call_deferred()


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _shot(tag: String) -> void:
	await _frames(3)
	root.get_texture().get_image().save_png(out + "/" + tag + ".png")


func _run() -> void:
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	change_scene_to_file("res://main.tscn")
	await _frames(8)
	main = current_scene as Main
	main.ignore_focus_loss = true
	main.demo_input_only = true
	var w := main._wizard
	w.health = 100000.0
	var cf := -main._camera.global_transform.basis.z
	var fwd := Vector3(cf.x, 0.0, cf.z).normalized()
	var s := Shackled.new()
	s.target = w
	main._world.add_child(s)
	s.position = w.position + fwd * 2.2
	s.rotation.y = atan2(-fwd.x, -fwd.z)
	s._chain_ready = 99.0
	await _frames(4)
	s.begin_posing()
	var anim: AnimationPlayer = s._anim
	var close := Camera3D.new()
	close.projection = Camera3D.PROJECTION_ORTHOGONAL
	close.size = 3.0
	main._world.add_child(close)
	var middle := s.global_position + Vector3.UP * 1.25
	var tags: PackedStringArray = ["walk", "hold", "impact", "hit"]
	var views: PackedStringArray = ["front", "side", "back"]
	for tag in tags:
		match tag:
			"walk":
				anim.play("walk", 0.0, 1.0)
				anim.seek(0.35, true)
			"hold":
				s.show_hold()
			"impact":
				s.show_punch_at(s._swing_at() + (Shackled.PUNCH_IMPACT - Shackled.PUNCH_SWING))
			"hit":
				anim.play("hit", 0.0, 1.0)
				anim.seek(Shackled.HIT_IMPACT, true)
		anim.pause()
		main._camera.make_current()
		await _shot(tag + "_game")
		for i in views.size():
			var dir := s.global_transform.basis.z.rotated(Vector3.UP, deg_to_rad(90.0 * i))
			close.look_at_from_position(middle + dir * 6.0, middle, Vector3.UP)
			close.make_current()
			await _shot(tag + "_" + views[i])
	# his chest, close up, the player out of the way
	w.position += fwd * -6.0
	anim.play("walk", 0.0, 1.0)
	anim.seek(0.35, true)
	anim.pause()
	close.size = 1.3
	var chest := s.global_position + Vector3.UP * 1.75
	for i in 2:
		var d := s.global_transform.basis.z.rotated(Vector3.UP, deg_to_rad(180.0 * i)) + Vector3.UP * 0.35
		close.look_at_from_position(chest + d.normalized() * 6.0, chest, Vector3.UP)
		close.make_current()
		await _shot("chest_%d" % i)
	# the fist, close up, in the hold
	s.show_hold()
	anim.pause()
	close.size = 0.5
	var fist: Vector3 = s._bone_point("RightHand")
	var hand_i := s._skeleton.find_bone("mixamorig_RightHand")
	if hand_i < 0:
		hand_i = s._skeleton.find_bone("mixamorig:RightHand")
	var fist_mid := s._skeleton.global_transform * s._skeleton.get_bone_global_pose(hand_i) * Vector3(0, 0.08, 0)
	for k in 6:
		var d := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(60.0 * k))
		close.look_at_from_position(fist_mid + d * 3.0, fist_mid, Vector3.UP)
		close.make_current()
		await _shot("fist_%d" % k)
	print("FIST at ", fist)
	print("SHOTS in ", out)
	quit()
