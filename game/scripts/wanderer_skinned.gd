class_name WandererSkinned
extends Node3D
## The wanderer as an imported, rigged and animated model, with the file's own walk and
## run clips. Model G (wanderer_model_g.gd): the Meshy-rigged mesh from
## assets/characters/wanderer/wanderer.glb. Model H (wanderer_model_h.gd): the same mesh
## rigged by Mixamo, assets/characters/wanderer_mixamo/wanderer_mixamo.glb, with G's walk
## and run copied onto its skeleton in Blender and its own idle clip for standing.
## Both are Mixamo skeletons (same bone names).
##
## Every frame wizard.gd calls animate(), which poses the skeleton by hand, in order:
## 1. Locomotion: the walk and run clips, played in step with his real ground speed
##    (both at one shared phase, so the feet stay in step while they blend), eased
##    into standing when he stops (the idle clip if the model has one, else a calm
##    rest pose with a slow breath). The legs turn toward the way he moves
##    (backward: the walk plays in reverse), the spine turns the chest back to the aim.
## 2. The fire arm: wizard.gd's cast pose (the quarterback hold while charging, the
##    overhand throw) laid over the clip on the left arm, and its body twist on the
##    spine; the right arm reaches toward the target for balance.
## The poses are computed here rather than by an AnimationTree, so the hand is final
## when the caster reads it in the same frame (left_hand).
##
## He faces +Z; his left side (the fire arm) is +X.

const SCENE := preload("res://assets/characters/wanderer/wanderer.glb")
const SHADER := preload("res://shaders/lit_actor_gltf.gdshader")

# ----- locomotion -----
const WALK_CLIP := &"walking"
const RUN_CLIP := &"running"
const CLIP_START := 1.0 / 24.0  # each loop's first key repeats its second: a cycle starts here
const WALK_SPEED := 1.45        # m/s: how fast the walk clip's feet pass under him at 1x
const RUN_SPEED := 4.5
const WALK_DROP := 0.028        # G's clips hold the feet a little above the ground: lower him
const RUN_DROP := 0.012         # (a model built with other drops passes its own to _init)
const ANIM_SPEED_MAX := 6.5     # a dash does not spin the legs any faster than this
const STAND_BELOW := 0.9        # m/s: below this he eases toward standing
const LEG_TURN_MAX := deg_to_rad(90.0)  # the legs turn this far toward the way he moves ...
const CHEST_TURN_MAX := deg_to_rad(60.0)  # ... and the chest turns back toward the aim this far
const BACK_ENTER := deg_to_rad(105.0)   # moving further round than this from the aim: walk backward
const BACK_LEAVE := deg_to_rad(80.0)
const SPINE_SHARE: Array[float] = [0.3, 0.65, 1.0]  # of the body turn, reached by Spine, Spine1, Spine2
const BREATH_RATE := 1.7        # radians per second
const ARM_BLEND_RATE := 11.0    # how fast the cast pose takes over the left arm (and lets go)

# ----- arms -----
const WRIST_COCK := -0.5        # the fire hand bends back (palm up under the flame) in the hold
# the right arm reaching toward the target (wizard.gd's BAL_R reaches out to the side
# for the sword; with an empty hand he points at the target): shoulder yaw, pitch, elbow
const BAL_YAW := 0.05
const BAL_PITCH := -1.2
const BAL_ELBOW := -0.3


## One looping clip, sampled into local bone poses.
class Clip:
	var anim: Animation
	var start: float
	var length: float
	var tracks := PackedInt32Array()
	var bones := PackedInt32Array()
	var is_rot: Array[bool] = []

	func _init(a: Animation, skeleton: Skeleton3D) -> void:
		anim = a
		start = CLIP_START
		length = a.length - CLIP_START
		for t in a.get_track_count():
			var type := a.track_get_type(t)
			if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D:
				continue
			var bone := skeleton.find_bone(String(a.track_get_path(t).get_concatenated_subnames()))
			if bone < 0:
				continue
			tracks.append(t)
			bones.append(bone)
			is_rot.append(type == Animation.TYPE_ROTATION_3D)

	## Writes the pose at `phase` (0..1 through one cycle) over the given arrays.
	func sample(phase: float, pos: Array[Vector3], rot: Array[Quaternion]) -> void:
		var t := start + fposmod(phase, 1.0) * length
		for i in tracks.size():
			if is_rot[i]:
				rot[bones[i]] = anim.rotation_track_interpolate(tracks[i], t)
			else:
				pos[bones[i]] = anim.position_track_interpolate(tracks[i], t)


