class_name Main
extends Node
## Scene root: sets up the 3D view, builds the world, routes input, and runs every
## system in the sketch's order.

const SHOW_HINT := false  # the controls hint along the bottom of the screen (off: the user wants the screen clean)
const HINT := "WASD move · Mouse aim · LMB sword · RMB rock throw · Space dodge"

## Debug only, set by the scripted demo (demo_driver.gd): keep the charge through focus
## changes and take input events from the demo alone.
var ignore_focus_loss := false
var demo_input_only := false

var _world: Node3D
var _camera: CameraRig
var _fire: ParticlePool
var _smoke: ParticlePool
var _stage: Stage  # level 1's prison yard, Desert, Cloister, square prison or opening cells (dev tool, key L)
var _effects: Effects
var _wizard: Wizard
var _caster: Caster
var _rocks: Rocks
var _viewer: ModelViewer  # debug only (--model-view)
var _recorder: FlightRecorder  # dev tool: the last seconds of play, saved with F8
var _hint: Label
var _health_bar: HealthBar
var _earth_pickup: EarthSpellPickup
var _mouse := Vector2.ZERO
var _time := 0.0
var _transitioning := false
var _encounter: PrisonEncounter
var _game_over: GameOverScreen
var _abilities: ElementalAbilities
var _room_reward: EarthSpellPickup
var _prepared_room_reward: EarthSpellPickup


func _ready() -> void:
	Lights.all.clear()  # drop the lights of the scene before a reload (model swap, stage swap)
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	_world = _create_view()

	_camera = CameraRig.new()
	_world.add_child(_camera)
	_camera.make_current()
	_add_resolve_pass()

	_fire = ParticlePool.new(3000, Mats.PARTICLE_FIRE, Mats.ORDER_FIRE)
	_smoke = ParticlePool.new(400, Mats.PARTICLE_SMOKE, Mats.ORDER_SMOKE)
	_world.add_child(_fire)
	_world.add_child(_smoke)

	if InspectCamera.use_gate_hall():
		var hall := LowPolyPrison.new()
		hall.gate_hall = true
		_stage = hall
	elif InspectCamera.use_cell_block():
		_stage = OpeningCellBlock.new()
	elif InspectCamera.use_square_prison():
		_stage = LowPolyPrison.new()
	elif InspectCamera.use_cloister():
		_stage = Cloister.new()
	elif InspectCamera.use_desert():
		_stage = Desert.new()
	elif InspectCamera.blockout:
		_stage = Blockout.new()
	else:
		_stage = Room.new()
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
	_wizard.abilities = _abilities
	_world.add_child(_abilities)
	var debug_menu := DebugAbilities.new()   # (dev tool, key F1: every ability, click to take it)
	debug_menu.abilities = _abilities
	debug_menu.caster = _caster
	add_child(debug_menu)
	if _stage is LowPolyPrison and not (_stage as LowPolyPrison).gate_hall and not _caster.rock_unlocked:
		var crystal := EarthCrystal.new()
		crystal.position = (_stage as LowPolyPrison).crystal_spawn()
		_world.add_child(crystal)
		_earth_pickup = EarthSpellPickup.new()
		_earth_pickup.player = _wizard
		_earth_pickup.caster = _caster
		_earth_pickup.camera = _camera
		_earth_pickup.crystal = crystal
		add_child(_earth_pickup)

	if SHOW_HINT:
		_add_hint()
	_add_health_bar()
	if _stage is LowPolyPrison and PrisonRun.active:
		_encounter = PrisonEncounter.new()
		_encounter.player = _wizard
		_encounter.arena = _stage as LowPolyPrison
		_encounter.world = _world
		_encounter.room_cleared.connect(_spawn_room_reward)
		_prepare_room_reward()
		add_child(_encounter)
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


func _add_hint() -> void:
	var layer := CanvasLayer.new()
	var label := Label.new()
	_hint = label
	_update_hint()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "monospace"])
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(220.0 / 255.0, 210.0 / 255.0, 200.0 / 255.0, 0.28))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.offset_left = 12
	label.offset_bottom = -10
	label.offset_top = -10
	layer.add_child(label)
	add_child(layer)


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


