# blender -b IN.blend --python runstop.py -- OUT.blend [--export GLB] [--pole DEG]
# Authors "run_stop" (run -> two braking steps -> idle) on the Mixamo wanderer, led by the left foot, and
# "run_stop_right" (the same led by the right foot; both end in the idle stance). Made from the sprint
# ("running" from sprint.py: 22 frames a cycle, frames 1..23, stride STRIDE m) at the game's run speed V0. Posed from curves (upper body blend run -> idle, hips height, lean and arm
# swing), legs placed by IK on planted foot targets, then baked to plain FK keys (one per frame)
# with the root travel keyed on the armature object's location.
import bpy, sys, math
from mathutils import Vector, Quaternion
from bpy_extras import anim_utils
args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]
export = args[args.index('--export') + 1] if '--export' in args else None
POLE = float(args[args.index('--pole') + 1]) if '--pole' in args else 90.0

P = 'mixamorig:'
FPS = 24
LAST = 21                 # frames 1..21 = 0.83 s
V0 = 5.2                  # entry speed (the game's run speed, wizard.gd MOVE_SPEED)
STRIDE = 3.0795           # m per run cycle (sprint.py prints it)
RUN_N = 22                # frames per run cycle (frames 1..23, 23 == 1)
CYCLE = STRIDE / V0       # the run cycle's duration at V0
PH0 = 0.15                # run phase at frame 1: the left foot still in the air, reaching forward
SHIFT = 0.06              # the stop's beats come this much later than in the first version (entry 0.25)
FIRST_AHEAD = float(args[args.index("--ahead") + 1]) if "--ahead" in args else 0.18  # the brake step lands this far ahead of the root
T_L, T_R = 0.10, 0.26     # left strike (brake step: the run's own landing is at 0.10 too), right strike (the last, firm step)
L_LIFT = float(args[args.index("--lift") + 1]) if "--lift" in args else 0.20
L_SET = 0.48  # the left foot leaves the ground behind and comes up beside
DEC_T, DEC_E = 0.36, 1.25   # after the left strike the speed falls as (1 - u)^E over DEC_T
HEEL_L, HEEL_R = 12.0, 14.0  # deg: the braking feet land heel first, toes up (+), and roll flat

sc = bpy.context.scene
arm = bpy.data.objects['wanderer_rig']
bones = [b.name for b in arm.data.bones]  # parents first
pbs = arm.pose.bones


def smooth(a, b, x):
    u = min(1.0, max(0.0, (x - a) / (b - a)))
    return u * u * (3 - 2 * u)


def curve(keys, t):
    """Catmull-Rom through (t, v) keys, clamped at the ends."""
    if t <= keys[0][0]:
        return keys[0][1]
    if t >= keys[-1][0]:
        return keys[-1][1]
    for i in range(len(keys) - 1):
        t0, v0 = keys[i]
        t1, v1 = keys[i + 1]
        if t <= t1:
            u = (t - t0) / (t1 - t0)
            vm = keys[i - 1][1] if i > 0 else v0
            vp = keys[i + 2][1] if i + 2 < len(keys) else v1
            m0 = (v1 - vm) * 0.5
            m1 = (vp - v0) * 0.5
            u2, u3 = u * u, u * u * u
            return (2*u3 - 3*u2 + 1) * v0 + (u3 - 2*u2 + u) * m0 + (-2*u3 + 3*u2) * v1 + (u3 - u2) * m1
    return keys[-1][1]


def travel(t):
    if t <= T_L:
        return V0 * t
    u = min(1.0, (t - T_L) / DEC_T)
    return V0 * T_L + V0 * DEC_T / (DEC_E + 1) * (1 - (1 - u) ** (DEC_E + 1))


S_END = travel(10.0)
HIPS_H = [(0.0, 0.95), (0.04, 0.905), (0.11, 0.862), (0.19, 0.880), (0.28, 0.826), (0.41, 0.900),
          (0.50, 0.933), (0.61, 0.918), (0.75, 0.923)]
