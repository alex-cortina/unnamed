class_name WandererSword
extends RefCounted
## The wanderer's sword (WandererSkinned.add_sword): the blade in his right fist, and what it does to his arm.
## It is only out while he fights, like Zagreus's: it appears with the first click (draw: a quick grow and a flash of
## glow), stays SWORD_HOLD seconds after the last swing ends, then vanishes (it fades as a glowing afterimage) and he
## is unarmed again. The fist closes and opens with it. Between swings he carries it low and loose (pose_carry); the dash
## attack coils the arm and thrusts it at the target (dash_arm). The swings themselves (their clips and timing) are
## WandererSkinned's: every frame it tells this how much a swing has the arm (tick).

# the sword is only out while he fights: it appears with the first click, stays
# SWORD_HOLD seconds after the last swing ends, then vanishes and he is unarmed again
const SWORD_HOLD := 1.25
const SWORD_STILL := 0.3  # below this much of locomotion's move (standing) for SWORD_STILL_T s, a sword no swing holds
const SWORD_STILL_T := 0.2  # vanishes (he carries it only while he moves)
const SWORD_APPEAR := 0.08      # s: it grows into the hand, with a flash of glow
const SWORD_VANISH := 0.22      # s: it fades away as a glowing afterimage (0.35: the user, 2026-10-17, wanted the carried
                                # sword gone and the arm back "quicker", from a stop)
