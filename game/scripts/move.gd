class_name Move
extends RefCounted
## The user's changes to one of the game's moves, made in the game's animation editor (PoseTool's timeline; the user's
## call, 2026-10-16: "if I launch the move in the game, I can just press P and start interacting with that move
## immediately"). A move is whatever a body does as one action (the wanderer's casts, sword swings and dodge; a
## Bloomrot's attack and fall; a Shackled's throw, pull and punch), named by the body (MovePlayer.clock). Its changes
## are key poses laid on top of it: at each key, each body part's turn from the move's own pose (a local rotation, the
## move's * it), on one smooth curve through the keys, from none at the move's start to none at its end unless those
## are keyed too. Kept as JSON in DIR/<kind>/<move>.json (kind: whose body: wanderer, bloomrot, shackled).

const DIR := "res://assets/moves"
const FPS := 30.0  # keys sit on this grid (s)

## One key: its time, and each part's bone (its name without the "mixamorig" prefix) -> its turn from the move's pose.
class KeyPose:
	var t := 0.0
	var bones: Dictionary[String, Quaternion] = {}

	func copy() -> KeyPose:
		var k := KeyPose.new()
		k.t = t
		k.bones = bones.duplicate()
		return k


## One run of a move as it played (MovePlayer records it): each frame's time and its parts' local rotations.
class Take:
	var times := PackedFloat32Array()
	var poses: Array[Dictionary] = []  # Dictionary[String, Quaternion] each

	func duration() -> float:
		return times[times.size() - 1] if not times.is_empty() else 0.0

	func add(t: float, pose: Dictionary[String, Quaternion]) -> void:
		times.append(t)
		poses.append(pose)

	## The pose at `t`, between its two frames.
	func pose_at(t: float) -> Dictionary[String, Quaternion]:
		var out: Dictionary[String, Quaternion] = {}
		if times.is_empty():
			return out
		var i := times.bsearch(t)
		if i <= 0:
			out.assign(poses[0])
			return out
		if i >= times.size():
			out.assign(poses[poses.size() - 1])
			return out
		var a: Dictionary = poses[i - 1]
		var b: Dictionary = poses[i]
		var u := clampf((t - times[i - 1]) / maxf(times[i] - times[i - 1], 1e-5), 0.0, 1.0)
		for bone: String in a:
			var qa: Quaternion = a[bone]
			var qb: Quaternion = b.get(bone, qa)
			out[bone] = qa.slerp(qb, u)
		return out


var id := ""     # the move's name, as its body calls it
var kind := ""
var length := 1.0  # s: the move's own length (its take's)
var keys: Array[KeyPose] = []  # in time order
var events: Dictionary[String, float] = {}  # "hit" -> s

static var dry_run := false  # (tests that pose without meaning a change: kept in memory only, never written)
static var _cache: Dictionary[String, Move] = {}  # "kind/id" -> its changes (none: not in it)
static var _looked: Dictionary[String, bool] = {}


static func snap(t: float) -> float:
	return roundf(t * FPS) / FPS


static func path_for(kind_name: String, move_id: String) -> String:
	return "%s/%s/%s.json" % [DIR, kind_name, move_id.validate_filename()]


## The changes to move `move_id` of `kind_name`'s body (read once, then kept), or null.
static func changes_for(kind_name: String, move_id: String) -> Move:
	var key := kind_name + "/" + move_id
	if not _looked.has(key):
		_looked[key] = true
		var m := load_move(kind_name, move_id)
		if m != null:
			_cache[key] = m
	return _cache.get(key, null)


## Everything read before is read again as it is next needed (Live mode: a move's file changed).
static func forget() -> void:
	_cache.clear()
	_looked.clear()


static func _remember(m: Move) -> void:
	var key := m.kind + "/" + m.id
	_looked[key] = true
	if m.keys.is_empty():
		_cache.erase(key)
	else:
		_cache[key] = m


func copy_keys() -> Array[KeyPose]:
	var out: Array[KeyPose] = []
	for k in keys:
		out.append(k.copy())
	return out


## The key at time `t` (on the grid), or -1.
func key_at(t: float) -> int:
	for i in keys.size():
		if absf(keys[i].t - t) < 0.5 / FPS:
			return i
	return -1