LEAN = [(0.0, 0.0), (0.08, -8.0), (0.18, -16.0), (0.28, -13.0), (0.40, 2.0), (0.5, 6.0), (0.62, -1.5), (0.75, 0.0)]  # deg, + forward
ARM_SWING = [(0.0, 0.0), (0.12, -6.0), (0.26, -14.0), (0.40, -6.0), (0.52, 6.0), (0.64, -2.0), (0.75, 0.0)]  # deg, - forward
HIPS_H, LEAN, ARM_SWING = [[k[0]] + [(t + SHIFT, v) for t, v in k[1:]] for k in (HIPS_H, LEAN, ARM_SWING)]
LEAN_SHARE = {'Hips': 0.35, 'Spine': 0.25, 'Spine1': 0.2, 'Spine2': 0.2, 'Neck': -0.25, 'Head': -0.25}


def use(name):
    act = bpy.data.actions[name]
    arm.animation_data.action = act
    arm.animation_data.action_slot = act.slots[0]


def local_pose():
    return {n: (pbs[n].location.copy(), pbs[n].rotation_quaternion.copy()) for n in bones}


def run_at(ph):
    f = 1 + RUN_N * (ph % 1.0)
    sc.frame_set(int(f), subframe=f - int(f))
    return local_pose(), {n: pbs[n].matrix.copy() for n in bones}


def fwd(t):
    return Vector((0, -travel(t), 0))


def rot_x(deg):
    return Quaternion((1, 0, 0), math.radians(deg))


# ---- references: the idle's first frame
for pb in pbs:
    pb.rotation_mode = 'QUATERNION'
arm.location = (0, 0, 0)
use('idle')
sc.frame_set(1)
idle_loc = local_pose()
idle_m = {n: pbs[n].matrix.copy() for n in bones}
arm.animation_data.action = None
times = [(f - 1) / FPS for f in range(1, LAST + 1)]
FLAT = {s: idle_m[P + s + 'Foot'].to_quaternion() for s in ('Left', 'Right')}
ANK = idle_m[P + 'LeftFoot'].translation.z
END = {s: idle_m[P + s + 'Foot'].translation + Vector((0, -S_END, 0)) for s in ('Left', 'Right')}

# ---- IK rig (temporary)
cons, empties, tgts = [], [], {}
for side, x in (('Left', 0.12), ('Right', -0.12)):
    tgt = bpy.data.objects.new("ik_" + side, None)
    pole = bpy.data.objects.new("pole_" + side, None)
    sc.collection.objects.link(tgt)
    sc.collection.objects.link(pole)
    pole.parent = arm
    pole.location = (x, -1.2, 0.55)
    c = pbs[P + side + 'Leg'].constraints.new('IK')
    c.target = tgt
    c.pole_target = pole
    c.pole_angle = math.radians(POLE)
    c.chain_count = 2
    cons.append((pbs[P + side + 'Leg'], c))
    empties += [tgt, pole]
    tgts[side] = tgt

ARMS = {'LeftShoulder', 'LeftArm', 'LeftForeArm', 'RightShoulder', 'RightArm', 'RightForeArm'}


