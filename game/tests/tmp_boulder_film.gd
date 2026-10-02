extends SceneTree
## Temporary (boulder film): boots the desert stage like review_capture.gd, clicks the boulder standing at CLICK,
## films it every 2 frames, and prints one line per frame: hand-rock distance, rock hiding his body (approx.,
## bone points inside the rock's screen hull and behind it), hand velocity, launch moment.
##   godot --path game --fixed-fps 60 --resolution 1280x720 -s res://tests/tmp_boulder_film.gd -- --out=DIR --cam=game|front --face=down|side

const CLICK := 120
const END := 240
var main: Node
var frame := 0
var out := ""
var cam := "game"
var face := "down"
var orbit := 0.0
var pending := ""
var _last_hand := Vector3.ZERO
var _was_holding := false


func _initialize() -> void:
	seed(12345)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--cam="):
			cam = a.substr(6)
		if a.begins_with("--orbit="):
			orbit = deg_to_rad(a.substr(8).to_float())
		if a.begins_with("--face="):
			face = a.substr(7)
	StageSelect.kind = StageSelect.Kind.DESERT
	StageSelect.chosen = true
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_root().add_child(main)
	RenderingServer.frame_post_draw.connect(_after_draw)


func _body_points(s: WandererSkinned) -> Array[Vector3]:
	var rig := s.rig
	var xf := rig.skeleton.global_transform
	var pts: Array[Vector3] = []
	for i in rig.n:
		var p := xf * rig.global[i].origin
		pts.append(p)
		var par := rig.parent[i]
		if par >= 0:
			var q := xf * rig.global[par].origin
			for k in range(1, 4):
				pts.append(q.lerp(p, k / 4.0))
	return pts


func _process(_delta: float) -> bool:
	frame += 1
	var wv: Variant = main.get("_wizard")
	if not wv is Wizard:
		return frame > 600
	var w: Wizard = wv
	var c: Caster = main.get("_caster")
	var camera: CameraRig = main.get("_camera")
	if frame == 2:
		w.max_health = 1.0e9
		w.health = w.max_health
		main.set("demo_input_only", true)
		main.set("ignore_focus_loss", true)
	if frame >= 2:
		var sp := camera.unproject_position(w.position + Vector3.UP * 1.0)
		main.set("_mouse", sp + (Vector2(0, 260) if face == "down" else Vector2(380, 0)))
	if frame == CLICK:
		c.rock_unlocked = true
		w.mana = w.max_mana
		c.throw_rock()
	if cam == "front" and frame >= 3:
		var yaw := w.yaw + orbit
		var center := w.position + Vector3(0, 0.95, 0)
		var eye := center + Vector3(sin(yaw) * cos(0.18), sin(0.18), cos(yaw) * cos(0.18)) * 3.0
		InspectCamera.active = true
		InspectCamera.yaw = yaw
		InspectCamera.tilt = 0.18
		InspectCamera.dist = 3.0
		camera.close_up(eye, center, 40.0)
	var s: WandererSkinned = w.get("_skinned")
	var hand := s.left_hand.global_position
	var hv := (hand - _last_hand) * 60.0
	_last_hand = hand
	if frame >= CLICK - 4 and frame <= END:
		var rocks: Rocks = main.get("_rocks")
		var rs: Array = rocks.get("_rocks")
		var rock: MeshInstance3D = null
		for r: Variant in rs:
			if r.active:
				rock = r.node
		var line := "f=%d t=%.3f hold=%s throw_t=%.3f yaw=%.2f" % [frame, (frame - CLICK) / 60.0, c.rock_holding, c.throw_t, w.yaw]
		if _was_holding and not c.rock_holding:
			line += " LAUNCH"
		_was_holding = c.rock_holding
		var aim := Vector3(sin(w.yaw), 0, cos(w.yaw))
		line += " hand=(%.2f,%.2f,%.2f) hand_fwd_spd=%.2f hand_spd=%.2f" % [hand.x, hand.y, hand.z, hv.dot(aim), hv.length()]
		var head := s.rig.skeleton.global_transform * s.rig.global[s.rig.bone("Head")].origin
		line += " head_y=%.2f" % head.y
		var xf := s.rig.skeleton.global_transform
		var L := s.rig.left
		var ps: Array[Vector3] = []
		for b: int in [L[1], L[2], L[3]]:
			ps.append(xf * s.rig.global[b].origin)
		var f3 := Vector3(sin(w.yaw), 0, cos(w.yaw))
		var l3 := Vector3.UP.cross(f3)
		var ua := (ps[1] - ps[0]).normalized()
		var fa := (ps[2] - ps[1]).normalized()
		line += " upper(f,u,l)=(%.2f,%.2f,%.2f) fore=(%.2f,%.2f,%.2f) pose=%s palm=%.2f" % [ua.dot(f3), ua.y, ua.dot(l3), fa.dot(f3), fa.y, fa.dot(l3), str(w.cast_pose), w.palm]
		if rock != null:
			var rp := rock.global_position
			var aabb := rock.get_aabb()
			var size := (rock.global_transform.basis * aabb.size).abs()
			line += " rock=(%.2f,%.2f,%.2f) rock_scale=%.2f rock_aabb_y=%.2f hand-rock=%.2f hand-rock_surface~%.2f" % [
				rp.x, rp.y, rp.z, rock.scale.x, aabb.size.y * rock.scale.x, hand.distance_to(rp), hand.distance_to(rp) - aabb.size.x * rock.scale.x * 0.5]
			# hidden fraction from the current camera
			var arr := rock.mesh.surface_get_arrays(0)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var cam_inv := camera.global_transform.affine_inverse()
			var p2 := PackedVector2Array()
			var near_d := INF
			for v in verts:
				var wp := rock.global_transform * v
				p2.append(camera.unproject_position(wp))
				near_d = minf(near_d, -(cam_inv * wp).z)
			var hull := Geometry2D.convex_hull(p2)
			var pts := _body_points(s)
			var hid := 0
			for p in pts:
				if Geometry2D.is_point_in_polygon(camera.unproject_position(p), hull) and -(cam_inv * p).z > near_d:
					hid += 1
			var head_hidden := Geometry2D.is_point_in_polygon(camera.unproject_position(head), hull) and -(cam_inv * head).z > near_d
			line += " hidden=%d%% head_hidden=%s" % [roundi(100.0 * hid / pts.size()), head_hidden]
		print(line)
		if frame % 2 == 0 and out != "":
			pending = "%s/%04d.jpg" % [out, frame]
	return frame > END


func _after_draw() -> void:
	if pending != "":
		get_root().get_texture().get_image().save_jpg(pending, 0.9)
		pending = ""