## Sets the key at time `t` (one there is replaced, or a new one added).
func set_key(t: float, bones: Dictionary[String, Quaternion]) -> void:
	var i := key_at(t)
	if i >= 0:
		keys[i].bones = bones.duplicate()
		return
	var k := KeyPose.new()
	k.t = snap(t)
	k.bones = bones.duplicate()
	keys.append(k)
	sort_keys()


func sort_keys() -> void:
	keys.sort_custom(func(a: KeyPose, b: KeyPose) -> bool: return a.t < b.t)


## Each part's turn from the move's own pose at `t` s: one smooth curve through the keys (cubic, through each key, not
## stopping at it), from none at 0 to none at the move's end where those are not keyed.
func delta_at(t: float) -> Dictionary[String, Quaternion]:
	var out: Dictionary[String, Quaternion] = {}
	if keys.is_empty():
		return out
	var list: Array[KeyPose] = keys.duplicate()
	var none := KeyPose.new()
	for bone: String in keys[0].bones:
		none.bones[bone] = Quaternion.IDENTITY
	if keys[0].t > 0.5 / FPS:
		list.push_front(none)
	if keys[keys.size() - 1].t < length - 0.5 / FPS:
		var end := none.copy()
		end.t = length
		list.append(end)
	if t <= list[0].t or list.size() == 1:
		return list[0].bones.duplicate()
	var last := list[list.size() - 1]
	if t >= last.t:
		return last.bones.duplicate()
	var i := 0
	while i < list.size() - 2 and t >= list[i + 1].t:
		i += 1
	var a := list[i]
	var b := list[i + 1]
	var pre := list[maxi(i - 1, 0)]
	var post := list[mini(i + 2, list.size() - 1)]
	var span := maxf(b.t - a.t, 1e-4)
	var u := (t - a.t) / span
	var pre_t := (pre.t - a.t) if pre != a else -span
	var post_t := (post.t - a.t) if post != b else 2.0 * span
	for bone: String in a.bones:
		var qa: Quaternion = a.bones[bone]
		var qb: Quaternion = b.bones.get(bone, qa)
		var qpre: Quaternion = pre.bones.get(bone, qa)
		var qpost: Quaternion = post.bones.get(bone, qb)
		out[bone] = qa.spherical_cubic_interpolate_in_time(qb, qpre, qpost, u, span, pre_t, post_t).normalized()
	return out


## Writes it (no keys left: its file goes), and the game plays it from now on.
func save() -> Error:
	_remember(self)
	if dry_run:
		return OK
	var path := path_for(kind, id)
	if keys.is_empty():
		if FileAccess.file_exists(path):
			return DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return OK
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("%s/%s" % [DIR, kind]))
	var data := {"move": id, "kind": kind, "length": length, "events": events, "keys": []}
	var key_list: Array = data["keys"]
	for k in keys:
		var bones := {}
		for bone: String in k.bones:
			var q: Quaternion = k.bones[bone]
			if q.is_equal_approx(Quaternion.IDENTITY):
				continue  # (an unchanged part)
			bones[bone] = [snappedf(q.x, 0.00001), snappedf(q.y, 0.00001), snappedf(q.z, 0.00001), snappedf(q.w, 0.00001)]
		key_list.append({"t": k.t, "bones": bones})
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	return OK


static func load_move(kind_name: String, move_id: String) -> Move:
	var path := path_for(kind_name, move_id)
	if not FileAccess.file_exists(path):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return null
	var data: Dictionary = parsed
	var m := Move.new()
	m.id = move_id
	m.kind = kind_name
	var length_v: float = data.get("length", 1.0)
	m.length = length_v
	var ev: Dictionary = data.get("events", {})
	for e: String in ev:
		var at: float = ev[e]
		m.events[e] = at
	var key_list: Array = data.get("keys", [])
	var all_bones: Dictionary[String, bool] = {}
	for item: Variant in key_list:
		var kd: Dictionary = item
		var k := KeyPose.new()
		var kt: float = kd.get("t", 0.0)
		k.t = kt
		var bones: Dictionary = kd.get("bones", {})
		for bone: String in bones:
			var v: Array = bones[bone]
			var q := PackedFloat32Array(v)
			k.bones[bone] = Quaternion(q[0], q[1], q[2], q[3]).normalized()
			all_bones[bone] = true
		m.keys.append(k)
	for k in m.keys:  # (every key names every changed part: the unchanged ones were left out of the file)
		for bone: String in all_bones:
			if not k.bones.has(bone):
				k.bones[bone] = Quaternion.IDENTITY
	m.sort_keys()
	return m
