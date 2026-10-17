class_name Main
extends Node
## Scene root: sets up the 3D view, builds the world (the stage StageSelect picks, the player, his spells), routes
## input, and runs every system in a fixed order each frame. The prison run's own parts in a room (its crystals, its
## fight) are RoomFlow's; the dev tools are the F1 menu (DebugAbilities), the inspect camera (Tab) and keys 1-3, L.

const COVER_FRAMES := 2  # a new room's first frames, black (_create_view)
## The special's key (the sword special, or the element's: Lightning Rod), and a crystal's (RoomFlow.INTERACT_KEY): E
## and F (the user's call, 2026-10-14; they were Q and E).
const SPECIAL_KEY := KEY_E

## Debug only, set by the scripted demo (demo_driver.gd): keep the charge through focus
## changes and take input events from the demo alone.
var ignore_focus_loss := false
var demo_input_only := false

var _world: Node3D
var _camera: CameraRig
var _fire: ParticlePool
var _smoke: ParticlePool
var _stage: Stage  # the square prison, its gate hall, or the desert (StageSelect)
var _effects: Effects
var _wizard: Wizard
var _pose_tool: PoseTool
var _caster: Caster
var _rocks: Rocks
var _viewer: ModelViewer  # debug only (--model-view)
var _recorder: FlightRecorder  # dev tool: the last seconds of play, saved with F8
var _health_bar: HealthBar
var _mouse := Vector2.ZERO
var _time := 0.0
var _transitioning := false
var _game_over: GameOverScreen
var _abilities: ElementalAbilities
var _rooms: RoomFlow  # the prison run in this room: its crystals and its fight
var _cover: ColorRect  # black over the 3D view for its first frames (_create_view)
var _cover_left := 0


func _ready() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	_world = _create_view()

	_camera = CameraRig.new()
	_world.add_child(_camera)
	_camera.make_current()
	_add_resolve_pass()

	_fire = ParticlePool.new(3000, Mats.PARTICLE_FIRE, Mats.ORDER_FIRE)
	_smoke = ParticlePool.new(1600, Mats.PARTICLE_SMOKE, Mats.ORDER_SMOKE)  # (room for Winter Form's blizzard)
	_world.add_child(_fire)
	_world.add_child(_smoke)

	_stage = StageSelect.make()
	_world.add_child(_stage)
	_camera.limit_to_yard = _stage.camera_yard_limited()

	_effects = Effects.new(_fire, _smoke)
	_world.add_child(_effects)
	_effects.shake_requested.connect(_camera.add_shake)

	_wizard = Wizard.new()
	_caster = Caster.new()
	_caster.rock_unlocked = not (_stage is LowPolyPrison) or (_stage as LowPolyPrison).gate_hall
	_wizard.camera = _camera
	_wizard.caster = _caster
	_wizard.obstacles = _stage.obstacles
	_wizard.stage = _stage
	_wizard.walk_bounds = _stage.movement_bounds()
	_wizard.position = _stage.player_spawn()
	if _stage is LowPolyPrison and PrisonRun.active:
		_wizard.health = PrisonRun.health
		_wizard.max_health = PrisonRun.max_health
		_wizard.mana = _wizard.max_mana   # (full in every new room: the user's call)
		_caster.rock_unlocked = PrisonRun.rock_unlocked
		if PrisonRun.arriving and not (_stage as LowPolyPrison).gate_hall:
			_wizard.position = Vector3(-5.5, 0, 0)
		PrisonRun.arriving = false
	_world.add_child(_wizard)
	_wizard.died.connect(_show_game_over)
	_stage.focus = _wizard
	if not _camera.limit_to_yard:
		_camera.start_at(_wizard.position)
	_caster.wizard = _wizard
	_caster.effects = _effects
	_caster.fire = _fire
	_caster.camera_rig = _camera
	_world.add_child(_caster)
	_rocks = Rocks.new()
	_rocks.smoke = _smoke
	_rocks.stage = _stage
	_rocks.camera = _camera
	_world.add_child(_rocks)
	_caster.rocks = _rocks
	_abilities = ElementalAbilities.new()
	_abilities.wizard = _wizard
	_abilities.caster = _caster
	_abilities.stage = _stage
	_abilities.fire = _fire
	_abilities.smoke = _smoke
	_wizard.abilities = _abilities
	_world.add_child(_abilities)
	var debug_menu := DebugAbilities.new()   # (dev tool, key F1: every ability, click to take it; the dev settings)
	debug_menu.abilities = _abilities
	debug_menu.caster = _caster
	debug_menu.wizard = _wizard
	debug_menu.spawn_zombie = _spawn_zombie
	debug_menu.spawn_shackled = _spawn_shackled
	add_child(debug_menu)
	_pose_tool = PoseTool.new()   # (dev tool, key C: pose the bodies on screen)
	add_child(_pose_tool)
	_rooms = RoomFlow.new()
	_rooms.world = _world
	_rooms.wizard = _wizard
	_rooms.caster = _caster
	_rooms.camera = _camera
	_rooms.abilities = _abilities
	_rooms.arena = _stage as LowPolyPrison
	add_child(_rooms)

	_add_health_bar()
	_rooms.start_encounter()
	_mouse = get_viewport().get_visible_rect().size / 2.0

	_recorder = FlightRecorder.new()
	_recorder.probes.append(func() -> String: return "aim (%.2f, %.2f)" % [_camera.aim_point.x, _camera.aim_point.z])
	_recorder.probes.append(_wizard.debug_state)
	add_child(_recorder)

	var args := OS.get_cmdline_user_args()
	if "--demo" in args:
		add_child(DemoDriver.new())
	if "--model-view" in args:
		ignore_focus_loss = true
		demo_input_only = true
		_viewer = ModelViewer.new(_camera, _wizard, _caster)
		add_child(_viewer)


