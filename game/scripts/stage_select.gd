class_name StageSelect
extends RefCounted
## Which stage main.gd builds: the prison run's rooms (the square prison, then its gate hall, seven rooms in a row) or
## the desert (a flat test arena). The choice survives scene reloads (static); the start menu and the prison run set it,
## a launch argument picks the first one (--prison-square, --gate-hall, --desert, --wall-test: the wall experiment), and the dev key L switches between
## the prison run (from its first room) and the desert.

enum Kind { SQUARE_PRISON, GATE_HALL, DESERT, WALL_TEST }

static var kind: Kind = Kind.SQUARE_PRISON
static var chosen := false  # a choice made in the game (a key, the menu, a gate) beats the launch arguments


## The stage to build now: the one chosen, else the launch argument's, else the square prison.
static func current() -> Kind:
	if not chosen:
		var args := OS.get_cmdline_user_args()
		if "--gate-hall" in args or "--gate-hall-blockout" in args:
			kind = Kind.GATE_HALL
		elif "--desert" in args:
			kind = Kind.DESERT
		elif "--wall-test" in args:
			kind = Kind.WALL_TEST
		elif "--prison-square" in args:
			kind = Kind.SQUARE_PRISON
	return kind


## Builds the current stage.
static func make() -> Stage:
	match current():
		Kind.GATE_HALL:
			var hall := LowPolyPrison.new()
			hall.gate_hall = true
			return hall
		Kind.DESERT:
			return Desert.new()
		Kind.WALL_TEST:
			return WallTest.new()
	return LowPolyPrison.new()


## Dev key L: from the desert, the prison run from its first room; from the prison, the desert. True if it used the event.
static func handle_input(event: InputEvent, tree: SceneTree) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_L:
		return false
	if current() == Kind.DESERT:
		PrisonRun.begin()
		kind = Kind.SQUARE_PRISON
	else:
		PrisonRun.clear()
		kind = Kind.DESERT
	chosen = true
	tree.reload_current_scene()
	return true
