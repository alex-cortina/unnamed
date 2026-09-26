# blender -b wanderer-mixamo.blend --python heavy.py -- OUT.blend [--export GLB] [--dry] [options]
# Makes "slash_heavy" from ActionForge's "Sword Heavy A" (../actionforge/sword-heavy-a.glb, CC0, Quaternius library,
# exported for a Mixamo skeleton: bones "mixamorigHips" etc., no colon; keys at 30 fps, 23 keys, 0.73 s): a crouched
# wind-up, then a horizontal slash that spins him round (he ends facing back) with a forward lunge (the hips travel
# about 1.5 m). The game plays it as the combo's first swing, on the whole body. The old slash_heavy is replaced (safe
# to run again); the other clips stay.
#  - Retarget by bone name, across the two rest poses (the source rests in a T-pose with straight legs, this rig in an
#    A-pose with the legs apart): each bone of this rig is first swung so it points the way the source bone points at
#    rest (the "same" rest pose), then turned by the source bone's own turn from its rest (in armature space). So each
#    bone points as the source bone does, with its twist. The hands keep their own rest bend to the forearm; only the
#    thumb and index exist here (the game closes them into a fist anyway).
#  - Size: the source is scaled by the hip height ratio (KH). The hips go where the scaled source hips go.
#  - Samples: SUB per source key (--sub, default 2: 60 fps), the source interpolated as the game would. Every sample
#    gets the feet placed below (so the game, which interpolates linearly between keys, never shows a foot through the
#    floor between the source's fast 30 fps keys).
#  - Legs by IK (two-bone, analytic, the knee in the plane the copied pose bends it in): the thigh and shin lengths
#    differ from the source's (this rig: longer thigh, shorter shin), so a copied pose would put the feet elsewhere. The
#    ankles go where the scaled source ankles go (their height kept above the ground as at rest), then:
#     - planted: a foot on the ground and slower than --v-plant m/s holds the ball of the foot still (it may roll about
#       it); one that lands still moving (a skid) is planted from its touchdown, where it comes to rest.
#     - steps: in between, the foot follows the source's path, eased onto the planted places, lifted at least
#       min(--lift, 12% of the step) at its middle. Where the source slides a foot along the ground (the wind-up's
#       front foot), it steps instead: up before it goes, on a straight line.
#     - start: he begins in the idle's stance: the planted foot turns from the idle's angle to the clip's on its ball
#       (over --pivot s), the other starts at its idle place and angle and steps from there.
#     - no toe under the floor: the ankle is lifted where the foot's turn would put the ball or tip below it.
#  - The gather (from source key --gather, for --gtime s): the clip ends turned round in a wide lunge, so he recovers:
#    the back foot steps up beside the front one (lifted --step-lift m), the front foot turns on its heel to the idle's
#    angle, and the body eases into the idle's first frame (turning back round to face ahead), which it then holds for
#    the last 20% (the game eases into the idle clip there).
#  - Root motion: the armature object's location (x, y) follows the hips, so the planted feet stay put in the game
#    (like mstop.py's run_stop). The hips' place over the root eases from the start's to the idle's by the end.
#  - Keys: one per sample at the blend's 24 fps, so the clip is stored KEY_RATE (60 / 24 = 2.5) times slower than it
#    plays (the game's HEAVY_KEY_RATE).
# It prints the planted times (FEET), the steps (STEP), the gather, the travel (TRAVEL; the game's lunge), per source
# key the root speed and each foot's height and motion (SPEED), and the hand's speed peak (STRIKE).
import bpy, sys, math, os
from mathutils import Matrix, Vector, Quaternion
from bpy_extras import anim_utils

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]


def opt(name, default):
    return float(args[args.index(name) + 1]) if name in args else default


export = args[args.index('--export') + 1] if '--export' in args else None
dry = '--dry' in args
GLB = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "actionforge", "sword-heavy-a.glb")
NAME = 'slash_heavy'
P = 'mixamorig:'
SP = 'mixamorig'
FPS = 24

