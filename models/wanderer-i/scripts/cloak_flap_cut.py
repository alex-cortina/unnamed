# NOT USED (a preview only, 2026-10-17; the user: "just revert it"). Kept so it is not tried again.
# The cloak's inner flap beside each hip cut off (a preview, then the user's call, 2026-10-17: with the casting arm
# raised that strip stayed "glued to the center of his body"; re-weighting it tore it, three ways, measured). The
# flap: cloak-coloured cloth beside the hip that stays put with the arms raised (as cloak_flap.py finds it); its faces
# go. Pictures: arms up, the hold, and standing, before and after. The one-piece model.
#   blender -b wanderer-i.blend --python scripts/cloak_flap_cut.py -- PICS_DIR [OUT.blend]
import bpy, bmesh, sys, os, math, numpy as np
from mathutils import Matrix, Quaternion

args = sys.argv[sys.argv.index("--") + 1:]
PICS = args[0]
OUT = args[1] if len(args) > 1 else ""
os.makedirs(PICS, exist_ok=True)
P = "mixamorig:"
STUCK = 0.04
BOX = ((0.13, 0.30), (-0.2, 0.12), (0.95, 1.28))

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
flap = np.zeros(len(me.vertices), bool)
for sgn in (1, -1):
    box = ((sgn * posed[:, 0] > BOX[0][0]) & (sgn * posed[:, 0] < BOX[0][1]) & (posed[:, 1] > BOX[1][0])
           & (posed[:, 1] < BOX[1][1]) & (posed[:, 2] > BOX[2][0]) & (posed[:, 2] < BOX[2][1]))
    flap |= cloak & box & (moved < STUCK)
bm = bmesh.new()
bm.from_mesh(me)
bm.faces.ensure_lookup_table()
gone = [f for f in bm.faces if sum(1 for v in f.verts if flap[v.index]) >= 2]  # (a face mostly in the flap goes too)
n_flap = len(gone)
bmesh.ops.delete(bm, geom=gone, context='FACES')
# ... and the specks the cut leaves: loose pieces of under SPECK faces beside the hips, where the flap was
SPECK = 40
bm.faces.ensure_lookup_table()
seen = set()
specks = []
for f in bm.faces:
    if f.index in seen:
        continue
    stack = [f]
    seen.add(f.index)
    piece = []
    while stack:
        g = stack.pop()
        piece.append(g)
        for e in g.edges:
            for h in e.link_faces:
                if h.index not in seen:
                    seen.add(h.index)
                    stack.append(h)
    if len(piece) < SPECK:
        c = sum((mw @ v.co for g in piece for v in g.verts), bpy.data.objects["wanderer"].location * 0) / sum(len(g.verts) for g in piece)
        if BOX[0][0] < abs(c.x) < BOX[0][1] + 0.04 and BOX[1][0] < c.y < BOX[1][1] and BOX[2][0] - 0.05 < c.z < BOX[2][1] + 0.05:
            specks.extend(piece)
bmesh.ops.delete(bm, geom=specks, context='FACES')
print("CUT %d flap points; %d faces cut, then %d speck faces (of %d)" % (flap.sum(), n_flap, len(specks), len(me.polygons)))
bm.to_mesh(me)
bm.free()
me.update()
render_all("after")
clear()
for o in (cam, sun):
    bpy.data.objects.remove(o)
if OUT:
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)