const SWORD_FLASH := 0.22       # s: the glow of its appearing lingers this long (it grows in faster)
const SWORD_FLASH_GLOW := 0.9   # opacity of the appearing flash, and of the vanishing afterimage
const SWORD_FADE_GLOW := 0.75
const SWORD_GLOW := Vector3(0.9, 0.3, 0.06)  # the dash afterimages' glow
const GLOW_NODE := "SwordGlow"
const ARM_FREE := 0.2  # s: after the sword has vanished, the arm comes back from holding it (the fist opens; 0.3 before)
const BLADE_BASE := -0.19  # the sword's local y (WandererModel.build_sword) where the trail starts (below the guard) ...
const BLADE_TIP := -0.97   # ... and ends
## The sword hand's fist: these bones curl about the axes of the slash clip's own fist, by add_sword's angles.
const FIST_BONES: Array[String] = ["RightHandThumb1", "RightHandThumb2", "RightHandThumb3", "RightHandIndex1", "RightHandIndex2", "RightHandIndex3"]
## Carried between swings, held low and loose (an anime swordsman's): the arm hangs, and the blade points down, a
## little out and back (CARRY_STAND: out, down, back), trailing further behind him as he runs (CARRY_RUN), its tip
## CARRY_TIP_CLEAR above the floor at the lowest. The wrist bends at most CARRY_WRIST_MAX toward that; the loose fist
## lets the sword pivot the rest (at most CARRY_PIVOT_MAX), and turn about the blade to put its edge down and back
## (at most CARRY_ROLL_MAX).
const CARRY_STAND := Vector3(0.6, 0.75, 0.85)
const CARRY_RUN := Vector3(0.55, 0.55, 1.0)
const CARRY_TIP_CLEAR := 0.08
const CARRY_WRIST_MAX := deg_to_rad(60.0)
const CARRY_PIVOT_MAX := deg_to_rad(90.0)
const CARRY_ROLL_MAX := deg_to_rad(60.0)
## ... and the sword arm keeps only this much of locomotion's swing (the sprint's pump would raise the blade past his
## head): the rest goes toward the idle's hanging arm.
const CARRY_ARM_KEEP := 0.3
## ... held straight (the elbow as at rest), reaching this far back from hanging, and this far out to his side.
const CARRY_REACH_BACK := deg_to_rad(45.0)
const CARRY_REACH_OUT := deg_to_rad(28.0)
const CARRY_MOVING := Vector2(0.15, 0.5)  # locomotion's move over which the carry pose comes in (none standing)
## ... and once it is in, it holds while the sword is out or fading: the sword vanishes behind his back, and only then
## does the arm come forward (ARM_FREE). Before, the stop brought the arm forward in 0.2 s with the sword still in the
## fist, and it faded out in front of him (measured 2026-10-16; the user: "it should dematerialize first, and then he
## should move his arm").
## The dash attack's wind-up (a coil before its thrust): the sword arm pulls back (the upper arm down, back and a
## little out; the forearm forward, the hand by the ribs), the blade level at the target; over WINDUP_IN s from the
## click, held, then let go over WINDUP_OUT (seconds after the click) as the thrust speeds up.
const WINDUP_UPPER := Vector3(0.3, 0.7, 0.85)  # out, down, back
const WINDUP_FORE := Vector3(0.05, -0.1, -0.95)  # out, down (up: negative), back (forward: negative)
const WINDUP_IN := 0.06
const WINDUP_OUT := Vector2(0.14, 0.22)
## ... then its thrust, straight at the target: the arm reaching out ahead of him (a little down to the forearm,
## level from there), the blade level along the lunge; from THRUST_IN.x to .y s after the click it takes the arm
## over from the wind-up, holds (through the swing's held stance, heavy_freeze / heavy_hold), then lets go over
## THRUST_OUT (seconds into its clip, after the hold) as the clip's recovery brings the arm back down.
const THRUST_UPPER := Vector3(0.1, 0.2, -1.0)  # out, down, back (forward: negative)
const THRUST_FORE := Vector3(0.0, 0.05, -1.0)
const THRUST_IN := Vector2(0.1, 0.2)
const THRUST_OUT := Vector2(0.46, 0.86)
## ... the left arm with it: straight out behind him (a fencer's counterweight), out, down, back.
const THRUST_LEFT := Vector3(0.3, 0.45, 0.85)
## ... gripped overhand: the palm down, the knuckles up (the forearm rolls about its own length, the way a forearm
## turns over). Without it the thrust left the palm up (measured: its up part +0.7), an underhand hold. It holds for
## the whole dash attack, at full strength from its first frame to its last (he carries the sword palm down, so
## nothing jumps; tied to the coil and the thrust, it let the palm turn up for a frame or two between them, and again
## as the arm came back down).
## ... and the wrist bends no more than a wrist can. To put the blade on the target the hand alone bent 66 degrees
## (measured in the thrust; the user: "a more natural movement"). Now the wrist bends DASH_WRIST at most, the sword
## turns in the fist DASH_PIVOT more (the handle lies slanted across the palm, as in a real thrust), and the forearm
## takes the rest.
const DASH_WRIST := deg_to_rad(30.0)
const DASH_PIVOT := deg_to_rad(20.0)
## ... and the handle sits deep in the fist: DASH_SEAT further to the palm's side than the grip has it. With the back
## of the hand up, the handle showed through the knuckles (the user: "make sure the sword is actually in his hand").
const DASH_SEAT := 0.04
## The way the right palm faces, in the hand bone's own axes (measured on the body in Blender, 2026-10-03: the flat
## plane of the hand's points, the side the thumb and the curled fingers are on, squared to the bone's length).
const PALM := Vector3(0.952, 0.0, -0.306)
## When the dash attack ends (say, into the combo's swing 1), its arm pose (laid over the
## clip) fades out over DASH_ARM_OUT s instead of dropping in one frame: the arm eases into
## what comes next.
const DASH_ARM_OUT := 0.14

## The sword node (in the hand bone's space, under a BoneAttachment3D "Sword").
var blade: Node3D
## 0..1: how much the fist is closed around it (the arm holds it).
var armed := 0.0
## The sword in the hand bone's space while a whole-body (heavy) swing has the arm (WandererSkinned.add_heavy).
var heavy_grip := Transform3D.IDENTITY

