# Builds the rigged Bloomrot (the new zombie) with all the old zombie's clips (Blender 5.2, headless).
# blender -b --python clips.py -- OUT.glb
# A copy of models/zombie/scripts/clips.py; every clip is made as the old zombie's is (notes below).
# The rig: ../mixamo/bloomrot-idle.fbx (rigged by Mixamo from ../mixamo-upload/bloomrot.obj,
# "Zombie Idle", 60 fps). The clips: the old zombie's Mixamo FBX files in
# ../../zombie/mixamo/ (the same Mixamo bones), moved onto the Bloomrot by `sample`: each
# bone takes the source bone's turn in the world (not its turn from its own rest pose:
# the two rigs' rest poses differ), and the hips' place is scaled by the hips' heights.
# (His own "Zombie Idle" is not used: moved like the others it came out empty.) The textures: Meshy's own 4K
# colour and normal maps from ../meshy/ (the upload carried a small colour map only).
#  - Meter scale: the FBX rig is in centimetres, turned 90 degrees (as the wanderer's
#    convert.py does). Rig `bloomrot_rig`, mesh `bloomrot`.
#  - `crawl` (zombie-crawl.fbx, "Zombie Crawl") and `run` (zombie-running.fbx, "Zombie
#    Running") loop. Their forward travel (a linear trend over the loop) is taken out: he
#    moves in place and the game moves him. It prints STRIDE: the metres per loop and
#    the speed the game needs (zombie.gd CRAWL_SPEED, RUN_SPEED).
#  - `stand_up` (zombie-stand-up.fbx, "Zombie Stand Up") plays once, between the crawl
#    and the run. The game switches to it 2 s into the crawl (zombie.gd CRAWL_TIME), so
#    it starts on the source frame whose pose is closest to the crawl's pose at that
#    time, and ends on the frame closest to the run's first pose. It prints STAND.
#    Standing up pulls his body back onto his feet: the hips' ground travel goes on the
#    rig object instead (root motion, x and y), and the hips stay over the rig. The game
#    moves him by it, so his feet stay planted.
#  - The run's arms reach forward, as if to grab (the user's ask): the upper arms take the
#    walk's (zombie-walk.fbx, "Zombie Walk") average reach, held in the rig's space so the
#    run's forward lean does not tip them down; the shoulders, forearms and hands take the
#    walk's average pose. A share of the run's own arm swing stays on top (REACH_BOUNCE),
#    so they bob with each step. Each upper arm turns REACH_SPREAD outward (about the
#    rig's up axis), so the hands are wider apart than in the walk (the user's ask). It
#    prints REACH, with the gap between the hands.
#  - `attack` (zombie-attack.fbx, "Zombie Attack") plays once, in place, when he reaches
#    the target: a wind-up, a two-handed swipe, then he settles back into the pose he
#    started in. The swing itself (source frames SWIPE_FROM..SWIPE_TO, where the hands
#    move fast) plays SWIPE_SPEED times faster; the wind-up and the settle keep their
#    speed, so the wind-up still reads. The right arm's motion (upper arm and forearm)
#    is RIGHT_ARM_BIG times bigger than the source's, turned from its first pose, so it
#    draws back further and sweeps out further (the user's ask). The shoulder is left as
#    it is: made bigger too, it flipped the arm straight up over his head at the hit. It prints ATTACK:
#    the length, the hit time (the right hand's peak speed) and the right hand's reach.
#  - `hit` (zombie-hit.fbx, "Zombie Reaction Hit") plays once, in place, when the sword
#    hits him: his head snaps back and his arms fly up, then he settles into the ready
#    pose it started in. The source only drifts for its first 0.25 s; the clip starts
#    HIT_LEAD frames before the snap (the first frame the pose turns faster than
#    HIT_SNAP radians per frame, summed over the bones), so he reacts at once. The
#    flinch is HIT_BIG times bigger than the source's (the user asked for more drama):
#    the spine, neck, head, upper arms and forearms turn that much further from the
#    clip's first pose (the shoulders are left alone, as in the attack). It prints HIT.
#  - `hit_2` (zombie-hit-2.fbx, "Zombie Reaction Hit", the second one): he doubles over
#    and staggers. The game alternates it with `hit`. Cut and made bigger as `hit` is.
#    The source staggers him about 0.75 m back; that travel is taken out (the hips stay
#    over their first place), because hits have no knockback (the user's call). It
#    prints the travel it took out.
#  - `hit_light` is `hit` made only HIT_LIGHT times bigger than the source (a muted head
#    snap, for the combo's second swing: the user's call).
#  - For each hit it prints IMPACT: the time of the snap's fastest frame, the "struck"
#    pose. The game jumps a hit straight to it (zombie.gd HIT_IMPACT, HIT_2_IMPACT), so he
#    is already struck while the hitstop holds the game still.
import bmesh, bpy, json, math, os, sys
import numpy as np
from mathutils import Matrix, Quaternion, Vector

