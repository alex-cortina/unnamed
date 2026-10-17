extends SceneTree
## The animation editor (PoseTool's timeline, Move, MovePlayer): the move playing as P is pressed opens on the
## timeline at that moment; a change keys itself and is saved at once; the game plays the move with it from then on;
## the playhead, keys, play, undo and clearing; a Bloomrot's move by clicking it.

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(message)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _key(tool: PoseTool, code: Key, ctrl := false, shift := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	e.ctrl_pressed = ctrl
	e.shift_pressed = shift
	tool._input(e)


func _deg(a: Quaternion, b: Quaternion) -> float:
	return rad_to_deg(a.angle_to(b))


func _throw(main: Main) -> void:
	var ev := InputEventAction.new()
	ev.action = &"charge"
	ev.pressed = true
	ev.device = DemoDriver.DEVICE
	main._unhandled_input(ev)
	var up := InputEventAction.new()
	up.action = &"charge"
	up.pressed = false
	up.device = DemoDriver.DEVICE
	main._unhandled_input(up)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	StageSelect.kind = StageSelect.Kind.SQUARE_PRISON
	StageSelect.chosen = true
	_check(change_scene_to_file("res://main.tscn") == OK, "Scene failed")
	await _frames(5)
	var main := current_scene as Main
	main.ignore_focus_loss = true
	main.demo_input_only = true
	for n in get_nodes_in_group(&"enemies"):
		(n as Node).queue_free()
	var path := Move.path_for("wanderer", "cast_boulder")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Move._looked.clear()
	Move._cache.clear()
	main._caster.rock_unlocked = true
	main._wizard.position = Vector3.ZERO
	main._camera.start_at(Vector3.ZERO)
	await _frames(3)
	main._mouse = main._camera.unproject_position(Vector3(0, 0, -4))
	var skin := main._wizard._skinned
	var player := MovePlayer.on(skin.rig.skeleton)
	_check(player.kind == "wanderer", "The wanderer has no move player")
	var tool := main._pose_tool

	# nothing done yet: the timeline is empty
	_check(tool.open(main._camera, main._wizard), "Tool did not open")
	_check(tool._move == null or tool._move.id == "idle", "A move before any was done")
	tool.close()

	# a whole throw, then a second: P at 0.6 s into it opens it there, the whole first run as its take
	_throw(main)
	await create_timer(2.2).timeout
	_check(player.last.has("cast_boulder"), "The throw was not recorded (last: %s)" % str(player.last.keys()))
	var full: Move.Take = player.last.get("cast_boulder", null)
	_throw(main)
	while skin._cast_t < 0.6:
		await process_frame
	_check(tool.open(main._camera, main._wizard), "Tool did not open mid-throw")
	_check(tool._move != null and tool._move.id == "cast_boulder", "The throw is not on the timeline")
	if tool._move == null:
		_finish()
		return
	_check(absf(tool._head - 0.6) < 0.06, "Playhead not at the moment of P (%.2f)" % tool._head)
	if "--capture" in OS.get_cmdline_user_args():
		await _frames(3)
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("res://../art/move-editor.png")
	_check(full != null and absf(tool._move.length - full.duration()) < 0.05,
		"Timeline is not the whole throw (%.2f)" % tool._move.length)
	var t: int = tool._move_t
	var target := tool._targets[t]
	var arm_b := PoseTool._find(target.sk, "LeftForeArm")
	var fore := PoseTool.PART_BONES.find("LeftForeArm")
	# posing at the playhead keys it and saves it
	var before := target.sk.get_bone_pose_rotation(arm_b)
	tool._selected = Vector2i(t, fore)
	tool._push_undo()
	tool._turn(Vector2i(t, fore), Quaternion(Vector3.UP, deg_to_rad(50.0)))
	var edited := target.sk.get_bone_pose_rotation(arm_b)
	_check(_deg(before, edited) > 30.0, "The forearm did not turn")
	_check(tool._move.keys.size() == 1 and FileAccess.file_exists(path), "The change was not keyed and saved")
	# away and back: the change is there; at the start, none
	tool._set_head(0.0)
	var start: Quaternion = tool._take.pose_at(0.0)["LeftForeArm"]
	_check(_deg(target.sk.get_bone_pose_rotation(arm_b), start) < 0.5, "Changed at the start")
	tool._set_head(0.6)
	_check(_deg(target.sk.get_bone_pose_rotation(arm_b), edited) < 1.0, "The change is not there at its key")
	# play loops
	_key(tool, KEY_SPACE)
	var h0 := tool._head
	await create_timer(0.2).timeout
	_check(tool._playing and absf(tool._head - h0) > 0.05, "Space did not play")
	_key(tool, KEY_SPACE)
	tool._set_head(0.6)
	tool.close()
	# the game plays the throw with the change
	await create_timer(1.8).timeout
	_throw(main)
	while skin._cast_t < 0.6:
		await process_frame
	var sk := skin.rig.skeleton
	await sk.skeleton_updated
	var base: Quaternion = player.take.pose_at(player.take_t)["LeftForeArm"]
	var change: Quaternion = tool._move.delta_at(player.take_t)["LeftForeArm"]
	var shown := sk.get_bone_pose_rotation(arm_b)
	_check(_deg(shown, base * change) < 2.0, "In the game the throw is not changed (%.1f deg off)" % _deg(shown, base * change))
	_check(_deg(shown, base) > 20.0, "In the game the change is too small (%.1f deg)" % _deg(shown, base))
	while skin.casting():
		await process_frame
	await create_timer(0.3).timeout  # (just after it: P opens the throw, not his standing)
	# Ctrl+Delete: all changes gone, the file too; Ctrl+Z brings them back
	_check(tool.open(main._camera, main._wizard) and tool._move != null and tool._move.id == "cast_boulder",
		"Reopened, the last move is not on the timeline")
	if tool._move != null:
		_key(tool, KEY_DELETE, true)
		_check(tool._move.keys.is_empty() and not FileAccess.file_exists(path), "Ctrl+Delete did not clear the move")
		_key(tool, KEY_Z, true)
		_check(tool._move.keys.size() == 1 and FileAccess.file_exists(path), "Undo did not bring the change back")
		_key(tool, KEY_DELETE, true)
	tool.close()
	await _enemy(main, tool)
	_finish()


func _finish() -> void:
	print("MOVE_EDITOR: %s (%d checks)" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(1 if _failures > 0 else 0)


## A Bloomrot: its move (it got up, or attacked) opens when one of its parts is clicked.
func _enemy(main: Main, tool: PoseTool) -> void:
	main._spawn_zombie()
	var zombie: Zombie = null
	for n in get_nodes_in_group(&"enemies"):
		if n is Zombie:
			zombie = n as Zombie
	_check(zombie != null, "No Bloomrot")
	if zombie == null:
		return
	main._wizard.health = 100000.0
	var waited := 0.0
	var zp := MovePlayer.on(zombie._skeleton)
	while zp.take_to_edit().is_empty() and waited < 8.0:
		await create_timer(0.25).timeout
		waited += 0.25
	_check(not zp.take_to_edit().is_empty(), "The Bloomrot recorded no move")
	_check(tool.open(main._camera, main._wizard), "Tool did not open")
	var t := -1
	for i in tool._targets.size():
		if tool._targets[i].node == zombie:
			t = i
	_check(t >= 0, "Bloomrot not frozen in the tool")
	if t >= 0:
		var arm := PoseTool.PART_BONES.find("RightArm")
		var line := tool._ends_of(Vector2i(t, arm))
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = tool._camera.unproject_position(line[0].lerp(line[1], 0.5))
		tool._input(click)
		click.pressed = false
		tool._input(click)
		_check(tool._move != null and tool._move.kind == "bloomrot" and tool._move_t == t,
			"Clicking the Bloomrot did not open its move (%s)" % (tool._move.id if tool._move != null else "none"))
	tool.close()