var rig: WandererRig
var _idle: AnimClip                # his standing clip (the carry's hanging arm), or null
var _hand := -1
var _grip := Transform3D.IDENTITY  # the sword in the hand bone's space while swinging
var _glow: Node3D                  # a copy of the sword in the glow material: its flash and fade
var _glow_mat: ShaderMaterial
var _overlay: Material            # the blade's enchantment, or null (overlay)
var _fist := PackedInt32Array()
var _fist_curl: Array[Quaternion] = []
var _carry_w := 1.0               # how much the arm carries the sword (no swing has it): the carry's arm and wrist
var _carry_held := 0.0            # the carry's level (CARRY_MOVING of the movement), latched while the sword is out
var _still_t := 0.0               # s he has stood still with the sword out and no swing
var _idle_arm: Array[Quaternion] = []  # the idle's first frame: the sword arm's shoulder, upper arm, forearm
var _state := 0                   # 0 away, 1 appearing, 2 held, 3 vanishing
var _t := 0.0                     # seconds in the state
var _flash := 99.0                # seconds since it appeared (its flash fades over SWORD_FLASH)
var _dash_arm_rot: Array[Quaternion] = []  # the arms' last dash pose (in _dash_arm_bones' order) ...
var _dash_arm_w := 0.0                     # ... and how much of it still shows
var _dash_pivot := Quaternion.IDENTITY     # ... and how the sword was turned in the fist (see DASH_PIVOT)


## Puts the sword (WandererModel.build_sword) in the right hand: `grip` places it in the hand bone's space while he
## swings (its origin in the fist, its -Y along the blade), `carry_at` between swings. `fist_deg`: the curl of each of
## FIST_BONES in degrees, about the axes of `fist_clip`'s own fist (its first frame); `idle` his standing clip. A rig
## without finger bones skips the fist.
func _init(r: WandererRig, grip: Transform3D, carry_at: Transform3D, fist_deg: PackedFloat32Array, fist_clip: AnimClip,
		idle: AnimClip) -> void:
	rig = r
	_idle = idle
	_hand = rig.right[3]
	_grip = grip
	var attach := BoneAttachment3D.new()
	attach.name = "Sword"
	rig.skeleton.add_child(attach)
	attach.bone_name = rig.skeleton.get_bone_name(_hand)  # (set once it knows its skeleton)
	blade = WandererModel.build_sword(attach)
	blade.name = "Blade"
	blade.transform = carry_at
	blade.visible = false
	_glow_mat = Mats.additive(SWORD_GLOW, 0.0)
	_glow = WandererModel.build_sword(attach)
	_glow.name = GLOW_NODE
	for n in _glow.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.material_override = _glow_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.visible = false
	# the fist: each finger bone turns from its rest about the axis the clip's fist turns it
	rig.to_rest(rig.pos_c, rig.rot_c)
	fist_clip.sample_at(0.0, rig.pos_c, rig.rot_c)
	for k in FIST_BONES.size():
		var b := rig.find(FIST_BONES[k])
		if b < 0:
			continue   # (a rig without finger bones: no fist to close)
		var q := (rig.rest_rot[b].inverse() * rig.rot_c[b]).normalized()
		if q.get_angle() < 0.001:
			continue   # (no fist in the clip for this bone: a body whose clips leave the fingers as sculpted)
		var axis := q.get_axis() if q.w >= 0.0 else -q.get_axis()
		_fist.append(b)
		_fist_curl.append(Quaternion(axis.normalized(), deg_to_rad(fist_deg[k])))


## A blade's enchantment, laid over the sword (Sharpened Blade's glint, Tidal Blade's water: ElementalAbilities);
## null takes it off.
func overlay(material: Material) -> void:
	if material == _overlay:
		return
	_overlay = material
	for n in blade.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_overlay = material


## The sword in world space (this frame's pose): its -Y along the blade (BLADE_BASE to BLADE_TIP).
func blade_world() -> Transform3D:
	return rig.skeleton.global_transform * rig.global[_hand] * blade.transform


