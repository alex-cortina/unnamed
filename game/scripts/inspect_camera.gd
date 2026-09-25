class_name InspectCamera
extends RefCounted
## Dev tool: a close orbit camera for judging the player model in the running game.
## Tab toggles it. Mouse wheel zooms, Q/E orbit, R/F tilt. The game keeps running,
## so he can still walk, swing and charge while you look. Keys 0-8 swap the model
## variant (0 = current, 1-8 = A-H) by reloading the scene; the view survives the swap.
## L swaps the stage between the dungeon and a daylight desert (desert.gd) the same way.

const VARIANT_KEYS: Dictionary[int, String] = {KEY_0: "", KEY_1: "a", KEY_2: "b", KEY_3: "c", KEY_4: "d", KEY_5: "e", KEY_6: "f", KEY_7: "g", KEY_8: "h"}
const ZOOM_MIN := 1.2
const ZOOM_MAX := 12.0
const ORBIT_SPEED := 1.6  # radians per second
const TILT_SPEED := 0.9
const TILT_MIN := -0.2
const TILT_MAX := 1.3
const LOOK_Y := 0.95
const FOV := 40.0

# static, so the view and the chosen model survive the scene reload on a model swap
static var active := false
static var variant := ""
static var variant_chosen := false  # a key press beats the --variant launch arg
static var desert := false
static var desert_chosen := false  # a key press beats the --desert launch arg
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
		if key.keycode == KEY_L:
			desert = not use_desert()
			desert_chosen = true
			tree.reload_current_scene()
			return true
		if VARIANT_KEYS.has(key.keycode):
			variant = VARIANT_KEYS[key.keycode]
			variant_chosen = true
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


## True when the desert is the stage: picked with L, else the --desert launch arg.
static func use_desert() -> bool:
	if not desert_chosen:
		desert = "--desert" in OS.get_cmdline_user_args()
	return desert


static func label() -> String:
	var model := "current" if variant == "" else variant.to_upper()
	return "Model: %s  ·  Tab inspect (wheel zoom, Q/E orbit, R/F tilt)  ·  1-8 models A-H, 0 current  ·  L desert/dungeon" % model