func _update_hint() -> void:
	if _hint == null:
		return
	var cam := "old" if CameraRig.old_camera else "Hades"
	_hint.text = HINT + "\n1 zombie  ·  2 hurt, 3 heal  ·  F8 save recording  ·  " + InspectCamera.label() + "  ·  C camera (%s)" % cam \
		+ "  ·  F1 abilities  ·  J swing sound (%d of 8)  ·  K its speed (%s)" % [WandererSkinned.whoosh_pick + 1,
		"set by the swing" if WandererSkinned.whoosh_steered else "its own"] \
		+ "  ·  O steel layer (%s)" % ("on" if WandererSkinned.slice_on else "off")


## Key 1 (dev tool): stands a new zombie in front of the player; each press adds one.
func _spawn_zombie() -> void:
	var zombie := Zombie.new()
	zombie.target = _wizard
	_world.add_child(zombie)
	zombie.place(_wizard.position, _camera.aim_point)
	if _encounter != null:
		zombie.arena = _stage as LowPolyPrison
		zombie.position = zombie.arena.constrain_enemy(_wizard.position, zombie.position)
		_encounter.track(zombie)


## Key C: swaps the Hades camera and the old perspective one (see CameraRig).
func _toggle_camera() -> void:
	CameraRig.old_camera = not CameraRig.old_camera
	_stage.set_cutaway(not CameraRig.old_camera)
	_update_hint()


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning or _game_over != null or _wizard.health <= 0.0:
		return
	if demo_input_only and event.device != DemoDriver.DEVICE:
		return  # recording: ignore the real mouse and keyboard
	if _room_reward != null:
		if _room_reward.state == EarthSpellPickup.State.CHOOSING:
			return
		if event is InputEventKey:
			var reward_key := event as InputEventKey
			if (reward_key.keycode == KEY_E or reward_key.physical_keycode == KEY_E) and reward_key.pressed and not reward_key.echo:
				if _room_reward.try_interact(): return
	if _earth_pickup != null:
		if _earth_pickup.state == EarthSpellPickup.State.CHOOSING:
			return
		if event is InputEventKey:
			var interact := event as InputEventKey
			if (interact.keycode == KEY_E or interact.physical_keycode == KEY_E) and interact.pressed and not interact.echo:
				if _earth_pickup.try_interact():
					return
	if InspectCamera.handle_input(event, get_tree()):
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
		if key.pressed and not key.echo and key.keycode == KEY_C:
			_toggle_camera()
			return
		if key.pressed and not key.echo and key.keycode == KEY_J:   # (a test: the four swing sounds)
			WandererSkinned.whoosh_pick = (WandererSkinned.whoosh_pick + 1) % WandererSkinned.WHOOSHES.size()
			_update_hint()
		if key.pressed and not key.echo and key.keycode == KEY_O:   # (a test: the steel layer on the swings)
			WandererSkinned.slice_on = not WandererSkinned.slice_on
			_update_hint()
		if key.pressed and not key.echo and key.keycode == KEY_K:
			WandererSkinned.whoosh_steered = not WandererSkinned.whoosh_steered
			_update_hint()
		if key.pressed and not key.echo and key.keycode == KEY_1:
			_spawn_zombie()
			return
		if key.pressed and not key.echo and key.keycode == KEY_2:  # (dev tool: try the health bar)
			_wizard.take_damage(10.0)
			return
		if key.pressed and not key.echo and key.keycode == KEY_3:
			_wizard.heal_full()
			return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_mouse = motion.position
		# safety net: if the right-button release was missed (e.g. released outside the window), throw now
		if _caster.uses_fire() and _caster.charging and (motion.button_mask & MOUSE_BUTTON_MASK_RIGHT) == 0:
			_caster.release_charge()
		return
	if event.is_action_pressed("swing"):
		_wizard.request_swing()
	elif event is InputEventKey and (event as InputEventKey).keycode == KEY_Q and (event as InputEventKey).pressed \
			and not (event as InputEventKey).echo and not InspectCamera.active:   # (Q orbits the inspect camera)
		_wizard.request_special()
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
	_stage.update_lights()
	if _stage is LowPolyPrison:
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if _gate_target(_mouse) >= 0 else Input.CURSOR_CROSS)