def author(lead):
    """The stop led by `lead`'s foot: it lands first (the brake step), the other foot lands
    next (the last, firm step), then the lead foot comes up to the idle stance."""
    other = 'Right' if lead == 'Left' else 'Left'
    ph0 = PH0 if lead == 'Left' else PH0 + 0.5
    for _pb, c in cons:  # the run as it is, without the IK
        c.mute = True
    arm.location = (0, 0, 0)
    use('running')
    run_loc, run_m = {}, {}
    for t in times:
        run_loc[t], run_m[t] = run_at(ph0 + t / CYCLE)
    first_tr = run_at(ph0 + T_L / CYCLE)[1][P + lead + 'Foot'].translation.copy()
    second_tr = run_at(ph0 + T_R / CYCLE)[1][P + other + 'Foot'].translation.copy()
    arm.animation_data.action = None
    for _pb, c in cons:
        c.mute = False
    first_plant = Vector((first_tr.x, -(travel(T_L) + FIRST_AHEAD), ANK))
    second_plant = Vector((END[other].x, END[other].y, ANK))

    def swing_in(run_rel, plant, run_at_strike, t, strike, drop, lift=None):
        """A foot in the air from the run's own path onto its plant at `strike`: the run's
        path (shifted to reach the plant), settling onto the plant point in the world over
        the last 0.1 s (or from the start) so it lands without skidding. Its height: the
        run's until the last `drop` seconds, then down; or, given `lift`, leaving the run's
        height for a low arc that peaks `lift` above the plant."""
        off = plant - fwd(strike) - run_at_strike
        p = fwd(t) + run_rel + Vector((off.x, off.y, 0.0)) * smooth(0, strike, t)
        p = p.lerp(Vector((plant.x, plant.y, p.z)), smooth(max(0.0, strike - 0.1), strike, t))
        p.z = run_rel.z + (plant.z - run_rel.z) * smooth(strike - drop, strike, t)
        if lift is not None:  # a low, quick swing through instead of the run's high knee
            arc = plant.z + lift * math.sin(math.pi * min(1.0, t / strike))
            p.z = run_rel.z + (arc - run_rel.z) * smooth(0.0, 0.1, t)
        return p

    def foot_target(side, t):
        """World ankle position and armature-space foot rotation."""
        run_rel = run_m[t][P + side + 'Foot'].translation
        run_q = run_m[t][P + side + 'Foot'].to_quaternion()
        if side == lead:
            if t < T_L:
                q = run_q.slerp(FLAT[side] @ rot_x(HEEL_L), smooth(T_L - 0.06, T_L, t))
                return swing_in(run_rel, first_plant, first_tr, t, T_L, 0.06), q
            if t < L_LIFT:
                return first_plant.copy(), FLAT[side] @ rot_x(HEEL_L * (1 - smooth(T_L, T_L + 0.07, t)))
            k = min(1.0, (t - L_LIFT) / (L_SET - L_LIFT))
            p = first_plant.lerp(END[side], smooth(0, 1, k))
            p.z += 0.05 * math.sin(math.pi * k)
            return p, FLAT[side] @ rot_x(10 * math.sin(math.pi * k))
        if t < T_R:
            q = run_q.slerp(FLAT[side] @ rot_x(HEEL_R), smooth(T_R - 0.07, T_R, t))
            return swing_in(run_rel, second_plant, second_tr, t, T_R, 0.09, 0.2), q
        return second_plant.copy(), FLAT[side] @ rot_x(HEEL_R * (1 - smooth(T_R, T_R + 0.08, t)))

    baked = {}
    for f in range(1, LAST + 1):
        t = times[f - 1]
        arm.location = fwd(t)
        w_body = smooth(0.03, 0.38, t)
        w_arm = smooth(0.03, 0.46, t)
        w_fore = smooth(0.03, 0.32, t)  # the elbows open first: the forearms drop as the arms fall
        for n in bones:
            short = n[len(P):]
            w = w_arm if (short in ARMS or 'Hand' in short) else w_body
            l0, q0 = run_loc[t][n]
            l1, q1 = idle_loc[n]
            if q0.dot(q1) < 0:
                q1 = -q1
            pbs[n].location = l0.lerp(l1, w)
            pbs[n].rotation_quaternion = q0.slerp(q1, w)
        bpy.context.view_layer.update()
        lean = curve(LEAN, t)
        for short, share in LEAN_SHARE.items():  # hips height and lean, the spine's share, the head's counter
            pb = pbs[P + short]
            m = pb.matrix.copy()
            r = (rot_x(lean * share).to_matrix() @ m.to_3x3()).to_4x4()
            r.translation = m.translation
            if short == 'Hips':
                run_z = run_m[t][P + 'Hips'].translation.z  # from the run's own height into the stop's
                r.translation.z = run_z + (curve(HIPS_H, t) - run_z) * smooth(0.0, 0.1, t)
            pb.matrix = r
            bpy.context.view_layer.update()
        # the arms blend in armature space, so the torso straightening up does not lift them
        for side in ('Left', 'Right'):
            for part in ('Arm', 'ForeArm', 'Hand'):
                n = P + side + part
                q0 = run_m[t][n].to_quaternion()
                q1 = idle_m[n].to_quaternion()
                if q0.dot(q1) < 0:
                    q1 = -q1
                m = pbs[n].matrix.copy()
                r = q0.slerp(q1, w_arm if part == 'Arm' else w_fore).to_matrix().to_4x4()
                r.translation = m.translation
                pbs[n].matrix = r
                bpy.context.view_layer.update()
        swing = curve(ARM_SWING, t)
        for side in ('Left', 'Right'):
            pb = pbs[P + side + 'Arm']
            m = pb.matrix.copy()
            r = (rot_x(swing).to_matrix() @ m.to_3x3()).to_4x4()
            r.translation = m.translation
            pb.matrix = r
        bpy.context.view_layer.update()
        feet = {}
        for side in ('Left', 'Right'):
            p, q = foot_target(side, t)
            tgts[side].location = p
            feet[side] = q
        bpy.context.view_layer.update()
        m = {n: pbs[n].matrix.copy() for n in bones}
        for side in ('Left', 'Right'):
            fm = feet[side].to_matrix().to_4x4()
            fm.translation = m[P + side + 'Foot'].translation
            m[P + side + 'Foot'] = fm
        baked[f] = (m, arm.location.copy())
        for side in ('Left', 'Right'):
            got = m[P + side + 'Foot'].translation + arm.location
            miss = (tgts[side].location - got).length
            if miss > 0.002:
                print("IK MISS", lead, f, side, round(miss, 4))
    return baked