from bpy_extras import anim_utils

OUT = sys.argv[sys.argv.index('--') + 1]
HERE = os.path.dirname(os.path.abspath(__file__))
MIX = os.path.join(HERE, "..", "..", "zombie", "mixamo")
RIG = os.path.join(HERE, "..", "mixamo", "bloomrot-idle.fbx")
MESHY = os.path.join(HERE, "..", "meshy", "Meshy_AI_Bloomrot_Skeleton_1009225642_texture")
HIPS = 'mixamorig:Hips'
HEIGHT = 1.9  # metres, as Meshy made him
CRAWL_TIME = 2.0  # seconds of crawl before he stands (zombie.gd CRAWL_TIME)
REACH_BOUNCE = 0.25  # share of the run's arm swing kept on the reaching arms
REACH_SPREAD = 8.0  # degrees each upper arm turns outward from the walk's reach
SWIPE_FROM, SWIPE_TO = 45, 73  # the attack's swing, in source frames (hands above ~2.5 m/s)
SWIPE_SPEED = 2.0  # how much faster the swing plays
RIGHT_ARM_BIG = 1.5  # how much bigger the right arm's attack motion is
HIT_SNAP = 0.25  # radians per frame (summed over the bones): the hit's snap has started
HIT_LEAD = 2  # frames kept before that
HIT_BIG = 1.6  # how much bigger the flinch is than the source's
HIT_LIGHT = 0.8  # ... and the muted one (hit_light): half as big as `hit`
# The overhand blow (the user's ask, 2026-10-09: "more of an upper-hand sort of swipe", straight down from above): his
# right arm rises over his head from OVER_FROM s to the swing's start, slams down to the hit (SWIPE_AT s: zombie.gd's,
# kept), stays down in front until he falls (SWIPE_END s), then eases back over OVER_BACK s. Directions in the rig's
# space: he faces -Y, his right is -X, up is +Z.
OVER_FROM, SWIPE_AT, SWIPE_END, OVER_BACK = 0.15, 0.92, 1.1, 0.5
OVER_UPPER = (-0.25, 0.25, 0.93)    # upper arm, raised: up, a little out and back
OVER_FORE = (-0.10, 0.80, 0.55)     # forearm, raised: bent back behind his head
HIT_UPPER = (-0.10, -0.70, -0.70)   # upper arm at the hit: forward and 45 degrees down (at 30 it ended level: he leans)
HIT_FORE = (0.0, -0.55, -0.83)      # forearm at the hit: on along it, a little lower
FALL_FROM, FALL_TO = 0.55, 1.10  # seconds into "Fall Flat": from the top of his stumble to flat on the ground
HIT_BIG_BONES = ('Spine', 'Spine1', 'Spine2', 'Neck', 'Head', 'LeftArm', 'LeftForeArm', 'RightArm', 'RightForeArm')

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def import_fbx(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(MIX, name))
    new = set(bpy.data.objects) - before
    arm = next(o for o in new if o.type == 'ARMATURE')
    return arm, [o for o in new if o is not arm]


# ---- the target rig: the Bloomrot's, at meter scale, no object turn
arm, extra = import_fbx(RIG)
fps = sc.render.fps
mesh = next(o for o in extra if o.type == 'MESH')
crawl_src = arm.animation_data.action
mw = mesh.matrix_world.copy()
mesh.parent = None
mesh.matrix_world = mw
bpy.ops.object.select_all(action='DESELECT')
for o in (mesh, arm):
    o.select_set(True)
