# The cloak that lies on his upper arms follows them (the user's call, 2026-10-16: "we need to do the real fix on the
# cloak": it "clips through when he moves his arms, like when he runs and casts spells"). Measured: the cloak lies on
# each upper arm from shoulder to elbow, 0 to 6 cm from the bone, and none of it followed the arm (76% the chains, the
# rest the chest and neck), so a moving arm came out through it. Now each cloak point near an upper arm (by its distance
# from the arm's middle line, fitted to his skin) takes FOLLOW of its weight from the arm, fading out from NEAR to FAR
# past the skin, and from the elbow on; near the shoulder's top it takes the half-turn pad (ShoulderPad) instead.
# The rest keeps the chains', scaled down. The game's shader push (LIMB_PUSH) stays as the safety net.
# The left arm takes the right arm's line, mirrored across his middle: fitted on its own, the left line ran 10 cm too
# far forward (the left skin's points on the arm bone reach further forward) and took 1440 points from the cloak's front
# (288 on the right), gluing a strip of it to the arm (the user: "attached to his body ... make it look like the other
# side"; the right side "is actually so good").
#   blender -b wanderer-i-cloak.blend --python cloak_arm_follow.py -- PICS_DIR [OUT.blend]
import bpy, sys, os, math
import numpy as np
from mathutils import Vector, Matrix, Quaternion

args = sys.argv[sys.argv.index("--") + 1:]
PICS = args[0]
OUT = args[1] if len(args) > 1 else ""
os.makedirs(PICS, exist_ok=True)
P = "mixamorig:"
FOLLOW = 0.8          # of a point's weight the arm takes, right on the arm
NEAR, FAR = 0.025, 0.08   # m past the skin: full follow within NEAR, none from FAR
PAD_SHARE = 0.6       # near the shoulder's top: of the follow, the pad's (the rest the arm's)
T_PAD = 0.3           # along the arm (0 the joint, 1 the elbow): below this the pad takes over toward the joint

rig = bpy.data.objects["wanderer_rig"]
body = bpy.data.objects["wanderer"]
cl = bpy.data.objects["cloak"]
RW = rig.matrix_world


def world_co(ob):
    n = len(ob.data.vertices)
    co = np.empty(n * 3)
    ob.data.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    M = np.array(ob.matrix_world)
    return co @ M[:3, :3].T + M[:3, 3]


def group_weights(ob, name):
    g = ob.vertex_groups.get(name)
    w = np.zeros(len(ob.data.vertices))
    if g is None:
        return w
    gi = g.index
    for v in ob.data.vertices:
        for e in v.groups:
            if e.group == gi:
                w[v.index] = e.weight
    return w


body_co = world_co(body)
cl_co = world_co(cl)


def arm_line(side):
    """The upper arm's middle line, fitted to his skin: (start, end, skin radius)."""
    j = np.array(RW @ rig.data.bones[P + side + "Arm"].head_local)
    e = np.array(RW @ rig.data.bones[P + side + "ForeArm"].head_local)
    axis = (e - j) / np.linalg.norm(e - j)
    L = np.linalg.norm(e - j)
    w = group_weights(body, P + side + "Arm")
    pts = body_co[w > 0.5]
    t = (pts - j) @ axis
    keep = (t > 0.05 * L) & (t < 0.95 * L)
    pts, t = pts[keep], t[keep]
    lo = pts[t < 0.37 * L]; hi = pts[t > 0.63 * L]
    tl, th = t[t < 0.37 * L].mean(), t[t > 0.63 * L].mean()
    lo, hi = lo.mean(0), hi.mean(0)
    d = (hi - lo) / (th - tl)
    a = lo + d * (0.0 - tl)
    b = lo + d * (L - tl)
    ab = b - a
    tt = np.clip(((pts - a) @ ab) / (ab @ ab), 0, 1)
    r = np.median(np.linalg.norm(pts - (a + np.outer(tt, ab)), axis=1))
    return a, b, r


def ensure_group(name):
    return cl.vertex_groups.get(name) or cl.vertex_groups.new(name=name)


# ---- pictures: the same poses before and after (from the front, close on his chest and arms)
sc = bpy.context.scene
cam = bpy.data.objects.new("front", bpy.data.cameras.new("front"))
cam.data.type = 'ORTHO'
cam.data.ortho_scale = 1.2
sc.collection.objects.link(cam)
cam.location = (0.0, -3.0, 1.3)
cam.rotation_euler = (math.radians(90), 0, 0)
sc.camera = cam
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN'))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(-20), math.radians(-25))
sc.collection.objects.link(sun)
sc.render.resolution_x = sc.render.resolution_y = 480
if rig.animation_data is None:
    rig.animation_data_create()


