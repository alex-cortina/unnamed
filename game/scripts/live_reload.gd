extends Node
## Live mode (dev tool; the user's call, 2026-10-16: "I need to not be restarting the game every time ... a live
## environment where I can just shotgun changes in quick"). Every EVERY s it looks at the project's code, shaders and
## moves, and takes in what changed while the game runs:
##   code (.gd): the new code takes the old one's place, the game's objects keeping their state, and the scripts that
##     use it are compiled again too (they keep a copy of its constants); with a mistake, the old code is put straight
##     back (in the same frame: the game never runs the broken one) and runs on. (A loose copy compiled on its own, the
##     first check, called wizard.gd wrong: it hands itself where a Wizard is wanted, and the copy is no Wizard.) Code
##     that runs only as a room is built, its _ready, shows after F5. Not this script itself: reloading the code that
##     is running crashed the game (measured, 2026-10-16); a note asks for a restart instead.
##   shaders (.gdshader, .gdshaderinc): compiled again, and the shaders that include a changed one.
##   moves (the animation editor's, assets/moves): read again.
## F5 builds the room again (the run goes on: the same room, his health, mana and spells), for code that runs as a room
## is built. A note on screen says what came in, or what did not; each also goes to LOG, for Claude.
## Not in an exported game (it is for working on the game).

const EVERY := 0.5  # s
const CODE_DIRS: PackedStringArray = ["res://scripts", "res://shaders"]
const MOVES_DIR := "res://assets/moves"
const LOG := "user://live_reload.log"
const NOTE_TIME := 3.0  # s a note stays

var _times: Dictionary[String, int] = {}  # file -> its modified time, as last seen
var _sums: Dictionary[String, String] = {}  # ... and, changed in the last seconds, its contents' sum (the time counts
                                             # whole seconds: two saves in one would look like one)
var _wait := 0.0
var _label: Label
var _note_left := 0.0


func _ready() -> void:
	if OS.has_feature("template"):
		queue_free()
		return
	name = "LiveReload"
	process_mode = Node.PROCESS_MODE_ALWAYS  # (also while the pose tool pauses the game: the moves come in there)
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.offset_top = 64.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.visible = false
	layer.add_child(_label)
	_scan(true)


func _process(delta: float) -> void:
	if _note_left > 0.0:
		_note_left -= delta
		if _note_left <= 0.0:
			_label.visible = false
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	_scan(false)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F5:
		var main := get_tree().current_scene as Main
		if main != null:
			get_viewport().set_input_as_handled()
			main.rebuild_room()
			_note("Room built again", Color(0.75, 0.9, 1.0))


## What changed since the last look (`first`: only note the times).
func _scan(first: bool) -> void:
	var scripts: PackedStringArray = []
	var shaders: PackedStringArray = []
	var moves := false
	var files: PackedStringArray = []
	for dir in CODE_DIRS:
		_files_in(dir, files)
	_files_in(MOVES_DIR, files)
	var now := int(Time.get_unix_time_from_system())
	for path in files:
		var t := FileAccess.get_modified_time(path)
		var was: int = _times.get(path, -1)
		_times[path] = t
		var changed := was != t
		if t >= now - 3:  # (recent: its contents tell)
			var sum := FileAccess.get_md5(path)
			changed = changed or sum != _sums.get(path, sum)
			_sums[path] = sum
		else:
			_sums.erase(path)
		if first or not changed:
			continue
		if path.ends_with(".gd"):
			scripts.append(path)
		elif path.ends_with(".gdshader") or path.ends_with(".gdshaderinc"):
			shaders.append(path)
		elif path.ends_with(".json"):
			moves = true
	for path: String in _times.keys():  # (a file gone: a move's changes taken off are read again too)
		if not path in files:
			_times.erase(path)
			_sums.erase(path)
			if path.ends_with(".json") and not first:
				moves = true
	if not scripts.is_empty():
		_reload_scripts(scripts)
	if not shaders.is_empty():
		_reload_shaders(shaders)
	if moves:
		Move.forget()
		_note("Moves reloaded", Color(0.75, 0.9, 1.0))


static func _files_in(dir_path: String, out: PackedStringArray) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for f in dir.get_files():
		if f.ends_with(".gd") or f.ends_with(".gdshader") or f.ends_with(".gdshaderinc") or f.ends_with(".json"):
			out.append(dir_path.path_join(f))
	for d in dir.get_directories():
		_files_in(dir_path.path_join(d), out)


func _reload_scripts(paths: PackedStringArray) -> void:
	var done: PackedStringArray = []
	var failed: PackedStringArray = []
	var names: PackedStringArray = []
	var mine: Script = get_script()
	var own := mine.resource_path
	for path in paths:
		if path == own:
			_note("Live mode itself changed: restart the game to use it", Color(1.0, 0.85, 0.5))
			return
		if not ResourceLoader.has_cached(path):
			continue  # (not in the game yet: it is read as it is first used)
		var text := FileAccess.get_file_as_string(path)
		var script := load(path) as GDScript
		var old := script.source_code
		script.source_code = text
		if script.reload(true) != OK:
			script.source_code = old  # (the old code back at once)
			script.reload(true)
			failed.append(path.get_file())
			continue
		done.append(path.get_file())
		var m := RegEx.create_from_string("(?m)^class_name\\s+(\\w+)").search(text)
		if m != null:
			names.append(m.get_string(1))
	# the scripts that use a changed class keep a copy of its constants: compiled again too
	if not names.is_empty():
		var users: PackedStringArray = []
		for path: String in _times:
			if not path.ends_with(".gd") or path.get_file() in done or path == own or not ResourceLoader.has_cached(path):
				continue  # (never this script: see above)
			var text := FileAccess.get_file_as_string(path)
			for n in names:
				if RegEx.create_from_string("\\b%s\\b" % n).search(text) != null:
					users.append(path)
					break
		for path in users:
			(load(path) as GDScript).reload(true)
	if not failed.is_empty():
		_note("Code error in %s: the old code still runs" % ", ".join(failed), Color(1.0, 0.55, 0.45))
	elif not done.is_empty():
		_note("Reloaded: %s" % ", ".join(done), Color(0.7, 1.0, 0.7))


func _reload_shaders(paths: PackedStringArray) -> void:
	var names: PackedStringArray = []
	for path in paths:
		if path.ends_with(".gdshaderinc"):
			if ResourceLoader.has_cached(path):
				(load(path) as ShaderInclude).code = FileAccess.get_file_as_string(path)
			names.append(path.get_file())
	for path: String in _times:  # (each shader changed, or including one that changed: compiled again)
		if not path.ends_with(".gdshader") or not ResourceLoader.has_cached(path):
			continue
		var text := FileAccess.get_file_as_string(path)
		var hit := path in paths
		for n in names:
			if text.contains(n):
				hit = true
		if hit:
			(load(path) as Shader).code = text
	var files: PackedStringArray = []
	for path in paths:
		files.append(path.get_file())
	_note("Reloaded: %s" % ", ".join(files), Color(0.7, 1.0, 0.7))


func _note(text: String, color: Color) -> void:
	_label.text = text
	_label.add_theme_color_override("font_color", color)
	_label.visible = true
	_note_left = NOTE_TIME
	var log_file := FileAccess.open(LOG, FileAccess.READ_WRITE if FileAccess.file_exists(LOG) else FileAccess.WRITE)
	if log_file != null:
		log_file.seek_end()
		log_file.store_line("%s  %s" % [Time.get_datetime_string_from_system(), text])