## A swing asks for it: it appears (if it is away or going).
func draw() -> void:
	if _state == 0 or _state == 3:
		_state = 1
		_t = 0.0


## It vanishes now, if it is out or appearing (Lightning Rod's throw: it leaves his hand).
func put_away() -> void:
	if _state == 1 or _state == 2:
		_state = 3
		_t = 0.0


## True while the sword is in his hand (for the trail and the afterimages).
func out() -> bool:
	return blade.visible


## The sword's blade, where the trail runs, in world space: [base, tip] (from this frame's pose).
func blade_points() -> PackedVector3Array:
	var t := blade_world()
	return PackedVector3Array([t * Vector3(0.0, BLADE_BASE, 0.0), t * Vector3(0.0, BLADE_TIP, 0.0)])


## Every frame, after the swings moved on: `slash_w` how much an upper-body swing has the arm (the swing's grip),
## `heavy_arm` how much a whole-body swing has it (its own grip, heavy_grip); `fighting` a swing plays or waits;
## `dash_done` the dash attack's thrust is done and no move key is held (it goes at once, standing); `move`
## locomotion's move (0 standing .. 1).
## `moving_input`: a movement key is held. Carried (he ran with it), letting them all go vanishes it at once (the user,
## 2026-10-17: "especially if the player lets go of any of the movement keys"), instead of after SWORD_STILL_T still.
func tick(dt: float, slash_w: float, heavy_arm: float, fighting: bool, dash_done: bool, move: float,
		moving_input: bool) -> void:
	var arm := maxf(slash_w, heavy_arm)
	var grip := _grip
	if arm > 0.001:
		grip = _grip.interpolate_with(heavy_grip, heavy_arm * (1.0 - slash_w) / arm)
	blade.transform = grip  # (in the fist as a hand holds it; carried, the wrist and the loose fist point it: _carry_wrist)
	_carry_w = 1.0 - arm
	_tick_state(dt, fighting, dash_done, move, not moving_input and _carry_held > 0.5)
	var now := _carry_moving(move)
	if _carry_w < 0.999 or (_state == 0 and armed <= 0.001):
		_carry_held = now  # (a swing has the arm, or the sword is gone and let go: the carry follows the movement again)
	elif _state != 0:
		_carry_held = maxf(_carry_held, now)  # (out or fading: it holds; armed lets it go once the sword is gone)


## It comes and goes (see the top): appearing, held while he fights and for SWORD_HOLD seconds after the last swing,
## then vanishing.
func _tick_state(dt: float, fighting: bool, dash_done: bool, move: float, let_go: bool) -> void:
	_t += dt
	_flash += dt
	var glow := 0.0
	var grow := 1.0
	if _flash < SWORD_FLASH and (_state == 1 or _state == 2):
		var f := _flash / SWORD_FLASH
		glow = SWORD_FLASH_GLOW * (1.0 - f) * (1.0 - f)
	match _state:
		1:
			if _t <= dt:
				_flash = 0.0
				glow = SWORD_FLASH_GLOW
			var k := minf(_t / SWORD_APPEAR, 1.0)
			blade.visible = true
			grow = lerpf(0.55, 1.0, U.ease_out_cubic(k))
			if k >= 1.0:
				_state = 2
				_t = 0.0
		2:
			_still_t = _still_t + dt if move < SWORD_STILL else 0.0
			if fighting and not dash_done:
				_t = 0.0  # the hold counts from the last swing's end
				_still_t = 0.0
			elif _t >= SWORD_HOLD or _still_t >= SWORD_STILL_T or dash_done or let_go:  # (standing still, it goes: he carries it only moving)
				_state = 3
				_t = 0.0
		3:
			var k := minf(_t / SWORD_VANISH, 1.0)
			blade.visible = false
			grow = lerpf(1.0, 1.2, U.ease_out_cubic(k))
			glow = SWORD_FADE_GLOW * (1.0 - k) * (1.0 - k)
			if k >= 1.0:
				_state = 0
	# the fist and the carry pose hold while the sword is out and while it vanishes (its glowing afterimage still in
	# the hand); once it is gone the arm comes back (ARM_FREE)
	var holding := _state == 1 or _state == 2 or _state == 3
	armed = move_toward(armed, 1.0 if holding else 0.0, dt / (0.12 if holding else ARM_FREE))
	blade.scale = Vector3.ONE * grow
	_glow.transform = blade.transform.scaled_local(Vector3.ONE * (grow * 1.04))  # a hair bigger: a halo
	_glow.visible = glow > 0.001
	_glow_mat.set_shader_parameter("opacity", glow)


