class_name AnimClip
extends RefCounted
## One clip of a rigged model, sampled by hand into local bone poses (WandererSkinned poses the skeleton itself,
## so the hand is final when the caster reads it in the same frame). Looping clips sample by phase (sample),
## one-shots by time (sample_at); travel gives the clip's root motion.

const START := 1.0 / 24.0  # each clip's first key repeats its second: a cycle starts here

var anim: Animation
var start: float
var length: float
var tracks := PackedInt32Array()
var bones := PackedInt32Array()
var is_rot: Array[bool] = []
var root_track := -1  # the rig node's own position: how far the clip moves him (run_stop)


func _init(a: Animation, skeleton: Skeleton3D) -> void:
	anim = a
	start = START
	length = a.length - START
	for t in a.get_track_count():
		var type := a.track_get_type(t)
		if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D:
			continue
		if type == Animation.TYPE_POSITION_3D and a.track_get_path(t).get_subname_count() == 0:
			root_track = t
			continue
		var bone := skeleton.find_bone(String(a.track_get_path(t).get_concatenated_subnames()))
		if bone < 0:
			continue
		tracks.append(t)
		bones.append(bone)
		is_rot.append(type == Animation.TYPE_ROTATION_3D)


## Writes the pose at `phase` (0..1 through one cycle) over the given arrays.
func sample(phase: float, pos: Array[Vector3], rot: Array[Quaternion]) -> void:
	sample_at(fposmod(phase, 1.0) * length, pos, rot)


## Writes the pose `time` seconds into the clip (clamped to its ends).
func sample_at(time: float, pos: Array[Vector3], rot: Array[Quaternion]) -> void:
	var t := start + clampf(time, 0.0, length)
	for i in tracks.size():
		if is_rot[i]:
			rot[bones[i]] = anim.rotation_track_interpolate(tracks[i], t)
		else:
			pos[bones[i]] = anim.position_track_interpolate(tracks[i], t)


## Where the clip has carried him `time` seconds in, in his own frame (x: his left, z: forward;
## zero without a root track).
func travel(time: float) -> Vector3:
	if root_track < 0:
		return Vector3.ZERO
	var t := start + clampf(time, 0.0, length)
	var d := anim.position_track_interpolate(root_track, t) - anim.position_track_interpolate(root_track, start)
	return Vector3(d.x, 0.0, d.z)
