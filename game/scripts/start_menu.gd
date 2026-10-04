class_name SpellswornStartMenu
extends Control
## The title screen is separate from gameplay, so scene reloads and L still work normally.

const BACKGROUND := preload("res://assets/ui/start-menu/forest_prison.png")
const MUSIC := preload("res://assets/audio/spellsworn_main_menu.ogg")
const MENU_FONT := preload("res://assets/fonts/Figtree.ttf")
const BUTTON_FONT_SIZE := 22
const MUSIC_VOLUME := -8.0
# Keep the owner's cropped title size and height, centred across the window.
const TITLE_SIZE := Vector2(1631.0 / 2560.0, 390.0 / 1440.0)
const TITLE_TOP := 170.0 / 1440.0
## Dev, for now (the user's call while his body is worked on): a plain launch skips the menu into the desert.
const DEV_START_IN_DESERT := true
const DEV_FLAGS: Array[String] = ["--skip-menu", "--desert", "--prison-square", "--gate-hall", "--gate-hall-blockout", "--demo", "--model-view"]

var _background: TextureRect
var _title: SpellswornWordmark
var _start_button: Button
var _quit_button: Button
var _music: AudioStreamPlayer
var _veil: ColorRect
var _starting := false

## Esc in the game asks for the menu itself: the dev skips below do not apply then (static: it survives the scene change).
static var asked_for := false


func _ready() -> void:
	if DEV_START_IN_DESERT and not asked_for and OS.get_cmdline_user_args().is_empty():   # (while working on his body: straight to the desert)
		StageSelect.kind = StageSelect.Kind.DESERT
		StageSelect.chosen = true
		_open_dev_level.call_deferred()
		return
	for flag in DEV_FLAGS:
		if flag in OS.get_cmdline_user_args() and not asked_for:
			_open_dev_level.call_deferred()
			return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	_background = TextureRect.new()
	_background.name = "BackgroundArtwork"
	_background.texture = BACKGROUND
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shading := ShaderMaterial.new()
	shading.shader = Shader.new()
	shading.shader.code = """shader_type canvas_item;
void fragment() {
    float top = 1.0 - smoothstep(0.0, 0.33, UV.y);
    float bottom = smoothstep(0.57, 1.0, UV.y);
    float sides = smoothstep(0.30, 0.72, abs(UV.x - 0.5));
    COLOR = vec4(0.012, 0.018, 0.03, clamp(top * 0.68 + bottom * 0.68 + sides * 0.13, 0.0, 0.85));
}"""
	shade.material = shading
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title = SpellswornWordmark.new()
	_title.name = "TitleArtwork"
	add_child(_title)
	_start_button = _button("START GAME")
	_start_button.name = "StartGame"
	_start_button.pressed.connect(_start_game)
	_quit_button = _button("QUIT")
	_quit_button.name = "QuitGame"
	_quit_button.pressed.connect(_quit_game)
	_music = AudioStreamPlayer.new()
	_music.name = "TitleMusic"
	var stream := MUSIC.duplicate() as AudioStreamOggVorbis
	stream.loop = true
	_music.stream = stream
	add_child(_music)
	_music.volume_db = MUSIC_VOLUME
	_music.play()
	_veil = ColorRect.new()
	_veil.color = Color(0.02, 0.025, 0.035, 0)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_start_button.grab_focus()


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var font := FontVariation.new()
	font.base_font = MENU_FONT
	font.variation_opentype = {"wght": 400.0}
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	button.add_theme_color_override("font_color", Color("d2c1a3"))
	button.add_theme_color_override("font_hover_color", Color("fff0cf"))
	button.add_theme_color_override("font_focus_color", Color("fff0cf"))
	button.add_theme_color_override("font_pressed_color", Color("ffffff"))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_child(button)
	return button


func _layout() -> void:
	if _title == null:
		return
	var view := get_viewport_rect().size
	_title.size = TITLE_SIZE * view
	_title.position = Vector2((view.x - _title.size.x) * 0.5, TITLE_TOP * view.y)
	var start_width := minf(300.0, view.x - 64.0)
	_start_button.position = Vector2((view.x - start_width) * 0.5, view.y - 149.0)
	_start_button.size = Vector2(start_width, 53.0)
	_quit_button.position = Vector2((view.x - 150.0) * 0.5, view.y - 83.0)
	_quit_button.size = Vector2(150.0, 38.0)


func _start_game() -> void:
	if _starting:
		return
	_starting = true
	_start_button.disabled = true
	_quit_button.disabled = true
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_veil, "color:a", 1.0, 0.65)
	tween.tween_property(_music, "volume_db", -80.0, 0.65)
	await tween.finished
	PrisonRun.begin()
	StageSelect.kind = StageSelect.Kind.SQUARE_PRISON
	StageSelect.chosen = true
	InspectCamera.active = false
	var error := get_tree().change_scene_to_file("res://main.tscn")
	if error != OK:
		push_error("Could not start the prison cell: %s" % error)
		_starting = false
		_start_button.disabled = false
		_quit_button.disabled = false
		_veil.color.a = 0.0
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_music.volume_db = MUSIC_VOLUME


func _quit_game() -> void:
	if not _starting:
		get_tree().quit()


func _open_dev_level() -> void:
	var error := get_tree().change_scene_to_file("res://main.tscn")
	if error != OK:
		push_error("Could not open the development level: %s" % error)