## The fist closes around it (as much as it is armed). Leaves the globals stale.
func pose_fist() -> void:
	if armed > 0.001:
		for k in _fist.size():
			rig.rot[_fist[k]] = rig.rot[_fist[k]].slerp(rig.rest_rot[_fist[k]] * _fist_curl[k], armed).normalized()


## Carried (the sword out, no swing has the arm): the arm hangs straight and reaches back, the blade low and loose
## (see CARRY_STAND). `move`: locomotion's move; `run`: how much he runs (0..1). Needs fresh globals; leaves them fresh.
func pose_carry(run: float) -> void:
	if _carry_arm():
		rig.compute_globals()
		_carry_reach()
		rig.compute_globals()
	if _carry_wrist(run):
		rig.compute_globals()


## How much of the carry pose shows: all while he moves, none standing (the arm hangs at his side as the sword goes).
func _carry_moving(move: float) -> float:
	return smoothstep(CARRY_MOVING.x, CARRY_MOVING.y, move)


## Carried (the sword out, no swing has the arm; a cast leaves it be: it throws with the left): the sword arm swings
## less (CARRY_ARM_KEEP of locomotion's), nearer the idle's hanging arm. True if it moved.
func _carry_arm() -> bool:
	var w := armed * _carry_w * _carry_held * (1.0 - CARRY_ARM_KEEP)
	if _idle == null or w <= 0.001:
		return false
	if _idle_arm.is_empty():
		rig.to_rest(rig.pos_b, rig.rot_b)
		_idle.sample_at(0.0, rig.pos_b, rig.rot_b)
		for k in 3:
			_idle_arm.append(rig.rot_b[rig.right[k]])
	for k in 3:
		var b := rig.right[k]
		rig.rot[b] = rig.rot[b].slerp(_idle_arm[k], w).normalized()
	return true


## Carried: the sword arm straight (the elbow as at rest) and reaching back from hanging (CARRY_REACH_BACK, _OUT).
func _carry_reach() -> void:
	var w := armed * _carry_w * _carry_held
	if w <= 0.001:
		return
	var arm := rig.right[1]
	var fore := rig.right[2]
	rig.rot[fore] = rig.rot[fore].slerp(rig.rest_rot[fore], w).normalized()
	var fwd := rig.chest_frame() * rig.fwd
	fwd = (fwd - rig.up * fwd.dot(rig.up)).normalized()
	var out_dir := fwd.cross(rig.up).normalized()
	var want := (-rig.up * cos(CARRY_REACH_BACK) - fwd * sin(CARRY_REACH_BACK)).normalized()
	want = (want * cos(CARRY_REACH_OUT) + out_dir * sin(CARRY_REACH_OUT)).normalized()
	rig.aim_bone(arm, fore, want, w)


