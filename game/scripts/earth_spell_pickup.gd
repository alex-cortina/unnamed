class_name EarthSpellPickup
extends CanvasLayer
## One run-local reward. Only an explicit spell choice consumes the crystal.

enum State { AVAILABLE, CHOOSING, CLAIMED }

## One choice's row in the menu: what _fill_row fills.
class Row:
	var icon: TextureRect
	var title: Label
	var rank: Label
	var text: Label
	var note: Label

signal claimed
const REACH := 1.8
const FONT := preload("res://assets/fonts/Figtree.ttf")
const MENU_WIDTH := 720.0
const ICON_SIZE := 96.0  # (the 48 px pixel-art icons, at 2x)

var player: Wizard
var caster: Caster
var camera: CameraRig
var crystal: EarthCrystal
var element: StringName = &"earth"
var abilities: ElementalAbilities
var state: State = State.AVAILABLE
var _prompt: Label
var _modal: Control
var _panel: PanelContainer
var _choice: Button
var _options: Array[Button] = []
var offered: Array[StringName] = []  # this crystal's choices (ElementCatalog.offer: three, in the menus' order)
var _rows: Array[Row] = []  # (_row)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 18
	root.theme = theme
	var tint := ElementCatalog.color(element)
	_prompt = _label("F  ·  Take %s Crystal" % String(element).capitalize(), 19, tint)
	_prompt.add_theme_color_override("font_shadow_color", Color.BLACK)
	_prompt.add_theme_constant_override("shadow_offset_y", 2)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_prompt)
	_prompt.hide()
	# the menu (the user's picks: three rows, dark and clean): the game dimmed behind, a title in the crystal's
	# colour, a thin line, then one row per choice (its icon, name, rank, text, and what it does to the loadout)
	_modal = Control.new()
	root.add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.025, 0.03, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_panel.custom_minimum_size.x = MENU_WIDTH
	center.add_child(_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	_panel.add_child(stack)
	var kicker := _label("·  %s CRYSTAL  ·" % String(element).to_upper(), 14, tint)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(kicker)
	var title := _label("Choose a spell" if element == &"earth" else "Choose one ability", 30, Color("f2ede4"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(tint, 0.45)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(rule)
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	stack.add_child(gap)
	_choice = _row(stack)
	if element == &"earth":
		_choice.name = "ChooseRockThrow"
		_fill_row(0, "earth_spell", ElementCatalog.title(&"earth", &"spell"), "", ElementCatalog.description(&"earth", &"spell"),
			"New spell  ·  right mouse button")
		_choice.pressed.connect(choose_rock_throw)
	else:
		var held: Dictionary[StringName, StringName] = {}
		for slot in ElementCatalog.ORDER:
			held[slot] = abilities.held(slot)
		offered = ElementCatalog.offer(element, held)
		if offered.is_empty():  # (every slot it has is locked to another element: a note, and on)
			_choice.name = "NothingChoice"
			_fill_row(0, "", "Nothing new", "", "Every %s ability's place is already taken." % String(element).capitalize(),
				"Continue")
			_choice.pressed.connect(take_nothing)
		else:
			_configure_option(_choice, 0)
			for i in range(1, offered.size()):
				_configure_option(_row(stack), i)
	var back := Button.new()
	back.text = "Back  ·  Esc"
	back.flat = true
	back.add_theme_font_size_override("font_size", 15)
	back.add_theme_color_override("font_color", Color("8c949a"))
	back.add_theme_color_override("font_hover_color", Color("e8e4dc"))
	back.pressed.connect(cancel)
	stack.add_child(back)
	_modal.hide()


## One choice's row, empty (_fill_row fills it): a dark glass bar, a thin border in the crystal's colour that lights
## up on hover or focus; the icon on the left, then the name and rank, the text, and a note on what it does.
func _row(stack: VBoxContainer) -> Button:
	var tint := ElementCatalog.color(element)
	var row := Button.new()
	row.custom_minimum_size = Vector2(MENU_WIDTH, ICON_SIZE + 24)
	row.focus_mode = Control.FOCUS_ALL
	row.add_theme_stylebox_override("normal", _row_box(Color(0.05, 0.06, 0.075, 0.88), Color(tint, 0.3), 0.0))
	row.add_theme_stylebox_override("hover", _row_box(Color(0.08, 0.09, 0.11, 0.94), tint, 0.35))
	row.add_theme_stylebox_override("pressed", _row_box(Color(0.1, 0.11, 0.13, 0.96), tint.lightened(0.3), 0.5))
	row.add_theme_stylebox_override("focus", _row_box(Color(0, 0, 0, 0), tint, 0.35))
	stack.add_child(row)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 18)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 12
	line.offset_right = -18
	line.offset_top = 12
	line.offset_bottom = -12
	row.add_child(line)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # (pixel art: crisp)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(icon)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 4)
	line.add_child(words)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(head)
	var name_label := _label("", 21, Color("f2ede4"))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var rank_label := _label("", 13, tint)
	head.add_child(rank_label)
	var text_label := _label("", 15, Color("a9b1b6"))
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size.x = MENU_WIDTH - ICON_SIZE - 64
	words.add_child(text_label)
	var note_label := _label("", 13, tint.lightened(0.25))
	words.add_child(note_label)
	var parts := Row.new()
	parts.icon = icon
	parts.title = name_label
	parts.rank = rank_label
	parts.text = text_label
	parts.note = note_label
	_rows.append(parts)
	return row


func _row_box(fill: Color, border: Color, glow: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.border_width_left = 3
	box.set_corner_radius_all(6)
	if glow > 0.0:
		box.shadow_color = Color(border, glow)
		box.shadow_size = 10
	return box


func _fill_row(index: int, icon_name: String, title: String, rank: String, text: String, note: String) -> void:
	var parts := _rows[index]
	var icon_path := "res://assets/ui/icons/%s.png" % icon_name
	parts.icon.texture = load(icon_path) as Texture2D if ResourceLoader.exists(icon_path) else null
	parts.title.text = title.to_upper()
	parts.rank.text = rank
	parts.text.text = text.replace("\n", " ")
	parts.note.text = note


func _configure_option(button: Button, index: int) -> void:
	_refresh_option(button, index)
	button.pressed.connect(choose_element.bind(index))
	_options.append(button)


func _refresh_option(button: Button, index: int) -> void:
	var slot := offered[index]
	var rank := abilities.rank_of(element, slot) + 1
	var upgrade := "RANK %d  ·  +%d%%" % [rank, (rank - 1) * 25] if rank > 1 else "RANK 1"
	var current := abilities.held(slot)
	var note := "New " + String(slot).replace("_", " ")
	if current != &"":
		note = ("Strengthens " if current == element else "Replaces ") + ElementCatalog.title(current, slot)
	elif slot == &"spell" and caster.rock_unlocked:
		note = "Replaces Boulder Throw"
	button.name = String(slot).capitalize().replace(" ", "") + "Choice"
	_fill_row(index, "%s_%s" % [element, slot], ElementCatalog.title(element, slot), upgrade,
		ElementCatalog.description(element, slot), note)


func choose_element(index: int) -> void:
	if state != State.CHOOSING or element == &"earth" or index < 0 or index >= offered.size():
		return
	abilities.equip(element, offered[index])
	state = State.CLAIMED
	crystal.hide()
	crystal.set_process(false)
	_close()
	claimed.emit()


func _box(fill: Color, border: Color, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.content_margin_left = margin
	box.content_margin_right = margin
	box.content_margin_top = margin
	box.content_margin_bottom = margin
	return box


func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func in_reach() -> bool:
	return is_instance_valid(player) and player.health > 0.0 and Vector2(player.global_position.x - crystal.global_position.x, player.global_position.z - crystal.global_position.z).length() <= REACH


func try_interact() -> bool:
	if not visible or not crystal.visible or state != State.AVAILABLE or not in_reach() or InspectCamera.active or get_tree().paused:
		return false
	state = State.CHOOSING
	for i in _options.size():
		_refresh_option(_options[i], i)
	_prompt.hide()
	_modal.show()
	player.vel = Vector3.ZERO
	caster.cancel_charge()
	get_tree().paused = true
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	_choice.grab_focus()
	return true


func choose_rock_throw() -> void:
	if state != State.CHOOSING or element != &"earth":
		return
	caster.rock_unlocked = true
	if PrisonRun.active:
		PrisonRun.rock_unlocked = true
	state = State.CLAIMED
	crystal.hide()
	crystal.set_process(false)
	_close()
	claimed.emit()


## An empty crystal (ElementCatalog.offer gave nothing): it is claimed with nothing, so the way on opens.
func take_nothing() -> void:
	if state != State.CHOOSING or not offered.is_empty():
		return
	state = State.CLAIMED
	crystal.hide()
	crystal.set_process(false)
	_close()
	claimed.emit()


func cancel() -> void:
	if state != State.CHOOSING:
		return
	state = State.AVAILABLE
	_close()


func _close() -> void:
	_modal.hide()
	_choice.release_focus()
	get_tree().paused = false
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)


func _input(event: InputEvent) -> void:
	if state != State.CHOOSING:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.keycode == KEY_ESCAPE and key.pressed and not key.echo:
			cancel()
			get_viewport().set_input_as_handled()
		elif key.keycode in [RoomFlow.INTERACT_KEY, Main.SPECIAL_KEY, KEY_L, KEY_TAB]:
			get_viewport().set_input_as_handled()


func _process(_dt: float) -> void:
	_panel.custom_minimum_size.x = minf(MENU_WIDTH, get_viewport().get_visible_rect().size.x - 32.0)
	_prompt.visible = state == State.AVAILABLE and in_reach() and not InspectCamera.active and not get_tree().paused
	if _prompt.visible:
		var point := crystal.global_position + Vector3(0, 2.1, 0)
		_prompt.visible = not camera.is_position_behind(point)
		_prompt.size = _prompt.get_minimum_size()
		_prompt.position = camera.unproject_position(point) - Vector2(_prompt.size.x * 0.5, _prompt.size.y)


func _exit_tree() -> void:
	if state == State.CHOOSING:
		get_tree().paused = false