sc = bpy.context.scene
arm = bpy.data.objects['wanderer_rig']
bones = [b.name for b in arm.data.bones]  # parents first
pbs = arm.pose.bones
HB = arm.data.bones
REST = {n: HB[n].matrix_local.copy() for n in bones}
R3 = {n: REST[n].to_3x3().normalized() for n in bones}

for pb in pbs:
    pb.rotation_mode = 'QUATERNION'
arm.location = (0, 0, 0)
arm.animation_data.action = None

# ---- the idle's first frame (the gather ends in it)
idle = bpy.data.actions['idle']
arm.animation_data.action = idle
arm.animation_data.action_slot = idle.slots[0]
sc.frame_set(1)
idle_m = {n: pbs[n].matrix.copy() for n in bones}
idle_q = {n: pbs[n].rotation_quaternion.copy() for n in bones}
idle_hips_loc = pbs[P + 'Hips'].location.copy()
arm.animation_data.action = None

# ---- bring in the glb
before = {k: set(getattr(bpy.data, k)) for k in ('objects', 'meshes', 'armatures', 'actions', 'materials', 'images', 'textures', 'collections')}
bpy.ops.import_scene.gltf(filepath=GLB)
src = [o for o in bpy.data.objects if o.type == 'ARMATURE' and o not in before['objects']][0]
sact = src.animation_data.action
sb = src.data.bones
SREST = {b.name: b.matrix_local.copy() for b in sb}
cb = anim_utils.action_get_channelbag_for_slot(sact, sact.slots[0])
KEYS = sorted({round(k.co.x, 4) for fc in cb.fcurves for k in fc.keyframe_points})
SRC_STEP = KEYS[1] - KEYS[0]  # frames at 24 fps between source keys
SRC_FPS = FPS / SRC_STEP
SUB = int(opt('--sub', 2))  # samples per source key: the game interpolates linearly between keys, so the feet
RATE = SRC_FPS * SUB        # are placed (IK, floor) on every 60 fps sample, not only on the source's 30 fps keys
KEY_RATE = RATE / FPS
FRAMES = [KEYS[0] + j * SRC_STEP / SUB for j in range((len(KEYS) - 1) * SUB + 1)]
print("SOURCE %s: %d keys, %.1f fps, %.3f s; sampled at %d fps -> stored %.2fx slower (KEY_RATE)" % (
    sact.name, len(KEYS), SRC_FPS, (KEYS[-1] - KEYS[0]) / FPS, RATE, KEY_RATE))


def sname(n):
    return SP + n[len(P):]


mapped = [n for n in bones if sname(n) in sb]
print("MAPPED %d of %d bones" % (len(mapped), len(bones)))

# ---- each bone's direction (its head to its main child's head), at rest, in both rigs
CHILD = {'Hips': 'Spine', 'Spine': 'Spine1', 'Spine1': 'Spine2', 'Spine2': 'Neck', 'Neck': 'Head', 'Head': 'HeadTop_End'}
for s in ('Left', 'Right'):
    CHILD.update({s + 'Shoulder': s + 'Arm', s + 'Arm': s + 'ForeArm', s + 'ForeArm': s + 'Hand',
                  s + 'UpLeg': s + 'Leg', s + 'Leg': s + 'Foot', s + 'Foot': s + 'ToeBase', s + 'ToeBase': s + 'Toe_End'})
    for fing in ('Thumb', 'Index'):
        for i in (1, 2, 3):
            CHILD[s + 'Hand' + fing + str(i)] = s + 'Hand' + fing + str(i + 1)
SAME_AS = {}  # bones that keep their rest bend to the parent: aligned like it
for s in ('Left', 'Right'):
    SAME_AS[s + 'Hand'] = s + 'ForeArm'


def short(n):
    return n[len(P):]


ALIGN = {}
for n in mapped:
    c = CHILD.get(short(n))
    if c is None or P + c not in HB or SP + c not in sb:
        continue
    dh = (HB[P + c].head_local - HB[n].head_local).normalized()
    ds = (sb[SP + c].head_local - sb[sname(n)].head_local).normalized()
    ALIGN[n] = dh.rotation_difference(ds).to_matrix()
