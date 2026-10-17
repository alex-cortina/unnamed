# NOT USED (tried 2026-10-17; the user: "that's not what I meant": they meant one small flap by the belt, not the whole
# under-arm cloth; reverted. Kept so it is not tried again.)
# The cloak under each armpit lifts with the arm, like a poncho's (the user, 2026-10-17: with the casting arm raised, a
# strip of cloak "is glued or stuck to the middle part of his body"; measured on the one-piece model: that cloth
# followed the chest and hips, and the arm only 20-30% in its top band, so it hung still while the sleeve went up).
# Each cloak point in the band beside the torso, below the armpit and above the hip, gives part of its body share to
# the upper arm: TOP of it right under the armpit, none by BOTTOM, scaled by how near the arm's line it is (full
# within NEAR, none past FAR). Both sides. Pictures of both arms raised, before and after, from the front and from
# behind-left (the game camera's slant).
#   blender -b wanderer-i.blend --python scripts/cloak_curtain.py -- PICS_DIR [OUT.blend]
import bpy, sys, os, math, numpy as np
from mathutils import Vector, Matrix, Quaternion

args = sys.argv[sys.argv.index("--") + 1:]
PICS = args[0]
OUT = args[1] if len(args) > 1 else ""
os.makedirs(PICS, exist_ok=True)
P = "mixamorig:"
GREEN_GR = 0.92
TOP, BOTTOM = 1.42, 1.0   # m: the band's heights (the arm joints at 1.535; the belt about 1.05)
TOP_SHARE = 0.75          # of a point's weight the arm takes right under the armpit ...
NEAR, FAR = 0.06, 0.20    # ... within NEAR of the arm's line; fading to none by FAR
SIDE_MIN, SIDE_MAX = 0.10, 0.34  # m out from his middle: the band beside the torso

ob = bpy.data.objects["wanderer"]; me = ob.data; mw = ob.matrix_world
rig = bpy.data.objects["wanderer_rig"]; RW = rig.matrix_world
sc = bpy.context.scene
groups = {g.name: g for g in ob.vertex_groups}
co = np.array([mw @ v.co for v in me.vertices])
img = None
for m in me.materials:
    for n in m.node_tree.nodes:
        if n.type == 'TEX_IMAGE' and n.image and n.image.colorspace_settings.name != 'Non-Color':
            img = n.image
W, H = img.size
px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)
nl = len(me.loops)
uv = np.empty(nl * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
lv = np.empty(nl, np.int64); me.loops.foreach_get("vertex_index", lv)
col = np.zeros((len(me.vertices), 3)); cnt = np.zeros(len(me.vertices))
ix = (np.mod(uv[:, 0], 1.0) * (W - 1)).astype(int); iy = (np.mod(uv[:, 1], 1.0) * (H - 1)).astype(int)
np.add.at(col, lv, px[iy, ix, :3]); np.add.at(cnt, lv, 1); col /= np.maximum(cnt, 1)[:, None]
cloth = col[:, 1] / np.maximum(col[:, 0], 1e-4) >= GREEN_GR

# ---- pictures
cams = []
for name, pos, rot in (("front", (0.0, -3.0, 1.2), (90, 0, 0)), ("backleft", (2.2, 2.2, 3.0), (52, 0, 135))):
    c = bpy.data.objects.new(name, bpy.data.cameras.new(name))
    c.data.type = 'ORTHO'; c.data.ortho_scale = 1.5
    c.location = pos; c.rotation_euler = tuple(math.radians(a) for a in rot)
    sc.collection.objects.link(c); cams.append(c)
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN'))
sun.data.energy = 3.0; sun.rotation_euler = (math.radians(50), math.radians(-20), math.radians(-25))
sc.collection.objects.link(sun)
sc.render.resolution_x = sc.render.resolution_y = 480
if rig.animation_data is None:
    rig.animation_data_create()


def clear():
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix()


def raise_arms(fwd, out):
    clear()
    for side, sgn in (("Left", 1), ("Right", -1)):
        pb = rig.pose.bones[P + side + "Arm"]
        bpy.context.view_layer.update()
        q = Quaternion((1, 0, 0), math.radians(fwd * sgn)) @ Quaternion((0, 1, 0), math.radians(-out * sgn))
        m = pb.matrix.copy(); loc = m.translation.copy()
        pb.matrix = Matrix.Translation(loc) @ q.to_matrix().to_4x4() @ Matrix.Translation(-loc) @ m
        bpy.context.view_layer.update()


def render_all(tag):
    for pname, fwd, out in (("rest", 0, 0), ("hold", 35, 75), ("up", 0, 140)):
        raise_arms(fwd, out) if fwd or out else clear()
        bpy.context.view_layer.update()
        for c in cams:
            sc.camera = c
            sc.render.filepath = os.path.join(PICS, "%s_%s_%s.png" % (pname, c.name, tag))
            bpy.ops.render.render(write_still=True)


render_all("before")
clear(); bpy.context.view_layer.update()

# ---- the weights
for side, sgn in (("Left", 1), ("Right", -1)):
    j = np.array(RW @ rig.data.bones[P + side + "Arm"].head_local)
    e = np.array(RW @ rig.data.bones[P + side + "ForeArm"].head_local)
    ab = e - j
    t = np.clip(((co - j) @ ab) / (ab @ ab), 0, 1)
    d_arm = np.linalg.norm(co - (j + np.outer(t, ab)), axis=1)
    up = np.clip((co[:, 2] - BOTTOM) / (TOP - BOTTOM), 0, 1)
    near = 1.0 - np.clip((d_arm - NEAR) / (FAR - NEAR), 0, 1)
    sel = cloth & (sgn * co[:, 0] > SIDE_MIN) & (sgn * co[:, 0] < SIDE_MAX) & (co[:, 2] > BOTTOM) & (co[:, 2] < TOP) & (co[:, 1] > -0.25)
    share = TOP_SHARE * up * near
    arm = groups[P + side + "Arm"]
    body = {groups[P + n].index for n in ("Hips", "Spine", "Spine1", "Spine2", "Neck", "CapeSwing") if P + n in groups}
    n_pts = 0; moved = 0.0
    for vi in np.nonzero(sel & (share > 0.01))[0]:
        v = me.vertices[int(vi)]
        body_w = sum(g.weight for g in v.groups if g.group in body)
        if body_w < 1e-4:
            continue
        give = min(body_w, float(share[vi]))
        for g in v.groups:
            if g.group in body:
                g.weight -= give * g.weight / body_w
        arm.add([int(vi)], give, 'ADD')
        n_pts += 1; moved += give
    print("CURTAIN %s: %d cloak points under the armpit now lift with the arm (%.0f weight moved)" % (side, n_pts, moved))

render_all("after")
clear()
for o in cams + [sun]:
    bpy.data.objects.remove(o)
if OUT:
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)
