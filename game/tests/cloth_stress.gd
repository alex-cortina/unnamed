extends SceneTree
## The cape's cloth under stress (ClothCape; the user's ask, 2026-10-16: "legit straight-up acrobatics and the cape will
## just be moving perfectly"). With the cloak model on (wanderer/cloak_trial or --cloak), at a fixed 60 fps, it plays:
## standing, a run and a stop, the sword combo, a dash attack, then acrobatics he has no clips for yet, made by turning
## his whole body in the test: a fast spin (two turns in half a second), a front flip, a cartwheel and a jump. Every frame
## it measures the cloth: how deep any point sits in his body's capsules, how much of its leash it uses, how fast it
## moves, and whether any number broke; it prints the worst of each part, and saves pictures (--out=DIR, --cam=side|back).
##   godot --path game --fixed-fps 60 --resolution 720x720 -s res://tests/cloth_stress.gd -- --cloak [--out=DIR] [--cam=side]

const PARTS: Array = [   # [name, first frame, last frame]
	["stand", 1, 60], ["run", 61, 150], ["stop", 151, 200], ["combo", 201, 320], ["dash attack", 321, 400],
	["spin", 401, 470], ["front flip", 471, 560], ["cartwheel", 561, 650], ["jump", 651, 730], ["settle", 731, 800],
	["boulder", 801, 920], ["push", 921, 1040],
]
const FRAMES := 1040

var main: Node
var frame := 0
var out := ""
var cam := "side"
var first_pic := 0   # (--from=FRAME: pictures from this frame on)
var pending := ""
var base := Transform3D.IDENTITY
var worst: Dictionary[String, Vector4] = {}   # part -> (deepest, leash, speed, broken)
var last := PackedVector3Array()
var swing: Dictionary[String, Vector2] = {}   # part -> (largest, sum) of the cape's lowest joints' swing (m)
var swing_n: Dictionary[String, int] = {}
var hooked := false
var cloth_ref: ClothCape
var tips: Array[PackedVector3Array] = []   # the back cape's lowest joints (world), the last three frames
var jerk: Dictionary[String, PackedFloat32Array] = {}
var hist_t: Array[PackedVector3Array] = []   # the animation's places, the net, what is shown (his skeleton's frame)
var hist_x: Array[PackedVector3Array] = []
var src: Dictionary[String, Vector3] = {}    # part -> summed jerk of (animation, net, shown)
var src_n: Dictionary[String, int] = {}
var tilt_f: Dictionary[String, PackedFloat32Array] = {}   # part -> each frame's most-tipped cloth segment (degrees off down)
var tilt_a: Dictionary[String, PackedFloat32Array] = {}   # ... the animation's own
var body_f: Dictionary[String, PackedFloat32Array] = {}   # ... his hips-neck line's tip off straight up (degrees)
var chest_f: Dictionary[String, PackedFloat32Array] = {}   # ... the cape's top bone's
var spin_f: Dictionary[String, PackedFloat32Array] = {}   # ... his chest's turn speed (rad/s)
var edges_a := PackedInt32Array()   # the cloak's stretch: sampled mesh edges, their rest lengths, the mesh's skin
var edges_b := PackedInt32Array()
var edge_len := PackedFloat32Array()
var sk_verts := PackedVector3Array()
var sk_bones := PackedInt32Array()
var sk_weights := PackedFloat32Array()
var sk_per := 4
var sk_bind: Array[Transform3D] = []
var sk_bone := PackedInt32Array()
var sk_mesh: MeshInstance3D
var stretch: Dictionary[String, PackedFloat32Array] = {}   # part -> each measured frame's 95% and worst edge stretch (ratio)
var rise: Dictionary[String, float] = {}   # part -> the most any cloth point rose above the animation's place (m, world up)   # part -> each frame's largest jump off a smooth path (m)


func _initialize() -> void:
	seed(7)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--from="):
			first_pic = a.substr(7).to_int()
		if a.begins_with("--cam="):
			cam = a.substr(6)
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)
	RenderingServer.frame_post_draw.connect(_after_draw)


func _press(action: String, down: bool) -> void:
	if action.begins_with("move_"):
		if down:
			Input.action_press(action)
		else:
			Input.action_release(action)
		return
	var e := InputEventAction.new()
	e.action = StringName(action)
	e.pressed = down
	e.device = DemoDriver.DEVICE
	Input.parse_input_event(e)