## The 3D view renders into a full-window SubViewport whose buffer holds finished
## sRGB values, exactly like the sketch's framebuffer (see shaders/common.gdshaderinc).
## HDR 2D keeps Godot from converting those values again on the way out, and the
## linear tone mapper leaves them alone; the shaders do the sketch's ACES themselves.
func _create_view() -> Node3D:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(container)

	# a new SubViewport's first frame can show its texture before anything is drawn in it (the graphics card's
	# leftover memory: a purple garble, the user saw it between rooms), so black covers it for COVER_FRAMES
	var cover := ColorRect.new()
	cover.color = Color.BLACK
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cover)
	_cover = cover
	_cover_left = COVER_FRAMES
	RenderingServer.frame_post_draw.connect(_count_cover)

	var view := SubViewport.new()
	view.use_hdr_2d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.handle_input_locally = false
	container.add_child(view)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK  # the resolve pass paints the sketch's clear color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	env.ambient_light_energy = 0.0  # hemisphere ambient comes from the materials
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = false  # FogExp2 is applied by the shaders
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.glow_enabled = true  # (bloom: the brightest spots, the sunlit stone, spill a soft glow round them)
	env.glow_hdr_threshold = 0.72
	env.glow_hdr_scale = 1.2
	env.glow_intensity = 0.55
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 0.0)
	env.set_glow_level(2, 0.6)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(4, 0.8)
	env.set_glow_level(5, 0.5)
	var we := WorldEnvironment.new()
	we.environment = env
	view.add_child(we)

	var world := Node3D.new()
	world.name = "World"
	view.add_child(world)
	return world


func _count_cover() -> void:
	_cover_left -= 1
	if _cover_left > 0:
		return
	RenderingServer.frame_post_draw.disconnect(_count_cover)
	_cover.queue_free()


func _exit_tree() -> void:
	if RenderingServer.frame_post_draw.is_connected(_count_cover):
		RenderingServer.frame_post_draw.disconnect(_count_cover)


## Full-screen quad, drawn first among transparent things, that turns the lit scene
## into the sketch's final colors.
func _add_resolve_pass() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = Mats.RESOLVE
	mat.render_priority = Mats.ORDER_RESOLVE
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	mi.position = Vector3(0, 0, -1)
	_camera.add_child(mi)


## The player's health bar, bottom left, and his mana bar, bottom right (health_bar.gd); the enemies' (enemy_bars.gd).
func _add_health_bar() -> void:
	var layer := CanvasLayer.new()
	_health_bar = HealthBar.new()
	_health_bar.wizard = _wizard
	layer.add_child(_health_bar)
	var mana_bar := HealthBar.new()
	mana_bar.wizard = _wizard
	mana_bar.mana = true
	layer.add_child(mana_bar)
	var enemy_bars := EnemyBars.new()   # (the enemies' bars, under them: enemy_bars.gd)
	enemy_bars.camera = _camera
	layer.add_child(enemy_bars)
	layer.move_child(enemy_bars, 0)   # (under the player's own bars)
	add_child(layer)


## Key 1 (dev tool): stands a new zombie in front of the player; each press adds one.
func _spawn_zombie() -> void:
	var zombie := Zombie.new()
	zombie.target = _wizard
	_world.add_child(zombie)
	zombie.place(_wizard.position, _camera.aim_point)
	if _rooms.encounter != null:
		zombie.arena = _stage as LowPolyPrison
		zombie.position = zombie.arena.constrain_enemy(_wizard.position, zombie.position)
		_rooms.encounter.track(zombie)


