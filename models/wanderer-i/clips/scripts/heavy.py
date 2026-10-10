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
#  - Legs by IK (two-bone, analytic, the knee over the toes, a hinge: no twist at the knee): the thigh and shin
#    lengths differ from the source's (this rig: longer thigh, shorter shin), so a copied pose would put the feet
#    elsewhere. The feet are not copied (the source's feet on this rig came out rolled and squashed when planted, and
#    flipped round in the air); they are made:
#     - planted: a foot on the ground and slower than --v-plant m/s holds the ball of the foot still; one that lands
#       still moving (a skid) is planted from its touchdown, where it comes to rest. It stands flat, as the rest pose
#       does (the ankle at its standing height, 0.12 m), turned to the clip's heading (its toes' way). Where the ankle
#       would then bend more than --df deg (default 50; the lunge's front foot: the hips are low for this rig's short
#       shins) or the leg cannot reach, the heel lifts (the foot turns about its ball, the toes stay flat), eased in
#       and out. A landing the leg cannot reach at all comes a sample later.
#     - steps: in between, the ankle follows the source's path, eased onto the planted places; the foot keeps its
#       level turn (its heading keeps its place to the hips' facing, eased from the take-off's to the landing's),
#       within --bend deg (45) and --twist deg (10) of its rest turn to the shin (near a take-off or landing, up to
#       that one's own). Its lowest point (the ball or toe tip) clears the floor by min(--lift, 12% of the step) at
#       its middle (--glide-lift where the source slides the foot along the ground: the wind-up's front foot, which
#       steps instead); the ankle lifts where it must, eased in from the take-off and out to the landing.
#     - start: he begins in the idle's stance: the planted foot turns from the idle's angle to the clip's on its ball
#       (over --pivot s), the other starts at its idle place and angle and steps from there.
#  - The gather (from source key --gather, for --gtime s): the clip ends turned round in a wide lunge, so he recovers:
#    the back foot steps up beside the front one (lifted --step-lift m), the front foot turns on its heel to the idle's
#    angle, and the body eases into the idle's first frame (turning back round to face ahead), which it then holds for
#    the last 20% (the game eases into the idle clip there).
#  - Hips raised in the deep lunge: below --hips-min (0.85) of their rest height they keep only --hips-keep (0.3) of
#    the dip (the source's hips drop to about half his height for this rig's short shins; the thighs then split so
#    wide that the robe between them stretches into a sheet). It prints HIPS: the lowest, before and after.
#  - Calmed (after the legs): the neck and head are smoothed over --head-smooth s (default 0.4; the source snaps the
#    head back at the strike, a twitch), and the left arm keeps --left-arm (0.2) of its turn from the idle's, its
#    elbow --left-elbow (1: all of its bend; the source lifts the arm high in a guard, which read as holding a
#    shield). It prints CALM: before and after.
#  - Root motion: the armature object's location (x, y) follows the hips, so the planted feet stay put in the game
#    (like mstop.py's run_stop). The hips' place over the root holds the start's, then eases to the idle's over the gather.
#  - Keys: one per sample at the blend's 24 fps, so the clip is stored KEY_RATE (60 / 24 = 2.5) times slower than it
#    plays (the game's HEAVY_KEY_RATE).
# It prints the planted times (FEET), late landings (REACH), the steps (STEP), the gather, per leg the foot's largest
# turn from rest, the planted ankle heights and heel lift (LEG), the travel (TRAVEL; the game's lunge), per source key
# the root speed and each foot's height and motion (SPEED), and the hand's speed peak (STRIKE).
import bpy, sys, math, os
from mathutils import Matrix, Vector, Quaternion
from bpy_extras import anim_utils

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]


def opt(name, default):
    return float(args[args.index(name) + 1]) if name in args else default