## Carried: the blade hangs low and loose (see CARRY_STAND): the wrist bends toward it, then the sword pivots in
## the fist the rest of the way and turns its edge down and back. True if the hand bent.
func _carry_wrist(run: float) -> bool:
	var w := armed * _carry_w * _carry_held
	if w <= 0.001:
		return false
	var hand_t := rig.global[_hand]
	var hand_g := hand_t.basis.orthonormalized()
	var sword_b := blade.transform.basis.orthonormalized()
	var dir := (hand_g * sword_b * Vector3.DOWN).normalized()
	# where it should point: out (his right), down, back, in his chest's frame; running, further back
	var fwd := rig.chest_frame() * rig.fwd
	fwd = (fwd - rig.up * fwd.dot(rig.up)).normalized()
	var out_dir := fwd.cross(rig.up).normalized()
	var mix := CARRY_STAND.lerp(CARRY_RUN, clampf(run, 0.0, 1.0))
	var want := (out_dir * mix.x - rig.up * mix.y - fwd * mix.z).normalized()
	# ... with its tip clear of the floor
	var grip := hand_t * blade.transform.origin
	var floor_y := rig.rest_global[rig.legs[0][3]].origin.dot(rig.up) + CARRY_TIP_CLEAR
	var reach := -BLADE_TIP
	var lowest := (floor_y - grip.dot(rig.up)) / reach  # the most the blade may point down (as its up component)
	if want.dot(rig.up) < lowest and lowest > -1.0:
		var flat := want - rig.up * want.dot(rig.up)
		var h := sqrt(maxf(0.0, 1.0 - lowest * lowest))
		want = (flat.normalized() * h + rig.up * lowest).normalized() if flat.length_squared() > 1e-8 else want
	# the wrist, as far as it bends
	var q := Quaternion(dir, want)
	if q.get_angle() > CARRY_WRIST_MAX:
		q = Quaternion(q.get_axis().normalized(), CARRY_WRIST_MAX)
	q = Quaternion.IDENTITY.slerp(q, w)
	var hand_new := Basis(q) * hand_g
	var parent_g := rig.global[rig.skeleton.get_bone_parent(_hand)].basis.orthonormalized()
	rig.rot[_hand] = (parent_g.inverse() * hand_new).get_rotation_quaternion().normalized()
	# the loose fist: the sword pivots the rest of the way, then turns its edge down and back
	var dir2 := (hand_new * sword_b * Vector3.DOWN).normalized()
	var p := Quaternion(dir2, want)
	if p.get_angle() > CARRY_PIVOT_MAX:
		p = Quaternion(p.get_axis().normalized(), CARRY_PIVOT_MAX)
	var along := (Basis(p) * dir2).normalized()
	var edge := (Basis(p) * hand_new * sword_b * Vector3.RIGHT).normalized()
	var edge_want := -rig.up - fwd
	edge_want -= along * edge_want.dot(along)
	if edge_want.length_squared() > 1e-6:
		var roll := clampf(edge.signed_angle_to(edge_want.normalized(), along), -CARRY_ROLL_MAX, CARRY_ROLL_MAX)
		p = Quaternion(along, roll) * p
	p = Quaternion.IDENTITY.slerp(p, w)
	var in_hand := hand_new.inverse() * Basis(p) * hand_new  # (the pivot, in the hand's own frame)
	blade.transform = Transform3D(in_hand * blade.transform.basis, blade.transform.origin)
	_glow.transform = blade.transform.scaled_local(Vector3.ONE * 1.04)  # (its halo, carried too)
	return true


## The dash attack's arm (see WINDUP_UPPER, THRUST_UPPER): coiled back, then thrust straight out at the target, the
## blade level along the lunge, or, locked on (`aim_on`), the arm and blade aimed into `aim` (world space). While it
## plays (`playing`): `tau` real seconds since it started, `clip_t` seconds into its clip at its own pace; `fire_arm`
## how much a fire cast has the left arm. After it, its last pose fades out (DASH_ARM_OUT). Needs fresh globals;
## leaves them fresh.
func dash_arm(dt: float, playing: bool, tau: float, clip_t: float, fire_arm: float, aim_on: bool, aim: Vector3) -> void:
	var moved := _dash_windup(tau, clip_t, fire_arm, aim_on, aim) if playing else _dash_arm_fade(dt)
	if moved:
		rig.compute_globals()


