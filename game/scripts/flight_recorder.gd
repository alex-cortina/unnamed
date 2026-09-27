class_name FlightRecorder
extends Node
## The "black box" (dev tool): always keeps the last KEEP seconds of play, one line per frame: the frame's time
## (real and as the game used it), the keys and buttons pressed that frame, and whatever the probes report (the
## wizard's place, speed and swing state, ...). Key F8 saves it to recordings/ next to the game folder, so a glitch
## can be read back afterwards. Add a probe (a Callable returning a String) for anything else worth watching.

const KEEP := 5.0            # s of play kept
const SAVE_KEY := KEY_F8
const MESSAGE_TIME := 2.5    # s the "saved" message shows

## Callables returning a String each, added to every frame's line.
var probes: Array[Callable] = []

var _lines: Array[String] = []
var _times: Array[float] = []  # each line's real time (s)
var _events := ""              # the keys and buttons of this frame so far
var _start_usec := 0
var _last_usec := 0
var _frame := 0
var _message: Label
var _message_t := 0.0


func _ready() -> void:
	process_priority = 1000  # after everything else this frame: it records the frame as it ended
	_start_usec = Time.get_ticks_usec()
	_last_usec = _start_usec
	var layer := CanvasLayer.new()
	layer.layer = 100
	_message = Label.new()
	_message.add_theme_font_size_override("font_size", 16)
	_message.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	_message.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_message.offset_left = 12
	_message.offset_top = 10
	_message.visible = false
	layer.add_child(_message)
	add_child(layer)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.echo:
			return
		if key.pressed and key.keycode == SAVE_KEY:
			save()
			return
		_events += " %s%s" % ["+" if key.pressed else "-", OS.get_keycode_string(key.keycode)]
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		var names := {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB"}
		var name_: String = names.get(button.button_index, "mouse%d" % button.button_index)
		_events += " %s%s" % ["+" if button.pressed else "-", name_]


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real := (now - _last_usec) / 1e6
	_last_usec = now
	var t := (now - _start_usec) / 1e6
	_frame += 1
	var line := "f%-6d t %8.3f  real %.4f  used %.4f%s |%s" % [
		_frame, t, real, minf(delta, 0.05), "  LAG" if real > 0.034 else "", _events if _events != "" else " -"]
	for probe in probes:
		line += " | %s" % [probe.call()]
	_events = ""
	_lines.append(line)
	_times.append(t)
	while not _times.is_empty() and _times[0] < t - KEEP:
		_times.pop_front()
		_lines.pop_front()
	if _message.visible:
		_message_t -= delta
		_message.visible = _message_t > 0.0


## Writes the kept seconds to recordings/rec-<date>-<time>.txt (beside the game folder) and shows where.
func save() -> void:
	var dir := ProjectSettings.globalize_path("res://").path_join("../recordings").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "-")
	var path := dir.path_join("rec-%s.txt" % stamp)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("FlightRecorder: can't write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return
	var fps_real := 0.0
	var lag := 0
	for l in _lines:
		if l.contains("  LAG"):
			lag += 1
	if _times.size() > 1:
		fps_real = (_times.size() - 1) / maxf(_times[-1] - _times[0], 1e-6)
	file.store_line("unnamed flight recording, saved %s" % Time.get_datetime_string_from_system(false, true))
	file.store_line("CPU %s, %d threads; %s; window %s; average %.1f fps over the last %.1f s; %d late frames (LAG: over 34 ms)" % [
		OS.get_processor_name(), OS.get_processor_count(), OS.get_name(), str(DisplayServer.window_get_size()),
		fps_real, (_times[-1] - _times[0]) if _times.size() > 1 else 0.0, lag])
	file.store_line("Each line: frame, real time, the frame's real length, the length the game used (at most 0.05), keys (+ down, - up), then the probes.")
	file.store_line("")
	for l in _lines:
		file.store_line(l)
	file.close()
	print("FlightRecorder: saved ", path)
	_message.text = "Recording saved: %s" % path.get_file()
	_message.visible = true
	_message_t = MESSAGE_TIME