for n, like in SAME_AS.items():
    ALIGN[P + n] = ALIGN[P + like]
for n in mapped:
    ALIGN.setdefault(n, None)  # leaves (the ends): they keep their parent's turn
worst = max(math.degrees(Matrix.to_quaternion(a).angle) for a in ALIGN.values() if a is not None)
print("REST: the rest poses differ by up to %.1f deg (a bone's direction)" % worst)

KH = HB[P + 'Hips'].head_local.z / sb[SP + 'Hips'].head_local.z
print("KH (hip height ratio) %.4f" % KH)
ANKLE_UP = {s: HB[P + s + 'Foot'].head_local.z - sb[SP + s + 'Foot'].head_local.z * KH for s in ('Left', 'Right')}


# ---- sample the source: per key, each bone's armature-space turn from its rest, and the joints' places
def src_at(f):
    sc.frame_set(int(math.floor(f)), subframe=f - math.floor(f))
    D, head = {}, {}
    for b in sb:
        m = src.matrix_world @ src.pose.bones[b.name].matrix
        D[b.name] = m.to_3x3().normalized() @ SREST[b.name].to_3x3().normalized().inverted()
        head[b.name] = m.translation.copy()
    return D, head


SRC = [src_at(f) for f in FRAMES]
for key, old in before.items():
    coll = getattr(bpy.data, key)
    for d in [d for d in coll if d not in old]:
        coll.remove(d)

legs = {s: [P + s + 'UpLeg', P + s + 'Leg', P + s + 'Foot'] for s in ('Left', 'Right')}
L1 = {s: (HB[legs[s][1]].head_local - HB[legs[s][0]].head_local).length for s in legs}
L2 = {s: (HB[legs[s][2]].head_local - HB[legs[s][1]].head_local).length for s in legs}


def fk(rot, hips_pos):
    """World (armature-space, the rig at the origin) 4x4 matrices from world rotations and the hips' place."""
    m = {}
    for n in bones:
        par = HB[n].parent
        if par is None:
            t = hips_pos
        else:
            off = REST[par.name].inverted() @ REST[n].translation  # the head in the parent's rest space
            t = m[par.name] @ off
        w = rot[n].to_4x4()
        w.translation = t
        m[n] = w
    return m


def retarget(D, head):
    """World rotations (the legs before IK), the hips' place and the ankles' places (scaled), for one source key."""
    rot = {}
    for n in bones:
        par = HB[n].parent
        if n in mapped and ALIGN.get(n) is not None:
            rot[n] = D[sname(n)] @ ALIGN[n] @ R3[n]
        elif par is not None:
            rot[n] = rot[par.name] @ R3[par.name].inverted() @ R3[n]  # keeps its rest turn to the parent
        else:
            rot[n] = R3[n]
    ank = {}
    for s in legs:
        a = head[SP + s + 'Foot'] * KH
        a.z += ANKLE_UP[s]
        ank[s] = a
    return rot, head[SP + 'Hips'] * KH, ank


def ik(rot, hips, ank):
    """Two-bone IK on both legs (the knee in the plane the pose bends it in); the feet keep their world turn."""
    m = fk(rot, hips)
    for s, (up, lo, ft) in legs.items():
        hip, knee, a0 = m[up].translation, m[lo].translation, m[ft].translation
        d = ank[s] - hip
        dist = min(d.length, (L1[s] + L2[s]) * 0.9999)
        ax = d.normalized()
        bend = (knee - hip) - ax * (knee - hip).dot(ax)
        if bend.length < 1e-4:
            bend = rot[up] @ Vector((0, 0, 1))
            bend = bend - ax * bend.dot(ax)
        bend.normalize()
        a = (L1[s] ** 2 + dist ** 2 - L2[s] ** 2) / (2 * dist)
        knee2 = hip + ax * a + bend * math.sqrt(max(0.0, L1[s] ** 2 - a * a))
        ank2 = hip + ax * dist
        q1 = (knee - hip).rotation_difference(knee2 - hip).to_matrix()
        rot[up] = q1 @ rot[up]
        q2 = (q1 @ (a0 - knee)).rotation_difference(ank2 - knee2).to_matrix()
        rot[lo] = q2 @ q1 @ rot[lo]
        m = fk(rot, hips)
    return m