## Where the flame sits: his left wrist, moved every frame (the caster reads it).
var left_hand: Node3D

var _body: Node3D  # the glb instance; turns with the legs
var _skeleton: Skeleton3D
var _walk: Clip
var _run: Clip
var _idle: Clip  # null: he stands in the rest pose and breathes
var _walk_drop := WALK_DROP
var _run_drop := RUN_DROP
var _n := 0

var _rest_pos: Array[Vector3] = []
var _rest_rot: Array[Quaternion] = []
var _rest_global: Array[Transform3D] = []
var _hang: Array[Basis] = []  # each bone's rest basis turned so it points straight down (arms)
var _parent := PackedInt32Array()

# pose buffers
var _pos: Array[Vector3] = []
var _rot: Array[Quaternion] = []
var _pos_b: Array[Vector3] = []
var _rot_b: Array[Quaternion] = []
var _global: Array[Transform3D] = []

var _hips := -1
var _spine: Array[int] = []
var _spine2 := -1
var _left: Array[int] = []   # shoulder, arm, forearm, hand
var _right: Array[int] = []

var _phase := 0.0
var _run_amount := 0.0
var _move := 0.0
var _leg_yaw := 0.0
var _backward := false
var _arm_w := 0.0
var _breath := 0.0
var _idle_phase := 0.0


## `scene`: the glb (with the clips "walking" and "running"); `idle_clip`: its standing
## clip, or empty for the rest pose; the drops lower his hips while walking / running.
func _init(scene: PackedScene = SCENE, idle_clip: StringName = &"", walk_drop: float = WALK_DROP, run_drop: float = RUN_DROP) -> void:
	name = "WandererSkinned"
	_walk_drop = walk_drop
	_run_drop = run_drop
	_body = scene.instantiate() as Node3D
	add_child(_body)
	for n in _body.find_children("*", "Skeleton3D", true, false):
		_skeleton = n as Skeleton3D
	var player: AnimationPlayer = null
	for n in _body.find_children("*", "AnimationPlayer", true, false):
		player = n as AnimationPlayer
	_walk = Clip.new(player.get_animation(WALK_CLIP), _skeleton)
	_run = Clip.new(player.get_animation(RUN_CLIP), _skeleton)
	if idle_clip != &"":
		_idle = Clip.new(player.get_animation(idle_clip), _skeleton)
	player.queue_free()  # the clips are sampled by hand (see animate)

	for n in _skeleton.find_children("*", "MeshInstance3D", true, false):
		_setup_mesh(n as MeshInstance3D)

	_n = _skeleton.get_bone_count()
	for i in _n:
		var rest := _skeleton.get_bone_rest(i)
		_rest_pos.append(rest.origin)
		_rest_rot.append(rest.basis.get_rotation_quaternion())
		_rest_global.append(_skeleton.get_bone_global_rest(i))
		var g := _rest_global[i].basis.orthonormalized()
		_hang.append(Basis(Quaternion(g.y.normalized(), Vector3.DOWN)) * g)
		_parent.append(_skeleton.get_bone_parent(i))
	_pos = _rest_pos.duplicate()
	_rot = _rest_rot.duplicate()
	_pos_b = _rest_pos.duplicate()
	_rot_b = _rest_rot.duplicate()
	_global = _rest_global.duplicate()

	_hips = _bone("Hips")
	_spine = [_bone("Spine"), _bone("Spine1"), _bone("Spine2")]
	_spine2 = _spine[2]
	_left = [_bone("LeftShoulder"), _bone("LeftArm"), _bone("LeftForeArm"), _bone("LeftHand")]
	_right = [_bone("RightShoulder"), _bone("RightArm"), _bone("RightForeArm"), _bone("RightHand")]

	left_hand = Node3D.new()
	left_hand.name = "LeftHand"
	left_hand.top_level = true
	add_child(left_hand)


## Mixamo bone names; the glTF importer turns "mixamorig:Hips" into "mixamorig_Hips".
func _bone(short: String) -> int:
	for prefix: String in ["mixamorig_", "mixamorig:", ""]:
		var i := _skeleton.find_bone(prefix + short)
		if i >= 0:
			return i
	push_error("%s: no bone named %s" % [_body.scene_file_path, short])
	return 0