func _part() -> String:
	for p: Array in PARTS:
		var a: int = p[1]
		var b: int = p[2]
		if frame >= a and frame <= b:
			return p[0]
	return "settle"


## His body turned about `axis` (its own, through his middle) by `angle`, and lifted by `lift` m.
func _turn(skinned: Node3D, axis: Vector3, angle: float, lift: float) -> void:
	var pivot := Vector3(0.0, 1.0, 0.0)
	skinned.transform = base * Transform3D(Basis.IDENTITY, pivot + Vector3.UP * lift) * Transform3D(Basis(axis, angle), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -pivot)


func _process(_delta: float) -> bool:
	frame += 1
	var wv: Variant = main.get("_wizard")
	if not wv is Wizard:
		return frame > 900
	var w: Wizard = wv
	var sk: WandererSkinned = w._skinned
	if frame == 2:
		w.max_health = 1.0e9
		w.health = w.max_health
		main.set("demo_input_only", true)
		main.set("ignore_focus_loss", true)
		main.set("_mouse", Vector2(360, 200))
		base = sk.transform
	match frame:
		61: _press("move_up", true)
		151: _press("move_up", false)
		201, 221, 241: _press("swing", true)
		202, 222, 242: _press("swing", false)
		321: _press("move_right", true)
		323: _press("dash", true)
		324: _press("dash", false)
		329: _press("swing", true)
		330: _press("swing", false)
		360: _press("move_right", false)
	# the acrobatics, made by turning his body in the test (he has no clips for them yet)
	var p := _part()
	if p == "spin":
		_turn(sk, Vector3.UP, TAU * 2.0 * clampf((frame - 401) / 30.0, 0.0, 1.0), 0.0)
	elif p == "front flip":
		var t := clampf((frame - 471) / 40.0, 0.0, 1.0)
		_turn(sk, Vector3.RIGHT, TAU * t, 0.8 * sin(PI * t))
	elif p == "cartwheel":
		var t := clampf((frame - 561) / 45.0, 0.0, 1.0)
		_turn(sk, Vector3.BACK, TAU * t, 0.5 * sin(PI * t))
	elif p == "jump":
		var t := clampf((frame - 651) / 40.0, 0.0, 1.0)
		_turn(sk, Vector3.UP, 0.0, 1.2 * sin(PI * t))
	elif frame > 400:
		sk.transform = base
	# the swing: how far the back cape's lowest joints are from where the pose alone puts them (springs or cloth alike),
	# read after the skeleton's own physics step
	if not hooked:
		hooked = true
		sk.rig.skeleton.skeleton_updated.connect(func() -> void: _swing(sk.rig))
	# the arm casts (the boulder's raised hand; Cold Bolt's two-handed push): the shoulder cape over a raised arm
	if frame == 801:
		sk.cast(&"boulder")
	if frame == 921:
		sk.cast(&"push")
	if frame == 6:
		_edges_setup(sk)
	if frame > 6 and frame % 4 == 0 and sk_mesh != null:
		var st := _stretch(sk)
		if not stretch.has(p):
			stretch[p] = PackedFloat32Array()
		stretch[p].append(st.x)
		stretch[p].append(st.y)
	# measure
	var cloth := sk._cloth
	cloth_ref = cloth
	if frame == 5 and cloth != null: print("RIDE points ", cloth.ride_i.size(), " of ", cloth.x.size())
	if cloth != null and frame > 3:
		var inv := sk.rig.skeleton.global_transform.affine_inverse()
		var tt := PackedVector3Array()
		var xx := PackedVector3Array()
		for i in cloth.x.size():
			tt.append(inv * cloth.target[i])
			xx.append(inv * cloth.x[i])
		hist_t.append(tt)
		hist_x.append(xx)
		var up_most := 0.0
		for i in cloth.x.size():
			up_most = maxf(up_most, cloth.x[i].y - cloth.target[i].y)
		var t_most := 0.0   # the cloth's segments' mean tip off straight down (degrees; 90: flat out, a Beyblade)
		var a_most := 0.0   # ... and the animation's own
		var segs := 0
		for i in cloth.x.size():
			if cloth.row[i] > 0:
				t_most += rad_to_deg((cloth.x[i] - cloth.x[i - 1]).angle_to(Vector3.DOWN))
				a_most += rad_to_deg((cloth.target[i] - cloth.target[i - 1]).angle_to(Vector3.DOWN))
				segs += 1
		t_most /= maxf(float(segs), 1.0)
		a_most /= maxf(float(segs), 1.0)
		if not tilt_f.has(p):
			tilt_f[p] = PackedFloat32Array()
			tilt_a[p] = PackedFloat32Array()
			spin_f[p] = PackedFloat32Array()
		tilt_f[p].append(t_most)
		tilt_a[p].append(a_most)
		spin_f[p].append(cloth.turn_speed)
		var skx := sk.rig.skeleton
		var gx := skx.global_transform
		var up_line := gx * skx.get_bone_global_pose(sk.rig.find("Neck")).origin - gx * skx.get_bone_global_pose(sk.rig.hips).origin
		var chest_y := (gx.basis * skx.get_bone_global_pose(cloth._parent).basis).y
		if not body_f.has(p):
			body_f[p] = PackedFloat32Array()
			chest_f[p] = PackedFloat32Array()
		body_f[p].append(rad_to_deg(up_line.angle_to(Vector3.UP)))
		chest_f[p].append(rad_to_deg(chest_y.angle_to(Vector3.UP)))
		var was_up: float = rise.get(p, 0.0)
		rise[p] = maxf(was_up, up_most)
		if hist_t.size() > 3:
			hist_t.pop_front()
			hist_x.pop_front()
		if hist_t.size() == 3:
			var jt := 0.0
			var jx := 0.0
			for i in tt.size():
				jt = maxf(jt, (hist_t[2][i] - 2.0 * hist_t[1][i] + hist_t[0][i]).length())
				jx = maxf(jx, (hist_x[2][i] - 2.0 * hist_x[1][i] + hist_x[0][i]).length())
			var cur3: Vector3 = src.get(p, Vector3.ZERO)
			src[p] = cur3 + Vector3(jt, jx, 0.0)
			src_n[p] = src_n.get(p, 0) + 1
		var m := cloth.measure()
		var speed := 0.0
		var broken := 0.0
		if last.size() == cloth.x.size():
			for i in cloth.x.size():
				speed = maxf(speed, cloth.x[i].distance_to(last[i]) * 60.0)
		for v in cloth.x:
			if not v.is_finite():
				broken = 1.0
		last = cloth.x.duplicate()
		var wv4: Vector4 = worst.get(p, Vector4.ZERO)
		worst[p] = Vector4(maxf(wv4.x, m.x), maxf(wv4.y, m.y), maxf(wv4.z, speed), maxf(wv4.w, broken))
	if out != "" and frame % 2 == 0 and (first_pic <= 0 or frame >= first_pic):
		var yaw := w.yaw + (PI * 0.5 if cam == "side" else (0.0 if cam == "front" else PI))
		InspectCamera.active = true
		InspectCamera.yaw = yaw
		InspectCamera.tilt = 0.2
		InspectCamera.dist = 4.0
		pending = "%s/%04d.jpg" % [out, frame]
	if frame >= FRAMES:
		if cloth == null:
			print("CLOTH none: the cloak model is not on")
		for part: Array in PARTS:
			var name_: String = part[0]
			var v: Vector4 = worst.get(name_, Vector4.ZERO)
			var sw: Vector2 = swing.get(name_, Vector2.ZERO)
			var sn: int = swing_n.get(name_, 1)
			var jj: PackedFloat32Array = jerk.get(name_, PackedFloat32Array([0.0]))
			var sorted_j := jj.duplicate()
			sorted_j.sort()
			var fps := float(Engine.physics_ticks_per_second) if Engine.max_fps == 0 else float(Engine.max_fps)
			fps = 1.0 / maxf(get_root().get_process_delta_time(), 1e-4)
			var k := fps * fps   # (a jump per frame, as an acceleration: m/s^2, so frame rates compare)
			var sv: Vector3 = src.get(name_, Vector3.ZERO)
			var sn2: int = src_n.get(name_, 1)
			print("SOURCE %-10s mean jerk: animation %6.1f   net %6.1f m/s2" % [name_, sv.x / sn2 * k, sv.y / sn2 * k])
			print("JERK %-12s acceleration median %6.1f  95%% %6.1f  most %6.1f m/s2" % [name_, sorted_j[sorted_j.size() >> 1] * k,
				sorted_j[int(sorted_j.size() * 0.95)] * k, sorted_j[sorted_j.size() - 1] * k])
			var sts: PackedFloat32Array = stretch.get(name_, PackedFloat32Array([1.0, 1.0]))
			var s95 := 0.0
			var smax := 0.0
			for q in sts.size() >> 1:
				s95 = maxf(s95, sts[q * 2])
				smax = maxf(smax, sts[q * 2 + 1])
			print("STRETCH %-12s cloak edges: 95%% of edges within x%.2f (worst frame), the worst edge x%.2f" % [name_, s95, smax])
			var r_up: float = rise.get(name_, 0.0)
			print("RISE %-12s %.2f m" % [name_, r_up])
			var e0 := PackedFloat32Array([0.0])
			var tf: PackedFloat32Array = tilt_f.get(name_, e0)
			var ta: PackedFloat32Array = tilt_a.get(name_, e0)
			var sf: PackedFloat32Array = spin_f.get(name_, e0)
			var bf: PackedFloat32Array = body_f.get(name_, e0)
			var cf: PackedFloat32Array = chest_f.get(name_, e0)
			print("BODY %-12s hips-neck %s   cape top bone %s" % [name_, _spread(bf, "deg"), _spread(cf, "deg")])
			print("TILT %-12s cloth %s   animation %s   chest turn %s" % [name_, _spread(tf, "deg"), _spread(ta, "deg"), _spread(sf, "rad/s")])
			print("PART %-12s deepest in body %.3f m   leash used %3.0f%%   fastest %5.1f m/s   %s   swing: most %.2f m, mean %.2f m" % [
				name_, maxf(v.x, 0.0), 100.0 * v.y, v.z, "BROKEN" if v.w > 0.0 else "ok", sw.x, sw.y / maxf(float(sn), 1.0)])
		quit(0)
	return false


