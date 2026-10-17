# NOT USED (tried 2026-10-17: with the arms raised the flap became spikes, long thin faces torn against the cloth
# round it, in Blender and in the game's hold and swipe frames; reverted. Kept so it is not tried again.)
# The cloak's inner flap beside his belt lifts with the cloth above it (the user, 2026-10-17: with the casting arm
# raised, "this one little piece" of cloak "is glued to the center of his body"; measured: a strip of 2676 cloak
# points beside his left hip (rest x 0.13-0.29, z 0.95-1.28) followed the hips 45% and the spine, so it hung still
# while the cloth above it rose with the arm). Each such point (both sides: cloak-coloured, beside the hip, moved
# under STUCK with the arms raised) takes the weights of its NEAR nearest cloak points that did rise, averaged by
# distance, so the flap goes where the cloth around it goes. The one-piece model.
#   blender -b wanderer-i.blend --python scripts/cloak_flap.py -- PICS_DIR [OUT.blend]
import bpy, sys, os, math, numpy as np
from mathutils import Vector, Matrix, Quaternion
from mathutils.kdtree import KDTree

args = sys.argv[sys.argv.index("--") + 1:]
PICS = args[0]
OUT = args[1] if len(args) > 1 else ""
os.makedirs(PICS, exist_ok=True)
P = "mixamorig:"
STUCK = 0.04   # m: moved less than this with the arms raised: stuck
NEAR = 12      # neighbours whose weights a stuck point takes
BOX = ((0.13, 0.30), (-0.2, 0.12), (0.95, 1.28))  # x out from the middle (mirrored), y, z: beside the hip, arms raised

ob = bpy.data.objects["wanderer"]
me = ob.data
mw = ob.matrix_world
rig = bpy.data.objects["wanderer_rig"]
sc = bpy.context.scene
img = None
for m in me.materials:
    for n in m.node_tree.nodes:
        if n.type == 'TEX_IMAGE' and n.image and n.image.colorspace_settings.name != 'Non-Color':
            img = n.image
W, H = img.size
px = np.empty(W * H * 4, np.float32)
img.pixels.foreach_get(px)
px = px.reshape(H, W, 4)
nl = len(me.loops)
uv = np.empty(nl * 2)
me.uv_layers[0].data.foreach_get("uv", uv)
uv = uv.reshape(-1, 2)
lv = np.empty(nl, np.int64)
me.loops.foreach_get("vertex_index", lv)
col = np.zeros((len(me.vertices), 3))
cnt = np.zeros(len(me.vertices))
ix = (np.mod(uv[:, 0], 1.0) * (W - 1)).astype(int)
iy = (np.mod(uv[:, 1], 1.0) * (H - 1)).astype(int)
np.add.at(col, lv, px[iy, ix, :3])
np.add.at(cnt, lv, 1)
col /= np.maximum(cnt, 1)[:, None]
gr = col[:, 1] / np.maximum(col[:, 0], 1e-4)
br = col[:, 2] / np.maximum(col[:, 0], 1e-4)
lum = col.mean(1)
cloak = (gr >= 0.92) | ((gr > 0.82) & (br < 0.74) & (lum > 0.33))
if rig.animation_data is None:
    rig.animation_data_create()


def clear():
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix()


def arms_up(deg, fwd=0):
    clear()
    for side, sgn in (("Left", 1), ("Right", -1)):
        pb = rig.pose.bones[P + side + "Arm"]
        bpy.context.view_layer.update()
        q = Quaternion((1, 0, 0), math.radians(fwd * sgn)) @ Quaternion((0, 1, 0), math.radians(-deg * sgn))
        m = pb.matrix.copy()
        loc = m.translation.copy()
        pb.matrix = Matrix.Translation(loc) @ q.to_matrix().to_4x4() @ Matrix.Translation(-loc) @ m
        bpy.context.view_layer.update()


cam = bpy.data.objects.new("front", bpy.data.cameras.new("front"))
cam.data.type = 'ORTHO'
cam.data.ortho_scale = 1.5
cam.location = (0.0, -3.0, 1.2)
cam.rotation_euler = (math.radians(90), 0, 0)
sc.collection.objects.link(cam)
sc.camera = cam
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN'))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(-20), math.radians(-25))
sc.collection.objects.link(sun)
sc.render.resolution_x = sc.render.resolution_y = 600


def render_all(tag):
    for name, deg, fwd in (("up", 140, 0), ("hold", 75, 35), ("rest", 0, 0)):
        if deg:
            arms_up(deg, fwd)
        else:
            clear()
        bpy.context.view_layer.update()
        sc.render.filepath = os.path.join(PICS, "%s_%s.png" % (name, tag))
        bpy.ops.render.render(write_still=True)


render_all("before")
arms_up(140)
dg = bpy.context.evaluated_depsgraph_get()
posed = np.array([mw @ v.co for v in ob.evaluated_get(dg).data.vertices])
rest = np.array([mw @ v.co for v in me.vertices])
moved = np.linalg.norm(posed - rest, axis=1)
clear()
bpy.context.view_layer.update()
W_OF = [{g.group: g.weight for g in v.groups} for v in me.vertices]
for side, sgn in (("Left", 1), ("Right", -1)):
    box = ((sgn * posed[:, 0] > BOX[0][0]) & (sgn * posed[:, 0] < BOX[0][1]) & (posed[:, 1] > BOX[1][0])
           & (posed[:, 1] < BOX[1][1]) & (posed[:, 2] > BOX[2][0]) & (posed[:, 2] < BOX[2][1]))
    stuck = np.nonzero(cloak & box & (moved < STUCK))[0]
    lifted = np.nonzero(cloak & (sgn * rest[:, 0] > 0.08) & (rest[:, 2] > 0.9) & (rest[:, 2] < 1.6) & (moved >= STUCK * 2))[0]
    kd = KDTree(len(lifted))
    for i, vi in enumerate(lifted):
        kd.insert(Vector(rest[vi]), i)
    kd.balance()
    for vi in stuck:
        acc = {}
        tot = 0.0
        for co, i, d in kd.find_n(Vector(rest[vi]), NEAR):
            wgt = 1.0 / (d + 0.01)
            for g, w in W_OF[lifted[i]].items():
                acc[g] = acc.get(g, 0.0) + w * wgt
            tot += wgt
        v = me.vertices[int(vi)]
        for g in list(v.groups):
            ob.vertex_groups[g.group].remove([int(vi)])
        for g, w in acc.items():
            if w / tot > 0.005:
                ob.vertex_groups[g].add([int(vi)], w / tot, 'REPLACE')
    print("FLAP %s: %d stuck cloak points beside the hip now follow their %d nearest lifted neighbours" % (side, len(stuck), NEAR))
render_all("after")
clear()
for o in (cam, sun):
    bpy.data.objects.remove(o)
if OUT:
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)