## Load the chosen model, upload its resources, and build its menu during room setup.
## The last-enemy callback only reveals these existing nodes.
func _prepare_room_reward() -> void:
	var element := ElementCatalog.ELEMENTS[randi_range(0, ElementCatalog.ELEMENTS.size() - 1)]
	var crystal := EarthCrystal.new()
	crystal.element = element
	crystal.position = Vector3.ZERO
	crystal.hide()
	_world.add_child(crystal)
	crystal.set_process(false)
	_prepared_room_reward = EarthSpellPickup.new()
	_prepared_room_reward.element = element
	_prepared_room_reward.abilities = _abilities
	_prepared_room_reward.player = _wizard
	_prepared_room_reward.caster = _caster
	_prepared_room_reward.camera = _camera
	_prepared_room_reward.crystal = crystal
	_prepared_room_reward.claimed.connect(_encounter.claim_reward)
	_prepared_room_reward.hide()
	add_child(_prepared_room_reward)
	_prepared_room_reward.process_mode = Node.PROCESS_MODE_DISABLED


func _spawn_room_reward() -> void:
	if _room_reward != null or _wizard.health <= 0.0 or _prepared_room_reward == null:
		return
	_room_reward = _prepared_room_reward
	_prepared_room_reward = null
	_room_reward.crystal.show()
	_room_reward.crystal.set_process(true)
	_room_reward.show()
	_room_reward.process_mode = Node.PROCESS_MODE_ALWAYS
	_abilities.burst(Vector3(0, 1.2, 0), _room_reward.element, 24)


func _show_game_over() -> void:
	if _game_over != null or _transitioning:
		return
	if _earth_pickup != null and _earth_pickup.state == EarthSpellPickup.State.CHOOSING:
		_earth_pickup.cancel()
	if _room_reward != null and _room_reward.state == EarthSpellPickup.State.CHOOSING:
		_room_reward.cancel()
	_wizard.vel = Vector3.ZERO
	_caster.cancel_charge()
	_clear_gameplay_input()
	if _encounter != null:
		_encounter._process(0.0)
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


func _restart_run() -> void:
	if _transitioning or _game_over == null:
		return
	_transitioning = true
	_restart_from_cell.call_deferred()


func _restart_from_cell() -> void:
	_clear_gameplay_input()
	PrisonRun.begin()
	InspectCamera.stage_kind = InspectCamera.StageKind.SQUARE_PRISON
	InspectCamera.stage_chosen = true
	InspectCamera.active = false
	CameraRig.old_camera = false
	Engine.time_scale = 1.0
	get_tree().paused = false
	var error := get_tree().change_scene_to_file("res://main.tscn")
	if error != OK:
		get_tree().paused = true
		_transitioning = false
		_game_over.allow_retry()
		push_error("Could not restart the run: %s" % error)


func _gate_target(point: Vector2, include_locked: bool = false) -> int:
	if _transitioning or InspectCamera.active or get_tree().paused or _wizard.health <= 0.0 or not (_stage is LowPolyPrison):
		return -1
	if not include_locked and _encounter != null and not _encounter.can_exit():
		return -1
	return (_stage as LowPolyPrison).gate_destination(point, _camera)


func _transition_prison(destination: int) -> void:
	if _transitioning or InspectCamera.active or get_tree().paused or _wizard.health <= 0.0:
		return
	if _encounter != null and (not _encounter.can_exit() or destination != InspectCamera.StageKind.GATE_HALL):
		return
	if destination != InspectCamera.StageKind.SQUARE_PRISON and destination != InspectCamera.StageKind.GATE_HALL:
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
	var previous := InspectCamera.stage_kind
	var previous_room := PrisonRun.room_number
	var finished := _encounter != null and PrisonRun.room_number == PrisonRun.ENEMY_COUNTS.size()
	if _encounter != null and not finished:
		PrisonRun.room_number += 1
	InspectCamera.stage_kind = destination as InspectCamera.StageKind
	InspectCamera.stage_chosen = true
	var error := get_tree().change_scene_to_file("res://start_menu.tscn" if finished else "res://main.tscn")
	if error == OK and finished:
		PrisonRun.clear()
	if error != OK:
		PrisonRun.room_number = previous_room
		InspectCamera.stage_kind = previous
		PrisonRun.arriving = false
		_transitioning = false
		push_error("Could not enter the prison room: %s" % error)
