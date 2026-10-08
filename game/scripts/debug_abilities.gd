class_name DebugAbilities
extends CanvasLayer
## Dev tool (key F1): every ability in the game at once, as a grid: the elements down the side (ElementCatalog), the
## columns across (the six ability slots, CLAUDE.md: weapon, dash, spell, magical attack, special spell, ultimate). Click one to take it, as a crystal's pick does (ElementalAbilities.equip:
## again ranks it up); its rank shows on it, and the ones held now are lit. A row above holds the base kit: the
## "None" to empty a slot, and earth's boulder throw (the spell slot's own: it clears the slot back to it). Hover for its text.
## Below it, the dev settings: a zombie, hurt and heal (also keys 1, 2, 3), the swing sound tests, and where the mana
## bar sits. It pauses the game while open.

const KEY := KEY_F1
const CELL := Vector2(180, 54)  # (six columns across a 1280-wide screen)
## The grid's columns, in the user's order (the six ability slots; the magical attack after the spell, the user's call).
## "special" is the magical attack (key Q: the sword's special move); the special spell (E) and the ultimate (X) have no
## abilities yet.
const COLUMNS: Array[StringName] = [&"weapon", &"dash", &"spell", &"special", &"special_spell", &"ultimate"]
const HEADERS: Dictionary[StringName, String] = {&"weapon": "Weapon (left click)", &"dash": "Dash", &"spell": "Spell (right click)",
	&"special": "Magical Attack (Q)", &"special_spell": "Special Spell (E)", &"ultimate": "Ultimate (X)"}
const COMING: Array[StringName] = [&"ultimate"]  # (no abilities yet: every cell "(none yet)")
const ROWS: Array[StringName] = [&"water", &"life", &"holy", &"cold", &"fire", &"lightning"]  # (the menu's row order, after earth)
const DEV_CELL := Vector2(195, 34)  # (the dev row's smaller buttons)

## Set by main before _ready.
var abilities: ElementalAbilities
var caster: Caster
var wizard: Wizard
var spawn_zombie: Callable
var spawn_shackled: Callable

var _panel: PanelContainer
var _grid: GridContainer
var _dev: GridContainer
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
	title.text = "Abilities (debug) · click to take or rank up (R: rank) · right-click to rank down · F1 to close"
	col.add_child(title)
	_grid = GridContainer.new()
	_grid.columns = 1 + COLUMNS.size()
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	col.add_child(_grid)
	var dev_title := Label.new()
	dev_title.text = "Dev"
	col.add_child(dev_title)
	_dev = GridContainer.new()
	_dev.columns = 4
	_dev.add_theme_constant_override("h_separation", 6)
	_dev.add_theme_constant_override("v_separation", 6)
	col.add_child(_dev)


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
	_rebuild_dev()
	# the header
	_grid.add_child(_label(""))
	for column in COLUMNS:
		_grid.add_child(_label(HEADERS[column]))
	# None per slot (the spell slot: no spell at all, not even the boulder); the special: the sword's own, always held
	_grid.add_child(_label("None"))
	for column in COLUMNS:
		if column in COMING:
			_grid.add_child(_none_yet("base"))
			continue
		if column == &"special_spell":
			var nothing := _held(column) == &""
			_grid.add_child(_button("None" + (" (held)" if nothing else ""), Color(0.5, 0.5, 0.5), nothing,
				"Nothing on this slot.", _clear.bind(column)))
			continue
		if column == &"special":
			var sword := _button("Sword Special (held)", Color(0.5, 0.5, 0.5), true,
				"Key Q: a dash forward into a wide slash. Every element's special replaces it, once there are some.", func() -> void: pass)
			sword.disabled = true   # (always held: shown lit, not greyed out)
			sword.add_theme_stylebox_override("disabled", sword.get_theme_stylebox("normal"))
			sword.add_theme_color_override("font_disabled_color", sword.get_theme_color("font_color"))
			_grid.add_child(sword)
			continue
		var empty := _held(column) == &"" and (column != &"spell" or not caster.rock_unlocked)
		_grid.add_child(_button("None" + (" (held)" if empty else ""), Color(0.5, 0.5, 0.5), empty,
			"Nothing on this slot.", _clear.bind(column)))
	# earth: the boulder throw (the spell slot's own: an empty spell slot with it unlocked), Sharpened Blade, Diamond Form
	_grid.add_child(_label("Earth"))
	for column in COLUMNS:
		if column == &"weapon" or column == &"dash":
			var sharp := _held(column) == &"earth"
			_grid.add_child(_button(ElementCatalog.title(&"earth", column) + (" (held)" if sharp else ""), ElementCatalog.color(&"earth"), sharp,
				ElementCatalog.description(&"earth", column), _take.bind(&"earth", column), CELL, _drop.bind(&"earth", column)))
		elif column == &"spell":
			var boulder := abilities.spell_element == &"" and caster.rock_unlocked
			_grid.add_child(_button("Boulder Throw" + (" (held)" if boulder else ""), ElementCatalog.color(&"earth"), boulder,
				"Lift a boulder, hold it a second, hurl it. 25 mana, 100 damage.", _take_boulder, CELL, _drop_boulder))
		else:
			_grid.add_child(_none_yet("earth"))
	# every element's abilities (no element specials yet)
	for element in ROWS:
		_grid.add_child(_label(String(element).capitalize()))
		for column in COLUMNS:
			if column == &"special" or column in COMING or not ElementCatalog.slots_of(element).has(column):
				_grid.add_child(_none_yet(String(element)))
				continue
			var rank := abilities.rank_of(element, column)
			var held := _held(column) == element
			var text := ElementCatalog.title(element, column) + ("  · R%d" % rank if rank > 0 else "")  # (R: rank; short, so it fits the narrower cells)
			_grid.add_child(_button(text, ElementCatalog.color(element), held, ElementCatalog.description(element, column),
				_take.bind(element, column), CELL, _drop.bind(element, column)))


