class_name StageSelect
extends RefCounted
## Which stage main.gd builds: the prison run's rooms (the square prison and its gate hall), the opening cell block,
## the Ember Cloister study, and the desert (a flat test arena). The choice survives scene reloads (static); the
## start menu and the prison run set it, a launch argument picks the first one (--prison-square, --gate-hall,
## --cell-block, --cloister, --desert), and the dev key L cycles through them.

enum Kind { SQUARE_PRISON, GATE_HALL, CELL_BLOCK, CLOISTER, DESERT }

static var kind: Kind = Kind.SQUARE_PRISON
static var chosen := false  # a choice made in the game (a key, the menu, a gate) beats the launch arguments


## The stage to build now: the one chosen, else the launch argument's, else the square prison.
static func current() -> Kind:
	if not chosen:
		var args := OS.get_cmdline_user_args()
		if "--gate-hall" in args or "--gate-hall-blockout" in args:
			kind = Kind.GATE_HALL
		elif "--cell-block" in args or "--cell-block-blockout" in args:
			kind = Kind.CELL_BLOCK
		elif "--cloister" in args:
			kind = Kind.CLOISTER
		elif "--desert" in args:
			kind = Kind.DESERT
		elif "--prison-square" in args:
			kind = Kind.SQUARE_PRISON
	return kind


## The stage after `from` in the dev key's cycle.
static func next(from: Kind) -> Kind:
	return (int(from) + 1) % Kind.size() as Kind


## Builds the current stage.
static func make() -> Stage:
	match current():
		Kind.GATE_HALL:
			var hall := LowPolyPrison.new()
			hall.gate_hall = true
			return hall
		Kind.CELL_BLOCK:
			return OpeningCellBlock.new()
		Kind.CLOISTER:
			return Cloister.new()
		Kind.DESERT:
			return Desert.new()
	return LowPolyPrison.new()


## Dev key L: the next stage (the run starts over). True if it used the event.
static func handle_input(event: InputEvent, tree: SceneTree) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_L:
		return false
	PrisonRun.clear()
	kind = next(current())
	chosen = true
	tree.reload_current_scene()
	return true