## Key 2 (dev tool): stands a new Shackled in front of the player; each press adds one.
func _spawn_shackled() -> void:
	var shackled := Shackled.new()
	shackled.target = _wizard
	_world.add_child(shackled)
	shackled.place(_wizard.position, _camera.aim_point)
	if _rooms.encounter != null:
		shackled.arena = _stage as LowPolyPrison
		shackled.position = shackled.arena.constrain_enemy(_wizard.position, shackled.position)


## Key P (dev tool): the pose tool on the wanderer and every enemy on screen.
func _open_pose_tool() -> void:
	if _pose_tool.open(_camera, _wizard):
		_clear_gameplay_input()


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning or _game_over != null or _wizard.health <= 0.0:
		return
	if demo_input_only and event.device != DemoDriver.DEVICE:
		return  # recording: ignore the real mouse and keyboard
	if event is InputEventKey and (event as InputEventKey).keycode == KEY_ESCAPE and (event as InputEventKey).pressed 			and not (event as InputEventKey).echo:   # (the spell pickup's own Esc closes its window first)
		_return_to_menu()
		return
	if _rooms.choosing() or _rooms.handle_input(event):
		return
	if InspectCamera.handle_input(event) or StageSelect.handle_input(event, get_tree()):
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			var destination := _gate_target(click.position, true)
			if destination >= 0:
				_transition_prison(destination)
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_1:   # (dev tool: a zombie in front of him)
			_spawn_zombie()
			return
		if key.pressed and not key.echo and key.keycode == KEY_2:   # (dev tool: a Shackled in front of him)
			_spawn_shackled()
			return
		if key.pressed and not key.echo and key.keycode == PoseTool.OPEN_KEY:   # (dev tool: freeze the bodies on screen to pose them: pose_tool.gd)
			_open_pose_tool()
			return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_mouse = motion.position
		# safety net: if the right-button release was missed (e.g. released outside the window), throw now
		if _caster.charged_spell() and _caster.charging and (motion.button_mask & MOUSE_BUTTON_MASK_RIGHT) == 0:
			_caster.release_charge()
		return
	if _wizard.grabbed() and (event.is_action_pressed("swing") or event.is_action_pressed("dash")
			or event.is_action_pressed("charge") or (event is InputEventKey and (event as InputEventKey).keycode == SPECIAL_KEY)):
		return  # (the Shackled's chain has him: Wizard.grab)
	if event.is_action_pressed("swing"):
		_wizard.request_swing()
	elif event is InputEventKey and (event as InputEventKey).keycode == SPECIAL_KEY and (event as InputEventKey).pressed \
			and not (event as InputEventKey).echo and not InspectCamera.active:   # (the special: the sword's, or the
		_abilities.press_special()                                       # element's; E moves the inspect camera)
	elif event.is_action_pressed("charge"):
		_abilities.press_cast()
	elif event.is_action_released("charge"):
		_abilities.release_cast()
	elif event.is_action_pressed("dash"):
		_wizard.request_dash()


func _notification(what: int) -> void:
	# losing focus mid-charge fizzles the charge instead of lobbing it at a stale aim point
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not ignore_focus_loss and _caster != null:
		for action: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
			Input.action_release(action)
		_caster.cancel_charge()


func _process(delta: float) -> void:
	if _transitioning:
		return
	if _wizard.health <= 0.0:
		_show_game_over()
		return
	var dt := minf(delta, 0.05)
	_time += dt

	_camera.tick(dt, _time, _wizard.position)
	_camera.update_aim(_mouse)
	var aim := _camera.aim_point if _viewer == null else _viewer.tick(dt)
	InspectCamera.tick(dt, _camera, _wizard.position)
	_wizard.tick(dt, _time, aim)
	_caster.tick(dt, _time)
	_abilities.tick(dt)
	_rocks.tick(dt)
	_stage.tick(dt, _time)
	_effects.tick(dt, _time)
	_wizard.tick_ghosts(dt)
	_fire.tick(dt)
	_smoke.tick(dt)
	if _stage is LowPolyPrison:
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if _gate_target(_mouse) >= 0 else Input.CURSOR_CROSS)


func _show_game_over() -> void:
	if _game_over != null or _transitioning:
		return
	_rooms.cancel_choices()
	_wizard.vel = Vector3.ZERO
	_caster.cancel_charge()
	_clear_gameplay_input()
	if _rooms.encounter != null:
		_rooms.encounter._process(0.0)
	_stop_game_audio(self)
	_game_over = GameOverScreen.new()
	_game_over.room_number = PrisonRun.room_number
	_game_over.restart_requested.connect(_restart_run)
	add_child(_game_over)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	get_tree().paused = true