bpy.context.view_layer.objects.active = arm
# Mixamo read the OBJ as centimetres: the rig comes back HEIGHT / 100 tall, its middle (not
# its feet) on the floor. Scale it to HEIGHT and stand its feet on the floor.
zs = [(mesh.matrix_world @ v.co).z for v in mesh.data.vertices]
k = HEIGHT / (max(zs) - min(zs))
fit = Matrix.Translation((0, 0, -min(zs) * k)) @ Matrix.Scale(k, 4)
RIG_SCALE = k   # (kept: the fall's source needs it later, and `k` is used again below)
arm.matrix_world = fit @ arm.matrix_world
mesh.matrix_world = fit @ mesh.matrix_world
print("SIZE scaled x %.1f to %.2f m, lifted %.3f m" % (k, HEIGHT, -min(zs) * k))
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
mesh.parent = arm
mesh.matrix_parent_inverse = Matrix.Identity(4)
for m in mesh.modifiers:
    if m.type == 'ARMATURE':
        m.object = arm
arm.name = arm.data.name = "bloomrot_rig"
mesh.name = mesh.data.name = "bloomrot"
arm.animation_data.action = None
# His upper body skinned again by Blender's bone heat (the Shackled's upper_body.py: his arms swung ARMS_OUT out, a
# watertight copy, heat on it, the weights taken back), not Mixamo's: with his arms hanging close to his sides, Mixamo
# had his belly follow his right upper arm, and in the run, as his arms reach forward, his belly's skin stretched over
# 100 times (the user saw it, 2026-10-09: "his torso expands and distorts"). It fades in from FADE_FROM to FADE_TO high
# (below his hips, his legs keep Mixamo's). BLOOMROT_RESKIN=0 builds without it (the baseline to measure against).
FADE_FROM, FADE_TO = 0.95, 1.10  # m up (his hips are 1.11 m up)
if os.environ.get("BLOOMROT_RESKIN", "1") == "1":
    sys.path.insert(0, os.path.join(HERE, "..", "..", "shackled", "scripts"))
    import upper_body
    upper_body.FADE_FROM, upper_body.FADE_TO = FADE_FROM, FADE_TO
    upper_body.rebuild(arm, mesh)
# His left eye socket like his right (the user's ask, 2026-10-09: "on his left eye here, it's colored beige when it
# should be brown ... It should be like his other eye"): Meshy painted that socket's floor beige (seen unlit too: the
# paint, not the light), on texels its atlas also uses for his brow and rim (painting them put brown spots there). So
# the beige triangles' faces take the UVs of one even, dark-brown piece inside his right socket instead (it was the most
# even: the right socket also has olive spots) (../eye-fix.json: their corners, picked in
# his rest pose, near the socket's dark middle and facing in toward it: the light ones (within 3.5 cm, not facing down),
# and the ones dark in the middle but light at a corner (within 4.5 cm; 90% of their texels: they showed as flecks).
# And five light pieces at its edge that the game camera sees inside it (they showed as a white fleck); the others at
# its lower lip stay light: from the game camera they lie on the bone, and brown they showed as flaps.
# (Matched by corners: a four-sided face here is two triangles in the game.)
eye = json.load(open(os.path.join(HERE, "..", "eye-fix.json")))
from mathutils.kdtree import KDTree
kd = KDTree(len(mesh.data.vertices))
for v in mesh.data.vertices:
    kd.insert(v.co, v.index)
kd.balance()
vert_polys = {}
for poly in mesh.data.polygons:
    for v in poly.vertices:
        vert_polys.setdefault(v, set()).add(poly.index)
uv_layer = mesh.data.uv_layers.active.data
eye_faces = set()
for tri in eye["fix"]:
    corners = []
    for p in tri:
        co, i, dist = kd.find(Vector(p))
        if dist < 1e-4:
            corners.append(i)
    if len(corners) == 3:
        eye_faces |= vert_polys[corners[0]] & vert_polys[corners[1]] & vert_polys[corners[2]]
for n, f in enumerate(sorted(eye_faces)):
    src = eye["source"][n % len(eye["source"])]
    for k, li in enumerate(mesh.data.polygons[f].loop_indices):
        uv_layer[li].uv = src[k % 3]
print("EYE %d faces (from %d triangles) take the right eye's UVs" % (len(eye_faces), len(eye["fix"])))
# parents before children (sample works down the tree)
bones = sorted((b.name for b in arm.data.bones), key=lambda n: len(arm.data.bones[n].parent_recursive))
hips_rest = arm.data.bones[HIPS].matrix_local
rest_rot = {n: arm.data.bones[n].matrix_local.to_quaternion() for n in bones}

