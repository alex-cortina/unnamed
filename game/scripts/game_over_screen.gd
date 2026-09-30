class_name GameOverScreen
extends CanvasLayer
## Remains interactive while the defeated game world is paused.

signal restart_requested

var room_number := 1
var _restart: Button
var _requested := false


func _ready() -> void:
	name = "GameOverScreen"
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.035, 0.045, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 24)
	center.add_child(stack)
	var font := FontVariation.new()
	font.base_font = load("res://assets/fonts/Figtree.ttf") as Font
	font.variation_opentype = {"wght": 400.0}
	var theme := Theme.new()
	theme.default_font = font
	stack.theme = theme
	var title := Label.new()
	title.text = "GAME OVER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color("e4d3b3"))
	stack.add_child(title)
	var detail := Label.new()
	detail.text = "You reached room %d of 7" % room_number
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_font_size_override("font_size", 18)
	detail.add_theme_color_override("font_color", Color("a9a296"))
	stack.add_child(detail)
	_restart = Button.new()
	_restart.name = "Restart"
	_restart.text = "RESTART"
	_restart.custom_minimum_size = Vector2(260, 56)
	_restart.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_restart.add_theme_font_size_override("font_size", 22)
	_restart.add_theme_color_override("font_color", Color("d2c1a3"))
	_restart.add_theme_color_override("font_hover_color", Color("fff0cf"))
	_restart.add_theme_color_override("font_focus_color", Color("fff0cf"))
	_restart.add_theme_color_override("font_pressed_color", Color.WHITE)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_restart.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_restart.pressed.connect(_request_restart)
	stack.add_child(_restart)


func _request_restart() -> void:
	if _requested:
		return
	_requested = true
	_restart.disabled = true
	restart_requested.emit()


func allow_retry() -> void:
	_requested = false
	_restart.disabled = false
