extends SceneTree
## Temp check (the Shackled's punch, Mixamo "Right Hook" in three stages): its timing, where the fist reaches, dodging
## it, after a yank, and a sword hit in the hold.
##   godot --path game --fixed-fps 60 -s res://tests/tmp_punch.gd

var main: Main
var w: Wizard
var fwd := Vector3.ZERO
var side := Vector3.ZERO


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
	s._chain_ready = 99.0
	return s


## Lets him punch the player standing still at `dist`; at the swing's start the player is moved to `dist2` m at `angle`
## degrees from his facing (+: his left). Prints when the fist hits, if it does.
func _reach(dist2: float, angle: float) -> String:
	var s := await _fresh(1.2)
	var damage_f := -1
	var hp := w.health
	var start_f := -1
	for f in 150:
		await process_frame
		if not is_instance_valid(s):
			break
		if s._state == Shackled.State.PUNCH and start_f < 0:
			start_f = f
		if start_f >= 0 and s._state == Shackled.State.PUNCH and absf(s._state_t - 0.733) < 0.009:
			var ahead := s._ahead()
			var dir := ahead.rotated(Vector3.UP, deg_to_rad(angle))   # (+: toward his left, facing +Z)
			w.position = Vector3(s.position.x, 0.0, s.position.z) + dir * dist2
			w.vel = Vector3.ZERO
		if w.health < hp and damage_f < 0:
			damage_f = f
	if damage_f < 0:
		return "miss"
	return "HIT at %.2f s" % ((damage_f - start_f) / 60.0)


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
	side = fwd.cross(Vector3.UP).normalized()

	# 1. timing: standing still at 1.2 m
	var s := await _fresh(1.2)
	var start_f := -1
	var hp := w.health
	var marks := PackedStringArray()
	for f in 160:
		await process_frame
		if s._state == Shackled.State.PUNCH and start_f < 0:
			start_f = f
		if start_f >= 0 and s._state == Shackled.State.PUNCH:
			var t := (f - start_f + 1) / 60.0
			for m: float in [0.1, 0.15, 0.3, 0.5, 0.7, 0.733, 0.8, 0.9, 1.2, 1.6]:
				if absf(t - m) < 0.008:
					marks.append("t%.2f=clip%.3f" % [m, s._anim.current_animation_position])
		if w.health < hp:
			marks.append("HIT %.0f at %.2f s (gap %.2f m)" % [hp - w.health, (f - start_f + 1) / 60.0,
				Vector2(s.position.x - w.position.x, s.position.z - w.position.z).length()])
			hp = w.health
		if start_f >= 0 and s._state == Shackled.State.WALK:
			marks.append("WALK again at %.2f s" % ((f - start_f + 1) / 60.0))
			break
	print("CASE timing (stand at 1.2 m): ", " ".join(marks))

	# 2. reach: where the fist goes (the player moved there as the swing starts)
	for d: float in [0.8, 1.0, 1.2, 1.4, 1.6]:
		print("CASE reach %.1f m straight ahead: %s" % [d, await _reach(d, 0.0)])
	for a: float in [-90.0, -45.0, 45.0, 90.0, 135.0, 180.0]:
		print("CASE reach 1.0 m at %+.0f deg (+ his left): %s" % [a, await _reach(1.0, a)])

	# 3. dodge away at several moments
	for at: float in [0.3, 0.6, 0.75, 0.85]:
		s = await _fresh(1.2)
		start_f = -1
		hp = w.health
		var got := "no hit"
		var dodged := false
		for f in 150:
			if start_f >= 0 and not dodged and (f - start_f) / 60.0 >= at:
				dodged = true
				Input.action_press("move_down")
				w.request_dash()
			await process_frame
			if s._state == Shackled.State.PUNCH and start_f < 0:
				start_f = f
			if w.health < hp:
				got = "HIT at %.2f s" % ((f - start_f) / 60.0)
				break
		_release_all()
		print("CASE dodge away at %.2f s into the punch: %s" % [at, got])

	# 4. a sword hit in the hold
	s = await _fresh(1.2)
	start_f = -1
	hp = w.health
	var res := PackedStringArray()
	var swung := false
	var last := -1
	for f in 150:
		if start_f >= 0 and not swung and (f - start_f) / 60.0 >= 0.3:
			swung = true
			w.request_swing()
		await process_frame
		if s._state == Shackled.State.PUNCH and start_f < 0:
			start_f = f
		if s._state != last:
			last = s._state
			res.append("%s@%.2f" % [Shackled.State.keys()[last], (f - maxi(start_f, 0)) / 60.0])
		if w.health < hp:
			res.append("PLAYER HIT")
			hp = w.health
	print("CASE sword in the hold: ", " ".join(res))

	# 5. after a yank (7 m, standing), and dodging out on landing
	for escape: bool in [false, true]:
		s = await _fresh(7.0)
		s._chain_ready = 0.0
		hp = w.health
		var land_f := -1
		var out := "no hit"
		for f in 240:
			await process_frame
			if s._state == Shackled.State.PUNCH and land_f < 0:
				land_f = f
				if escape:
					Input.action_press("move_down")
					w.request_dash()
			if w.health < hp:
				out = "HIT at %.2f s after landing (gap %.2f m)" % [(f - land_f) / 60.0,
					Vector2(s.position.x - w.position.x, s.position.z - w.position.z).length()]
				break
		_release_all()
		print("CASE yank%s: landed %.2f m from him; %s" % [", dodge out on landing" if escape else "", 1.0, out])
	quit(0)