func _dash_arm_bones() -> Array[int]:
	return [rig.right[1], rig.right[2], _hand, rig.left[1], rig.left[2], rig.left[3]]


## After the dash attack: its last arm pose, fading out (DASH_ARM_OUT). True if it moved.
func _dash_arm_fade(dt: float) -> bool:
	if _dash_arm_w <= 0.0:
		return false
	_dash_arm_w = maxf(0.0, _dash_arm_w - dt / DASH_ARM_OUT)
	var w := smoothstep(0.0, 1.0, _dash_arm_w)
	var bones := _dash_arm_bones()
	for k in mini(bones.size(), _dash_arm_rot.size()):
		rig.rot[bones[k]] = rig.rot[bones[k]].slerp(_dash_arm_rot[k], w).normalized()
	_pivot_blade(Quaternion.IDENTITY.slerp(_dash_pivot, w), DASH_SEAT * w)
	return true


## Where the dash attack's blade points (skeleton space): along the stab; locked on, from the hand into the target.
func _dash_blade_to(fwd: Vector3, aim_on: bool, aim_l: Vector3) -> Vector3:
	if aim_on:
		var to_h := aim_l - rig.global[_hand].origin
		if to_h.length() > 0.05:
			return to_h.normalized()
	return fwd


## The sword turned in the fist by `q` (in the hand's own frame) and moved `seat` m to the palm's side, from where
## the grip has it.
func _pivot_blade(q: Quaternion, seat: float) -> void:
	blade.transform = Transform3D(Basis(q) * blade.transform.basis, blade.transform.origin + PALM * seat)
	_glow.transform = blade.transform.scaled_local(Vector3.ONE * 1.04)