# the other sources stay at FBX scale on their own rigs; they are only sampled
run_arm, extra = import_fbx("zombie-running.fbx")
stand_arm, extra2 = import_fbx("zombie-stand-up.fbx")
walk_arm, extra3 = import_fbx("zombie-walk.fbx")
attack_arm, extra4 = import_fbx("zombie-attack.fbx")
hit_arm, extra5 = import_fbx("zombie-hit.fbx")
hit2_arm, extra6 = import_fbx("zombie-hit-2.fbx")
fall_arm, extra7 = import_fbx(os.path.join(HERE, "..", "mixamo", "bloomrot-fall-flat.fbx"))
for o in extra + extra2 + extra3 + extra4 + extra5 + extra6 + extra7:
    bpy.data.objects.remove(o)
# the crawl's source: a second copy at FBX scale, like the others
crawl_arm, extra = import_fbx("zombie-crawl.fbx")
for o in extra:
    bpy.data.objects.remove(o)


def hips_height(src):
    return (src.matrix_world @ src.data.bones[HIPS].head_local).z


# the fall's source: his own Mixamo rig, at 1/100 size as above. Its rest pose has the hips near the floor and its
# clip lifts them to standing, so it is lifted to his rest hips' height (sample() scales the hips' travel by the two
# rest heights) and that lift is taken back out of the clip (FALL_LIFT), so the hips' real heights stay.
fall_arm.matrix_world = Matrix.Scale(RIG_SCALE, 4) @ fall_arm.matrix_world
bpy.context.view_layer.update()
FALL_LIFT = hips_height(arm) - hips_height(fall_arm)
fall_arm.matrix_world = Matrix.Translation((0, 0, FALL_LIFT)) @ fall_arm.matrix_world
bpy.context.view_layer.update()

print("HIPS height: Bloomrot %.3f m, old zombie %.3f m -> clips' travel x %.3f" % (
    hips_height(arm), hips_height(crawl_arm), hips_height(arm) / hips_height(crawl_arm)))


def sample(src, f):
    """Per bone (location in metres, rotation) of the source rig at frame f, moved onto
    the target rig, plus the hips' place in the target's armature space. Each target bone
    takes its source bone's world turn; a bone the source lacks keeps its rest pose."""
    sc.frame_set(int(math.floor(f)), subframe=f - math.floor(f))
    scale = hips_height(arm) / hips_height(src)
    src_rot = src.matrix_world.to_quaternion()
    pose, world = {}, {}
    for n in bones:
        b = arm.data.bones[n]
        parent = b.parent
        # the turn this bone has with its basis left at rest, under its posed parent
        up = rest_rot[n] if parent is None else world[parent.name] @ rest_rot[parent.name].inverted() @ rest_rot[n]
        sb = src.pose.bones.get(n)
        if sb is None:
            want = up
        else:
            want = src_rot @ sb.matrix.to_quaternion()
        rot = up.inverted() @ want
        world[n] = want
        loc = Vector()
        if n == HIPS:
            head = src.matrix_world @ sb.head
            head = Vector((head.x * scale, head.y * scale, head.z * scale))
            loc = rest_rot[n].inverted() @ (head - b.head_local)
        pose[n] = (loc, rot)
    hl, hr = pose[HIPS]
    hips = (hips_rest @ Matrix.LocRotScale(hl, hr, None)).translation
    return pose, hips


def pose_gap(a, b):
    """How different two poses are: the sum of the bones' turn differences (radians)."""
    return sum(a[n][1].rotation_difference(b[n][1]).angle for n in bones)


def write(name, frames, hips_shift, root=None):
    """A new action `name` on the target rig from the (pose, hips) list `frames`.
    hips_shift(i, hips) gives the armature-space shift for the hips on key i;
    root(i) gives the rig object's location on key i (root motion), or None."""
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = act
    for pb in arm.pose.bones:
        pb.rotation_mode = 'QUATERNION'
    for i, (pose, hips) in enumerate(frames):
        f = i + 1
        for n in bones:
            loc, rot = pose[n]
            pb = arm.pose.bones[n]
            if n == HIPS:
                m = hips_rest @ Matrix.LocRotScale(loc, rot, None)
                m.translation += hips_shift(i, hips)
                loc = (hips_rest.inverted() @ m).translation
            pb.location = loc
            pb.rotation_quaternion = rot
            pb.keyframe_insert("location", frame=f)
            pb.keyframe_insert("rotation_quaternion", frame=f)
        if root is not None:
            arm.location = root(i)
            arm.keyframe_insert("location", frame=f)
    arm.location = (0, 0, 0)
    for sl in act.slots:
        sl.name_display = "zombie_rig"
    arm.animation_data.action = None
    return act