def to_local(rot):
    q = {}
    for n in bones:
        par = HB[n].parent
        if par is None:
            b = R3[n].inverted() @ rot[n]
        else:
            b = (R3[par.name].inverted() @ R3[n]).inverted() @ rot[par.name].inverted() @ rot[n]
        q[n] = b.to_quaternion().normalized()
    return q


def to_world(q):
    rot = {}
    for n in bones:
        par = HB[n].parent
        l = q[n].to_matrix()
        rot[n] = R3[n] @ l if par is None else rot[par.name] @ (R3[par.name].inverted() @ R3[n]) @ l
    return rot


def smooth(a, b, x):
    u = min(1.0, max(0.0, (x - a) / (b - a)))
    return u * u * (3 - 2 * u)


def foot_low(rot, s):
    """How far the lowest of the ball and the toe tip is from the ankle, up (negative: below), for this foot turn."""
    ft, tb, te = P + s + 'Foot', P + s + 'ToeBase', P + s + 'Toe_End'
    ball = rot[ft] @ (R3[ft].inverted() @ (REST[tb].translation - REST[ft].translation))
    tip = ball + rot[tb] @ (R3[tb].inverted() @ (REST[te].translation - REST[tb].translation)) + rot[te] @ Vector((0, HB[te].length, 0))
    return min(ball.z, tip.z)


def ball_off(rot, s):
    """The ball of the foot (the toe joint) from the ankle, for this foot turn."""
    ft, tb = P + s + 'Foot', P + s + 'ToeBase'
    return rot[ft] @ (R3[ft].inverted() @ (REST[tb].translation - REST[ft].translation))


N_SRC = len(SRC)
G0 = (int(opt('--gather', 17)) - 1) * SUB    # the source key (1-based) where the gather starts
GTIME = opt('--gtime', 0.4)                  # s: the gather: it moves for G_MOVE of it, then holds the idle's first frame
G_MOVE = 0.8
GK = int(round(GTIME * RATE))
LAST = G0 + GK                               # the last sample (0-based)
PIVOT = opt('--pivot', 0.25)                 # s: at the start the planted foot turns from the idle's angle to the clip's
V_PLANT = opt('--v-plant', 0.9)              # m/s: a foot on the ground slower than this is planted
LOW = 0.04                                   # m: "on the ground": the ball or toe tip below this
LIFT = opt('--lift', 0.07)                   # m: the most a foot is lifted in a step it takes along the ground
STEP_LIFT = opt('--step-lift', 0.06)         # m: the back foot's lift in the gather
dt = 1.0 / RATE
keys = [retarget(D, head) for D, head in SRC]
keys += [keys[-1]] * (LAST + 1 - N_SRC)      # past the source's end: its last pose holds (under the gather)
rots = [{n: r.copy() for n, r in k[0].items()} for k in keys]
hips = [k[1].copy() for k in keys]
ank = {s: [k[2][s].copy() for k in keys] for s in legs}


def turn_foot(rot, s, want, w):
    """Turns the foot (the toes with it) from its turn toward `want` (world), by w."""
    n = P + s + 'Foot'
    a = rot[n].to_quaternion()
    b = want.to_quaternion()
    if a.dot(b) < 0:
        b = -b
    turn = a.slerp(b, w).to_matrix() @ rot[n].inverted()
    for part in ('Foot', 'ToeBase', 'Toe_End'):
        rot[P + s + part] = turn @ rot[P + s + part]


idle_rot = {n: idle_m[n].to_3x3().normalized() for n in bones}