## A greyed-out cell: no ability of this element for this column yet.
func _none_yet(element: String) -> Button:
	var none := _button("(none yet)", Color(0.35, 0.35, 0.35), false, "No %s ability here yet." % element, func() -> void: pass)
	none.disabled = true
	return none


## The dev settings' row: each button does its thing, then the row shows the new state.
func _rebuild_dev() -> void:
	for c in _dev.get_children():
		c.queue_free()
	var grey := Color(0.6, 0.6, 0.6)
	var steered := "by swing" if WandererSounds.whoosh_steered else "its own"
	_dev.add_child(_button("Zombie (1)", grey, false, "A zombie in front of him.", spawn_zombie, DEV_CELL))
	_dev.add_child(_button("Shackled (2)", grey, false, "A Shackled in front of him.", spawn_shackled, DEV_CELL))
	_dev.add_child(_button("Swing sound %d of %d" % [WandererSounds.whoosh_pick + 1, WandererSounds.WHOOSHES.size()], grey,
		false, "Which whoosh the sword plays (1: the light whoosh, made fuller).", _next_whoosh, DEV_CELL))
	_dev.add_child(_button("Sound speed: " + steered, grey, false,
		"Each whoosh sped up or slowed down to its swing's length, or at its own speed.", _toggle_steered, DEV_CELL))
	_dev.add_child(_button("Steel layer: " + ("on" if WandererSounds.slice_on else "off"), grey, false,
		"The knife slice laid under each whoosh.", _toggle_slice, DEV_CELL))
	_dev.add_child(_button("Mana bar: " + ("under health" if HealthBar.stacked else "right side"), grey, false,
		"Where the mana bar sits.", _toggle_mana_bar, DEV_CELL))


func _next_whoosh() -> void:
	WandererSounds.whoosh_pick = (WandererSounds.whoosh_pick + 1) % WandererSounds.WHOOSHES.size()
	_rebuild_dev()


func _toggle_steered() -> void:
	WandererSounds.whoosh_steered = not WandererSounds.whoosh_steered
	_rebuild_dev()


func _toggle_slice() -> void:
	WandererSounds.slice_on = not WandererSounds.slice_on
	_rebuild_dev()


func _toggle_mana_bar() -> void:
	HealthBar.stacked = not HealthBar.stacked
	_rebuild_dev()


func _held(slot: StringName) -> StringName:
	return abilities.held(slot)


func _take(element: StringName, slot: StringName) -> void:
	abilities.equip(element, slot)
	_rebuild()


func _drop(element: StringName, slot: StringName) -> void:
	abilities.rank_down(element, slot)
	_rebuild()


func _drop_boulder() -> void:
	if abilities.spell_element == &"" and caster.rock_unlocked:
		_clear(&"spell")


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
		&"special_spell": abilities.special_element = &""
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


func _button(text: String, color: Color, held: bool, tip: String, on_press: Callable, size := CELL,
		on_right := Callable()) -> Button:
	var b := Button.new()
	if on_right.is_valid():
		b.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click != null and click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
				on_right.call())
	b.text = text
	b.tooltip_text = tip
	b.custom_minimum_size = size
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
