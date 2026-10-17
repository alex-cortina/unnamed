extends SceneTree
## Live mode (LiveReload): a script changed on disk comes into the running game, its objects keeping their state; a
## change with a mistake stays out and the old code runs on; two saves in one second both come in; a move's file is
## read again; F5 builds the room again with the run as it was. (It changes prison_encounter.gd on disk for a moment,
## and always puts it back.)

const PATH := "res://scripts/prison_encounter.gd"

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(message)


func _write(text: String) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _volume(encounter: PrisonEncounter) -> float:
	var script: GDScript = encounter.get_script()
	return script.get_script_constant_map()["AMBIENT_VOLUME"]


func _run() -> void:
	root.size = Vector2i(1280, 720)
	PrisonRun.begin()
	StageSelect.kind = StageSelect.Kind.SQUARE_PRISON
	StageSelect.chosen = true
	_check(change_scene_to_file("res://main.tscn") == OK, "Scene failed")
	for _i in 5:
		await process_frame
	var original := FileAccess.get_file_as_string(PATH)
	var live := root.get_node_or_null("LiveReload")
	_check(live != null, "Live mode is not running")
	var main := current_scene as Main
	main.ignore_focus_loss = true
	main.demo_input_only = true
	var encounter := main._rooms.encounter
	var remaining := encounter.remaining
	_check(remaining > 0, "No fight")
	await create_timer(1.2).timeout
	# a clean change: in, the encounter keeping its state
	_write(original.replace("const AMBIENT_VOLUME := -12.0", "const AMBIENT_VOLUME := -11.0"))
	await create_timer(1.2).timeout
	_check(is_equal_approx(_volume(encounter), -11.0), "The change did not come in (%.1f)" % _volume(encounter))
	_check(encounter.remaining == remaining and is_instance_valid(encounter), "The encounter lost its state")
	# a second save in the same second: in too
	_write(original.replace("const AMBIENT_VOLUME := -12.0", "const AMBIENT_VOLUME := -10.0"))
	await create_timer(0.7).timeout
	_check(is_equal_approx(_volume(encounter), -10.0), "A second quick save did not come in (%.1f)" % _volume(encounter))
	# a mistake: left out, the old code runs on
	_write(original.replace("const AMBIENT_VOLUME := -12.0", "const AMBIENT_VOLUME := -12.0 +"))
	await create_timer(1.2).timeout
	_check(is_equal_approx(_volume(encounter), -10.0) and encounter.has_method("can_exit"), "A mistake broke the code")
	_check(not encounter.can_exit(), "The old code does not run")
	var label: Label = live.get("_label")
	_check(label.visible and label.text.contains("Code error"), "No note about the mistake (%s)" % label.text)
	# back as it was
	_write(original)
	await create_timer(1.2).timeout
	_check(is_equal_approx(_volume(encounter), -12.0), "Putting it back did not come in")
	# a move's file: read again
	Move.changes_for("wanderer", "live_test")
	_check(Move._looked.has("wanderer/live_test"), "Move lookup not kept")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Move.DIR + "/wanderer"))
	var mf := FileAccess.open(Move.path_for("wanderer", "live_test"), FileAccess.WRITE)
	mf.store_string("{\"keys\": []}")
	mf.close()
	await create_timer(1.2).timeout
	_check(not Move._looked.has("wanderer/live_test"), "Moves were not read again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Move.path_for("wanderer", "live_test")))
	# F5: the room again, the run as it was
	main._wizard.health = 61.0
	var room := PrisonRun.room_number
	var key := InputEventKey.new()
	key.keycode = KEY_F5
	key.pressed = true
	live.call("_unhandled_input", key)
	for _i in 8:
		await process_frame
	var again := current_scene as Main
	_check(again != null and again != main, "F5 did not build the room again")
	if again != null:
		_check(PrisonRun.room_number == room and is_equal_approx(again._wizard.health, 61.0),
			"The run did not go on (room %d, health %.0f)" % [PrisonRun.room_number, again._wizard.health])
		_check(again._rooms.encounter != null and again._rooms.encounter.remaining > 0, "The rebuilt room has no fight")
	_check(FileAccess.get_file_as_string(PATH) == original, "prison_encounter.gd was not put back")
	print("LIVE_RELOAD: %s (%d checks)" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(1 if _failures > 0 else 0)
