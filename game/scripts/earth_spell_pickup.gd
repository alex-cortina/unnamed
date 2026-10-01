class_name EarthSpellPickup
extends CanvasLayer
## One run-local reward. Only an explicit spell choice consumes the crystal.

enum State { AVAILABLE, CHOOSING, CLAIMED }
signal claimed
const REACH := 1.8
const FONT := preload("res://assets/fonts/Figtree.ttf")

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
	_prompt = _label("E  ·  Take %s Crystal" % String(element).capitalize(), 19, ElementCatalog.color(element))
	_prompt.add_theme_color_override("font_shadow_color", Color.BLACK)
	_prompt.add_theme_constant_override("shadow_offset_y", 2)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_prompt)
	_prompt.hide()
	_modal = Control.new()
	root.add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.045, 0.055, 0.82)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _box(Color("182328"), Color("8c805a"), 28))
	_panel.custom_minimum_size.x = 440
	center.add_child(_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	_panel.add_child(stack)
	stack.add_child(_label(String(element).to_upper() + " CRYSTAL", 14, ElementCatalog.color(element)))
	stack.add_child(_label("Choose a spell" if element == &"earth" else "Choose one ability", 30, Color("f4ead6")))
	var subtitle := _label("Learn a power held within the crystal.", 17, Color("b0b9b5"))
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(subtitle)
	_choice = Button.new()
	_choice.name = "ChooseRockThrow"
	_choice.custom_minimum_size.y = 132
	_choice.text = "Rock Throw\n\nHurl a chunk of earth at your target.\nRight mouse button"
	_choice.add_theme_font_size_override("font_size", 18)
	_choice.add_theme_color_override("font_color", Color("f0dfb6"))
	_choice.add_theme_stylebox_override("normal", _box(Color("2b352e"), Color("9c905e"), 18))
	_choice.add_theme_stylebox_override("hover", _box(Color("3e4938"), Color("d3bf80"), 18))
	_choice.add_theme_stylebox_override("pressed", _box(Color("455239"), Color("efcf86"), 18))
	_choice.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Color("ead397"), 0))
	_choice.pressed.connect(choose_rock_throw)
	stack.add_child(_choice)
	if element != &"earth":
		_choice.pressed.disconnect(choose_rock_throw)
		_configure_option(_choice, 0)
		for i in range(1, 3):
			var option := Button.new()
			option.theme = _choice.theme
			option.add_theme_stylebox_override("normal", _box(Color("2b352e"), ElementCatalog.color(element).darkened(0.4), 12))
			option.add_theme_stylebox_override("hover", _box(Color("3e4938"), ElementCatalog.color(element), 12))
			option.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), ElementCatalog.color(element), 0))
			stack.add_child(option)
			_configure_option(option, i)
	var back := Button.new()
	back.text = "Back  ·  Esc"
	back.flat = true
	back.pressed.connect(cancel)
	stack.add_child(back)
	_modal.hide()


func _configure_option(button: Button, index: int) -> void:
	_refresh_option(button, index)
	button.pressed.connect(choose_element.bind(index))
	_options.append(button)


func _refresh_option(button: Button, index: int) -> void:
	var slot := ElementCatalog.SLOTS[index]
	var rank := abilities.rank_of(element, slot) + 1
	var upgrade := "Rank %d · +%d%% strength" % [rank, (rank - 1) * 25] if rank > 1 else "Rank 1"
	var current := abilities.spell_element if slot == &"spell" else (abilities.weapon_element if slot == &"weapon" else abilities.dash_element)
	var replacement := String(slot).capitalize() + " upgrade"
	if current != &"":
		replacement = ("Strengthens " if current == element else "Replaces ") + ElementCatalog.title(current, slot)
	elif slot == &"spell":
		replacement = "Replaces Rock Throw" if caster.rock_unlocked else "Right-click spell"
	button.name = String(slot).capitalize() + "Choice"
	button.text = "%s · %s\n%s\n%s" % [ElementCatalog.title(element, slot), upgrade, replacement, ElementCatalog.description(element, slot)]
	button.add_theme_font_size_override("font_size", 16)
	button.custom_minimum_size.y = 100


func choose_element(index: int) -> void:
	if state != State.CHOOSING or element == &"earth" or index < 0 or index >= ElementCatalog.SLOTS.size():
		return
	abilities.equip(element, ElementCatalog.SLOTS[index])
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
		elif key.keycode in [KEY_E, KEY_L, KEY_B, KEY_TAB]:
			get_viewport().set_input_as_handled()


func _process(_dt: float) -> void:
	_panel.custom_minimum_size.x = minf(440.0 if element == &"earth" else 660.0, get_viewport().get_visible_rect().size.x - 32.0)
	_prompt.visible = state == State.AVAILABLE and in_reach() and not InspectCamera.active and not get_tree().paused
	if _prompt.visible:
		var point := crystal.global_position + Vector3(0, 2.1, 0)
		_prompt.visible = not camera.is_position_behind(point)
		_prompt.size = _prompt.get_minimum_size()
		_prompt.position = camera.unproject_position(point) - Vector2(_prompt.size.x * 0.5, _prompt.size.y)


func _exit_tree() -> void:
	if state == State.CHOOSING:
		get_tree().paused = false