def clear():
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix()


def swing_arms(fwd, out):
    """Both arms swung forward `fwd` degrees (the right back as much: a run's stride) and out `out` degrees."""
    clear()
    for side, sgn in (("Left", 1), ("Right", -1)):
        pb = rig.pose.bones[P + side + "Arm"]
        bpy.context.view_layer.update()
        q = Quaternion((1, 0, 0), math.radians(fwd * sgn)) @ Quaternion((0, 1, 0), math.radians(-out * sgn))
        m = pb.matrix.copy()
        loc = m.translation.copy()
        pb.matrix = Matrix.Translation(loc) @ q.to_matrix().to_4x4() @ Matrix.Translation(-loc) @ m
        bpy.context.view_layer.update()
        pad = rig.pose.bones.get(P + side + "ShoulderPad")
        if pad is not None:  # (the game turns it half as far as the arm: WandererRig.pads)
            pad.rotation_mode = 'QUATERNION'
            pad.rotation_quaternion = Quaternion().slerp(rig.pose.bones[P + side + "Arm"].rotation_quaternion, 0.5)
    bpy.context.view_layer.update()


def clip(name, frame):
    clear()
    rig.animation_data.action = bpy.data.actions[name]
    sc.frame_set(frame)


POSES = [("rest", clear), ("swing_fwd_40", lambda: swing_arms(40, 10)), ("arms_out_70", lambda: swing_arms(0, 70)),
         ("arms_up_150", lambda: swing_arms(0, 150)), ("cast", lambda: clip("cast_quick", 14)),
         ("slash", lambda: clip("slash_1", 22))]


def render_all(tag):
    for name, setup in POSES:
        setup()
        bpy.context.view_layer.update()
        sc.render.filepath = os.path.join(PICS, "%s_%s.png" % (name, tag))
        bpy.ops.render.render(write_still=True)


render_all("before")

# ---- the weights
clear()
bpy.context.view_layer.update()
sp_x = (RW @ rig.data.bones[P + "Spine2"].head_local).x
ra, rb, rr = arm_line("Right")
mirror = np.array([-1.0, 1.0, 1.0])
LINES = {"Right": (ra, rb, rr), "Left": ((ra - [sp_x, 0, 0]) * mirror + [sp_x, 0, 0], (rb - [sp_x, 0, 0]) * mirror + [sp_x, 0, 0], rr)}
for side in ("Left", "Right"):
    a, b, r = LINES[side]
    ab = b - a
    t = np.clip(((cl_co - a) @ ab) / (ab @ ab), -0.5, 1.5)
    tc = np.clip(t, 0, 1)
    d = np.linalg.norm(cl_co - (a + np.outer(tc, ab)), axis=1)
    past = d - r
    near = 1.0 - np.clip((past - NEAR) / (FAR - NEAR), 0, 1)
    near = near * near * (3 - 2 * near)
    along = 1.0 - np.clip((t - 1.0) / 0.25, 0, 1)       # (fading out past the elbow)
    along *= np.clip((t + 0.15) / 0.15, 0, 1)            # (and above the joint)
    follow = FOLLOW * near * along
    pad_part = np.where(t < T_PAD, PAD_SHARE * (1.0 - np.clip(t / T_PAD, 0, 1)), 0.0)
    arm_w = follow * (1.0 - pad_part)
    pad_w = follow * pad_part
    ga, gp = ensure_group(P + side + "Arm"), ensure_group(P + side + "ShoulderPad")
    changed = np.nonzero(follow > 0.01)[0]
    for vi in changed:
        v = cl.data.vertices[int(vi)]
        keep = 1.0 - follow[vi]
        for e in v.groups:
            e.weight *= keep
        ga.add([int(vi)], float(arm_w[vi]), 'ADD')
        gp.add([int(vi)], float(pad_w[vi]), 'ADD')
    print("FOLLOW %s: arm line %s to %s, skin radius %.1f cm; %d cloak points now follow it (%d of them over half)" % (
        side, np.round(a, 3), np.round(b, 3), r * 100, len(changed), int((follow > 0.4).sum())))

render_all("after")
for o in (cam, sun):
    bpy.data.objects.remove(o)
clear()
if OUT:
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)