## "median M  95% N  most K unit" of `v`.
func _spread(v: PackedFloat32Array, unit: String) -> String:
	var o := v.duplicate()
	o.sort()
	return "median %5.1f 95%% %5.1f most %5.1f %s" % [o[o.size() >> 1], o[int(o.size() * 0.95)], o[o.size() - 1], unit]


func _swing(rig: WandererRig) -> void:
	var s := rig.skeleton
	var top := s.get_bone_global_pose(s.get_bone_parent(rig.find("Cape0_0")))
	var p := _part()
	var most := 0.0
	for ci in 8:
		var g := top
		var b := -1
		for k in 8:
			var bk := rig.find("Cape%d_%d" % [ci, k])
			if bk < 0:
				break
			g = g * s.get_bone_rest(bk)
			b = bk
		if b < 0:
			continue
		most = maxf(most, s.get_bone_global_pose(b).origin.distance_to(g.origin))
	# jitter: each lowest joint's jump off the straight line through its last two places (m, this frame), in his own
	# frame (his running carries it smoothly; a jerk is a step against that)
	var here := PackedVector3Array()
	for ci in 8:
		var bl := -1
		for k in 8:
			var bk := rig.find("Cape%d_%d" % [ci, k])
			if bk < 0:
				break
			bl = bk
		if bl >= 0:
			here.append(s.get_bone_global_pose(bl).origin)
	tips.append(here)
	if tips.size() > 3:
		tips.pop_front()
	if tips.size() == 3 and tips[0].size() == here.size():
		var j := 0.0
		for i in here.size():
			j = maxf(j, (tips[2][i] - 2.0 * tips[1][i] + tips[0][i]).length())
		if not jerk.has(p):
			jerk[p] = PackedFloat32Array()
		jerk[p].append(j)
		var c2 := cloth_ref
		var fps_now := 1.0 / maxf(get_root().get_process_delta_time(), 1e-4)
		if c2 != null and j * fps_now * fps_now > 500.0:
			print("POP F%d %-10s %.0f m/s2  hits capsules %d backstop %d leash %d tether %d" % [frame, p, j * fps_now * fps_now,
				c2.hits.x, c2.hits.y, c2.hits.z, c2.hits.w])
	var cur: Vector2 = swing.get(p, Vector2.ZERO)
	swing[p] = Vector2(maxf(cur.x, most), cur.y + most)
	swing_n[p] = swing_n.get(p, 0) + 1