## The dash attack's coil and thrust (see dash_arm). True if it moved.
func _dash_windup(tau: float, clip_t: float, fire_arm: float, aim_on: bool, aim: Vector3) -> bool:
	var release := 1.0 - smoothstep(THRUST_OUT.x, THRUST_OUT.y, clip_t)
	var coil := smoothstep(0.0, WINDUP_IN, tau) * (1.0 - smoothstep(WINDUP_OUT.x, WINDUP_OUT.y, tau))
	var thrust := smoothstep(THRUST_IN.x, THRUST_IN.y, tau) * release
	var w := maxf(coil, thrust)
	var share := thrust / maxf(coil + thrust, 1e-6)  # (how much of the pose is the thrust's, against the coil's)
	var fwd := rig.fwd  # (the stab's way: the body faces it; the fighting stance turns his chest aside)
	var arm := rig.right[1]
	var fore := rig.right[2]
	var aim_l := Vector3.ZERO
	if aim_on:  # locked on: the stab's way is from the shoulder into the target (tipped up or down to it)
		aim_l = rig.skeleton.global_transform.affine_inverse() * aim
		var to := aim_l - rig.global[arm].origin
		if to.length() > 0.05:
			fwd = to.normalized()
	var out_dir := fwd.cross(rig.up).normalized()
	var up_t := (out_dir * WINDUP_UPPER.x - rig.up * WINDUP_UPPER.y - fwd * WINDUP_UPPER.z).normalized().slerp(
		(out_dir * THRUST_UPPER.x - rig.up * THRUST_UPPER.y - fwd * THRUST_UPPER.z).normalized(), share)
	var fore_t := (out_dir * WINDUP_FORE.x - rig.up * WINDUP_FORE.y - fwd * WINDUP_FORE.z).normalized().slerp(
		(out_dir * THRUST_FORE.x - rig.up * THRUST_FORE.y - fwd * THRUST_FORE.z).normalized(), share)
	rig.aim_bone(arm, fore, up_t, w)
	rig.compute_globals()
	rig.aim_bone(fore, _hand, fore_t, w)
	rig.compute_globals()
	# the grip overhand: the wrist straight, then the forearm rolls the palm down
	rig.rot[_hand] = rig.rest_rot[_hand]
	rig.compute_globals()
	var along := (rig.global[_hand].origin - rig.global[fore].origin).normalized()
	var palm := rig.global[_hand].basis.orthonormalized() * PALM
	var flat := palm - along * palm.dot(along)
	var down := -rig.up - along * (-rig.up).dot(along)
	if flat.length() > 1e-5 and down.length() > 0.05:
		rig.turn_bone(fore, Quaternion(along, flat.normalized().signed_angle_to(down.normalized(), along)))
		rig.compute_globals()
	# the blade level at the target (locked on: from the hand into the target). The wrist bends DASH_WRIST of the way
	# at most, the sword turns in the fist DASH_PIVOT more, and the forearm takes what is left (the elbow bends, the
	# hand a little off the line).
	var wb := smoothstep(0.0, 0.05, tau) * release  # (at the target at once)
	var aim_w := maxf(w, wb)
	var sword_b := blade.transform.basis.orthonormalized()
	var dir := (rig.global[_hand].basis.orthonormalized() * sword_b * Vector3.DOWN).normalized()
	var qb := Quaternion(dir, _dash_blade_to(fwd, aim_on, aim_l))
	var rest_of := qb.get_angle() - DASH_WRIST - DASH_PIVOT
	if rest_of > 0.0:
		rig.turn_bone(fore, Quaternion(qb.get_axis().normalized(), rest_of * aim_w))
		rig.compute_globals()
		dir = (rig.global[_hand].basis.orthonormalized() * sword_b * Vector3.DOWN).normalized()
		qb = Quaternion(dir, _dash_blade_to(fwd, aim_on, aim_l))
	if qb.get_angle() > DASH_WRIST:
		qb = Quaternion(qb.get_axis().normalized(), DASH_WRIST)
	rig.turn_bone(_hand, Quaternion.IDENTITY.slerp(qb, aim_w))
	rig.compute_globals()
	var hand_new := rig.global[_hand].basis.orthonormalized()
	dir = (hand_new * sword_b * Vector3.DOWN).normalized()
	var pv := Quaternion(dir, _dash_blade_to(fwd, aim_on, aim_l))
	if pv.get_angle() > DASH_PIVOT:
		pv = Quaternion(pv.get_axis().normalized(), DASH_PIVOT)
	_dash_pivot = (hand_new.inverse() * Basis(Quaternion.IDENTITY.slerp(pv, aim_w)) * hand_new).get_rotation_quaternion()
	_pivot_blade(_dash_pivot, DASH_SEAT * smoothstep(0.0, 0.05, tau))
	# the left arm straight out behind him (not over a fire cast, which has that arm)
	var wl := thrust * (1.0 - fire_arm)
	if wl > 0.001:
		var back := (-out_dir * THRUST_LEFT.x - rig.up * THRUST_LEFT.y - fwd * THRUST_LEFT.z).normalized()
		rig.rot[rig.left[2]] = rig.rot[rig.left[2]].slerp(rig.rest_rot[rig.left[2]], wl).normalized()  # (the elbow straight ...
		rig.rot[rig.left[3]] = rig.rot[rig.left[3]].slerp(rig.rest_rot[rig.left[3]], wl).normalized()  # ... and the wrist: the hand in line)
		rig.compute_globals()
		rig.aim_bone(rig.left[1], rig.left[2], back, wl)
	_dash_arm_rot.clear()
	for b in _dash_arm_bones():
		_dash_arm_rot.append(rig.rot[b])
	_dash_arm_w = 1.0
	return true


## The sword in an afterimage (WandererSkinned.pose_ghost): where it is now, and shown if it is.
func pose_ghost(ghost: Skeleton3D) -> void:
	var copy := ghost.get_node_or_null(NodePath("Sword/" + String(blade.name)))
	if copy is Node3D:
		var sword_copy := copy as Node3D
		sword_copy.transform = blade.transform
		sword_copy.visible = blade.visible
