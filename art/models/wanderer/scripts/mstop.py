# blender -b wanderer-mixamo.blend --python mstop.py -- OUT.blend [--export GLB] [--dry] [options]
# Makes "run_stop" and "run_stop_right" from Mixamo's "Run To Stop" (mixamo/wanderer-run-to-stop.fbx, the same
# Mixamo rig, 30 fps, with root motion; it replaces runstop.py's hand-made stop). The old clips are replaced.
#  - The FBX: the right foot pushes off, the left foot lands far ahead (the brake step, FBX frame ~6.5), the
#    right foot drags up behind on its toes, and he rocks back into a bladed stance (left ahead, right turned
#    out). The hips travel 0.79 m. It is led by the left foot: "run_stop". "run_stop_right" is the same
#    mirrored (each bone's turn from its rest, reflected across his middle, onto the other side's bone).
#  - Speed: the FBX runs in at 3.0 m/s; the game's sprint goes 5.2 (wizard.gd MOVE_SPEED). The clip is
#    retimed, not stretched: it plays V0 / 3.0 times as fast up to the brake step (in the air nothing slows
#    him), then eases to its own pace by --ease (FBX frame). The ground it covers stays the FBX's, so the
#    feet land where the FBX puts them (no slide added) and he enters at exactly V0.
#  - Root motion: the armature object's location (x and y, the game's travel) follows the hips, so the
#    planted feet stay put. At the start the hips sit where the sprint has them at the entry phase.
#  - Entry: the sprint phase whose feet (relative to the hips) match the FBX's first frame best; the right
#    foot planted. It prints ENTRY: the game's STOP_ENTRY (wanderer_skinned.gd). The mirrored clip enters
#    half a cycle later.
#  - The end (--gather, FBX frame; --gtime s): the FBX ends in a bladed stance, the idle stands square. So
#    he gathers: the back foot steps up to its idle place, the front foot turns on its heel to its idle
#    angle, and the body blends into the idle's first frame (legs by IK). The clip then ends exactly in
#    the idle pose and holds it still for the last 22% (the game fades into the idle clip there, so
#    nothing slides). --gtime 0 skips it (ends in the FBX pose).
#  - Legs by IK (each leg's pole angle found so IK keeps the FBX's knee): the mirrored clip needs it, as
#    this rig's right leg is not an exact mirror of the left (a mirrored pose would sink that foot 2 cm);
#    the back foot, which the FBX drags forward on its toes (0.4 m, the tip a little under the floor), is
#    lifted up to --drag-lift m so it swings through low instead; and the gather's feet.
#  - The neck and head are left as they are: the FBX's neck turns against the chest, so the head keeps
#    facing ahead (SWAY prints their ranges, and the sprint's).
# It prints the game speed per frame (SPEED), and per foot the ground slide while planted (SLIDE).
import bpy, sys, math, os
from mathutils import Matrix, Vector, Quaternion
from bpy_extras import anim_utils

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]


def opt(name, default):
    return float(args[args.index(name) + 1]) if name in args else default


export = args[args.index('--export') + 1] if '--export' in args else None
dry = '--dry' in args
FBX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mixamo", "wanderer-run-to-stop.fbx")
P = 'mixamorig:'
FPS = 24
V0 = 5.2                    # m/s: the game's run speed (wizard.gd MOVE_SPEED)
RUN_N = 22                  # the sprint: frames per cycle (sprint.py), keys 1..23
START = opt('--start', 1.0)       # FBX frame the clip starts at
CONTACT = opt('--contact', 6.5)   # FBX frame: the left (brake) foot lands; the fast pace holds until here
EASE = opt('--ease', 14.0)        # FBX frame: back to the FBX's own pace
GATHER = opt('--gather', 22.0)    # FBX frame: the gather starts
GTIME = opt('--gtime', 0.72)      # s: the gather's length: it moves for G_MOVE of it, then holds the idle's first frame
G_MOVE = 0.78
LIFT = opt('--lift', 0.06)        # m: the back foot's step height
PIVOT_UP = opt('--pivot-up', 8.0)  # deg: the front foot's toes lift as it turns on its heel
DRAG_LIFT = opt('--drag-lift', 0.04)  # m: the back foot's lift where the FBX drags its toes forward