def mean_rot(qs):
    """The average of a list of rotations (all turned to the first one's side)."""
    total = Quaternion((0.0, 0.0, 0.0, 0.0))
    for q in qs:
        total += q if q.dot(qs[0]) >= 0.0 else -q
    return total.normalized()


def rig_rot(pose, n):
    """The rotation of bone n in the rig's space, for this pose."""
    b = arm.data.bones[n]
    rest = b.matrix_local.to_quaternion()
    if b.parent is None:
        return rest @ pose[n][1]
    return rig_rot(pose, b.parent.name) @ b.parent.matrix_local.to_quaternion().inverted() @ rest @ pose[n][1]


def reach(frames, walk):
    """The walk's reaching arms on `frames` (the run), with a little of their swing."""
    for side in ('Left', 'Right'):
        upper = 'mixamorig:%sArm' % side
        rest = [n for n in bones if n.startswith('mixamorig:' + side) and
                any(k in n for k in ('Shoulder', 'ForeArm', 'Hand'))]
        out = math.radians(REACH_SPREAD) * (1 if side == 'Left' else -1)  # his left is +X
        up_target = Quaternion(Vector((0, 0, 1)), out) @ mean_rot([rig_rot(p, upper) for p, _ in walk])
        local = {n: mean_rot([p[n][1] for p, _ in walk]) for n in rest}
        run_mean = mean_rot([p[upper][1] for p, _ in frames])
        swing = []
        for pose, _ in frames:
            for n in rest:
                pose[n] = (pose[n][0], local[n])
            # the upper arm: the walk's reach in the rig's space, under this frame's chest
            b = arm.data.bones[upper]
            parent = rig_rot(pose, b.parent.name) @ b.parent.matrix_local.to_quaternion().inverted() @ b.matrix_local.to_quaternion()
            held = parent.inverted() @ up_target
            bob = Quaternion().slerp(run_mean.inverted() @ pose[upper][1], REACH_BOUNCE)
            pose[upper] = (pose[upper][0], held @ bob)
            swing.append(math.degrees(bob.angle))
        print("REACH %s: upper arm bob up to %.1f deg (run swing kept %.0f%%)" % (side, max(swing), REACH_BOUNCE * 100))


def bigger(frames, names, k):
    """Makes the motion of bones `names` k times bigger: each turns k times as far from
    its pose on the clip's first frame."""
    first = {n: frames[0][0][n][1] for n in names}
    for pose, _ in frames:
        for n in names:
            d = first[n].inverted() @ pose[n][1]
            if d.w < 0.0:
                d.negate()
            axis, angle = d.to_axis_angle()
            pose[n] = (pose[n][0], first[n] @ Quaternion(axis, angle * k))


def loop_clip(name, src, adjust=None):
    act = src.animation_data.action
    f0, f1 = (int(f) for f in act.frame_range)
    frames = [sample(src, f) for f in range(f0, f1 + 1)]
    if adjust is not None:
        adjust(frames)
    travel = frames[-1][1] - frames[0][1]
    travel.z = 0.0
    secs = (f1 - f0) / fps
    print("STRIDE %s %.4f m per loop (%.3f s at %d fps) -> speed %.4f m/s; forward is -Y: %.4f, side drift %.4f"
          % (name, travel.length, secs, fps, travel.length / secs, -travel.y, travel.x))
    n = len(frames) - 1
    write(name, frames, lambda i, h: -travel * (i / n))
    return frames


crawl = loop_clip("crawl", crawl_arm)
wf0, wf1 = (int(f) for f in walk_arm.animation_data.action.frame_range)
walk = [sample(walk_arm, f) for f in range(wf0, wf1)]
run = loop_clip("run", run_arm, lambda frames: reach(frames, walk))
arm.animation_data.action = bpy.data.actions["run"]
gaps = []
for f in range(1, len(run) + 1):
    sc.frame_set(f)
    gaps.append((arm.pose.bones['mixamorig:LeftHand'].head - arm.pose.bones['mixamorig:RightHand'].head).length)