# ---- the feet: planted (on the ground and slow) samples hold still; in between, the foot steps (lifted)
low_src = {s: [foot_low(r, s) for r in rots] for s in legs}
runs = {}
glides = {}
for s in legs:
    A = ank[s]
    n = N_SRC
    speed = [(A[min(k + 1, n - 1)] - A[max(k - 1, 0)]).xy.length / (dt * (min(k + 1, n - 1) - max(k - 1, 0))) for k in range(n)]
    # (the ankle too: the source's toes dip under the floor while a foot swings through)
    low = [A[k].z + low_src[s][k] < LOW and A[k].z < HB[legs[s][2]].head_local.z + LOW for k in range(n)]
    planted = [low[k] and speed[k] < V_PLANT for k in range(n)]
    planted[0] = planted[n - 1] = True
    for k in range(n - 1, 0, -1):  # a foot that lands still moving (a skid) is planted from its touchdown
        if planted[k] and low[k - 1] and not planted[k - 1]:
            j = k - 1
            while j > 0 and low[j] and not planted[j]:
                j -= 1
            if not low[j]:
                for i in range(j + 1, k):
                    planted[i] = True
    rs = []
    for k in range(n):
        if planted[k] and (not rs or rs[-1][1] != k - 1):
            rs.append([k, k])
        elif planted[k]:
            rs[-1][1] = k
    runs[s] = rs
    glides[s] = [all(low[k] for k in range(b, rs[i + 1][0] + 1)) for i, (a, b) in enumerate(rs[:-1])]
    print("FEET %s: planted %s" % (s, ", ".join("%.3f-%.3f s" % (a * dt, b * dt) for a, b in rs)))
# the start: the foot planted longest from the first key anchors him; the other starts at its idle place beside it.
# A run holds the ball of the foot where it comes to rest (its last key); the foot may still roll about it (a heel
# coming down after a toe-first landing).
# Both feet start in the idle's turn: the planted one turns to the clip's on its ball (over PIVOT), the other as it
# takes its first step.
anchor = max(legs, key=lambda s: runs[s][0][1])
other = 'Left' if anchor == 'Right' else 'Right'
idle_ank = {s: idle_m[P + s + 'Foot'].translation.copy() for s in legs}
n_piv = max(1, int(round(PIVOT * RATE)))
b0, c0 = runs[other][0][1], runs[other][1][0]
for k in range(N_SRC):
    turn_foot(rots[k], anchor, idle_rot[P + anchor + 'Foot'], 1.0 - smooth(0.0, n_piv, k))
    turn_foot(rots[k], other, idle_rot[P + other + 'Foot'], 1.0 - smooth(b0, c0, k))
low_off = {s: [foot_low(r, s) for r in rots] for s in legs}
balls = {s: [ball_off(r, s).xy for r in rots] for s in legs}
lock = {s: [(ank[s][b].xy + balls[s][b]) for a, b in runs[s]] for s in legs}
root0 = lock[anchor][0] - balls[anchor][0] - idle_ank[anchor].xy  # the ground place where he stands at the start
lock[other][0] = root0 + idle_ank[other].xy + balls[other][0]
for s in legs:
    rs = runs[s]
    src_xy = [k[2][s].xy.copy() for k in keys]
    for i, (a, b) in enumerate(rs):
        for k in range(a, (LAST if i == len(rs) - 1 else b) + 1):
            ank[s][k].x, ank[s][k].y = lock[s][i] - balls[s][k]
        if i + 1 < len(rs):  # the step to the next run: the lock offsets eased across it, and a lift
            c = rs[i + 1][0]
            off_a = lock[s][i] - balls[s][b] - src_xy[b]
            off_b = lock[s][i + 1] - balls[s][c] - src_xy[c]
            dist = (lock[s][i + 1] - lock[s][i]).length
            h = min(LIFT, 0.12 * dist)
            for k in range(b + 1, c):
                u = (k - b) / (c - b)
                if glides[s][i]:  # the source slides it along the ground: a step instead (up before it goes)
                    xy = lock[s][i].lerp(lock[s][i + 1], smooth(0.0, 1.0, u)) - balls[s][k]
                else:
                    xy = src_xy[k] + off_a.lerp(off_b, smooth(0.0, 1.0, u))
                ank[s][k].x, ank[s][k].y = xy
                need = h * math.sin(math.pi * u)
                ank[s][k].z += max(0.0, need - (ank[s][k].z + low_off[s][k]))
            if b < G0:  # (later ones are replaced by the gather)
                print("STEP %s %.3f-%.3f s: %.3f m, lift %.3f m%s" % (s, b * dt, c * dt, dist, h, " (a glide in the source)" if glides[s][i] else ""))