func _after_draw() -> void:
	if pending != "":
		get_root().get_texture().get_image().save_jpg(pending, 0.9)
		pending = ""


## The cloak mesh's skin and a sample of its edges, for the stretch measure (its vertices skinned on the CPU).
func _edges_setup(sk: WandererSkinned) -> void:
	var skel := sk.rig.skeleton
	for n in skel.find_children("*", "MeshInstance3D", true, false):
		if (n as Node).name.begins_with("cloak") and (n as MeshInstance3D).skin != null:
			sk_mesh = n as MeshInstance3D
			break
	if sk_mesh == null:
		print("STRETCH: no cloak mesh")
		return
	var arr := sk_mesh.mesh.surface_get_arrays(0)
	sk_verts = arr[Mesh.ARRAY_VERTEX]
	sk_bones = arr[Mesh.ARRAY_BONES]
	sk_weights = arr[Mesh.ARRAY_WEIGHTS]
	sk_per = int(float(sk_bones.size()) / float(maxi(sk_verts.size(), 1)))
	for i in sk_mesh.skin.get_bind_count():
		sk_bind.append(sk_mesh.skin.get_bind_pose(i))
		var b := sk_mesh.skin.get_bind_bone(i)
		if b < 0:
			b = skel.find_bone(sk_mesh.skin.get_bind_name(i))
		sk_bone.append(b)
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for _k in 40000:
		var t := rng.randi_range(0, int(idx.size() / 3.0) - 1) * 3
		var a := idx[t]
		var b := idx[t + 1 + rng.randi_range(0, 1)]
		var l := sk_verts[a].distance_to(sk_verts[b])
		if l < 0.015:
			continue
		edges_a.append(a)
		edges_b.append(b)
		edge_len.append(l)
	print("STRETCH: %d cloak edges sampled, %d vertices, %d bones a vertex" % [edges_a.size(), sk_verts.size(), sk_per])
	# a check of the measure: skinned with every bone at rest, each vertex must be where the mesh has it
	var errs := PackedFloat32Array()
	var worst_v := -1
	for v in range(0, sk_verts.size(), 7):
		var q := Vector3.ZERO
		for k in sk_per:
			var w := sk_weights[v * sk_per + k]
			if w <= 0.0:
				continue
			var bi := sk_bones[v * sk_per + k]
			q += (sk.rig.rest_global[sk_bone[bi]] * sk_bind[bi] * sk_verts[v]) * w
		errs.append(q.distance_to(sk_verts[v]))
		if worst_v < 0 or errs[errs.size() - 1] > errs[worst_v]:
			worst_v = errs.size() - 1
	var sorted_e := errs.duplicate()
	sorted_e.sort()
	print("STRETCH CHECK at rest: vertex off by median %.4f  95%% %.4f  most %.4f m" % [sorted_e[sorted_e.size() >> 1], sorted_e[int(sorted_e.size() * 0.95)], sorted_e[sorted_e.size() - 1]])
	var wv := worst_v * 7
	var names := ""
	for k in sk_per:
		names += "%s %.2f  " % [skel.get_bone_name(sk_bone[sk_bones[wv * sk_per + k]]), sk_weights[wv * sk_per + k]]
	print("STRETCH CHECK worst vertex %d at %s: %s" % [wv, sk_verts[wv], names])
	print("STRETCH CHECK bind of bone 0: %s  rest_global: %s  bone rest: %s" % [sk_bind[0], sk.rig.rest_global[sk_bone[0]], skel.get_bone_global_rest(sk_bone[0])])


func _skin(skel: Skeleton3D, v: int) -> Vector3:
	var p := Vector3.ZERO
	for k in sk_per:
		var w := sk_weights[v * sk_per + k]
		if w <= 0.0:
			continue
		var bi := sk_bones[v * sk_per + k]
		p += (skel.get_bone_global_pose(sk_bone[bi]) * sk_bind[bi] * sk_verts[v]) * w
	return p


## (95% edge stretch, worst edge stretch) of the sampled edges now, as a ratio to rest.
func _stretch(sk: WandererSkinned) -> Vector2:
	var skel := sk.rig.skeleton
	var r := PackedFloat32Array()
	for e in edges_a.size():
		var d := _skin(skel, edges_a[e]).distance_to(_skin(skel, edges_b[e]))
		r.append(d / edge_len[e])
	r.sort()
	return Vector2(r[int(r.size() * 0.95)], r[r.size() - 1])