export = args[args.index('--export') + 1] if '--export' in args else None
dry = '--dry' in args
SRC_NAME = args[args.index('--src') + 1] if '--src' in args else "sword-heavy-a.glb"  # in ../actionforge (an .fbx: ../mixamo)
IS_FBX = SRC_NAME.lower().endswith('.fbx')  # (a Mixamo clip on this very character: bones "mixamorig:Hips" etc.)
GLB = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mixamo" if IS_FBX else "actionforge", SRC_NAME)
NAME = args[args.index('--name') + 1] if '--name' in args else 'slash_heavy'
FROM = int(opt('--from', 1)) - 1  # the source key (1-based) where the clip starts: past 1 it starts mid-source (a
IDLE_START = FROM == 0            # swing of a combo, going on from the one before), in the source's pose, not the idle's
P = 'mixamorig:'
SP = 'mixamorig:' if IS_FBX else 'mixamorig'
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
fps_before = sc.render.fps
if IS_FBX:
    bpy.ops.import_scene.fbx(filepath=GLB)
else:
    bpy.ops.import_scene.gltf(filepath=GLB)
SRC_SCENE_FPS = sc.render.fps  # (the FBX import sets the scene's rate to the clip's: its keys are frames at that rate)
sc.render.fps = fps_before
src = [o for o in bpy.data.objects if o.type == 'ARMATURE' and o not in before['objects']][0]
sact = src.animation_data.action
sb = src.data.bones
SREST = {b.name: src.matrix_world @ b.matrix_local for b in sb}  # (world: a Mixamo FBX armature is turned and in cm)
cb = anim_utils.action_get_channelbag_for_slot(sact, sact.slots[0])
KEYS = sorted({round(k.co.x, 4) for fc in cb.fcurves for k in fc.keyframe_points})
if IS_FBX:  # (Mixamo's keys can come unevenly spaced: take every whole frame of its rate instead)
    KEYS = [float(f) for f in range(int(round(KEYS[0])), int(round(KEYS[-1])) + 1)]
SRC_STEP = KEYS[1] - KEYS[0]  # frames (at the source's scene rate) between source keys
SRC_FPS = SRC_SCENE_FPS / SRC_STEP
SUB = int(opt('--sub', 2))  # samples per source key: the game interpolates linearly between keys, so the feet
RATE = SRC_FPS * SUB        # are placed (IK, floor) on every 60 fps sample, not only on the source's 30 fps keys
KEY_RATE = RATE / FPS
TO = min(len(KEYS), int(opt('--to', len(KEYS)))) - 1  # ... and ends (the next swing's wind-up comes after it)
FRAMES = [KEYS[FROM] + j * SRC_STEP / SUB for j in range((TO - FROM) * SUB + 1)]
print("SOURCE %s: %d keys, %.1f fps, %.3f s; sampled at %d fps -> stored %.2fx slower (KEY_RATE)" % (
    sact.name, len(KEYS), SRC_FPS, (KEYS[-1] - KEYS[0]) / SRC_SCENE_FPS, RATE, KEY_RATE))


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
    ds = (SREST[SP + c].translation - SREST[sname(n)].translation).normalized()
    ALIGN[n] = dh.rotation_difference(ds).to_matrix()
for n, like in SAME_AS.items():
    ALIGN[P + n] = ALIGN[P + like]
for n in mapped:
    ALIGN.setdefault(n, None)  # leaves (the ends): they keep their parent's turn
worst = max(math.degrees(Matrix.to_quaternion(a).angle) for a in ALIGN.values() if a is not None)
print("REST: the rest poses differ by up to %.1f deg (a bone's direction)" % worst)

KH = HB[P + 'Hips'].head_local.z / SREST[SP + 'Hips'].translation.z
print("KH (hip height ratio) %.4f" % KH)
ANKLE_UP = {s: HB[P + s + 'Foot'].head_local.z - SREST[SP + s + 'Foot'].translation.z * KH for s in ('Left', 'Right')}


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


FT = {s: P + s + 'Foot' for s in legs}
TB = {s: P + s + 'ToeBase' for s in legs}
TE = {s: P + s + 'Toe_End' for s in legs}
REL = {n: R3[HB[n].parent.name].inverted() @ R3[n] for n in bones if HB[n].parent is not None}
# The rest pose stands flat (ankle 0.12 m up, the ball and toe tip on the floor): a planted foot is that foot, turned
# about the vertical to its heading (the toes' direction, YAW0 at rest).
FLAT_Z = {s: HB[FT[s]].head_local.z for s in legs}
BALL0 = {s: REST[TB[s]].translation - REST[FT[s]].translation for s in legs}
YAW0 = {s: math.atan2(R3[TB[s]].col[1].y, R3[TB[s]].col[1].x) for s in legs}