# ---- the gather: the back foot steps up beside the front one, which turns on its heel; the body eases into the
# idle's first frame (it then holds it: the game fades into the idle clip there)
front = min(legs, key=lambda s: ank[s][G0].y)  # (he faces -y)
back = 'Left' if front == 'Right' else 'Right'
root_end = ank[front][G0].xy - idle_ank[front].xy
hips_end = idle_m[P + 'Hips'].translation + Vector((root_end.x, root_end.y, 0.0))
back0 = ank[back][G0].copy()
back1 = idle_ank[back] + Vector((root_end.x, root_end.y, 0.0))
front_z0 = ank[front][G0].z
print("GATHER from sample %d (%.3f s) for %.2f s: the %s foot steps %.3f m up beside the %s, which turns %.1f deg" % (
    G0 + 1, G0 * dt, GTIME, back, (back1 - back0).xy.length, front,
    math.degrees(2.0 * math.acos(min(1.0, abs(rots[G0][P + front + 'Foot'].to_quaternion().dot(idle_rot[P + front + 'Foot'].to_quaternion())))))))
for k in range(G0, LAST + 1):
    u = min(1.0, (k - G0) / (GK * G_MOVE))
    wb = smooth(0.0, 1.0, u)
    ks = smooth(0.05, 0.75, u)
    kp = smooth(0.3, 0.9, u)
    ql = to_local(rots[k])
    q = {}
    for n in bones:
        a, b = ql[n], idle_q[n]
        if a.dot(b) < 0:
            b = -b
        q[n] = a.slerp(b, wb)
    feet = {s: rots[k][P + s + 'Foot'] for s in legs}
    rots[k] = to_world(q)
    for s, kk in ((front, kp), (back, ks)):  # the feet turn on their own timing (the toes follow their foot)
        n = P + s + 'Foot'
        a = feet[s].to_quaternion()
        b = idle_rot[n].to_quaternion()
        if a.dot(b) < 0:
            b = -b
        turn = a.slerp(b, kk).to_matrix() @ rots[k][n].inverted()
        for part in ('Foot', 'ToeBase', 'Toe_End'):
            rots[k][P + s + part] = turn @ rots[k][P + s + part]
    hips[k] = hips[k].lerp(hips_end, wb)
    ank[front][k].z = front_z0 + (idle_ank[front].z - front_z0) * kp
    p = back0.lerp(back1, ks)
    p.z += STEP_LIFT * math.sin(math.pi * ks)
    ank[back][k] = p

# ---- no toe below the floor: lift the ankle where the foot's turn would put the ball or tip under it
for s in legs:
    for k in range(LAST + 1):
        lo = ank[s][k].z + foot_low(rots[k], s)
        if lo < 0.0:
            ank[s][k].z -= lo

baked = [(rots[k], ik(rots[k], hips[k], {s: ank[s][k] for s in legs})) for k in range(LAST + 1)]
n_keys = len(baked)

# ---- the root: the hips' ground place, less their place over the root (from the start's to the idle's)
h_idle = idle_m[P + 'Hips'].translation.xy.copy()
h0 = baked[0][1][P + 'Hips'].translation.xy - root0
roots = []
for k, (rot, m) in enumerate(baked):
    o = h0.lerp(h_idle, smooth(0.0, n_keys - 1, k))
    hxy = m[P + 'Hips'].translation.xy
    roots.append(Vector((hxy.x - o.x, hxy.y - o.y, 0.0)))
print("TRAVEL %.3f m forward, %.3f m sideways (root, over the clip); %.3f m forward by the gather's start" % (
    roots[0].y - roots[-1].y, roots[-1].x - roots[0].x, roots[0].y - roots[G0].y))