sc = bpy.context.scene
arm = bpy.data.objects['wanderer_rig']
bones = [b.name for b in arm.data.bones]  # parents first
pbs = arm.pose.bones
S3 = Matrix.Diagonal((-1.0, 1.0, 1.0))
REST = {b.name: b.matrix_local.to_3x3().normalized() for b in arm.data.bones}


def smooth(a, b, x):
    u = min(1.0, max(0.0, (x - a) / (b - a)))
    return u * u * (3 - 2 * u)


def use(name):
    act = bpy.data.actions[name]
    arm.animation_data.action = act
    arm.animation_data.action_slot = act.slots[0]


def flip(n):
    return n.replace('Left', '#').replace('Right', 'Left').replace('#', 'Right')


def mats():
    return {n: pbs[n].matrix.copy() for n in bones}


def rot_x(deg):
    return Quaternion((1, 0, 0), math.radians(deg))


for pb in pbs:
    pb.rotation_mode = 'QUATERNION'
arm.location = (0, 0, 0)
arm.animation_data.action = None

# ---- references: the idle's first frame, the sprint over one cycle
use('idle')
sc.frame_set(1)
idle_loc = {n: (pbs[n].location.copy(), pbs[n].rotation_quaternion.copy()) for n in bones}
idle_m = mats()
use('running')
sprint = []
for i in range(200):
    f = 1 + RUN_N * i / 200
    sc.frame_set(int(f), subframe=f - int(f))
    sprint.append(mats())
arm.animation_data.action = None

# ---- bring in the FBX
before = {k: set(getattr(bpy.data, k)) for k in ('objects', 'meshes', 'armatures', 'actions', 'materials', 'images', 'textures')}
fps_keep = sc.render.fps
bpy.ops.import_scene.fbx(filepath=FBX)
SRC_FPS = sc.render.fps
sc.render.fps = fps_keep
src = [o for o in bpy.data.objects if o.type == 'ARMATURE' and o not in before['objects']][0]
sact = src.animation_data.action
SRC_END = sact.frame_range[1]
print("SOURCE", sact.name, sact.frame_range[:], "fps", SRC_FPS)
worst_r = 0.0
for n in bones:
    bh, bs = arm.data.bones[n], src.data.bones[n]
    if bh.parent is not None:
        lh = bh.parent.matrix_local.inverted() @ bh.matrix_local
        ls = bs.parent.matrix_local.inverted() @ bs.matrix_local
        worst_r = max(worst_r, lh.to_quaternion().rotation_difference(ls.to_quaternion()).angle)
print("REST MATCH: max local rotation diff %.4f deg" % math.degrees(worst_r))

hrest = arm.data.bones[P + 'Hips']
r3i = hrest.matrix_local.to_3x3().inverted()
cache = {}


def src_mats(f):
    """wanderer_rig's armature-space bone matrices at FBX frame f (the armature at the origin: world)."""
    key = round(f, 4)
    if key in cache:
        return cache[key]
    sc.frame_set(int(math.floor(f)), subframe=f - math.floor(f))
    q = {n: src.pose.bones[n].matrix_basis.to_quaternion().normalized() for n in bones}
    head = src.matrix_world @ src.pose.bones[P + 'Hips'].head
    for n in bones:
        pbs[n].rotation_quaternion = q[n]
    pbs[P + 'Hips'].location = r3i @ (head - hrest.head_local)
    bpy.context.view_layer.update()
    cache[key] = mats()
    return cache[key]


def mirror(m):
    """The pose reflected across his middle: each bone's turn from its rest, reflected, on the other side's bone."""
    o = {}
    for n in bones:
        d = m[n].to_3x3().normalized() @ REST[n].inverted()
        r = (S3 @ d @ S3) @ REST[flip(n)]
        t = r.to_4x4()
        t.translation = S3 @ m[n].translation
        o[flip(n)] = t
    return o