def frame(x, y):
    """The orthonormal frame (columns) with y along y and x as near x as it can be."""
    y = y.normalized()
    x = (x - y * x.dot(y)).normalized()
    return Matrix((x, y, x.cross(y))).transposed()


# the knee's hinge at rest: it bends toward the toes' direction (so a leg solved with its knee over its toes, at
# rest, is the rest pose)
HINGE0 = {}
for s in legs:
    toes0 = Vector((math.cos(YAW0[s]), math.sin(YAW0[s]), 0.0))
    hinge = R3[legs[s][0]].col[1].cross(-toes0).normalized()
    for n in legs[s][:2]:
        HINGE0[n] = frame(hinge, R3[n].col[1]).transposed()


def leg_ik(rot, hips_pos, s, target, yaw):
    """Two-bone IK for one leg, the knee over the toes (it bends toward the heading `yaw`), as a hinge (no twist at
    the knee). Sets the thigh's and shin's world turns; returns where the ankle ends up."""
    up, lo, ft = legs[s]
    hip = fk_hip(rot, hips_pos, up)
    d = target - hip
    dist = min(d.length, (L1[s] + L2[s]) * 0.9999)
    ax = d.normalized()
    toes = Vector((math.cos(yaw), math.sin(yaw), 0.0))
    bend = toes - ax * toes.dot(ax)
    if bend.length < 1e-4:
        bend = Vector((0.0, 0.0, 1.0)) - ax * ax.z
    bend.normalize()
    a = (L1[s] ** 2 + dist ** 2 - L2[s] ** 2) / (2 * dist)
    knee = hip + ax * a + bend * math.sqrt(max(0.0, L1[s] ** 2 - a * a))
    ank2 = hip + ax * dist
    hinge = bend.cross(ax)
    rot[up] = frame(hinge, knee - hip) @ HINGE0[up] @ R3[up]
    rot[lo] = frame(hinge, ank2 - knee) @ HINGE0[lo] @ R3[lo]
    return ank2


def fk_hip(rot, hips_pos, up):
    """The hip joint (the thigh's head), world."""
    par = HB[up].parent.name  # the hips
    return hips_pos + rot[par] @ (R3[par].inverted() @ (REST[up].translation - REST[par].translation))


def foot_local(rot, s):
    return (REL[FT[s]].inverted() @ rot[legs[s][1]].inverted() @ rot[FT[s]]).to_quaternion().normalized()


def bend_twist(q):
    """A foot's turn from rest to the shin, as its bend (swing) and its twist about its own length (bone y), degrees."""
    q = q.normalized()
    if q.w < 0:
        q = -q
    tw = Quaternion((q.w, 0.0, q.y, 0.0))
    tw = tw.normalized() if tw.magnitude > 1e-9 else Quaternion()
    sw = q @ tw.inverted()
    return sw, tw