func _clear_gameplay_input() -> void:
	for action: StringName in [&"move_up", &"move_down", &"move_left", &"move_right", &"swing", &"charge", &"dash"]:
		Input.action_release(action)


func _stop_game_audio(node: Node) -> void:
	if node is AudioStreamPlayer:
		(node as AudioStreamPlayer).stop()
	elif node is AudioStreamPlayer3D:
		(node as AudioStreamPlayer3D).stop()
	for child in node.get_children():
		_stop_game_audio(child)


## Live mode's F5 (LiveReload): this room built again, the run going on as it was (his health, mana and spells), for
## code that runs only as a room is built.
func rebuild_room() -> void:
	if _transitioning:
		return
	_transitioning = true
	if PrisonRun.active:
		PrisonRun.health = _wizard.health
		PrisonRun.max_health = _wizard.max_health
		PrisonRun.mana = _wizard.mana
		PrisonRun.rock_unlocked = _caster.rock_unlocked
	if _pose_tool.active:
		_pose_tool.close()
	_clear_gameplay_input()
	InspectCamera.active = false
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()


func _restart_run() -> void:
	if _transitioning or _game_over == null:
		return
	_transitioning = true
	_restart_from_cell.call_deferred()


func _restart_from_cell() -> void:
	_clear_gameplay_input()
	PrisonRun.begin()
	StageSelect.kind = StageSelect.Kind.SQUARE_PRISON
	StageSelect.chosen = true
	InspectCamera.active = false
	Engine.time_scale = 1.0
	get_tree().paused = false
	var error := get_tree().change_scene_to_file("res://main.tscn")
	if error != OK:
		get_tree().paused = true
		_transitioning = false
		_game_over.allow_retry()
		push_error("Could not restart the run: %s" % error)


## Esc: back to the main menu, at once (for now, with no question). The run ends.
func _return_to_menu() -> void:
	_transitioning = true
	_rooms.cancel_choices()
	_wizard.vel = Vector3.ZERO
	_caster.cancel_charge()
	_clear_gameplay_input()
	_open_menu.call_deferred()


func _open_menu() -> void:
	InspectCamera.active = false
	Engine.time_scale = 1.0
	get_tree().paused = false
	SpellswornStartMenu.asked_for = true
	var error := get_tree().change_scene_to_file("res://start_menu.tscn")
	if error == OK:
		PrisonRun.clear()
	else:
		SpellswornStartMenu.asked_for = false
		_transitioning = false
		push_error("Could not open the main menu: %s" % error)


func _gate_target(point: Vector2, include_locked: bool = false) -> int:
	if _transitioning or InspectCamera.active or get_tree().paused or _wizard.health <= 0.0 or not (_stage is LowPolyPrison):
		return -1
	if not include_locked and _rooms.encounter != null and not _rooms.encounter.can_exit():
		return -1
	return (_stage as LowPolyPrison).gate_destination(point, _camera)


func _transition_prison(destination: int) -> void:
	if _transitioning or InspectCamera.active or get_tree().paused or _wizard.health <= 0.0:
		return
	if _rooms.encounter != null and (not _rooms.encounter.can_exit() or destination != StageSelect.Kind.GATE_HALL):
		return
	if destination != StageSelect.Kind.SQUARE_PRISON and destination != StageSelect.Kind.GATE_HALL:
		return
	_transitioning = true
	if not PrisonRun.active:
		PrisonRun.begin()
	PrisonRun.health = _wizard.health
	PrisonRun.max_health = _wizard.max_health
	PrisonRun.mana = _wizard.mana
	PrisonRun.rock_unlocked = _caster.rock_unlocked
	PrisonRun.arriving = true
	_wizard.vel = Vector3.ZERO
	_caster.cancel_charge()
	_enter_prison_room.call_deferred(destination)


func _enter_prison_room(destination: int) -> void:
	var previous := StageSelect.kind
	var previous_room := PrisonRun.room_number
	var finished := _rooms.encounter != null and PrisonRun.room_number == PrisonRun.ENEMY_COUNTS.size()
	if _rooms.encounter != null and not finished:
		PrisonRun.room_number += 1
	StageSelect.kind = destination as StageSelect.Kind
	StageSelect.chosen = true
	var error := get_tree().change_scene_to_file("res://start_menu.tscn" if finished else "res://main.tscn")
	if error == OK and finished:
		PrisonRun.clear()
	if error != OK:
		PrisonRun.room_number = previous_room
		StageSelect.kind = previous
		PrisonRun.arriving = false
		_transitioning = false
		push_error("Could not enter the prison room: %s" % error)
