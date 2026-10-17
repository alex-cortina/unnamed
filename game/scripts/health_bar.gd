class_name HealthBar
extends Control
## The player's health bar, bottom left (health_bar.gdshader: a glass tube of churning red liquid in a thin,
## see-through iron frame), with his health as a number beside it (white with a thin black outline, a little
## see-through, faintly glowing; hidden: SHOW_NUMBER). It follows `wizard`'s health: after a hit the lost part lingers
## pale (TRAIL_WAIT), then drains away (TRAIL_SPEED), and the liquid flashes. Its length follows his max health, and
## its size the window's height (SIZE at 1080 pixels high, at his starting max health).

const SHADER := preload("res://shaders/health_bar.gdshader")
const SIZE := Vector2(330.0, 30.0)   # pixels, at 1080 high, at Wizard.START_HEALTH max health: longer with more
                                     # (the user's call: the bar's length is how max health shows)
const MARGIN := Vector2(28.0, 28.0)  # pixels from the window's left and bottom edges, at 1080 high
const BORDER := 2.0                  # pixels of frame, at 1080 high (1.5 at least)
const TRAIL_WAIT := 0.45             # seconds the lost part lingers before it drains
const TRAIL_SPEED := 0.9             # of the whole bar per second it drains
const FLASH_TIME := 0.25             # seconds a hit's flash lasts
const SHOW_NUMBER := false  # his health as a number beside the bar (off: the user wants no numbers on screen)
const TEXT_HEX := Color(1.0, 1.0, 1.0, 0.72)  # (a little see-through)
const TEXT_SIZE := 24.0  # pixels, at 1080 high
const OUTLINE := 3.5     # pixels of thin black outline round its letters, at 1080 high (1 at least)
## ... with a faint glow round it: layers of soft white outline behind it, each wider and fainter (pixels at 1080
## high, and how opaque)
const GLOW: Array[Vector2] = [Vector2(3.0, 0.11), Vector2(6.0, 0.055), Vector2(10.0, 0.028)]
## The number's font: Figtree (the user's pick; assets/fonts, SIL Open Font License: OFL.txt), at this weight
const FONT := preload("res://assets/fonts/Figtree.ttf")
const FONT_WEIGHT := 500

## Set by main before _ready.
var wizard: Wizard
## Set by main before _ready: the mana bar instead (the wizard's mana), bottom right, mirrored, in blue (MANA_COLS).
var mana := false
## The mana bar's place (the F1 menu's Dev row): bottom right, mirrored (false), or just under the health bar, thinner (true: the health
## bar moves up to make room). A test of both looks.
static var stacked := false
const STACK_THIN := 0.7   # (stacked, the mana bar this much of the health bar's height ...)
const STACK_GAP := 6.0    # (... and this many pixels under it, at 1080 high)
## the mana bar's liquid: its depths, its body, its bright swirls, its meniscus, the part just spent
const MANA_COLS: Array[Vector3] = [Vector3(0.004, 0.02, 0.07), Vector3(0.03, 0.18, 0.62), Vector3(0.2, 0.55, 1.0),
	Vector3(0.3, 0.65, 1.0), Vector3(0.4, 0.5, 0.65)]

var _bar: ColorRect
var _label: Label
var _text_group: CanvasGroup  # (the number and its outline, drawn together, then faded as one: TEXT_HEX.a)
var _glows: Array[Label] = []  # (behind _label: its glow)
var _mat: ShaderMaterial
var _trail := 1.0
var _wait := 0.0
var _flash := 0.0
var _last := -1.0


func _ready() -> void:
	# (it keeps its place at the screen's bottom while the game is paused too: the pose tool pauses it, and a window
	# made bigger then left the bars where the smaller one had them, mid-screen: the user's report, 2026-10-16)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	if mana:
		var names: Array[StringName] = [&"deep_col", &"body_col", &"hot_col", &"edge_col", &"lost_col"]
		for i in MANA_COLS.size():
			_mat.set_shader_parameter(names[i], MANA_COLS[i])
	_bar = ColorRect.new()
	_bar.material = _mat
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	var font := FontVariation.new()
	font.base_font = FONT
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): FONT_WEIGHT}
	for g in GLOW:  # (its glow: the outline alone, the letters themselves clear)
		var glow := Label.new()
		glow.add_theme_font_override("font", font)
		glow.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.0))
		glow.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0, g.y))
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.visible = SHOW_NUMBER
		add_child(glow)
		_glows.append(glow)
	_text_group = CanvasGroup.new()
	_text_group.visible = SHOW_NUMBER
	_text_group.self_modulate = Color(1.0, 1.0, 1.0, TEXT_HEX.a)
	add_child(_text_group)
	_label = Label.new()
	_label.add_theme_font_override("font", font)
	_label.add_theme_color_override("font_color", Color(TEXT_HEX.r, TEXT_HEX.g, TEXT_HEX.b))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_group.add_child(_label)


func _process(dt: float) -> void:
	if wizard == null:
		return
	var k := get_viewport_rect().size.y / 1080.0
	var size_px := (Vector2(SIZE.x * wizard.max_health / Wizard.START_HEALTH, SIZE.y) * k).round()
	if mana and stacked:
		size_px.y = roundf(size_px.y * STACK_THIN)
	_bar.size = size_px
	_bar.position = Vector2(MARGIN.x * k, get_viewport_rect().size.y - MARGIN.y * k - size_px.y).round()
	if mana and not stacked:
		_bar.position.x = get_viewport_rect().size.x - MARGIN.x * k - size_px.x
	if not mana and stacked:   # (up, over the mana bar)
		_bar.position.y -= roundf((SIZE.y * STACK_THIN + STACK_GAP) * k)
	_mat.set_shader_parameter("mirror", mana and not stacked)
	_mat.set_shader_parameter("size", size_px)
	_mat.set_shader_parameter("border", maxf(1.5, BORDER * k))
	var value := wizard.mana if mana else wizard.health
	var fill := clampf(value / (wizard.max_mana if mana else wizard.max_health), 0.0, 1.0)
	if _last >= 0.0 and value < _last - 0.01:   # (a hit, or mana spent: the lost part lingers, then drains)
		_wait = TRAIL_WAIT
		_flash = 1.0
	_last = value
	if fill > _trail:
		_trail = fill
	elif _wait > 0.0:
		_wait -= dt
	else:
		_trail = move_toward(_trail, fill, TRAIL_SPEED * dt)
	_flash = maxf(0.0, _flash - dt / FLASH_TIME)
	_mat.set_shader_parameter("fill", fill)
	_mat.set_shader_parameter("trail", _trail)
	_mat.set_shader_parameter("flash", _flash * _flash)
	_label.text = "%d / %d" % [ceili(wizard.health), roundi(wizard.max_health)]
	_label.add_theme_font_size_override("font_size", roundi(TEXT_SIZE * k))
	_label.add_theme_constant_override("outline_size", maxi(1, roundi(OUTLINE * k)))
	_label.position = Vector2(_bar.position.x + size_px.x + 14.0 * k, _bar.position.y + (size_px.y - _label.size.y) / 2.0)
	for i in _glows.size():
		var glow := _glows[i]
		glow.text = _label.text
		glow.add_theme_font_size_override("font_size", roundi(TEXT_SIZE * k))
		glow.add_theme_constant_override("outline_size", maxi(1, roundi(GLOW[i].x * 2.0 * k)))
		glow.position = _label.position
