class_name MovePlayer
extends SkeletonModifier3D
## On every body the animation editor can change (the wanderer, the Bloomrots, the Shackled): it runs after the body's
## own animation and code, as the skeleton's first modifier (before the cape's springs). Each frame it asks the body
## which move it is in and how far (clock), records the move's own pose (Move.Take: the editor shows and changes the
## move from it), and lays the user's changes to that move (Move.changes_for) on top, at that time.

const KEEP := 6.0  # s: a take longer than this stops recording (a stuck move)
## The moves that go on and on (standing, walking, running). Standing just after a move ended (under RECENT s before),
## the editor opens that move, not the idle; running or walking, the run or walk he is in (opening a stop he ran on
## from showed the stop's pose, not the run's: the user's report, 2026-10-16, "the sword is incorrect").
const LOOPS: PackedStringArray = ["idle", "walk", "walk_back", "run"]
const RECENT := 1.0

static var editing := false  # (the pose tool is open: the bodies are frozen, it shows them itself)

var kind := ""
## () -> Array [move: String, t: float]: the move the body is in ("": none, walking or standing) and its time in it
## (s; < 0: counted here from its start)
var clock: Callable
var take: Move.Take        # the move playing now, as recorded so far
var take_id := ""
var take_t := 0.0
var last: Dictionary[String, Move.Take] = {}  # each move's last full run
var recent := ""  # the move that played last
var recent_action := ""  # ... of the ones that are not LOOPS, and when it ended (s, Time)
var recent_end := -100.0
var _bones: Dictionary[String, int] = {}


## Puts one on skeleton `sk` (the first time), for `kind_name`'s body, its moves told by `move_clock`.
static func on(sk: Skeleton3D, kind_name := "", move_clock := Callable()) -> MovePlayer:
	for c in sk.get_children():
		if c is MovePlayer:
			return c as MovePlayer
	var p := MovePlayer.new()
	p.name = "MovePlayer"
	p.kind = kind_name
	p.clock = move_clock
	sk.add_child(p)
	sk.move_child(p, 0)
	for part in PoseTool.PART_BONES:
		var b := PoseTool._find(sk, part)
		if b >= 0:
			p._bones[part] = b
	return p


## For the editor: the move to show (the one playing, as its last full run if that is longer than this one so far; or
## the one that played last), [move, take, time now]; [] if none yet.
func take_to_edit() -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	if (take_id == "" or take_id == "idle") and last.has(recent_action) and now - recent_end < RECENT:
		var done: Move.Take = last[recent_action]
		return [recent_action, done, done.duration()]
	if take_id != "" and take != null:
		var full: Move.Take = last.get(take_id, null)
		if full != null and full.duration() > take.duration():
			return [take_id, full, take_t]
		return [take_id, take, take_t]
	if recent != "" and last.has(recent):
		return [recent, last[recent], 0.0]
	return []


func _process_modification_with_delta(delta: float) -> void:
	if editing or not clock.is_valid():
		return
	var sk := get_skeleton()
	if sk == null:
		return
	var now: Array = clock.call()
	var id: String = now[0]
	var own_t: float = now[1]
	var restart := id != take_id or (own_t >= 0.0 and own_t < take_t - 0.0001)
	if restart:
		if take_id != "" and take != null and take.times.size() > 1:
			last[take_id] = take
			recent = take_id
			if not take_id in LOOPS:
				recent_action = take_id
				recent_end = Time.get_ticks_msec() / 1000.0
		take = Move.Take.new() if id != "" else null
		take_t = maxf(own_t, 0.0)
	else:
		take_t = own_t if own_t >= 0.0 else take_t + delta
	take_id = id
	if id == "":
		return
	var pose: Dictionary[String, Quaternion] = {}
	for part: String in _bones:
		pose[part] = sk.get_bone_pose_rotation(_bones[part])
	if take.duration() < KEEP:
		take.add(take_t, pose)
	var changes := Move.changes_for(kind, id)
	if changes == null:
		return
	var d := changes.delta_at(take_t)
	for part: String in d:
		if _bones.has(part):
			sk.set_bone_pose_rotation(_bones[part], (pose[part] * d[part]).normalized())