## The model's material, as the project's lit actor material (see GLTF in
## lit.gdshaderinc): lit by the scene's lights, hemisphere and fog like everything else.
func _setup_mesh(mi: MeshInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for s in mi.mesh.get_surface_count():
		var m := ShaderMaterial.new()
		m.shader = SHADER
		var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
		if src != null:
			m.set_shader_parameter("albedo", src.albedo_color)
			if src.albedo_texture != null:
				m.set_shader_parameter("use_map", true)
				m.set_shader_parameter("map", src.albedo_texture)
			if src.normal_enabled and src.normal_texture != null:
				m.set_shader_parameter("use_normal_map", true)
				m.set_shader_parameter("normal_map", src.normal_texture)
		mi.set_surface_override_material(s, m)


# =====================================================================
# Animation
# =====================================================================

## Poses him for this frame from the player's state (wizard.gd calls it after the
## cast pose is updated), then moves left_hand to the wrist.
func animate(dt: float, w: Wizard) -> void:
	_tick_locomotion(dt, w)
	_compute_globals()
	var cp := w.cast_pose
	var arm_on := w.caster.charging or w.caster.throw_t >= 0.0
	_arm_w = U.damp(_arm_w, 1.0 if arm_on else 0.0, ARM_BLEND_RATE, dt)
	_turn_spine(cp)
	_compute_globals()
	_pose_left_arm(cp)
	_pose_right_arm(cp)
	_compute_globals()
	for i in _n:
		_skeleton.set_bone_pose_position(i, _pos[i])
		_skeleton.set_bone_pose_rotation(i, _rot[i])
	left_hand.global_position = _skeleton.global_transform * _global[_left[3]].origin


func _tick_locomotion(dt: float, w: Wizard) -> void:
	var local_vel := Basis(Vector3.UP, w.yaw).inverse() * Vector3(w.vel.x, 0.0, w.vel.z)
	var speed := local_vel.length()

	# which way the legs walk: toward the movement, or backward away from it
	var leg_target := 0.0
	if speed > 0.3:
		var ang := atan2(local_vel.x, local_vel.z)
		if _backward and absf(ang) < BACK_LEAVE:
			_backward = false
		elif not _backward and absf(ang) > BACK_ENTER:
			_backward = true
		if _backward:
			ang = wrapf(ang + PI, -PI, PI)
		leg_target = clampf(ang, -LEG_TURN_MAX, LEG_TURN_MAX)
	_leg_yaw = U.angle_damp(_leg_yaw, leg_target, 9.0, dt)
	_body.rotation.y = _leg_yaw

	# walk <-> run by speed; the shared phase advances by ground covered / stride
	var s := minf(speed, ANIM_SPEED_MAX)
	_run_amount = U.damp(_run_amount, clampf((s - WALK_SPEED) / (RUN_SPEED - WALK_SPEED), 0.0, 1.0), 10.0, dt)
	var stride := lerpf(WALK_SPEED * _walk.length, RUN_SPEED * _run.length, _run_amount)
	_phase = fposmod(_phase + (-1.0 if _backward else 1.0) * s / stride * dt, 1.0)
	_move = U.damp(_move, clampf(s / STAND_BELOW, 0.0, 1.0), 10.0, dt)
	_breath += dt * BREATH_RATE
	if _idle != null:
		_idle_phase = fposmod(_idle_phase + dt / _idle.length, 1.0)

	# walk, blended toward run
	for i in _n:
		_pos[i] = _rest_pos[i]
		_rot[i] = _rest_rot[i]
		_pos_b[i] = _rest_pos[i]
		_rot_b[i] = _rest_rot[i]
	_walk.sample(_phase, _pos, _rot)
	if _run_amount > 0.001:
		_run.sample(_phase, _pos_b, _rot_b)
		for i in _n:
			_pos[i] = _pos[i].lerp(_pos_b[i], _run_amount)
			_rot[i] = _rot[i].slerp(_rot_b[i], _run_amount)
	_pos[_hips].y -= lerpf(_walk_drop, _run_drop, _run_amount)
	# ... and toward standing (the rest pose, breathing) when slow
	if _move < 0.999:
		_stand_pose()
		for i in _n:
			_pos[i] = _pos_b[i].lerp(_pos[i], _move)
			_rot[i] = _rot_b[i].slerp(_rot[i], _move)


## The standing pose into the b buffers: the idle clip, or the rest pose with a slow
## breath in the chest.
func _stand_pose() -> void:
	for i in _n:
		_pos_b[i] = _rest_pos[i]
		_rot_b[i] = _rest_rot[i]
	if _idle != null:
		_idle.sample(_idle_phase, _pos_b, _rot_b)
		return
	var breath := sin(_breath) * 0.012
	var chest := _spine[1]
	_rot_b[chest] = _rot_b[chest] * Quaternion(Vector3.RIGHT, breath)


## Local poses -> skeleton-space transforms (parents come before children).
func _compute_globals() -> void:
	for i in _n:
		var local := Transform3D(Basis(_rot[i]), _pos[i])
		var p := _parent[i]
		_global[i] = local if p < 0 else _global[p] * local


## The chest faces the aim again after the legs turned (spread down the spine), plus
## the cast pose's body twist, lean and roll.
func _turn_spine(cp: PackedFloat32Array) -> void:
	var tw := Basis.from_euler(Vector3(cp[Wizard.P.LEAN], cp[Wizard.P.TWIST], cp[Wizard.P.ROLL]), EULER_ORDER_XYZ)
	var back := clampf(_leg_yaw, -CHEST_TURN_MAX, CHEST_TURN_MAX)
	var turn := (Basis(Vector3.UP, -back) * tw).get_rotation_quaternion()
	var prev := Quaternion.IDENTITY
	for k in _spine.size():
		var b := _spine[k]
		var d := Quaternion.IDENTITY.slerp(turn, SPINE_SHARE[k])
		# new global = d * global; new local = (prev * parent)^-1 * d * global
		var parent_q := _global[_parent[b]].basis.get_rotation_quaternion()
		var own_q := _global[b].basis.get_rotation_quaternion()
		_rot[b] = ((prev * parent_q).inverse() * d * own_q).normalized()
		prev = d


## The upper body's turn from its rest pose to now (clip, legs and twist included).
func _chest_frame() -> Basis:
	return _global[_spine2].basis.orthonormalized() * _rest_global[_spine2].basis.orthonormalized().inverse()


## The fire arm in wizard.gd's pose: the shoulder turned by (pitch, yaw), the elbow
## bent, the wrist bent back as the elbow cocks, all from the arm hanging straight
## down; laid over the clip by the charge / throw blend.
func _pose_left_arm(cp: PackedFloat32Array) -> void:
	if _arm_w <= 0.001:
		return
	var chest := _chest_frame()
	var sh := chest * Basis.from_euler(Vector3(cp[Wizard.P.PITCH], cp[Wizard.P.YAW], 0.0), EULER_ORDER_YXZ)
	var elbow := sh * Basis(Vector3.RIGHT, cp[Wizard.P.ELBOW])
	var cock := clampf(cp[Wizard.P.ELBOW] / Wizard.COCK_L[Wizard.P.ELBOW], 0.0, 1.0)
	var wrist := elbow * Basis(Vector3.RIGHT, WRIST_COCK * cock)
	_override_chain(_left, [sh * _hang[_left[1]], elbow * _hang[_left[2]], wrist * _hang[_left[3]]], _arm_w)


## The right arm reaches toward the target while charging / throwing (the pose's BAL).
func _pose_right_arm(cp: PackedFloat32Array) -> void:
	var bal := cp[Wizard.P.BAL] * _arm_w
	if bal <= 0.001:
		return
	var chest := _chest_frame()
	var sh := chest * Basis.from_euler(Vector3(BAL_PITCH, BAL_YAW, 0.0), EULER_ORDER_YXZ)
	var elbow := sh * Basis(Vector3.RIGHT, BAL_ELBOW)
	_override_chain(_right, [sh * _hang[_right[1]], elbow * _hang[_right[2]], elbow * _hang[_right[3]]], clampf(bal, 0.0, 1.0))


## Blends an arm (upper arm, forearm, hand) toward target skeleton-space bases.
## chain[0] is the shoulder (collarbone), which keeps the clip's pose.
func _override_chain(chain: Array[int], targets: Array[Basis], weight: float) -> void:
	var parent_basis := _global[chain[0]].basis
	for k in 3:
		var b := chain[k + 1]
		var target := targets[k].orthonormalized()
		var local_target := (parent_basis.orthonormalized().inverse() * target).get_rotation_quaternion()
		_rot[b] = _rot[b].slerp(local_target, weight).normalized()
		parent_basis = target


# =====================================================================
# Dash afterimages
# =====================================================================

## A copy of the skeleton and its skinned mesh in `material`, for an afterimage.
func make_ghost(material: Material) -> Skeleton3D:
	var ghost := _skeleton.duplicate() as Skeleton3D
	for n in ghost.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mi.get_surface_override_material_count():
			mi.set_surface_override_material(s, null)
	return ghost


## Freezes a ghost (from make_ghost, under the top-level `root`) in the current pose.
func pose_ghost(ghost: Skeleton3D, root: Node3D) -> void:
	for i in _n:
		ghost.set_bone_pose_position(i, _pos[i])
		ghost.set_bone_pose_rotation(i, _rot[i])
	root.global_transform = _skeleton.global_transform
