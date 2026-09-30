class_name InspectCamera
extends RefCounted
## Dev tool: a close orbit camera for judging the player model in the running game.
## Tab toggles it. Mouse wheel zooms, Q/E orbit, R/F tilt. The game keeps running,
## so he can still walk, swing and charge while you look. L swaps the stage between the
## prison yard, desert, Cloister, square prison, and opening cells by reloading the scene; the view survives the swap.

const ZOOM_MIN := 1.2
const ZOOM_MAX := 12.0
const ORBIT_SPEED := 1.6  # radians per second
const TILT_SPEED := 0.9
const TILT_MIN := -0.2
const TILT_MAX := 1.3
const LOOK_Y := 0.95
const FOV := 40.0

# static, so the view survives the scene reload on a stage swap
static var active := false
enum StageKind { PRISON, DESERT, CLOISTER, SQUARE_PRISON, CELL_BLOCK, GATE_HALL }
static var stage_kind: StageKind = StageKind.PRISON
static var stage_chosen := false  # a key press beats launch arguments
static var blockout := true  # level 1 as its blockout (Blockout), not the real art: key B
static var yaw := 0.0
static var tilt := 0.25
static var dist := 3.0


## Handles the dev keys. Returns true when the event was used.
static func handle_input(event: InputEvent, tree: SceneTree) -> bool:
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return false
		if key.keycode == KEY_TAB:
			active = not active
			return true
		if key.keycode == KEY_B:
			PrisonRun.clear()
			blockout = not blockout
			tree.reload_current_scene()
			return true
		if key.keycode == KEY_L:
			PrisonRun.clear()
			stage_kind = next_stage(current_stage())
			stage_chosen = true
			tree.reload_current_scene()
			return true
	elif event is InputEventMouseButton and active:
		var button := event as InputEventMouseButton
		if not button.pressed:
			return false
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(ZOOM_MIN, dist * 0.9)
			return true
		if button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(ZOOM_MAX, dist / 0.9)
			return true
	return false


## Moves the camera to the orbit around `center` when active. Call after the game
## camera's own update.
static func tick(dt: float, camera: CameraRig, center: Vector3) -> void:
	if not active:
		return
	if Input.is_key_pressed(KEY_Q):
		yaw -= ORBIT_SPEED * dt
	if Input.is_key_pressed(KEY_E):
		yaw += ORBIT_SPEED * dt
	if Input.is_key_pressed(KEY_R):
		tilt = minf(TILT_MAX, tilt + TILT_SPEED * dt)
	if Input.is_key_pressed(KEY_F):
		tilt = maxf(TILT_MIN, tilt - TILT_SPEED * dt)
	var look := center + Vector3(0, LOOK_Y, 0)
	var eye := look + Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt)) * dist
	camera.close_up(eye, look, FOV)  # perspective while active; the game camera takes over again after


## A stage choice survives scene reloads; a launch argument selects only the initial stage.
static func current_stage() -> StageKind:
	if not stage_chosen:
		var args := OS.get_cmdline_user_args()
		if "--gate-hall" in args or "--gate-hall-blockout" in args:
			stage_kind = StageKind.GATE_HALL
		elif "--cell-block" in args or "--cell-block-blockout" in args:
			stage_kind = StageKind.CELL_BLOCK
		elif "--prison-square" in args:
			stage_kind = StageKind.SQUARE_PRISON
		elif "--cloister" in args:
			stage_kind = StageKind.CLOISTER
		elif "--desert" in args:
			stage_kind = StageKind.DESERT
	return stage_kind


static func next_stage(current: StageKind) -> StageKind:
	match current:
		StageKind.PRISON:
			return StageKind.DESERT
		StageKind.DESERT:
			return StageKind.CLOISTER
		StageKind.CLOISTER:
			return StageKind.SQUARE_PRISON
		StageKind.SQUARE_PRISON:
			return StageKind.CELL_BLOCK
		StageKind.CELL_BLOCK:
			return StageKind.GATE_HALL
	return StageKind.PRISON


static func use_desert() -> bool:
	return current_stage() == StageKind.DESERT


static func use_cloister() -> bool:
	return current_stage() == StageKind.CLOISTER


static func use_square_prison() -> bool:
	return current_stage() == StageKind.SQUARE_PRISON


static func use_cell_block() -> bool:
	return current_stage() == StageKind.CELL_BLOCK


static func use_gate_hall() -> bool:
	return current_stage() == StageKind.GATE_HALL


static func label() -> String:
	return "Tab inspect (wheel zoom, Q/E orbit, R/F tilt)  ·  L yard/desert/cloister/square prison/cell block/gate hall  ·  B blockout/art  ·  T (blockout) tall/low front walls  ·  I (blockout) ivy on/off"
