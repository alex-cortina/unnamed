class_name DebugAbilities
extends CanvasLayer
## Dev tool (key F1): every ability in the game at once, as a grid: the elements down the side (ElementCatalog), the
## three slots across (spell, weapon, dash). Click one to take it, as a crystal's pick does (ElementalAbilities.equip:
## again ranks it up); its rank shows on it, and the ones held now are lit. A row above holds the base kit: the
## "None" to empty a slot, and earth's boulder throw (the spell slot's own: it clears the slot back to it). Hover for its text.
## It pauses the game while open.

const KEY := KEY_F1
const CELL := Vector2(230, 64)

## Set by main before _ready.
var abilities: ElementalAbilities
var caster: Caster

var _panel: PanelContainer
var _grid: GridContainer
var _was_paused := false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.05, 0.07, 0.94)
	box.border_color = Color(0.6, 0.55, 0.45, 0.8)
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", box)
	_panel.visible = false
	add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_panel.add_child(col)
	var title := Label.new()
	title.text = "Abilities (debug) · click to take or rank up · F1 to close"
	col.add_child(title)
	_grid = GridContainer.new()
	_grid.columns = 1 + ElementCatalog.SLOTS.size()
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	col.add_child(_grid)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY:
			_toggle()
			get_viewport().set_input_as_handled()


func _toggle() -> void:
	if _panel.visible:
		_panel.visible = false
		get_tree().paused = _was_paused
		return
	_was_paused = get_tree().paused
	get_tree().paused = true
	_rebuild()
	_panel.visible = true
	_panel.reset_size()
	_panel.position = (get_viewport().get_visible_rect().size - _panel.size) / 2.0


func _rebuild() -> void:
	for c in _grid.get_children():
		c.queue_free()
	# the header: the slots
	_grid.add_child(_label(""))
	for slot in ElementCatalog.SLOTS:
		_grid.add_child(_label(String(slot).capitalize()))
	# None per slot (the spell slot: no spell at all, not even the boulder)
	_grid.add_child(_label("None"))
	for slot in ElementCatalog.SLOTS:
		var empty := _held(slot) == &"" and (slot != &"spell" or not caster.rock_unlocked)
		_grid.add_child(_button("None" + (" (held)" if empty else ""), Color(0.5, 0.5, 0.5), empty,
			"Nothing on this slot.", _clear.bind(slot)))
	# earth: the boulder throw (the spell slot's own: an empty spell slot with it unlocked); no earth weapon or dash yet
	_grid.add_child(_label("Earth"))
	var earth := ElementCatalog.color(&"earth")
	var boulder := abilities.spell_element == &"" and caster.rock_unlocked
	_grid.add_child(_button("Boulder Throw" + (" (held)" if boulder else ""), earth, boulder,
		"Lift a boulder, hold it a second, hurl it. 25 mana, 100 damage.", _take_boulder))
	for i in ElementCatalog.SLOTS.size() - 1:
		var none := _button("(none yet)", Color(0.35, 0.35, 0.35), false, "No earth ability for this slot yet.", func() -> void: pass)
		none.disabled = true
		_grid.add_child(none)
	# every element's three
	for element in ElementCatalog.ELEMENTS:
		_grid.add_child(_label(String(element).capitalize()))
		for slot in ElementCatalog.SLOTS:
			var rank := abilities.rank_of(element, slot)
			var held := _held(slot) == element
			var text := ElementCatalog.title(element, slot) + ("  · rank %d" % rank if rank > 0 else "")
			_grid.add_child(_button(text, ElementCatalog.color(element), held, ElementCatalog.description(element, slot),
				_take.bind(element, slot)))


func _held(slot: StringName) -> StringName:
	match slot:
		&"spell": return abilities.spell_element
		&"weapon": return abilities.weapon_element
	return abilities.dash_element


func _take(element: StringName, slot: StringName) -> void:
	abilities.equip(element, slot)
	_rebuild()


func _take_boulder() -> void:
	_clear(&"spell")
	caster.rock_unlocked = true
	if PrisonRun.active:
		PrisonRun.rock_unlocked = true
	_rebuild()


func _clear(slot: StringName) -> void:
	match slot:
		&"spell":
			abilities.spell_element = &""
			caster.rock_unlocked = false
		&"weapon": abilities.weapon_element = &""
		&"dash": abilities.dash_element = &""
	if PrisonRun.active:
		PrisonRun.elements[slot] = &""
		PrisonRun.rock_unlocked = caster.rock_unlocked
	_rebuild()


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(90, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _button(text: String, color: Color, held: bool, tip: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.custom_minimum_size = CELL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color.r, color.g, color.b, 0.55 if held else 0.14)
	box.border_color = Color(color.r, color.g, color.b, 1.0 if held else 0.5)
	box.set_border_width_all(2 if held else 1)
	box.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", box)
	var hover := box.duplicate() as StyleBoxFlat
	hover.bg_color = Color(color.r, color.g, color.b, 0.4)
	b.add_theme_stylebox_override("hover", hover)
	b.pressed.connect(on_press)
	return b
