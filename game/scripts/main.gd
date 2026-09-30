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
		_caster.rock_unlocked = PrisonRun.rock_unlocked
		if PrisonRun.arriving and not (_stage as LowPolyPrison).gate_hall:
			_wizard.position = Vector3(-5.5, 0, 0)
		PrisonRun.arriving = false
	_world.add_child(_wizard)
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
	_world.add_child(_rocks)
	_caster.rocks = _rocks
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


## The player's health bar, bottom left, and his mana bar, bottom right (health_bar.gd).
func _add_health_bar() -> void:
	var layer := CanvasLayer.new()
	_health_bar = HealthBar.new()
	_health_bar.wizard = _wizard
	layer.add_child(_health_bar)
	var mana_bar := HealthBar.new()
	mana_bar.wizard = _wizard
	mana_bar.mana = true
	layer.add_child(mana_bar)
	add_child(layer)


func _update_hint() -> void:
	if _hint == null:
		return
	var cam := "old" if CameraRig.old_camera else "Hades"
	_hint.text = HINT + "\n1 zombie  ·  2 hurt, 3 heal  ·  F8 save recording  ·  " + InspectCamera.label() + "  ·  C camera (%s)" % cam


## Key 1 (dev tool): stands a new zombie in front of the player; each press adds one.
func _spawn_zombie() -> void:
	var zombie := Zombie.new()
	zombie.target = _wizard
	_world.add_child(zombie)
	zombie.place(_wizard.position, _camera.aim_point)


## Key C: swaps the Hades camera and the old perspective one (see CameraRig).
func _toggle_camera() -> void:
	CameraRig.old_camera = not CameraRig.old_camera
	_stage.set_cutaway(not CameraRig.old_camera)
	_update_hint()


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if demo_input_only and event.device != DemoDriver.DEVICE:
		return  # recording: ignore the real mouse and keyboard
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
			var destination := _gate_target(click.position)
			if destination >= 0:
				_transition_prison(destination)
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_C:
			_toggle_camera()
			return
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
		if Caster.FIRE and _caster.charging and (motion.button_mask & MOUSE_BUTTON_MASK_RIGHT) == 0:
			_caster.release_charge()
		return
	if event.is_action_pressed("swing"):
		_wizard.request_swing()
	elif event.is_action_pressed("charge"):
		if Caster.FIRE:
			_caster.start_charge()
		else:
			_caster.throw_rock()
	elif event.is_action_released("charge"):
		if Caster.FIRE:
			_caster.release_charge()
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
	var dt := minf(delta, 0.05)
	_time += dt

	_camera.tick(dt, _time, _wizard.position)
	_camera.update_aim(_mouse)
	var aim := _camera.aim_point if _viewer == null else _viewer.tick(dt)
	InspectCamera.tick(dt, _camera, _wizard.position)
	_wizard.tick(dt, _time, aim)
	_caster.tick(dt, _time)
	_rocks.tick(dt)
	_stage.tick(dt, _time)
	_effects.tick(dt, _time)
	_wizard.tick_ghosts(dt)
	_fire.tick(dt)
	_smoke.tick(dt)
	_stage.update_lights()
	if _stage is LowPolyPrison:
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if _gate_target(_mouse) >= 0 else Input.CURSOR_CROSS)


func _gate_target(point: Vector2) -> int:
	if _transitioning or InspectCamera.active or get_tree().paused or _wizard.health <= 0.0 or not (_stage is LowPolyPrison):
		return -1
	return (_stage as LowPolyPrison).gate_destination(point, _camera)


func _transition_prison(destination: int) -> void:
	if _transitioning or get_tree().paused or _wizard.health <= 0.0:
		return
	if destination != InspectCamera.StageKind.SQUARE_PRISON and destination != InspectCamera.StageKind.GATE_HALL:
		return
	_transitioning = true
	if not PrisonRun.active:
		PrisonRun.begin()
	PrisonRun.health = _wizard.health
	PrisonRun.max_health = _wizard.max_health
	PrisonRun.rock_unlocked = _caster.rock_unlocked
	PrisonRun.arriving = true
	_wizard.vel = Vector3.ZERO
	_caster.cancel_charge()
	_enter_prison_room.call_deferred(destination)


func _enter_prison_room(destination: int) -> void:
	var previous := InspectCamera.stage_kind
	InspectCamera.stage_kind = destination as InspectCamera.StageKind
	InspectCamera.stage_chosen = true
	var error := get_tree().change_scene_to_file("res://main.tscn")
	if error != OK:
		InspectCamera.stage_kind = previous
		PrisonRun.arriving = false
		_transitioning = false
		push_error("Could not enter the prison room: %s" % error)