def clamp_foot(q, bend_max, twist_max):
    sw, tw = bend_twist(q)
    ta = 2.0 * math.atan2(tw.y, tw.w)
    ta = max(-twist_max, min(twist_max, ta))
    tw = Quaternion((0.0, 1.0, 0.0), ta)
    if sw.w < 0:
        sw = -sw
    sa = sw.angle
    if sa > bend_max:
        sw = Quaternion(sw.axis, bend_max)
    return sw @ tw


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
G0 = (int(opt('--gather', 17)) - 1 - FROM) * SUB  # the source key (1-based) where the gather starts
GTIME = opt('--gtime', 0.4)                  # s: the gather: it moves for G_MOVE of it, then holds the idle's first frame
G_MOVE = 0.8
GK = int(round(GTIME * RATE))
LAST = G0 + GK                               # the last sample (0-based)
PIVOT = opt('--pivot', 0.25)                 # s: at the start the planted foot turns from the idle's angle to the clip's
V_PLANT = opt('--v-plant', 0.9)              # m/s: a foot on the ground slower than this is planted
LOW = opt('--low', 0.04)                     # m: "on the ground": the ball or toe tip below this ...
LOW_AFTER = (int(opt('--low-after', 1e6)) - 1 - FROM) * SUB  # ... or from this source key (1-based) on (a swing whose
LOW2 = opt('--low2', LOW)                     # feet land a little high, heels up) below this
LIFT = opt('--lift', 0.07)                   # m: the most a foot is lifted in a step it takes along the ground
STEP_LIFT = opt('--step-lift', 0.06)         # m: the back foot's lift in the gather
GLIDE_LIFT = opt('--glide-lift', 0.03)       # m: ... and in a step it takes where the source glides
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
    lo = [LOW2 if k >= LOW_AFTER else LOW for k in range(n)]
    low = [A[k].z + low_src[s][k] < lo[k] and A[k].z < HB[legs[s][2]].head_local.z + lo[k] for k in range(n)]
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
if IDLE_START:
    b0, c0 = runs[other][0][1], runs[other][1][0]
    for k in range(N_SRC):
        turn_foot(rots[k], anchor, idle_rot[P + anchor + 'Foot'], 1.0 - smooth(0.0, n_piv, k))
        turn_foot(rots[k], other, idle_rot[P + other + 'Foot'], 1.0 - smooth(b0, c0, k))
balls = {s: [ball_off(r, s).xy for r in rots] for s in legs}
lock = {s: [(ank[s][b].xy + balls[s][b]) for a, b in runs[s]] for s in legs}
if IDLE_START:
    root0 = lock[anchor][0] - balls[anchor][0] - idle_ank[anchor].xy  # the ground place where he stands at the start
    lock[other][0] = root0 + idle_ank[other].xy + balls[other][0]
else:  # mid-source: the hips stand over the root as in the idle (as the swing before ends: it starts in the idle's)
    root0 = hips[0].xy - idle_m[P + 'Hips'].translation.xy


def heading(rot, s):
    h = rot[TB[s]].col[1]
    return math.atan2(h.y, h.x)


def flat_ball(s, yaw):
    return (Matrix.Rotation(yaw - YAW0[s], 3, 'Z') @ BALL0[s]).xy


def wrap(a):
    return (a + math.pi) % (2.0 * math.pi) - math.pi


# ---- the feet. A planted foot stands as the rest pose does (flat: the ball and the toe tip on the floor, the ankle at
# its standing height), turned about the vertical to the clip's heading (its toes' way), with its ball on the run's
# lock. F: the place under the ankle of that flat foot. In the air, A: where the ankle goes, and `clear`: how high the
# foot's lowest point (the ball or the toe tip) must be.
head_pre = {s: [heading(rots[k], s) for k in range(LAST + 1)] for s in legs}
src_ank = {s: [k[2][s].copy() for k in keys] for s in legs}
plant = {s: [False] * (LAST + 1) for s in legs}
run_of = {s: [None] * (LAST + 1) for s in legs}
F = {s: [None] * (LAST + 1) for s in legs}
A = {s: [None] * (LAST + 1) for s in legs}
clear = {s: [0.0] * (LAST + 1) for s in legs}
for s in legs:
    rs = runs[s]
    for i, (a, b) in enumerate(rs):
        for k in range(a, (LAST if i == len(rs) - 1 else b) + 1):
            plant[s][k] = True
            run_of[s][k] = i
            F[s][k] = lock[s][i] - flat_ball(s, head_pre[s][k])

