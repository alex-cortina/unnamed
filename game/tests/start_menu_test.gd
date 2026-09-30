extends SceneTree
## godot --path game --script res://tests/start_menu_test.gd -- --capture-dir=<folder>
## Runs the actual menu, its mouse controls, and the transition to the opening cell.

var _failures := 0
var _checks := 0
var _scene_changes := 0


func _initialize() -> void:
	scene_changed.connect(_on_scene_changed)
	_run.call_deferred()


func _on_scene_changed() -> void:
	_scene_changes += 1


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(message)


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _capture(suffix: String) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			await process_frame
			RenderingServer.force_draw()
			var path := arg.trim_prefix("--capture-dir=") + "/" + suffix + ".png"
			_check(root.get_texture().get_image().save_png(path) == OK, "Menu capture failed: " + suffix)


func _mouse(position: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.device = DemoDriver.DEVICE
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.global_position = position
	event.pressed = down
	Input.parse_input_event(event)


func _check_layout(menu: SpellswornStartMenu, title: Control, label: String) -> void:
	var viewport_rect := root.get_visible_rect().grow(1.0)
	var controls: Array[Control] = [menu._start_button, menu._quit_button]
	if title != null:
		controls.append(title)
	for control in controls:
		var rect := control.get_global_rect()
		_check(rect.size.x > 0.0 and rect.size.y > 0.0, "%s: empty control %s" % [label, control.name])
		_check(viewport_rect.encloses(rect), "%s: control outside viewport: %s" % [label, control.name])
	_check(not menu._start_button.get_global_rect().intersects(menu._quit_button.get_global_rect()), label + ": Start and Quit overlap")
	if title != null:
		_check(title.get_global_rect().position.y < viewport_rect.size.y * 0.25, label + ": title is not at the top")
		_check(not title.get_global_rect().intersects(menu._start_button.get_global_rect()), label + ": title overlaps Start")


func _run() -> void:
	var main_scene_path := str(ProjectSettings.get_setting("application/run/main_scene"))
	_check(main_scene_path == "res://start_menu.tscn", "Project does not launch the start menu")
	_check(change_scene_to_file("res://start_menu.tscn") == OK, "Menu scene failed to load")
	await _frames(10)
	var menu := current_scene as SpellswornStartMenu
	_check(menu != null, "Launch did not produce SpellswornStartMenu")
	if menu == null:
		quit(1)
		return
	await create_timer(1.25).timeout
	var title := menu.find_child("TitleArtwork", true, false) as Control
	var background := menu.find_child("BackgroundArtwork", true, false) as TextureRect
	_check(title is SpellswornWordmark, "Spellsworn title wordmark is missing")
	_check(background != null and background.texture != null, "Forest prison background art is missing")
	_check(not menu._starting and not menu._start_button.disabled, "Menu cannot begin a run")
	_check(not menu._quit_button.disabled, "Quit button is disabled before starting")
	_check(not paused, "Menu unexpectedly paused the SceneTree")
	var menu_music := menu._music
	_check(menu_music != null and menu_music.stream is AudioStreamOggVorbis, "Menu music is not an imported Ogg stream")
	if menu_music == null:
		quit(1)
		return
	var stream := menu_music.stream as AudioStreamOggVorbis
	_check(stream != null and stream.loop, "Menu music does not loop")
	_check(menu_music.playing, "Title music did not start")
	var playback_before := menu_music.get_playback_position()
	await create_timer(0.20).timeout
	_check(menu_music.get_playback_position() > playback_before, "Music playback did not advance")
	if stream != null:
		menu_music.seek(stream.get_length() - 0.12)
		await create_timer(0.35).timeout
		_check(menu_music.playing and menu_music.get_playback_position() < 1.0, "Title music did not loop after its end")
		menu_music.seek(0.0)
	var unmuted_db := menu_music.volume_db
	root.size = Vector2i(1280, 720)
	await _frames(5)
	_check_layout(menu, title, "1280x720")
	await _capture("start-menu-1280")
	root.size = Vector2i(800, 600)
	await _frames(5)
	_check_layout(menu, title, "800x600")
	await _capture("start-menu-800")
	root.size = Vector2i(1920, 1080)
	await _frames(5)
	_check_layout(menu, title, "1920x1080")
	root.size = Vector2i(1280, 720)
	await _frames(5)
	print("START_MENU_TEST: title, music and responsive layout checked")
	# Exercise the actual button: mouse down must not start the run.
	var start_center := menu._start_button.get_global_rect().get_center()
	_mouse(start_center, true)
	await _frames(2)
	_check(not menu._starting and current_scene == menu, "Mouse press started before release")
	var changes_before := _scene_changes
	InspectCamera.active = true
	_mouse(start_center, false)
	await _frames(2)
	_check(menu._starting, "Mouse release did not start the game")
	for _i in 8:
		menu._start_button.pressed.emit()
	# Real repeated clicks during the fade must not queue more scene transitions.
	_mouse(start_center, true)
	_mouse(start_center, false)
	await create_timer(0.20).timeout
	_check(is_instance_valid(menu) and menu._starting, "Menu did not remain visible during its transition")
	_check(is_instance_valid(menu_music) and menu_music.volume_db < unmuted_db - 5.0, "Menu music did not fade while starting")
	await create_timer(1.05).timeout
	await _frames(12)
	var game := current_scene as Main
	_check(game != null, "Start did not enter the game")
	if game != null:
		game.ignore_focus_loss = true
		game.demo_input_only = true
		_check(game._stage is LowPolyPrison and not (game._stage as LowPolyPrison).gate_hall, "Start entered the wrong level")
		_check(InspectCamera.stage_chosen and InspectCamera.stage_kind == InspectCamera.StageKind.SQUARE_PRISON, "Start did not select Level 1's prison cell")
		_check(game._wizard.position.distance_to(Vector3(2.25, 0, 10.75)) < 0.1, "Start did not spawn in the exterior cell")
		_check(game._earth_pickup != null and not game._caster.rock_unlocked, "Level 1 did not start with its spell reward")
		_check(not InspectCamera.active, "Start left the inspection camera active")
	_check(_scene_changes == changes_before + 1, "Repeated Start caused multiple scene transitions")
	_check(not is_instance_valid(menu), "Start menu remains alive in gameplay")
	_check(not is_instance_valid(menu_music), "Menu music player remains alive in gameplay")
	_check(not paused, "Start left gameplay paused")
	print("START_MENU: %s (%d checks; title, music loop/fade, sizes, mouse release, repeated Start, opening cell, audio cleanup)" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(0 if _failures == 0 else 1)
