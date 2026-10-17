extends SceneTree
## Lightning Rod (lightning's special, key Q): the throw, where it lands, its strikes (pace, damage, wet), the sword
## attacks it blocks, what still works while it is away, picking it up, and the crystals' three choices.
##   godot --path game --headless --fixed-fps 60 -s res://tests/lightning_rod_test.gd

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


func _key(code: Key) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.pressed = true
	k.device = DemoDriver.DEVICE
	_main._unhandled_input(k)


func _action(action: StringName) -> void:
	var a := InputEventAction.new()
	a.action = action
	a.pressed = true
	a.device = DemoDriver.DEVICE
	_main._unhandled_input(a)


## Aims the mouse at `at` on the ground (the aim point follows next frame).
func _aim(at: Vector3) -> void:
	_main._mouse = _main._camera.unproject_position(at)


func _rod() -> LightningRod:
	return _main._abilities._rod


## Throws at `at` and waits for it to stick. Returns false if it never did.
func _throw(at: Vector3) -> bool:
	_aim(at)
	await _frames(3)
	_key(Main.SPECIAL_KEY)
	var waited := 0.0
	while waited < 2.0:
		await process_frame
		waited += _main.get_process_delta_time()
		if _rod().state == LightningRod.State.STUCK:
			return true
	return false


## Waits for the swing to end (game time: frames run faster than 60 a second here), and a little more.
func _swing_done() -> void:
	var t := 0.0
	while _main._wizard.sword_busy() and t < 3.0:
		await process_frame
		t += _main.get_process_delta_time()
	await _seconds(0.3)


## Waits `s` seconds of game time (frames can run faster than 60 a second here).
func _seconds(s: float) -> void:
	var t := 0.0
	while t < s:
		await process_frame
		t += _main.get_process_delta_time()