# ---- the gather: the back foot steps up beside the front one, which turns on its heel; the body eases into the
# idle's first frame (it then holds it: the game fades into the idle clip there)
front = min(legs, key=lambda s: F[s][G0].y)  # (he faces -y)
back = 'Left' if front == 'Right' else 'Right'
assert all(plant[front][G0:]), "the front foot must stay planted through the gather"
root_end = F[front][G0] - idle_ank[front].xy
hips_end = idle_m[P + 'Hips'].translation + Vector((root_end.x, root_end.y, 0.0))
back0 = F[back][G0].copy()
back1 = idle_ank[back].xy + root_end
print("GATHER from sample %d (%.3f s) for %.2f s: the %s foot steps %.3f m up beside the %s, which turns %.1f deg" % (
    G0 + 1, G0 * dt, GTIME, back, (back1 - back0).length, front,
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
    F[front][k] = F[front][G0].copy()  # (its heel holds while it turns)
    F[back][k] = back0.lerp(back1, ks)
    plant[back][k] = ks <= 0.0 or ks >= 1.0
    run_of[back][k] = None
    A[back][k] = Vector((F[back][k].x, F[back][k].y, FLAT_Z[back]))
    clear[back][k] = STEP_LIFT * math.sin(math.pi * ks)

# ---- the hips, raised in the deep lunge: below --hips-min of their rest height they keep only --hips-keep of the
# dip. The source's hips drop low for this rig's short shins; there the thighs split so wide (the front one flat
# forward) that the robe between them stretches into a sheet. Higher, they split less.
HIPS_MIN = opt('--hips-min', 0.85) * HB[P + 'Hips'].head_local.z
HIPS_KEEP = opt('--hips-keep', 0.3)
low_before = min(h.z for h in hips)
for k in range(LAST + 1):
    if hips[k].z < HIPS_MIN:
        hips[k].z = HIPS_MIN - (HIPS_MIN - hips[k].z) * HIPS_KEEP
print("HIPS lowest %.3f m -> %.3f m (rest %.3f m)" % (low_before, min(h.z for h in hips), HB[P + 'Hips'].head_local.z))

# ---- the legs, by IK with the knee over the toes (a hinge: no twist at the knee).
# Planted: the flat foot as above. Where the ankle would have to bend more than --df (the lunge's front foot: the hips
# are low for this rig's short shins) or the leg cannot reach, the heel lifts (the foot turns about its ball; the toes
# stay flat on the floor), eased in and out over HEEL_EASE samples.
# In the air: the foot keeps its level turn (its heading keeps its place to the hips' facing, eased from the take-off's
# to the landing's; its heel lift eased between theirs), within --bend and --twist of its rest turn to the shin (or the
# take-off's and landing's own, if more); the ankle lifts where the ball or toe tip would come lower than `clear`.
DF = math.radians(opt('--df', 50.0))
BEND = math.radians(opt('--bend', 45.0))
TWIST = math.radians(opt('--twist', 10.0))
HEEL_MAX = 40
HEEL_EASE = 4
head = {s: [heading(rots[k], s) for k in range(LAST + 1)] for s in legs}
hy = []
for k in range(LAST + 1):
    f = rots[k][P + 'Hips'] @ R3[P + 'Hips'].inverted() @ Vector((0.0, -1.0, 0.0))
    a = math.atan2(f.y, f.x)
    hy.append(a if not hy else hy[-1] + wrap(a - hy[-1]))
solved = [{n: r.copy() for n, r in rots[k].items()} for k in range(LAST + 1)]


def planted_pose(k, s, th):
    """The planted foot's ankle place and the foot's and toes' world turns, its heel lifted `th` about its ball."""
    yaw = head[s][k]
    t = Matrix.Rotation(yaw - YAW0[s], 3, 'Z')
    flat = Vector((F[s][k].x, F[s][k].y, FLAT_Z[s]))
    ball = flat + t @ BALL0[s]
    lift = Matrix.Rotation(th, 3, Vector((0.0, 0.0, 1.0)).cross(Vector((math.cos(yaw), math.sin(yaw), 0.0))))
    return ball + lift @ (flat - ball), lift @ t, t


def solve_planted(k, s, th):
    rot = solved[k]
    ankle, ft, tb = planted_pose(k, s, th)
    got = leg_ik(rot, hips[k], s, ankle, head[s][k])
    rot[FT[s]] = ft @ R3[FT[s]]
    rot[TB[s]] = tb @ R3[TB[s]]
    rot[TE[s]] = tb @ R3[TE[s]]
    return (got - ankle).length


heel = {s: [0.0] * (LAST + 1) for s in legs}
short = {s: [0.0] * (LAST + 1) for s in legs}
for k in range(LAST + 1):
    for s in legs:
        if not plant[s][k]:
            continue
        best = None
        for d in range(HEEL_MAX + 1):
            m = solve_planted(k, s, math.radians(d))
            over = max(0.0, bend_twist(foot_local(solved[k], s))[0].angle - DF)
            score = 10.0 * max(0.0, m - 1e-3) + over
            if best is None or score < best[0] - 1e-6:
                best = (score, math.radians(d), m)
            if score <= 0.0:
                break
        heel[s][k], short[s][k] = best[1], best[2]
# a landing (or take-off) the leg cannot reach is in the air (above the floor by REACH_CLEAR at least): the foot lands
# a sample later (or leaves earlier)
REACH_CLEAR = 0.04
reach_air = {s: set() for s in legs}
for s in legs:
    for i, (a, b) in enumerate(runs[s]):
        k = a
        while k > 0 and plant[s][k] and run_of[s][k] == i and short[s][k] > 0.01:
            plant[s][k] = False
            reach_air[s].add(k)
            print("REACH %s: out of reach by %.3f m at %.3f s: it lands a sample later" % (s, short[s][k], k * dt))
            k += 1
        k = b
        while i + 1 < len(runs[s]) and plant[s][k] and run_of[s][k] == i and short[s][k] > 0.01:
            plant[s][k] = False
            reach_air[s].add(k)
            print("REACH %s: out of reach by %.3f m at %.3f s: it leaves the floor a sample earlier" % (s, short[s][k], k * dt))
            k -= 1
for s in legs:  # ease the heel lift in and out
    need = heel[s][:]
    for k in range(LAST + 1):
        if not plant[s][k]:
            continue
        v = 0.0
        for j in range(max(0, k - HEEL_EASE), min(LAST, k + HEEL_EASE) + 1):
            if all(plant[s][i] for i in range(min(j, k), max(j, k) + 1)):
                v = max(v, need[j] * (1.0 - abs(k - j) / (HEEL_EASE + 1.0)))
        heel[s][k] = v
miss = {s: 0.0 for s in legs}
for k in range(LAST + 1):
    for s in legs:
        if plant[s][k]:
            miss[s] = max(miss[s], solve_planted(k, s, heel[s][k]))


def toe_local(rot, s):
    return (REL[TB[s]].inverted() @ rot[FT[s]].inverted() @ rot[TB[s]]).to_quaternion().normalized()


# the steps: the source's path for the ankle, its offsets to the planted places eased across it
for s in legs:
    k = 0
    while k <= LAST:
        if plant[s][k] or A[s][k] is not None:
            k += 1
            continue
        b = k - 1
        c = k
        while not plant[s][c]:
            c += 1
        ab, ac = planted_pose(b, s, heel[s][b])[0], planted_pose(c, s, heel[s][c])[0]
        off_a, off_b = ab - src_ank[s][b], ac - src_ank[s][c]
        ball_b = ab + solved[b][FT[s]] @ (R3[FT[s]].inverted() @ BALL0[s])
        ball_c = ac + solved[c][FT[s]] @ (R3[FT[s]].inverted() @ BALL0[s])
        dist = (ball_c - ball_b).xy.length
        i = run_of[s][b]
        glide = i is not None and i < len(glides[s]) and glides[s][i]
        h = min(GLIDE_LIFT if glide else LIFT, 0.12 * dist)
        for j in range(b + 1, c):
            u = (j - b) / (c - b)
            w = smooth(0.0, 1.0, u)
            p = src_ank[s][j] + off_a.lerp(off_b, w)
            if glide:  # the source slides it along the ground: a step instead (up before it goes)
                p.x, p.y = ab.xy.lerp(ac.xy, w)
            A[s][j] = p
            clear[s][j] = max(h * math.sin(math.pi * u), REACH_CLEAR if j in reach_air[s] else 0.0)
        print("STEP %s %.3f-%.3f s: %.3f m, lift %.3f m%s" % (s, b * dt, c * dt, dist, h, " (a glide in the source)" if glide else ""))
        k = c

def solve_air(k, s, up):
    """The foot in the air at sample k, its ankle `up` above A (and more if the toes need it); returns the lift."""
    b = max(j for j in range(k) if plant[s][j])
    c = min(j for j in range(k + 1, LAST + 1) if plant[s][j])
    w = smooth(0.0, 1.0, (k - b) / (c - b))
    ob = wrap(head[s][b] - hy[b])
    oc = ob + wrap(wrap(head[s][c] - hy[c]) - ob)
    yaw = hy[k] + ob + (oc - ob) * w
    th = heel[s][b] + (heel[s][c] - heel[s][b]) * w
    want = Matrix.Rotation(th, 3, Vector((0.0, 0.0, 1.0)).cross(Vector((math.cos(yaw), math.sin(yaw), 0.0))))         @ Matrix.Rotation(yaw - YAW0[s], 3, 'Z') @ R3[FT[s]]
    sb, tb_ = bend_twist(foot_local(solved[b], s))
    sc_, tc = bend_twist(foot_local(solved[c], s))
    eb, ec = 1.0 - smooth(0.0, 0.35, w), smooth(0.65, 1.0, w)  # (a take-off's or landing's own, near it)
    bend_lim = max(BEND, sb.angle * eb, sc_.angle * ec)
    tw_lim = max(TWIST, abs(2.0 * math.atan2(tb_.y, tb_.w)) * eb, abs(2.0 * math.atan2(tc.y, tc.w)) * ec)
    qt_b, qt_c = toe_local(solved[b], s), toe_local(solved[c], s)
    if qt_b.dot(qt_c) < 0:
        qt_c = -qt_c
    qt = qt_b.slerp(qt_c, w)
    target = A[s][k] + Vector((0.0, 0.0, up))
    rot = solved[k]
    for _ in range(16):
        got = leg_ik(rot, hips[k], s, target, yaw)
        q = (REL[FT[s]].inverted() @ rot[legs[s][1]].inverted() @ want).to_quaternion()
        q = clamp_foot(q, bend_lim, tw_lim)
        rot[FT[s]] = rot[legs[s][1]] @ REL[FT[s]] @ q.to_matrix()
        rot[TB[s]] = rot[FT[s]] @ REL[TB[s]] @ qt.to_matrix()
        rot[TE[s]] = rot[TB[s]] @ REL[TE[s]]
        low = got.z + foot_low(rot, s)
        if low >= clear[s][k] - 1e-4:
            break
        target.z += clear[s][k] - low
    return target.z - A[s][k].z


# first the lift each sample needs, then that eased in from the take-off and out to the landing, then the pose
air_up = {s: [solve_air(k, s, 0.0) if not plant[s][k] else 0.0 for k in range(LAST + 1)] for s in legs}
lifted = {s: 0.0 for s in legs}
air_bt = {s: [0.0, 0.0] for s in legs}
for s in legs:
    for k in range(LAST + 1):
        if plant[s][k]:
            continue
        b = max(j for j in range(k) if plant[s][j])
        c = min(j for j in range(k + 1, LAST + 1) if plant[s][j])
        up = max(air_up[s][j] * (smooth(b, j, k) if k <= j else 1.0 - smooth(j, c, k)) for j in range(b + 1, c))
        lifted[s] = max(lifted[s], solve_air(k, s, up))
        sw, tw = bend_twist(foot_local(solved[k], s))
        air_bt[s][0] = max(air_bt[s][0], math.degrees(sw.angle))
        air_bt[s][1] = max(air_bt[s][1], abs(math.degrees(2.0 * math.atan2(tw.y, tw.w))))

for s in legs:
    pl = [k for k in range(LAST + 1) if plant[s][k]]
    ang = [math.degrees(foot_local(solved[k], s).angle) for k in range(LAST + 1)]
    ang = [min(a, 360.0 - a) for a in ang]
    hl = [k for k in pl if heel[s][k] > 1e-4]
    print("LEG %s: foot turn from rest up to %.1f deg planted, %.1f in the air (bend %.1f, twist %.1f); planted ankle %.3f-%.3f m "
          "(heel lifted up to %.1f deg%s); short of reach up to %.4f m; air ankle lifted up to %.3f m for the toes" % (
              s, max(ang[k] for k in pl), max([ang[k] for k in range(LAST + 1) if not plant[s][k]] or [0.0]), air_bt[s][0], air_bt[s][1],
              min(planted_pose(k, s, heel[s][k])[0].z for k in pl), max(planted_pose(k, s, heel[s][k])[0].z for k in pl),
              math.degrees(max(heel[s])), (" at %.3f-%.3f s" % (hl[0] * dt, hl[-1] * dt)) if hl else "", miss[s], lifted[s]))

# ---- the head and the free (left) arm, calmed: the source snaps the head back at the strike (about 28 deg in 0.07 s,
# a twitch) and lifts the left arm high in a guard (up to 118 deg from the idle's hang; it read as holding a shield).
# The neck and head are smoothed over --head-smooth s; the left arm keeps --left-arm of its turn from the idle's (a
# little lift), the elbow (the forearm) --left-elbow of its own (the bend).
# Only those bones and the bones below them change.
HEAD_SMOOTH = opt('--head-smooth', 0.4)
LEFT_ARM = opt('--left-arm', 0.2)
LEFT_ELBOW = opt('--left-elbow', 1.0)
CALM_HEAD = [P + 'Neck', P + 'Head']
CALM_ARM = [P + 'LeftShoulder', P + 'LeftArm', P + 'LeftForeArm']


def below(roots_):
    out_ = set()
    for n in bones:
        b = HB[n]
        while b is not None:
            if b.name in roots_:
                out_.add(n)
                break
            b = b.parent
    return out_


CALMED = below({CALM_HEAD[0], CALM_ARM[0]})
loc = [to_local(solved[k]) for k in range(LAST + 1)]
before_q = {n: [loc[k][n].copy() for k in range(LAST + 1)] for n in CALM_HEAD + CALM_ARM}
sigma = max(1e-6, HEAD_SMOOTH * RATE / 4.0)  # the window (about 4 sigma) is HEAD_SMOOTH s
reach = int(math.ceil(2.0 * sigma))
for n in CALM_HEAD:
    src_q = before_q[n]
    for k in range(LAST + 1):
        acc = Quaternion((0.0, 0.0, 0.0, 0.0))
        for j in range(k - reach, k + reach + 1):
            q = src_q[min(LAST, max(0, j))]
            if q.dot(src_q[k]) < 0:
                q = -q
            w = math.exp(-0.5 * ((j - k) / sigma) ** 2)
            acc = Quaternion((acc.w + q.w * w, acc.x + q.x * w, acc.y + q.y * w, acc.z + q.z * w))
        loc[k][n] = acc.normalized()
for n in CALM_ARM:
    for k in range(LAST + 1):
        q0 = idle_q[n].copy()
        if q0.dot(loc[k][n]) < 0:
            q0 = -q0
        loc[k][n] = q0.slerp(loc[k][n], LEFT_ELBOW if n == P + 'LeftForeArm' else LEFT_ARM)
for k in range(LAST + 1):
    new = to_world(loc[k])
    for n in CALMED:
        solved[k][n] = new[n]


def worst_step(qs):
    return max(math.degrees(qs[k].rotation_difference(qs[k + 1]).angle) for k in range(len(qs) - 1)) * RATE / 60.0


def widest(qs, n):
    return max(math.degrees(idle_q[n].rotation_difference(q).angle) for q in qs)


for n in CALM_HEAD:
    print("CALM %s: largest turn per 60 fps frame %.1f -> %.1f deg" % (n[len(P):], worst_step(before_q[n]), worst_step([loc[k][n] for k in range(LAST + 1)])))
for n in CALM_ARM:
    print("CALM %s: largest turn from the idle's %.1f -> %.1f deg" % (n[len(P):], widest(before_q[n], n), widest([loc[k][n] for k in range(LAST + 1)], n)))

baked = [(solved[k], fk(solved[k], hips[k])) for k in range(LAST + 1)]
n_keys = len(baked)

# ---- the root: the hips' ground place, less their place over the root (from the start's to the idle's)
h_idle = idle_m[P + 'Hips'].translation.xy.copy()
h0 = baked[0][1][P + 'Hips'].translation.xy - root0
roots = []
for k, (rot, m) in enumerate(baked):
    o = h0.lerp(h_idle, smooth(G0, n_keys - 1, k))  # (held until the gather: a swing cut from the same source
    # after this one, starting where its gather starts, has the same)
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
