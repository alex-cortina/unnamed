extends SceneTree
## (temp) Cloth stretch in the game, cloth physics included: the skinned mesh is computed here from the bone poses the
## physics left (read in the simulator's modification_processed signal, before the skeleton restores them), and every
## mesh edge is measured against its rest length. Stands, runs, stops. --nophys turns the cape physics off.

const MEASURE_STAND: Array[int] = [40, 52]
const MEASURE_RUN: Array[int] = [100, 112, 124, 136, 148, 160, 172, 184, 196]
const MEASURE_STOP: Array[int] = [212, 224, 236, 260, 300]

var main: Main
var frame := 0
var skel: Skeleton3D
var sim: SpringBoneSimulator3D
var verts := PackedVector3Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var bind_bone := PackedInt32Array()
var bind_pose: Array[Transform3D] = []
var cape_vert := PackedByteArray()
var e0 := PackedInt32Array()
var e1 := PackedInt32Array()
var rest_len := PackedFloat32Array()
var totals := {}


func _initialize() -> void:
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate() as Main
	get_root().add_child(main)


func _setup() -> void:
	var w: Wizard = main._wizard
	var body: WandererSkinned = w.get("_skinned")
	skel = body.rig.skeleton
	for n in skel.find_children("*", "SpringBoneSimulator3D", false, false):
		sim = n as SpringBoneSimulator3D
	var mi: MeshInstance3D = null
	for n in skel.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.skin != null and (mi == null or m.mesh.get_surface_count() > 0 and _count(m) > _count(mi)):
			mi = m
	var skin := mi.skin
	for b in skin.get_bind_count():
		var bb := skin.get_bind_bone(b)
		if bb < 0:
			bb = skel.find_bone(skin.get_bind_name(b))
		bind_bone.append(bb)
		bind_pose.append(skin.get_bind_pose(b))
	var base := 0
	var seen := {}
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var per := floori(float(bo.size()) / v.size())
		for i in v.size():
			verts.append(v[i])
			for k in 4:
				bones.append(bo[i * per + k] if k < per else 0)
				weights.append(we[i * per + k] if k < per else 0.0)
		for t in range(0, idx.size(), 3):
			for k in 3:
				var a := base + idx[t + k]
				var b := base + idx[t + (k + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not seen.has(key):
					seen[key] = true
					e0.append(key.x)
					e1.append(key.y)
		base += v.size()
	cape_vert.resize(verts.size())
	for i in verts.size():
		var c := 0.0
		for k in 4:
			var bb := bind_bone[bones[i * 4 + k]]
			if bb >= 0 and skel.get_bone_name(bb).contains("Cape"):
				c += weights[i * 4 + k]
		cape_vert[i] = 1 if c > 0.05 else 0
	var rest := _skin(true)
	rest_len.resize(e0.size())
	for e in e0.size():
		rest_len[e] = (rest[e0[e]] - rest[e1[e]]).length()
	print("SKIN vertices %d, edges %d, binds %d, cape vertices %d" % [verts.size(), e0.size(), bind_bone.size(), cape_vert.count(1)])


func _count(m: MeshInstance3D) -> int:
	var am := m.mesh as ArrayMesh
	if am == null:
		return 0
	var n := 0
	for s in am.get_surface_count():
		n += am.surface_get_array_len(s)
	return n


func _skin(at_rest: bool) -> PackedVector3Array:
	var mats: Array[Transform3D] = []
	for b in bind_bone.size():
		var g := skel.get_bone_global_rest(bind_bone[b]) if at_rest else skel.get_bone_global_pose(bind_bone[b])
		mats.append(g * bind_pose[b])
	var out := PackedVector3Array()
	out.resize(verts.size())
	for i in verts.size():
		var p := Vector3.ZERO
		for k in 4:
			var wk := weights[i * 4 + k]
			if wk > 0.0:
				p += (mats[bones[i * 4 + k]] * verts[i]) * wk
		out[i] = p
	return out


func _measure(tag: String) -> void:
	var p := _skin(false)
	var n25 := 0
	var n25c := 0
	for e in e0.size():
		var l0 := rest_len[e]
		if l0 < 1e-5:
			continue
		if (p[e0[e]] - p[e1[e]]).length() > 2.5 * l0:
			n25 += 1
			if cape_vert[e0[e]] == 1 or cape_vert[e1[e]] == 1:
				n25c += 1
	var t: Vector3i = totals.get(tag, Vector3i.ZERO)
	totals[tag] = t + Vector3i(n25, n25c, 1)


func _on_mod() -> void:
	if frame in MEASURE_STAND:
		_measure("stand")
	elif frame in MEASURE_RUN:
		_measure("run")
	elif frame in MEASURE_STOP:
		_measure("stop")


func _process(_d: float) -> bool:
	frame += 1
	if frame == 2:
		main.demo_input_only = true
		main.ignore_focus_loss = true
		main.set("_mouse", Vector2(640, 200))
		_setup()
		if sim != null:
			sim.modification_processed.connect(_on_mod)
			if "--nophys" in OS.get_cmdline_user_args():
				sim.active = false
	if (sim == null or not sim.active) and frame > 2:
		var tag := "stand" if frame in MEASURE_STAND else ("run" if frame in MEASURE_RUN else ("stop" if frame in MEASURE_STOP else ""))
		if tag != "":
			_measure(tag)   # (a body without cape physics: its pose as the game sets it)
	if frame == 60:
		Input.action_press("move_up")
	if frame == 200:
		Input.action_release("move_up")
	if frame >= 302:
		for tag: String in ["stand", "run", "stop"]:
			var t: Vector3i = totals.get(tag, Vector3i.ZERO)
			print("STRETCH %-5s edges past 2.5x per frame: %6.0f  (on cape-chain cloth %6.0f)  over %d frames" % [tag, float(t.x) / maxi(t.z, 1), float(t.y) / maxi(t.z, 1), t.z])
		return true
	return false