## Takes it back: by the recall (walking over it no longer does: the user's call, 2026-10-11), and waits out its lock.
func _pick_up() -> void:
	_action(&"swing")
	await _seconds(LightningRod.RECALL_REACH + LightningRod.RECALL_FLIGHT + LightningRod.RECALL_LOCK + 0.1)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	PrisonRun.begin()
	StageSelect.kind = StageSelect.Kind.SQUARE_PRISON
	StageSelect.chosen = true
	_check(change_scene_to_file("res://main.tscn") == OK, "Load failed")
	await _frames(25)
	_main = current_scene as Main
	_main.demo_input_only = true
	_main.ignore_focus_loss = true
	_remove_enemies()
	var wizard := _main._wizard
	var abilities := _main._abilities
	wizard.position = Vector3.ZERO
	wizard.vel = Vector3.ZERO
	_main._camera.start_at(Vector3.ZERO)

	# --- without it, Q is the sword special
	_key(Main.SPECIAL_KEY)
	await _frames(5)
	_check(wizard._skinned.special_swing(), "Q without a special did not play the sword special")
	_check(not abilities.sword_away(), "The sword special threw the sword")
	var waited := 0
	while wizard.sword_busy() and waited < 600:
		await process_frame
		waited += 1

	# --- the throw
	abilities.equip(&"lightning", &"special")
	_check(abilities.held(&"special") == &"lightning", "Lightning Rod not held")
	var target := Vector3(0, 0, -5)
	var foe := _enemy(target + Vector3(1.0, 0, 0))
	var far := _enemy(target + Vector3(4.0, 0, 0))   # (outside its 2.5 m)
	_aim(target)
	await _frames(3)
	var health0 := foe.health
	_key(Main.SPECIAL_KEY)
	await _frames(1)
	_check(abilities.sword_away() and _rod().state == LightningRod.State.CASTING, "Q did not start the throw")
	_key(Main.SPECIAL_KEY)   # (mashed: one throw only)
	_action(&"swing")   # (a click in the wind-up: no swing)
	await _frames(1)
	_check(not wizard.sword_busy(), "A click during the throw swung a sword")
	var stuck := false
	var thrown_at := -1
	for i in 120:
		await process_frame
		if thrown_at < 0 and _rod().state == LightningRod.State.FLYING:
			thrown_at = i
		if _rod().state == LightningRod.State.STUCK:
			stuck = true
			break
	_check(stuck, "The sword never stuck")
	var spot := _rod()._spot
	print("ROD: left the hand %d frames after the press; stuck at (%.2f, %.2f), aimed (%.2f, %.2f)" % [thrown_at + 2, spot.x, spot.z, target.x, target.z])
	_check(Vector2(spot.x - target.x, spot.z - target.z).length() < 0.3, "It did not land where aimed")
	await _frames(2)
	var first := health0 - foe.health
	print("ROD: first strike on landing took %.1f (the flight's pass did not reach him: 1 m off its path)" % first)
	_check(absf(first - 25.0) < 0.01, "The first strike was not 25")
	_check(far.health == 1000.0, "A foe outside its reach was hurt")

	# --- its pace: one strike a second, for good
	var times: Array[float] = []
	var last := foe.health
	var t := 0.0
	while t < 3.2:
		await process_frame
		t += _main.get_process_delta_time()
		if foe.health < last:
			times.append(t)
			last = foe.health
	print("ROD: strikes at %s s after the first" % str(times))
	_check(times.size() == 3, "Not one strike a second")
	if times.size() == 3:
		_check(absf(times[1] - times[0] - 1.0) < 0.05 and absf(times[2] - times[1] - 1.0) < 0.05, "Strikes not 1 s apart")

	# --- wet: double
	foe.soak()
	last = foe.health
	var wet_wait := 0.0
	while wet_wait < 1.5:
		await process_frame
		wet_wait += _main.get_process_delta_time()
		if foe.health < last:
			break
	print("ROD: a strike on a wet foe took %.1f" % (last - foe.health))
	_check(absf(last - foe.health - 50.0) < 0.01, "A wet foe did not take double")

	# --- while it is away: no second throw; the spell still works
	var spot_before := _rod()._spot
	_key(Main.SPECIAL_KEY)
	await _frames(5)
	_check(_rod().state == LightningRod.State.STUCK and _rod()._spot == spot_before, "A second Q did something")
	_check(not (wizard._skinned.special_swing() and wizard.sword_busy()), "Q played the sword special with the sword away")
	var mana0 := wizard.mana
	_main._caster.rock_unlocked = true
	_aim(Vector3(3, 0, 0))
	await _frames(2)
	_action(&"charge")
	await _frames(2)
	_check(_main._caster._rock_pending or _main._caster.throw_t >= 0.0 or wizard.mana < mana0, "The spell did not work with the sword away")
	await _frames(90)

	# --- the recall (the user's design, 2026-10-11): a click calls it back into his hand, no swing; the same timing
	# from anywhere; no swing until RECALL_LOCK after it lands; then swings again
	for start: Vector3 in [Vector3.ZERO, Vector3(0, 0, 5)]:
		wizard.position = start
		await _frames(2)
		_check(_rod().state == LightningRod.State.STUCK, "Not stuck before the recall")
		_action(&"swing")
		await _frames(1)
		_check(_rod().state == LightningRod.State.RECALLING, "A click did not call the sword back")
		_check(not wizard.sword_busy(), "A click with the sword away swung")
		var took := 0.0
		while _rod().state == LightningRod.State.RECALLING and took < 2.0:
			await process_frame
			took += _main.get_process_delta_time()
		print("ROD: recalled from %.1f m in %.3f s" % [Vector2(start.x - _rod()._spot.x, start.z - _rod()._spot.z).length(), took])
		_check(absf(took - LightningRod.RECALL_REACH - LightningRod.RECALL_FLIGHT) < 0.05, "The recall's time was not fixed")
		_check(_rod()._sword == null and wizard._skinned.has_sword(), "The sword did not come back into his hand")
		_action(&"swing")
		await _frames(1)
		_check(not wizard.sword_busy(), "A swing went off in the recall's lock")
		await _seconds(LightningRod.RECALL_LOCK + 0.05)
		_action(&"swing")
		await _frames(3)
		_check(wizard.sword_busy(), "No swing after the recall's lock")
		var swing_wait := 0.0
		while wizard.sword_busy() and swing_wait < 3.0:
			await process_frame
			swing_wait += _main.get_process_delta_time()
		await _seconds(0.3)
		_main._camera.start_at(wizard.position)
		await _frames(2)
		_check(await _throw(wizard.position + Vector3(0, 0, -4)), "Re-throw for the recall test never stuck")

	# --- a click in a dodge with the sword away: the recall, not the dash attack
	_aim(Vector3(6, 0, 6))
	await _frames(3)
	_action(&"dash")
	await _frames(2)
	_check(wizard.dodging(), "The dodge did not work with the sword away")
	_action(&"swing")
	await _frames(2)
	_check(not wizard._skinned.dash_attack_active(), "The dash attack played with the sword away")
	_check(_rod().state == LightningRod.State.RECALLING, "A click in the dodge did not call it back")
	await _seconds(LightningRod.RECALL_REACH + LightningRod.RECALL_FLIGHT + LightningRod.RECALL_LOCK + 0.1)
	_check(not abilities.sword_away(), "The sword did not come back after the dodge's recall")
	_main._camera.start_at(wizard.position)
	await _frames(2)
	_check(await _throw(wizard.position + Vector3(4, 0, 0)), "Re-throw for the pickup test never stuck")

	# --- walking over it: it stays (the user's call, 2026-10-11); only the recall takes it back
	wizard.position = _rod()._spot
	await _seconds(0.3)
	_check(abilities.sword_away() and _rod().state == LightningRod.State.STUCK, "Walking over it picked it up")
	wizard.position = _rod()._spot + Vector3(0, 0, 3)
	await _frames(2)
	await _pick_up()
	_check(not abilities.sword_away() and _rod().state == LightningRod.State.IDLE, "The recall did not take it back")
	_check(_rod()._sword == null, "The thrown sword stayed on the ground")
	_action(&"swing")
	await _frames(3)
	_check(wizard.sword_busy(), "No swing after picking it up")
	await _swing_done()

	# --- Q mid-swing: ignored
	_action(&"swing")
	await _frames(3)
	_key(Main.SPECIAL_KEY)
	await _frames(1)
	_check(not abilities.sword_away(), "Q mid-swing threw the sword")
	await _swing_done()

	# --- where it lands: never past 8 m, at least 2 m out, never in a wall
	wizard.position = Vector3.ZERO
	_main._camera.start_at(Vector3.ZERO)
	await _frames(2)
	_check(await _throw(Vector3(0, 0, -7.0 * 3)), "Long throw never stuck")
	var long_d := Vector2(_rod()._spot.x, _rod()._spot.z).length()
	print("ROD: aimed 21 m away: landed %.2f m away" % long_d)
	_check(long_d <= LightningRod.RANGE + 0.01, "It flew past its range")
	await _pick_up()
	wizard.position = Vector3.ZERO
	await _frames(2)
	_check(await _throw(Vector3(0.1, 0, 0.1)), "Short throw never stuck")
	var short_d := Vector2(_rod()._spot.x - 0.0, _rod()._spot.z - 0.0).length()
	print("ROD: aimed at his feet: landed %.2f m away" % short_d)
	_check(short_d >= LightningRod.MIN_RANGE - 0.3, "An aim at his feet left it at his feet")
	await _pick_up()
	var stage := _main._stage
	wizard.position = Vector3.ZERO
	await _frames(2)
	var reached_wall := true
	var dirs: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	for dir in dirs:
		wizard.position = Vector3.ZERO
		await _frames(2)
		if not await _throw(dir * 30.0):
			reached_wall = false
			continue
		var s := _rod()._spot
		var walkable := wizard.reachable(s)
		print("ROD: thrown toward %s: landed (%.2f, %.2f); his feet could stand there: %s" % [str(dir), s.x, s.z, str(walkable.distance_to(s) < 0.05)])
		_check(walkable.distance_to(s) < 0.05 and stage.contains_projectile(s, 0.0), "It landed where he cannot walk")
		await _pick_up()
		_check(not abilities.sword_away(), "Could not pick it up there")
	_check(reached_wall, "A throw at a wall never stuck")

	# --- taking the special off while it is away gives the sword back
	wizard.position = Vector3.ZERO
	await _frames(2)
	_check(await _throw(Vector3(0, 0, -4)), "Throw never stuck")
	abilities.rank_down(&"lightning", &"special")
	await _frames(2)
	_check(abilities.held(&"special") == &"" and not abilities.sword_away() and _rod()._sword == null, "Taking it off kept the sword away")

	# --- the crystals: always three, in the menus' order; Lightning Rod one of lightning's
	var rod_seen := 0
	for i in 200:
		for element in ElementCatalog.ELEMENTS:
			var picks := ElementCatalog.offer(element)
			_check(picks.size() == 3, "A crystal did not offer three")
			var sorted := picks.duplicate()
			sorted.sort_custom(func(a: StringName, b: StringName) -> bool: return ElementCatalog.ORDER.find(a) < ElementCatalog.ORDER.find(b))
			_check(picks == sorted, "A crystal's choices out of order")
			if element != &"lightning":
				_check(str(picks) == str([&"weapon", &"dash", &"spell"]), "A crystal without a special did not offer weapon, dash, spell")
			elif picks.has(&"special"):
				rod_seen += 1
	print("ROD: Lightning Rod in %d of 200 lightning crystals (three of four: about 150 expected)" % rod_seen)
	_check(rod_seen > 100 and rod_seen < 200, "Lightning Rod not one of three at random")

	print("LIGHTNING_ROD: %s (%d checks)" % ["PASS" if _failures == 0 else "FAIL", _checks])
	quit(0 if _failures == 0 else 1)