baked_l = author('Left')
baked_r = author('Right')

# ---- remove the IK rig, write plain keys
for pb, c in cons:
    pb.constraints.remove(c)
for e in empties:
    bpy.data.objects.remove(e)
for name in ('run_stop', 'run_stop_right'):
    if name in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions[name])


def write(name, frames):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    slot = act.slots.new('OBJECT', "wanderer_rig")
    arm.animation_data.action = act
    arm.animation_data.action_slot = slot
    for f, (m, root) in frames.items():
        sc.frame_set(f)
        arm.location = root
        arm.keyframe_insert('location', frame=f, group="Object Transforms")
        for n in bones:
            pbs[n].matrix = m[n]
            bpy.context.view_layer.update()
        for n in bones:
            pbs[n].keyframe_insert('rotation_quaternion', frame=f, group=n)
            if n == P + 'Hips':
                pbs[n].keyframe_insert('location', frame=f, group=n)
    cb = anim_utils.action_get_channelbag_for_slot(act, slot)
    byb = {}
    for fc in cb.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = 'LINEAR'
        if fc.data_path.endswith('rotation_quaternion'):
            byb.setdefault(fc.data_path, [None] * 4)[fc.array_index] = fc
    for fcs in byb.values():
        prev = None
        for i in range(len(fcs[0].keyframe_points)):
            q = Quaternion([fcs[c].keyframe_points[i].co.y for c in range(4)])
            if prev is not None and q.dot(prev) < 0:
                q = -q
                for c in range(4):
                    fcs[c].keyframe_points[i].co.y = q[c]
            prev = q
        for fc in fcs:
            fc.update()
    act.frame_range = (1, LAST)
    act.use_frame_range = True
    arm.animation_data.action = None
    return act


write('run_stop', baked_l)
write('run_stop_right', baked_r)

arm.location = (0, 0, 0)
for pb in pbs:
    pb.location = (0, 0, 0)
    pb.rotation_quaternion = (1, 0, 0, 0)
use('idle')
sc.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
if export:
    bpy.ops.export_scene.gltf(filepath=export, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                              export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                              export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("DONE")