arm.animation_data.action = None
print("REACH hands apart %.2f to %.2f m (spread %.0f deg per arm)" % (min(gaps), max(gaps), REACH_SPREAD))

# ---- the stand-up: from the crawl's pose at CRAWL_TIME to the run's first pose
act = stand_arm.animation_data.action
f0, f1 = (int(f) for f in act.frame_range)
stand = [sample(stand_arm, f) for f in range(f0, f1 + 1)]
at = crawl[round(CRAWL_TIME * fps) % (len(crawl) - 1)][0]
s = min(range(0, len(stand) // 2), key=lambda i: pose_gap(stand[i][0], at))
e = min(range(len(stand) // 2, len(stand)), key=lambda i: pose_gap(stand[i][0], run[0][0]))
stand = stand[s:e + 1]
start = stand[0][1].copy(); start.z = 0.0
print("STAND source frames %d..%d (%.3f s); gap to the crawl %.2f rad, to the run %.2f rad"
      % (f0 + s, f0 + e, (e - s) / fps, pose_gap(stand[0][0], at), pose_gap(stand[-1][0], run[0][0])))
end = stand[-1][1] - start
print("STAND root travel x %.3f  y %.3f m (forward is -Y)" % (end.x, end.y))


def flat(h):
    return Vector((h.x, h.y, 0.0))


# the hips stay over the rig's origin (as in the loops); the rig carries the travel
write("stand_up", stand, lambda i, h: -flat(h), root=lambda i: flat(stand[i][1]) - start)

# ---- the attack (it starts and ends in the same pose, in place)
af0, af1 = (int(f) for f in attack_arm.animation_data.action.frame_range)
src_frames = []  # the source frame for each output key: the swing plays SWIPE_SPEED faster
f = float(af0)
while f < af1:
    src_frames.append(f)
    f += SWIPE_SPEED if SWIPE_FROM <= f < SWIPE_TO else 1.0
src_frames.append(float(af1))
attack = [sample(attack_arm, f) for f in src_frames]
bigger(attack, ['mixamorig:RightArm', 'mixamorig:RightForeArm'], RIGHT_ARM_BIG)


def smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3.0 - 2.0 * x)


def over_the_top(a, b, s):
    """A direction s of the way from `a` to `b` (0..1), swinging in the forward-up plane over the top (back, up,
    forward, down: an overhand blow), not straight across (the raised forearm and the struck one point nearly apart)."""
    ang = lambda d: math.atan2(d.z, -d.y)   # 0: forward, 90 deg: up, 180 deg: back
    t = ang(a) + (ang(b) - ang(a)) * s
    r_ = (1.0 - s) * Vector((0.0, a.y, a.z)).length + s * Vector((0.0, b.y, b.z)).length
    return Vector((a.x + (b.x - a.x) * s, -math.cos(t) * r_, math.sin(t) * r_)).normalized()


def overhand(frames):
    """The right arm aimed through the overhand blow (OVER_*, HIT_*): per key, a target for the upper arm and the
    forearm and how much of it to take; each bone turns from the clip's own pose toward it (its parents as posed)."""
    peak = next(i for i, f in enumerate(src_frames) if f >= SWIPE_FROM)
    hit, down = round(SWIPE_AT * fps), round(SWIPE_END * fps)
    back, start = down + round(OVER_BACK * fps), round(OVER_FROM * fps)
    over_u, over_f = Vector(OVER_UPPER).normalized(), Vector(OVER_FORE).normalized()
    hit_u, hit_f = Vector(HIT_UPPER).normalized(), Vector(HIT_FORE).normalized()
    chain = ['mixamorig:RightArm', 'mixamorig:RightForeArm']
    for i, (pose, hips) in enumerate(frames):
        if i < peak:
            w, tu, tf = smooth((i - start) / max(1, peak - start)), over_u, over_f
        elif i < hit:
            s = ((i - peak) / max(1, hit - peak)) ** 2   # (speeding up as it comes down)
            w, tu, tf = 1.0, over_the_top(over_u, hit_u, s), over_the_top(over_f, hit_f, s)
        elif i < down:
            w, tu, tf = 1.0, hit_u, hit_f
        else:
            w, tu, tf = 1.0 - smooth((i - down) / max(1, back - down)), hit_u, hit_f
        if w <= 0.0:
            continue
        world = {}
        for n in bones:
            b = arm.data.bones[n]
            up = rest_rot[n] if b.parent is None else world[b.parent.name] @ rest_rot[b.parent.name].inverted() @ rest_rot[n]
            loc, rot = pose[n]
            want = up @ rot
            if n in chain:
                aim = (tu, tf)[chain.index(n)]
                turn = (want @ Vector((0.0, 1.0, 0.0))).rotation_difference(aim)
                want = Quaternion().slerp(turn, w) @ want
                pose[n] = (loc, up.inverted() @ want)
            world[n] = want


overhand(attack)
write("attack", attack, lambda i, h: Vector())
arm.animation_data.action = bpy.data.actions["attack"]
hands, reach_fwd = [], 0.0
for k in range(1, len(attack) + 1):
    sc.frame_set(k)
    hands.append(arm.pose.bones['mixamorig:RightHand'].head.copy())
    reach_fwd = max(reach_fwd, -hands[-1].y)
arm.animation_data.action = None
hit = max(range(1, len(hands)), key=lambda k: (hands[k] - hands[k - 1]).length)
print("ATTACK %.3f s (source %.3f s); hit at %.3f s (hand %.1f m/s); right hand reaches %.2f m forward; hips move up to %.3f m" % (
    (len(attack) - 1) / fps, (af1 - af0) / fps, hit / fps, (hands[hit] - hands[hit - 1]).length * fps, reach_fwd,
    max((flat(h) - flat(attack[0][1])).length for _, h in attack)))

# ---- the hit reactions: from the moment they move, bigger
def hit_clip(name, src, pin_hips, big=HIT_BIG):
    f0, f1 = (int(f) for f in src.animation_data.action.frame_range)
    frames = [sample(src, f) for f in range(f0, f1 + 1)]
    moves = next(i for i in range(1, len(frames)) if pose_gap(frames[i][0], frames[i - 1][0]) > HIT_SNAP)
    frames = frames[max(0, moves - HIT_LEAD):]
    bigger(frames, ['mixamorig:' + n for n in HIT_BIG_BONES], big)
    first = flat(frames[0][1])
    if pin_hips:
        write(name, frames, lambda i, h: first - flat(h))
    else:
        write(name, frames, lambda i, h: Vector())
    travel = flat(frames[-1][1]) - first
    fastest = max(range(1, min(len(frames), int(0.6 * fps))), key=lambda i: pose_gap(frames[i][0], frames[i - 1][0]))
    print("IMPACT %s at %.3f s (frame %d of the clip)" % (name, fastest / fps, fastest + 1))
    print("HIT %s source frames %d..%d: %.3f s (the source's first %.3f s cut); travel x %.3f y %.3f m%s" % (
        name, f0 + max(0, moves - HIT_LEAD), f1, (len(frames) - 1) / fps, (moves - HIT_LEAD) / fps,
        travel.x, travel.y, " (taken out)" if pin_hips else " (left in the hips)"))


hit_clip("hit", hit_arm, False)
hit_clip("hit_light", hit_arm, False, HIT_LIGHT)
hit_clip("hit_2", hit2_arm, True)

# `fall` ("Fall Flat", Mixamo, on the Bloomrot himself; the user's ask, 2026-10-09: "blend that into his fall animation
# after he swings"): only its fall, FALL_FROM..FALL_TO s (before it, he stumbles 2 m forward; after it, he lies and
# twitches). The game plays it over its own fall time (zombie.gd FALL_TIME: the timing stays, the clip fits it, the
# user's call) and slides him on itself, so its forward travel is taken out (the hips stay over the rig: the source has
# stumbled 2 m by then). It prints FALL.
fa0, fa1 = (int(f) for f in fall_arm.animation_data.action.frame_range)
fall = [sample(fall_arm, f) for f in range(fa0 + round(FALL_FROM * fps), fa0 + round(FALL_TO * fps) + 1)]
write("fall", fall, lambda i, h: -flat(h) - Vector((0.0, 0.0, FALL_LIFT)))   # (over his feet, as the attack starts)
print("FALL source %.2f..%.2f s: %d frames (%.3f s at %d fps); its end pose to the stand-up's first: %.2f (summed turns);"
      " hips %.2f -> %.2f m up (the source rig's, lifted %.2f: %.2f -> %.2f)" % (
    FALL_FROM, FALL_TO, len(fall), (len(fall) - 1) / fps, fps, pose_gap(fall[-1][0], stand[0][0]), fall[0][1].z - FALL_LIFT,
    fall[-1][1].z - FALL_LIFT, FALL_LIFT, *[(sc.frame_set(f), (fall_arm.matrix_world @ fall_arm.pose.bones[HIPS].head).z)[1]
                     for f in (fa0 + round(FALL_FROM * fps), fa0 + round(FALL_TO * fps))]))

for o in (run_arm, stand_arm, crawl_arm, walk_arm, attack_arm, hit_arm, hit2_arm, fall_arm):
    bpy.data.objects.remove(o)
for a in list(bpy.data.actions):
    if a.name not in ("crawl", "run", "stand_up", "attack", "hit", "hit_light", "hit_2", "fall"):
        bpy.data.actions.remove(a)
arm.animation_data.action = bpy.data.actions["crawl"]
sc.frame_start, sc.frame_end = 1, len(crawl)

# ---- Meshy's own 4K colour and normal maps
mat = bpy.data.materials.new("bloomrot")
mat.use_nodes = True
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
col = bpy.data.images.load(MESHY + ".png"); col.name = "bloomrot_color"
tc = nt.nodes.new('ShaderNodeTexImage'); tc.image = col
nt.links.new(tc.outputs['Color'], bsdf.inputs['Base Color'])
nrm = bpy.data.images.load(MESHY + "_normal.png"); nrm.name = "bloomrot_normal"
nrm.colorspace_settings.name = 'Non-Color'
tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = nrm
nm = nt.nodes.new('ShaderNodeNormalMap')
nt.links.new(tn.outputs['Color'], nm.inputs['Color'])
nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
bsdf.inputs['Metallic'].default_value = 0.0
bsdf.inputs['Roughness'].default_value = 0.9
mesh.data.materials.clear()
mesh.data.materials.append(mat)

# ---- his body cut into PARTS along his bones, for his death (the user's ask, 2026-10-09: "Can we make the pieces from
# his model?"; big chunks, about 10): each face goes to the part whose bones pull its corners most. Every part stays
# skinned to the whole rig, so alive he looks the same; the game (BoneBurst.from_body) throws them apart, each frozen in
# the pose he died in. The shading's normals are kept as they were before the cut (so no seams show where parts meet).
# It prints PARTS.
PARTS = {
    "head": ("Neck", "Head", "HeadTop_End"),
    "chest": ("Spine1", "Spine2", "LeftShoulder", "RightShoulder"),
    "hips": ("Hips", "Spine"),
    "left_upper_arm": ("LeftArm",),
    "left_forearm": ("LeftForeArm", "LeftHand"),
    "right_upper_arm": ("RightArm",),
    "right_forearm": ("RightForeArm", "RightHand"),
    "left_thigh": ("LeftUpLeg",),
    "left_shin": ("LeftLeg", "LeftFoot", "LeftToeBase", "LeftToe_End"),
    "right_thigh": ("RightUpLeg",),
    "right_shin": ("RightLeg", "RightFoot", "RightToeBase", "RightToe_End"),
}
def part_of(group_name):
    bone = group_name.replace("mixamorig:", "")
    for part, bones in PARTS.items():
        if bone in bones or any(bone.startswith(b) for b in bones if b.endswith("Hand")):   # (the fingers: the hand's)
            return part
    return "hips"
me = mesh.data
me.normals_split_custom_set([tuple(n.vector) for n in me.corner_normals])
group_part = {g.index: part_of(g.name) for g in mesh.vertex_groups}
names = list(PARTS)
vert_pull = np.zeros((len(me.vertices), len(names)))
for v in me.vertices:
    for g in v.groups:
        vert_pull[v.index, names.index(group_part[g.group])] += g.weight
face_part = [int(np.argmax(vert_pull[list(p.vertices)].sum(0))) for p in me.polygons]
parts = []
for k, part in enumerate(names):
    o = mesh.copy()
    o.data = me.copy()
    o.name = o.data.name = "bloomrot_part_" + part
    sc.collection.objects.link(o)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if face_part[f.index] != k], context='FACES')
    bm.to_mesh(o.data)
    bm.free()
    parts.append((part, len(o.data.polygons)))
bpy.data.objects.remove(mesh)
print("PARTS " + ", ".join("%s %d faces" % p for p in parts))

for img in bpy.data.images:
    if img.packed_file is None and img.has_data:
        img.pack()

bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                          export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                          export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("SAVED", OUT)
