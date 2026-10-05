extends SceneTree
## Temp check (the Shackled's chain and punch): each case a fresh Shackled in the desert, the player driven by script.
##   godot --path game --fixed-fps 60 -s res://tests/tmp_shackled_attacks.gd

class Log:
	var states: PackedStringArray = []
	var caught := false
	var damage := 0.0
	var arrive_gap := -1.0


var main: Main
var w: Wizard
var fwd := Vector3.ZERO   # the camera's forward, flat: the Shackled stands along it, so "move_right" is sideways
var right := Vector3.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _release_all() -> void:
	for a: String in ["move_up", "move_down", "move_left", "move_right"]:
		Input.action_release(a)


func _fresh(dist: float) -> Shackled:
	for n in main._world.get_children():
		if n is Shackled:
			n.queue_free()
	_release_all()
	await _frames(2)
	w.release()
	w.health = 100000.0
	w.position = Vector3.ZERO
	w.vel = Vector3.ZERO
	var s := Shackled.new()
	s.target = w
	main._world.add_child(s)
	s.position = w.position + fwd * dist
	s.rotation.y = atan2(-fwd.x, -fwd.z)
	s._chain_ready = 0.0
	return s


func _gap(s: Shackled) -> float:
	return Vector2(s.position.x - w.position.x, s.position.z - w.position.z).length()


## Runs until `frames` pass, calling `step` each frame with (frame, shackled); logs state changes and damage.
func _watch(s: Shackled, frames: int, step: Callable) -> Log:
	var rec := Log.new()
	var last := -1
	var hp := w.health
	for f in frames:
		step.call(f, s)
		await process_frame
		if not is_instance_valid(s):
			break
		if s._state != last:
			last = s._state
			rec.states.append("%s@%.2fs(gap %.1f)" % [Shackled.State.keys()[last], f / 60.0, _gap(s)])
			if last == Shackled.State.PULL:
				rec.caught = true
			if last == Shackled.State.PUNCH and rec.caught:
				rec.arrive_gap = _gap(s)
		if w.health < hp:
			rec.damage += hp - w.health
			rec.states.append("HIT %.0f @%.2fs" % [hp - w.health, f / 60.0])
			hp = w.health
	return rec


func _report(label: String, rec: Log) -> void:
	print("CASE %-34s caught=%s damage=%.0f arrive_gap=%.2f | %s" % [label, rec.caught, rec.damage, rec.arrive_gap,
		" ".join(rec.states)])


func _run() -> void:
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	change_scene_to_file("res://main.tscn")
	await _frames(6)
	main = current_scene as Main
	main.ignore_focus_loss = true
	main.demo_input_only = true
	w = main._wizard
	var cf := -main._camera.global_transform.basis.z
	fwd = Vector3(cf.x, 0.0, cf.z).normalized()
	right = fwd.cross(Vector3.UP).normalized()
	var none := func(_f: int, _s: Shackled) -> void: pass
	var s: Shackled

	# 1. standing still at 7 m
	s = await _fresh(7.0)
	_report("stand still, 7 m", await _watch(s, 240, none))
	# 2. walking sideways the whole time
	s = await _fresh(7.0)
	Input.action_press("move_right")
	_report("walk sideways throughout, 7 m", await _watch(s, 240, none))
	_release_all()
	# 3. walking sideways, starting at the release (0.6 s)
	s = await _fresh(7.0)
	_report("walk sideways from the release", await _watch(s, 240, func(f: int, _s: Shackled) -> void:
		if f == 36: Input.action_press("move_right")))
	_release_all()
	# 4. dodge sideways at the release
	s = await _fresh(7.0)
	_report("dodge sideways at the release", await _watch(s, 240, func(f: int, _s: Shackled) -> void:
		if f == 35: Input.action_press("move_right")
		if f == 36: w.request_dash()))
	_release_all()
	# 4b. dodge sideways 3 and 6 frames after the release
	for late: int in [3, 6, 10]:
		s = await _fresh(7.0)
		_report("dodge sideways %d frames after" % late, await _watch(s, 240, func(f: int, _s: Shackled) -> void:
			if f == 35 + late: Input.action_press("move_right")
			if f == 36 + late: w.request_dash()))
		_release_all()
	# 5. dodge sideways early (in the wind-up, 0.3 s)
	s = await _fresh(7.0)
	_report("dodge sideways early (0.3 s)", await _watch(s, 240, func(f: int, _s: Shackled) -> void:
		if f == 17: Input.action_press("move_right")
		if f == 18: w.request_dash()))
	_release_all()
	# 6. dodge toward him along the line at the release
	s = await _fresh(7.0)
	_report("dodge toward him at the release", await _watch(s, 240, func(f: int, _s: Shackled) -> void:
		if f == 35: Input.action_press("move_up")
		if f == 36: w.request_dash()))
	_release_all()
	# 7. dodge away along the line at the release
	s = await _fresh(7.0)
	_report("dodge away at the release", await _watch(s, 240, func(f: int, _s: Shackled) -> void:
		if f == 35: Input.action_press("move_down")
		if f == 36: w.request_dash()))
	_release_all()
	# 8. Spirit Form: a dodge (Life on the dash) as the chain arrives
	w.abilities.dash_element = &"life"
	s = await _fresh(7.0)
	_report("Spirit Form dodge as it arrives", await _watch(s, 240, func(f: int, sh: Shackled) -> void:
		if sh._state == Shackled.State.CHAIN_OUT and sh._chain_out > 3.0 and not w.dodging() and f < 60:
			Input.action_press("move_up")
			w.request_dash()))
	w.abilities.dash_element = &""
	_release_all()
	# 9. caught, then dodge away the moment he lets go
	s = await _fresh(7.0)
	var fled := [false]
	_report("caught, dodge out on arrival", await _watch(s, 240, func(_f: int, sh: Shackled) -> void:
		if sh._state == Shackled.State.PUNCH and not fled[0]:
			fled[0] = true
			Input.action_press("move_down")
			w.request_dash()))
	_release_all()
	# 10. caught, then mashing swing and dodge during the pull (both ignored while held)
	s = await _fresh(7.0)
	_report("mash swing+dodge while pulled", await _watch(s, 240, func(_f: int, sh: Shackled) -> void:
		if sh._state == Shackled.State.PULL:
			w.request_swing()
			w.request_dash()))
	_release_all()
	# 11. close: the punch alone, standing at 2 m
	s = await _fresh(2.0)
	_report("punch range, stand still", await _watch(s, 120, none))
	# 12. too far: 13 m (he walks in first)
	s = await _fresh(13.0)
	_report("13 m away, stand still", await _watch(s, 300, none))
	# 13. sword: swing at him until he dies
	s = await _fresh(1.9)
	s._chain_ready = 99.0
	w.health = 100000.0
	var hp0 := s.health
	var died := [false]
	s.died.connect(func() -> void: died[0] = true)
	for f in 600:
		if f % 12 == 0:
			w.request_swing()
		await process_frame
		if died[0]:
			print("CASE sword until he dies: dead after %.1f s (from %.0f health)" % [f / 60.0, hp0])
			break
	if not died[0]:
		print("CASE sword until he dies: still alive, health %.0f" % s.health)
	quit(0)