def rel(m, n):
    return m[P + n].translation - m[P + 'Hips'].translation


# ---- the pace: FBX frames per game frame. V0 / the FBX's run-in speed up to the brake step (in the air
# nothing slows him), then easing to the FBX's own pace by EASE.
def hips_src(f):
    sc.frame_set(int(math.floor(f)), subframe=f - math.floor(f))
    return src.matrix_world @ src.pose.bones[P + 'Hips'].head


v_src = (hips_src(START + 3) - hips_src(START)).xy.length * SRC_FPS / 3
R0 = V0 / v_src
print("FBX run-in speed %.3f m/s -> plays %.3fx up to frame %.1f, then eases to its own pace by frame %.1f" % (v_src, R0, CONTACT, EASE))


def rate(f):
    return R0 + (1.0 - R0) * smooth(CONTACT, EASE, f)


# game time -> FBX frame, by small steps
tab_t, tab_f = [0.0], [START]
while tab_f[-1] < SRC_END:
    f = tab_f[-1]
    df = 0.01
    tab_t.append(tab_t[-1] + df / (SRC_FPS * rate(f + df / 2)))
    tab_f.append(f + df)
T_SRC_END = tab_t[-1]


def fbx_frame(t):
    if t >= T_SRC_END:
        return SRC_END
    lo, hi = 0, len(tab_t) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if tab_t[mid] <= t:
            lo = mid
        else:
            hi = mid
    u = (t - tab_t[lo]) / (tab_t[hi] - tab_t[lo])
    return tab_f[lo] + (tab_f[hi] - tab_f[lo]) * u


def game_time(f):
    for i in range(len(tab_f)):
        if tab_f[i] >= f:
            return tab_t[i]
    return tab_t[-1]


T_GATHER = game_time(GATHER) if GTIME > 0 else T_SRC_END
T_END = T_GATHER + GTIME if GTIME > 0 else T_SRC_END
LAST = 1 + int(math.ceil(T_END * FPS - 1e-6))
T_END = (LAST - 1) / FPS
times = [(k - 1) / FPS for k in range(1, LAST + 1)]
print("TIMING brake step at %.3f s, gather from %.3f s, end %.3f s (frames 1..%d)" % (game_time(CONTACT), T_GATHER, T_END, LAST))

# ---- the entry: the sprint phase that matches the FBX's first frame (feet relative to the hips)
m0 = src_mats(START)
FEET = (('RightFoot', 1.0), ('RightToeBase', 1.0), ('LeftFoot', opt('--swing-w', 0.05)), ('LeftToeBase', opt('--swing-w', 0.05)))


def match(m_src, lead_mirror):
    costs = []
    for i, ms in enumerate(sprint):
        c = 0.0
        for n, w in FEET:
            ns = flip(n) if lead_mirror else n
            c += w * (rel(ms, ns) - rel(m_src, ns)).length_squared
        costs.append((c, i / 200))
    return sorted(costs)


best = match(m0, False)
PH = best[0][1]
print("ENTRY (left-led) best sprint phases: " + ", ".join("%.3f (%.3f m)" % (p, math.sqrt(c / 2.6)) for c, p in best[:5]))
bestr = match(mirror(m0), True)
print("ENTRY (right-led, mirrored) best phases: " + ", ".join("%.3f (%.3f m)" % (p, math.sqrt(c / 2.6)) for c, p in bestr[:5]))
for side in ('Left', 'Right'):
    for part in ('Foot', 'ToeBase'):
        a = rel(sprint[int(PH * 200) % 200], side + part)
        b = rel(m0, side + part)
        print("  at %.3f %-14s sprint (%.3f %.3f %.3f) fbx (%.3f %.3f %.3f)" % (PH, side + part, *a, *b))

# ---- sample everything needed, then drop the FBX
src_frames = [min(SRC_END, fbx_frame(t)) for t in times]
SRC = [src_mats(f) for f in src_frames]
G0 = src_mats(min(SRC_END, fbx_frame(T_GATHER)))
for key, old in before.items():
    coll = getattr(bpy.data, key)
    for d in [d for d in coll if d not in old]:
        coll.remove(d)
