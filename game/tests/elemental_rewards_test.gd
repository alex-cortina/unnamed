extends SceneTree

var _checks := 0
var _failures := 0
var _main: Main

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(message)

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _enemy(at: Vector3) -> Zombie:
	var zombie := Zombie.new()
	zombie.target = _main._wizard
	zombie.arena = _main._stage as LowPolyPrison
	zombie.position = at
	zombie.health = 1000.0
	_main._world.add_child(zombie)
	zombie._state = Zombie.State.RUN
	zombie.set_process(false)
	return zombie

func _remove_enemies() -> void:
	for node in get_nodes_in_group(&"enemies"):
		node.free()

func _capture(name: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	await _frames(3)
	RenderingServer.force_draw()
	_check(root.get_texture().get_image().save_png("res://../art/low-poly-prison/" + name + ".png") == OK, "Capture failed")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	PrisonRun.begin()
	StageSelect.kind = StageSelect.Kind.SQUARE_PRISON
	StageSelect.chosen = true
	_check(change_scene_to_file("res://main.tscn") == OK, "Load failed")
	await _frames(4)
	_main = current_scene as Main
	_main.ignore_focus_loss = true
	_main.demo_input_only = true
	_main.set_process(false)
	_main._rooms.encounter.set_process(false)
	var initial := get_first_node_in_group(&"enemies") as Zombie
	initial._hurt(1000.0, Vector3.ZERO)
	await _frames(2)
	_check(_main._rooms.room_reward != null and _main._rooms.room_reward._options.size() == ElementCatalog.slots_of(_main._rooms.room_reward.element).size(), "No reward after last kill")  # (3, or 4 with a special spell: water's Maelstrom)
	_check(not _main._rooms.encounter.can_exit() and not _main._rooms.encounter._music.playing, "Reward gate or cutoff incorrect")
	var reward := _main._rooms.room_reward
	_check(ElementCatalog.ELEMENTS.has(reward.element), "Invalid random element")
	_check(not reward.try_interact(), "Reward collected remotely")
	_main._wizard.position = Vector3.ZERO
	_check(reward.try_interact() and paused, "Reward did not pause when collected")
	var fixed_element := reward.element
	reward.cancel()
	_check(not paused and reward.state == EarthSpellPickup.State.AVAILABLE and reward.element == fixed_element, "Cancel rerolled/consumed reward")
	_check(reward.try_interact(), "Reward could not reopen")
	reward.choose_element(0)
	var ability := _main._abilities
	var original_rank := ability.rank_of(fixed_element, &"spell")
	for _i in 8: reward.choose_element(0)
	_check(ability.rank_of(fixed_element, &"spell") == original_rank and _main._rooms.encounter.can_exit(), "Repeated choices granted multiple rewards")
	_check(not paused and not reward.crystal.visible, "Claim left modal/crystal active")
	var wizard := _main._wizard
	var caster := _main._caster
	for element in ElementCatalog.ELEMENTS:
		_remove_enemies()
		var a := _enemy(Vector3(0, 0, -2))
		var b := _enemy(Vector3(1, 0, -2.5))
		var c := _enemy(Vector3(-1, 0, -3))
		wizard.position = Vector3.ZERO
		wizard.yaw = PI
		wizard.health = 50.0
		wizard.mana = 100.0
		ability.equip(element, &"spell")
		ability._cooldown = 0.0
		ability._cast_delay = -1.0
		caster._fire_since = 99.0
		caster._pending = false
		caster._rock_pending = false
		caster.camera_rig.aim_point = Vector3(0, 0, -2)
		if element == &"fire":
			ability.press_cast()
			_check(caster.charging and wizard.mana == 82.0, "Fire charge did not cost base mana")
			for _i in 15: caster.tick(0.1, 0.0)
			_check(caster.charge > 0.99 and wizard.mana <= 55.1, "Charging did not scale/drain mana")
			ability.release_cast()
			_check(caster._pending and not caster.charging, "Fire release did not queue throw")
			caster.throw_t = Wizard.THROW_RELEASE
			caster.tick(0.01, 0.0)
			_check(not caster._pending, "Fireball did not leave hand")
			_main._effects.explode(a.position, 1.0)
			_check(a.health < 850.1 and a.burn_left > 0.0, "Fireball did not damage/burn")
			caster._fire_since = 99.0
			wizard.mana = 18.0
			ability.press_cast()
			caster.tick(0.1, 0.0)
			_check(not caster.charging and wizard.mana >= 0.0, "Mana depletion left charge stuck")
			caster._pending = false
		elif element == &"water":
			# Tidal Wave is gathered as the boulder is held (25 mana, 1 s), then rolls out: it hits, wets, and carries
			var at := a.position
			ability.press_cast()
			_check(ability.wave_gathered() >= 0.0 and wizard.mana == 75.0 and caster.rock_holding, "Wave gathering did not start")
			for _i in 8: ability.press_cast()
			_check(wizard.mana == 75.0, "Wave spam paid twice")
			for _i in 62: ability.tick(1.0 / 60.0)
			_check(ability._waves.size() == 1 and not caster.rock_holding, "Wave did not roll out after its gathering")
			for _i in 60: ability.tick(1.0 / 60.0)
			_check(a.health < 1000.0, "Elemental spell did no damage: water")
			_check(a.wet_left > 0.0, "Wave did not wet")
			_check((a.position - at).dot(Vector3(0, 0, -1)) > 1.0, "Wave did not carry its foe")
			a.position = at
		elif element == &"cold":
			# Cold Bolt: a toss, a bolt that leaves the hand, flies and strikes; spam waits its turn (BOLT_EVERY)
			ability.press_cast()
			var mana_after := wizard.mana
			_check(mana_after == 92.0 and wizard._skinned.casting(), "Cold Bolt did not cost 8 or toss")
			for _i in 8: ability.press_cast()
			_check(wizard.mana == mana_after, "Cold Bolt spam bypassed its pace")
			for _i in 30: ability.tick(1.0 / 60.0)
			_check(a.health < 1000.0, "Elemental spell did no damage: cold")
			_check(a.chill_left > 0.0, "Lance did not chill")
			for _i in 60: ability.tick(1.0 / 60.0)  # (the remembered click's bolt too, then nothing left in flight)
			_check(ability._bolts.is_empty(), "Cold Bolt left flying")
		else:
			ability.press_cast()
			var mana_after := wizard.mana
			for _i in 8: ability.press_cast()
			_check(wizard.mana == mana_after and mana_after < 100.0, "Cast spam bypassed cost/cooldown")
			var a_before := a.health
			var b_before := b.health
			var c_before := c.health
			if element == &"lightning":  # (it strikes when his fist is fully out)
				for _i in ceili((Wizard.ModelH.CAST_RELEASE + 0.03) * 60.0): ability.tick(1.0 / 60.0)
			else:
				ability.tick(Wizard.THROW_RELEASE + 0.01)
			_check(a.health < 1000.0, "Elemental spell did no damage: " + String(element))
			if element == &"water": _check(a.wet_left > 0.0, "Wave did not wet")
			if element == &"cold": _check(a.chill_left > 0.0, "Lance did not chill")
			if element == &"lightning": _check(a_before - a.health > c_before - c.health and b_before - b.health > c_before - c.health, "Lightning did not strike its spot and jump to one more")  # (c: only what else hit all three)
			if element == &"life": _check(wizard.health > 50.0, "Life pulse did not heal")
		wizard.mana = 0.0
		caster._pending = false
		caster.cancel_charge()
		ability._cooldown = 0.0
		ability.press_cast()
		_check(wizard.mana == 0.0 and not caster.charging and ability._cast_delay < 0.0, "Free cast at zero mana")
		ability.equip(element, &"weapon")
		a.position = Vector3(0, 0, -2)
		var before := a.health
		wizard.health = 50.0
		wizard.mana = 50.0
		ability.weapon_hit(a)
		_check(a.health < before, "Weapon enchant did no damage: " + String(element))
		if element == &"life": _check(wizard.health > 50.0, "Siphon did not heal")
		if element == &"water": _check(wizard.mana > 50.0, "Tide blade did not restore mana")
		ability.equip(element, &"dash")
		wizard.mana = 100.0
		wizard.health = 50.0
		wizard.position = Vector3.ZERO
		a.position = Vector3(0, 0, -1)
		before = a.health
		ability._start_dash()
		wizard.position = Vector3(0, 0, -2)
		ability.tick(0.02)
		# every dash is free (Water Form even gives mana)
		_check(wizard.mana >= 100.0 or wizard.mana == wizard.max_mana, "Dash cost mana: " + String(element))
		if element == &"water":
			# Water Form: only wets (no damage)
			_check(a.health == before and a.wet_left > 0.0, "Water Form did not just wet")
		if element == &"life":
			# the only dash with i-frames: no heal; hurt in the dash, nothing; out of it, hurt as ever
			_check(wizard.health == 50.0, "Life dash still heals")
			wizard._dash_t = 0.1
			wizard.take_damage(20.0)
			_check(wizard.health == 50.0, "Life dash gave no i-frames")
			wizard._dash_t = 0.0
			wizard.take_damage(20.0)
			_check(wizard.health == 30.0, "Life dash i-frames outlast the dash")
			wizard.health = 50.0
		elif element != &"holy":  # (holy's barrier takes blows its own way)
			wizard._dash_t = 0.1
			wizard.take_damage(5.0)
			_check(wizard.health == 45.0, "Dash gave i-frames: " + String(element))
			wizard._dash_t = 0.0
			wizard.health = 50.0
		if element in [&"cold", &"lightning"]:
			_check(a.health < before, "Dash did no damage: " + String(element))
		if element == &"fire":
			# Phoenix Form: sets foes it passes on fire, no blow
			_check(a.health == before and a.burn_left > 0.0, "Phoenix Form did not just set its foe on fire")
		if element == &"holy":
			# Seraph Form: no blow; its barrier soaks 25, smites whoever strikes it, then breaks
			_check(a.health == before, "Seraph Form hit by dashing")
			wizard.take_damage(33.0, a)
			_check(wizard.health == 42.0 and ability._ward == 0.0, "Seraph barrier did not soak 25")
			_check(a._smite_left > 0.0, "Seraph barrier did not smite its striker")
			ability._start_dash()
			_check(ability._ward == 0.0, "Seraph barrier ignored its 3 s cooldown")
			ability.tick(3.05)
			ability._start_dash()
			_check(ability._ward > 0.0, "Seraph barrier did not come back after 3 s")
			ability.tick(1.4)
			wizard.health = 50.0
			wizard.take_damage(10.0)
			_check(wizard.health == 50.0, "Seraph barrier gone before 1.5 s")
			ability.tick(0.15)
			wizard.take_damage(10.0)
			_check(wizard.health == 40.0, "Seraph barrier outlasted 1.5 s")
			wizard.health = 50.0
		wizard.mana = 0.0
		ability._start_dash()
		_check(ability._dash_active, "Dash did not work at zero mana: " + String(element))
	_remove_enemies()
	var combo := _enemy(Vector3(0, 0, -2))
	combo.element_hit(0.0, &"water")
	combo.element_hit(10.0, &"lightning")
	_check(combo.health == 980.0, "Wet lightning did not double damage")
	combo.element_hit(0.0, &"cold")
	_check(combo.frozen_left == 1.5 and not combo._tick_elements(0.1), "Wet cold did not freeze")
	combo.element_hit(0.0, &"fire")
	_check(combo.frozen_left == 0.0 and combo.wet_left == 0.0, "Fire did not thaw/dry")
	var before_burn := combo.health
	combo._tick_elements(1.0)
	_check(is_equal_approx(combo.health, before_burn - 6.0), "Burn tick incorrect")
	combo.element_hit(0.0, &"water")
	_check(combo.burn_left == 0.0, "Water did not extinguish burn")
	var old_rank := ability.rank_of(&"holy", &"weapon")
	ability.equip(&"holy", &"weapon")
	_check(ability.rank_of(&"holy", &"weapon") == old_rank + 1 and ability.power(&"holy", &"weapon") > 1.0, "Repeat upgrade did not strengthen")
	# Inspect every color and menu next to the actual player; choose only on the first test reward.
	_remove_enemies()
	wizard.position = Vector3(0, 0, 2)
	_main._camera.start_at(Vector3.ZERO)
	_main._camera.tick(0.01, 0.0, Vector3.ZERO)
	for element in ElementCatalog.ELEMENTS:
		var crystal := EarthCrystal.new()
		crystal.element = element
		_main._world.add_child(crystal)
		var picker := EarthSpellPickup.new()
		picker.element = element
		picker.abilities = ability
		picker.player = wizard
		picker.caster = caster
		picker.camera = _main._camera
		picker.crystal = crystal
		_main.add_child(picker)
		wizard.position = Vector3(0, 0, 1.5)
		_check(picker.try_interact(), "Element picker failed")
		await _capture("reward-" + String(element))
		picker.cancel()
		picker.free()
		crystal.free()
	var saved_spell := ability.spell_element
	var saved_weapon := ability.weapon_element
	var saved_dash := ability.dash_element
	_main._transition_prison(StageSelect.Kind.GATE_HALL)
	await _frames(5)
	_main = current_scene as Main
	_check(_main._abilities.spell_element == saved_spell and _main._abilities.weapon_element == saved_weapon and _main._abilities.dash_element == saved_dash, "Loadout lost between rooms")
	_check(_main._abilities.rank_of(&"holy", &"weapon") == old_rank + 1, "Upgrade ranks lost between rooms")
	_main._wizard.take_damage(1000.0)
	_main._game_over._request_restart()
	await _frames(5)
	_main = current_scene as Main
	_check(_main._abilities.spell_element == &"" and _main._abilities.weapon_element == &"" and _main._abilities.dash_element == &"" and PrisonRun.ability_ranks.is_empty(), "Restart retained elemental rewards")
	_check(_main._rooms.earth_pickup != null and _main._rooms.room_reward == null, "Restart kept reward crystal")
	print("ELEMENTAL_REWARDS: %s (%d checks)" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(0 if _failures == 0 else 1)