print("KEYS %d (%.3f s at the source's pace), stored at %d fps (KEY_RATE %.2f)" % (n_keys, (n_keys - 1) * dt, FPS, KEY_RATE))


# ---- write the action
def write(name):
    if name in bpy.data.actions:
        bpy.data.actions.remove(bpy.data.actions[name])
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    slot = act.slots.new('OBJECT', "wanderer_rig")
    arm.animation_data.action = act
    arm.animation_data.action_slot = slot
    for k, ((rot, m), root) in enumerate(zip(baked, roots), start=1):
        arm.location = root
        arm.keyframe_insert('location', frame=k, group="Object Transforms")
        for n in bones:
            par = HB[n].parent
            if par is None:
                basis = R3[n].inverted() @ rot[n]
            else:
                p = par.name
                basis = (R3[p].inverted() @ R3[n]).inverted() @ rot[p].inverted() @ rot[n]
            pbs[n].rotation_quaternion = basis.to_quaternion().normalized()
            pbs[n].keyframe_insert('rotation_quaternion', frame=k, group=n)
        hp = m[P + 'Hips'].translation - root
        pbs[P + 'Hips'].location = R3[P + 'Hips'].inverted() @ (hp - REST[P + 'Hips'].translation)
        pbs[P + 'Hips'].keyframe_insert('location', frame=k, group=P + 'Hips')
    cbw = anim_utils.action_get_channelbag_for_slot(act, slot)
    byb = {}
    for fc in cbw.fcurves:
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
    act.frame_range = (1, n_keys)
    act.use_frame_range = True
    return act


write(NAME)


# ---- report: root speed, feet (height, slide while on the ground), the hand's speed
def report():
    rows = []
    for k in range(1, n_keys + 1):
        sc.frame_set(k)
        pos = {}
        for s in ('Left', 'Right'):
            pos[s] = (arm.matrix_world @ pbs[P + s + 'ToeBase'].head, arm.matrix_world @ pbs[P + s + 'Toe_End'].tail,
                      arm.matrix_world @ pbs[P + s + 'Foot'].head)
        rows.append((arm.location.copy(), pos, arm.matrix_world @ pbs[P + 'RightHand'].head))
    slide = {'Left': 0.0, 'Right': 0.0}
    top = (0.0, 0)
    for k in range(1, n_keys):
        (r0, p0, h0_), (r1, p1, h1) = rows[k - 1], rows[k]
        dt = 1.0 / RATE
        s = "SPEED S%2d t%.3f root %.2f m/s (%.3f %.3f)" % (k + 1, k * dt, (r1 - r0).length / dt, r1.x, r1.y)
        for side in ('Left', 'Right'):
            b0, e0, a0 = p0[side]
            b1, e1, a1 = p1[side]
            ground = b0.z < 0.03 and b1.z < 0.03
            d = (b1 - b0).xy.length
            if ground:
                slide[side] += d
            s += "  %s ball z%.3f tip z%.3f heel z%.3f %s%.3f" % (side[0], b1.z, e1.z, a1.z, "*" if ground else " ", d)
        hs = ((h1 - r1) - (h0_ - r0)).length / dt
        if hs > top[0]:
            top = (hs, k + 1)
        if k % SUB == 0:
            print(s)
    print("SLIDE %s: ball below 3 cm, total horizontal motion L %.3f m, R %.3f m (this counts lift-offs, touchdowns and the gather's heel turn;"
          " the planted runs themselves hold the ball still)" % (NAME, slide['Left'], slide['Right']))
    print("STRIKE hand speed peak %.1f m/s (in place) at %.3f s" % (top[0], (top[1] - 1) / RATE))


report()
arm.animation_data.action = None
arm.location = (0, 0, 0)
for pb in pbs:
    pb.location = (0, 0, 0)
    pb.rotation_quaternion = (1, 0, 0, 0)
arm.animation_data.action = idle
arm.animation_data.action_slot = idle.slots[0]
sc.frame_set(1)
if dry:
    sys.exit(0)
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
if export:
    bpy.ops.export_scene.gltf(filepath=export, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                              export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                              export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("DONE")