for pb in pbs:
    pb.location = (0, 0, 0)
    pb.rotation_quaternion = (1, 0, 0, 0)

# ---- IK rig for the gather (temporary)
cons, empties, tgts, poles = [], [], {}, {}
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
    c.chain_count = 2
    c.influence = 0.0
    cons.append(c)
    empties += [tgt, pole]
    tgts[side] = tgt
    poles[side] = pole


def calibrate():
    """Each leg's IK pole angle: the one that keeps the knee where FK has it (targets at the FK ankles)."""
    probe = [SRC[0], SRC[len(SRC) // 3], SRC[-1]]
    for side, c in zip(('Left', 'Right'), cons):
        best = None
        for deg in range(-180, 180, 5):
            c.pole_angle = math.radians(deg)
            err = 0.0
            for m in probe:
                c.influence = 0.0
                arm.location = (0, 0, 0)
                for n in bones:
                    pbs[n].matrix = m[n]
                    if n != P + 'Hips':
                        pbs[n].location = (0, 0, 0)
                    bpy.context.view_layer.update()
                hip, knee, ank = pbs[P + side + 'UpLeg'].head, pbs[P + side + 'Leg'].head.copy(), pbs[P + side + 'Leg'].tail
                ax = (ank - hip).normalized()
                d = (knee - hip) - ax * (knee - hip).dot(ax)
                poles[side].location = knee + d.normalized() * 0.4
                tgts[side].location = ank.copy()
                c.influence = 1.0
                bpy.context.view_layer.update()
                err += (pbs[P + side + 'Leg'].head - knee).length
            if best is None or err < best[0]:
                best = (err, deg)
        c.pole_angle = math.radians(best[1])
        c.influence = 0.0
        print("POLE %s %d deg (knee off by %.4f m)" % (side, best[1], best[0] / len(probe)))


calibrate()


def ypr(m3, name):
    d = m3.normalized() @ REST[name].inverted()
    e = d.to_euler('YXZ')
    return e.z, e.x, e.y


def author(mirrored):
    lead = 'Right' if mirrored else 'Left'   # the brake foot, ahead at the end
    back = 'Left' if mirrored else 'Right'
    ph = (PH + 0.5) % 1.0 if mirrored else PH
    frames = [mirror(m) for m in SRC] if mirrored else SRC
    g0 = mirror(G0) if mirrored else G0
    o0 = sprint[int(round(ph * 200)) % 200][P + 'Hips'].translation.xy  # the hips over the root at the entry
    o1 = idle_m[P + 'Hips'].translation.xy
    # the gather: the front foot turns on its heel where it stands; the stance is the idle's around it
    front_q0 = g0[P + lead + 'Foot'].to_quaternion()
    back_q0 = g0[P + back + 'Foot'].to_quaternion()
    front_a = g0[P + lead + 'Foot'].translation.copy()
    back_a0 = g0[P + back + 'Foot'].translation.copy()
    root_end = (front_a - idle_m[P + lead + 'Foot'].translation).xy
    back_a1 = idle_m[P + back + 'Foot'].translation + Vector((root_end.x, root_end.y, 0.0))
    front_q1 = idle_m[P + lead + 'Foot'].to_quaternion()
    back_q1 = idle_m[P + back + 'Foot'].to_quaternion()
    if front_q0.dot(front_q1) < 0:
        front_q1 = -front_q1
    if back_q0.dot(back_q1) < 0:
        back_q1 = -back_q1
    print("GATHER %s: root to (%.3f %.3f), back foot steps %.3f m, front foot turns %.1f deg, back foot %.1f deg" % (
        lead, root_end.x, root_end.y, (back_a1 - back_a0).length, math.degrees(front_q0.rotation_difference(front_q1).angle),
        math.degrees(back_q0.rotation_difference(back_q1).angle)))
    baked = {}
    bend = {'Left': Vector((0, -1, 0)), 'Right': Vector((0, -1, 0))}
    stats = {'miss': 0.0, 'knee': 0.0}
    for k, t in enumerate(times, start=1):
        m = frames[k - 1]
        u = min(1.0, (t - T_GATHER) / (GTIME * G_MOVE)) if GTIME > 0 else -1.0
        hips_w = m[P + 'Hips'].translation.copy()
        wb = smooth(0.0, 1.0, u) if u > 0 else 0.0
        if u > 0:
            hips_w = hips_w.lerp(idle_m[P + 'Hips'].translation + Vector((root_end.x, root_end.y, 0.0)), wb)
        o = o0.lerp(o1, smooth(0.0, T_GATHER + GTIME * G_MOVE, t))
        root = Vector((hips_w.x - o.x, hips_w.y - o.y, 0.0))
        arm.location = root
        for c in cons:  # FK first, without the IK
            c.influence = 0.0
        # FK: the FBX pose (moved by the root), blended toward the idle in the gather
        for n in bones:
            pbs[n].matrix = Matrix.Translation(-root) @ m[n]
            if n != P + 'Hips':
                pbs[n].location = (0, 0, 0)  # (a loose bone, like RightFoot, must not hold on to its place)
            bpy.context.view_layer.update()
        if u > 0:
            for n in bones:
                q0 = pbs[n].rotation_quaternion.copy()
                q1 = idle_loc[n][1]
                if q0.dot(q1) < 0:
                    q1 = -q1
                pbs[n].rotation_quaternion = q0.slerp(q1, wb)
            bpy.context.view_layer.update()
            hm = pbs[P + 'Hips'].matrix.copy()
            hm.translation = hips_w - root
            pbs[P + 'Hips'].matrix = hm
            bpy.context.view_layer.update()
        # legs by IK: the mirrored clip everywhere (the right leg's rest is not an exact mirror of the left's,
        # so a mirrored pose would put its foot off the ground: IK puts each ankle at the mirrored place);
        # and in the gather, onto the planted front foot and the stepping back foot. The pole: the FK knee.
        want = {}
        for side in ('Left', 'Right'):
            a = m[P + side + 'Foot'].translation.copy()
            if side == back:  # the back foot swings through low instead of dragging its toes
                a.z += DRAG_LIFT * smooth(1.0, 2.8, src_frames[k - 1]) * (1 - smooth(7.0, 11.0, src_frames[k - 1]))
            want[side] = (a, m[P + side + 'Foot'].to_quaternion())
        if u > 0:
            kp = smooth(0.35, 0.9, u)    # the front foot turns on its heel
            ks = min(1.0, max(0.0, (u - 0.05) / 0.5))  # the back foot steps
            qf = front_q0.slerp(front_q1, kp) @ rot_x(PIVOT_UP * math.sin(math.pi * kp))
            p = back_a0.lerp(back_a1, smooth(0.0, 1.0, ks))
            p.z += LIFT * math.sin(math.pi * ks)
            qb = back_q0.slerp(back_q1, smooth(0.0, 1.0, ks))
            want[lead] = (front_a.copy(), qf)
            want[back] = (p, qb)
        infl = 1.0
        for c in cons:
            c.influence = infl
        knee_fk = {}
        for side, pole in poles.items():
            hip = pbs[P + side + 'UpLeg'].head
            knee = pbs[P + side + 'Leg'].head
            ank = pbs[P + side + 'Leg'].tail
            ax = (ank - hip).normalized()
            d = (knee - hip) - ax * (knee - hip).dot(ax)
            if d.length > 0.01:
                bend[side] = d.normalized()
            pole.location = knee + bend[side] * 0.4
            knee_fk[side] = knee + arm.location
            if side in want:
                off = pbs[P + side + 'Leg'].tail - pbs[P + side + 'Foot'].head
                tgts[side].location = want[side][0] + off
        bpy.context.view_layer.update()
        mm = mats()
        for side, (a, q) in want.items():
            fm = q.to_matrix().to_4x4()
            fm.translation = mm[P + side + 'Foot'].translation
            ev = mm[P + side + 'Foot']
            for child in ('ToeBase', 'Toe_End'):  # the toes keep their turn from the foot
                mm[P + side + child] = fm @ ev.inverted() @ mm[P + side + child]
            mm[P + side + 'Foot'] = fm
            if infl > 0.99:
                miss = (a - (fm.translation + arm.location)).length
                kd = (pbs[P + side + 'Leg'].head + arm.location - knee_fk[side]).length
                stats['miss'] = max(stats['miss'], miss)
                if u <= 0:
                    stats['knee'] = max(stats['knee'], kd)
                if miss > 0.003:
                    print("IK MISS", lead, k, side, round(miss, 4))
        baked[k] = (mm, root.copy())
    for c in cons:
        c.influence = 0.0
    print("IK %s: worst ankle miss %.4f m; knee moved from the FK knee by at most %.4f m (before the gather)" % (lead, stats['miss'], stats['knee']))
    return baked


def write(name, frames):
    if name in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions[name])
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


def report(name):
    """Speed per frame, and each foot's slide while it is on the ground (the ball below 2 cm)."""
    use(name)
    prev, rows = None, []
    for k in range(1, LAST + 1):
        sc.frame_set(k)
        root = arm.location.copy()
        pos = {}
        for side in ('Left', 'Right'):
            a = arm.matrix_world @ pbs[P + side + 'Foot'].head
            b = arm.matrix_world @ pbs[P + side + 'ToeBase'].head
            e = arm.matrix_world @ pbs[P + side + 'Toe_End'].tail
            pos[side] = (a, b, e)
        rows.append((root, pos))
    print("%s: %d frames" % (name, LAST))
    slide = {'Left': 0.0, 'Right': 0.0}
    for k in range(1, LAST):
        (r0, p0), (r1, p1) = rows[k - 1], rows[k]
        sp = (r1 - r0).length * FPS
        s = "SPEED F%2d t%.3f root %.2f m/s (%.3f %.3f)" % (k, (k - 1) / FPS, sp, r1.x, r1.y)
        for side in ('Left', 'Right'):
            a0, b0, e0 = p0[side]
            a1, b1, e1 = p1[side]
            ground = b0.z < 0.02 and b1.z < 0.02
            d = (b1 - b0).xy.length
            if ground:
                slide[side] += d
            s += "  %s ball z%.3f %s%.3f tip z%.3f" % (side[0], b1.z, "*" if ground else " ", d, e1.z)
        print(s)
    print("SLIDE %s: ball on the ground, total horizontal motion L %.3f m, R %.3f m" % (name, slide['Left'], slide['Right']))
    sway(name, range(1, LAST + 1))


def sway(name, frames):
    use(name)
    for short in ('Neck', 'Head'):
        v = []
        for k in frames:
            sc.frame_set(k)
            v.append(ypr(pbs[P + short].matrix.to_3x3(), P + short))
        rng = []
        for i in (0, 2, 1):  # yaw, roll, pitch
            rng += [math.degrees(min(x[i] for x in v)), math.degrees(max(x[i] for x in v))]
        print("SWAY %s %-4s yaw %.1f..%.1f roll %.1f..%.1f pitch %.1f..%.1f (deg)" % (name, short, *rng))


baked_l = author(False)
baked_r = author(True)
for side in ('Left', 'Right'):
    for c in list(pbs[P + side + 'Leg'].constraints):
        pbs[P + side + 'Leg'].constraints.remove(c)
for e in empties:
    bpy.data.objects.remove(e)
arm.location = (0, 0, 0)
write('run_stop', baked_l)
write('run_stop_right', baked_r)
report('run_stop')
report('run_stop_right')
sway('running', range(1, RUN_N + 1))

arm.location = (0, 0, 0)
for pb in pbs:
    pb.location = (0, 0, 0)
    pb.rotation_quaternion = (1, 0, 0, 0)
use('idle')
sc.frame_set(1)
if dry:
    sys.exit(0)
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
if export:
    bpy.ops.export_scene.gltf(filepath=export, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                              export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                              export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("DONE")
