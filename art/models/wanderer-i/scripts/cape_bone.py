# A helper bone for the back of the cloak: "CapeSwing". The game turns it so the cloak swings back and stays behind
# his rear leg (WandererRig.swing_cape).
# Why: when he runs, his feet go through the cloak (the user's report, 2026-10-03). Measured: the back of the cloak
# rides the hips (0.7 and more below the waist) and hangs straight down; the back foot kicks up behind him, through
# it. No physics (the user's call): the bone is turned by a rule from the pose.
# How: the bone hangs from HINGE (the middle of the back, at Spine1's height), a child of the hips, so at no swing the
# cloak moves as it did. Each cloak point (the cloak's paint, see cloak_free.py) gives a share of its weights to the
# bone: nothing above the hinge, all of it RAMP_Z lower (a soft bend, not a crease), and only the back of the cloak
# (from nothing at SIDE_Y, his sides, to all at BACK_Y). Points that the swinging cloak shares with the body are
# split first. No vertex moves.
#   blender -b wanderer-i.blend --python cape_bone.py -- OUT.blend
import bpy, sys, numpy as np
from mathutils import Vector
OUT = sys.argv[sys.argv.index("--") + 1]
NAME = "CapeSwing"
HINGE = Vector((0.0, 0.03, 1.15))   # metres, world: on the cloak's back at Spine1's height
LENGTH = 0.4
RAMP_Z = 0.35
PIECE = 400
TOUCH = 0.004
SIDE_Y, BACK_Y = -0.15, -0.02
m = bpy.data.objects["wanderer"]; me = m.data; rig = bpy.data.objects["wanderer_rig"]
MW = np.array(m.matrix_world)
if NAME in rig.data.bones: raise SystemExit("the bone is there already")
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='EDIT')
inv = rig.matrix_world.inverted()
eb = rig.data.edit_bones.new(NAME)
eb.head = inv @ HINGE; eb.tail = inv @ (HINGE - Vector((0, 0, LENGTH))); eb.roll = 0.0
eb.parent = rig.data.edit_bones["mixamorig:Hips"]; eb.use_connect = False; eb.use_deform = True
bpy.ops.object.mode_set(mode='OBJECT')
nv = len(me.vertices); rest = np.empty(nv * 3); me.vertices.foreach_get("co", rest); co = rest.reshape(-1, 3) @ MW[:3, :3].T + MW[:3, 3]
img = bpy.data.images["texture_0.001"]; TW, TH = img.size
px = np.empty(TW * TH * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(TH, TW, 4)
nf = len(me.polygons); pv = np.empty(nf * 3, np.int32); me.polygons.foreach_get("vertices", pv); pv = pv.reshape(-1, 3)
uv = np.empty(nf * 6); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 3, 2)
B = np.array([[1 / 3, 1 / 3, 1 / 3], [0.6, 0.2, 0.2], [0.2, 0.6, 0.2], [0.2, 0.2, 0.6]])
q = np.einsum("sk,tkc->tsc", B, uv * [TW, TH])
c = px[np.clip(q[..., 1].astype(int), 0, TH - 1), np.clip(q[..., 0].astype(int), 0, TW - 1), :3]
fcloak = ((c[..., 1] > 0.15) & (c[..., 2] < c[..., 1] * 0.86) & (c[..., 0] < c[..., 1] * 1.3)).mean(1) >= 0.5
# (a lone face among faces of the other kind takes their kind, as in cloak_free.py)
from collections import defaultdict
e2f = defaultdict(list)
for f in range(nf):
    v = pv[f]
    for a, b in ((v[0], v[1]), (v[1], v[2]), (v[2], v[0])): e2f[(min(a, b), max(a, b))].append(f)
nb = [[] for _ in range(nf)]
for fs in e2f.values():
    if len(fs) == 2: nb[fs[0]].append(fs[1]); nb[fs[1]].append(fs[0])
for _ in range(3):
    new = fcloak.copy()
    for f in range(nf):
        if len(nb[f]) >= 2 and all(fcloak[g] != fcloak[f] for g in nb[f]): new[f] = not fcloak[f]
    fcloak = new
def smooth(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def zone(c): return smooth(HINGE.z - c[:, 2], 0.0, RAMP_Z) * smooth(c[:, 1], SIDE_Y, BACK_Y)
# Which cloak pieces swing (a piece: cloak-painted faces joined to each other through shared points): the big ones
# (PIECE points or more), and the small ones that touch a big one (within TOUCH: the cloak's own rim is many loose
# slivers). The other small pieces stay: the skirt's hem has the same yellow rim as the cloak, and taken for cloak it
# tore off into long shards.
par = np.arange(nv)
def find(a):
    while par[a] != a: par[a] = par[par[a]]; a = par[a]
    return a
for f in np.nonzero(fcloak)[0]:
    a, b, c3 = (find(int(x)) for x in pv[f])
    par[b] = a; par[find(c3)] = a
root = np.array([find(i) for i in range(nv)]); ids, cnt = np.unique(root, return_counts=True); size = dict(zip(ids.tolist(), cnt.tolist()))
from mathutils.kdtree import KDTree
isbig = np.array([size[int(r)] >= PIECE for r in root]) & np.isin(np.arange(nv), np.unique(pv[fcloak]))
bi = np.nonzero(isbig)[0]; kd = KDTree(len(bi))
for k, i in enumerate(bi): kd.insert(Vector(co[i]), k)
kd.balance()
near = {}                                      # small piece (its root) -> its nearest distance to a big piece
for i in np.unique(pv[fcloak]):
    r = int(root[i])
    if size[r] < PIECE: near[r] = min(near.get(r, 1e9), kd.find(Vector(co[i]))[2])
keep = np.array([size[int(root[f[0]])] >= PIECE or near.get(int(root[f[0]]), 1e9) < TOUCH for f in pv])
zf = zone(co)[pv].max(1) > 0.01
pieces = {int(root[f[0]]) for f in pv[fcloak & zf]}
print("CLOAK pieces where it swings: %d; %d have %d points or more; %d small ones touch a big one (the cloak's own rim) and swing; %d small ones do not (the skirt's rim) and stay" % (
    len(pieces), sum(size[r] >= PIECE for r in pieces), PIECE, sum(size[r] < PIECE and near[r] < TOUCH for r in pieces), sum(size[r] < PIECE and near[r] >= TOUCH for r in pieces)))
fcloak &= keep
# Meshy's shell joins the cloak to the skirt and the legs in places (they share points). Where the cloak swings, such
# a point is split in two: the cloak takes a copy, the body keeps its own (else the faces between stretch into spikes).
import bmesh
stored = np.empty(nf * 9, np.float32); me.corner_normals.foreach_get("vector", stored); stored = stored.reshape(-1, 3)
vc = np.zeros(nv, bool); vc[pv[fcloak].ravel()] = True; vo = np.zeros(nv, bool); vo[pv[~fcloak].ravel()] = True
shared = np.nonzero(vc & vo & (zone(co) > 0.01))[0]
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table(); targetmap = {}
for v in [bm.verts[int(i)] for i in shared]:
    copies = [bmesh.utils.face_vert_separate(f, v) for f in list(v.link_faces) if fcloak[f.index]]
    copies = [c for c in copies if c is not None and c != v]
    for c in copies[1:]: targetmap[c] = copies[0]
bmesh.ops.weld_verts(bm, targetmap=targetmap); bm.to_mesh(me); bm.free(); me.update()
assert len(me.polygons) == nf
me.normals_split_custom_set([tuple(n) for n in stored]); me.update()
print("SPLIT %d points that the swinging cloak shared with the body; %d vertices now (was %d)" % (len(shared), len(me.vertices), nv))
nv = len(me.vertices); rest = np.empty(nv * 3); me.vertices.foreach_get("co", rest); co = rest.reshape(-1, 3) @ MW[:3, :3].T + MW[:3, 3]
me.polygons.foreach_get("vertices", pv.ravel())
vc = np.zeros(nv, bool); vc[pv[fcloak].ravel()] = True; vo = np.zeros(nv, bool); vo[pv[~fcloak].ravel()] = True
cloak = vc & ~vo
share = cloak * zone(co)
g = m.vertex_groups.new(name=NAME); groups = list(m.vertex_groups); n = 0
for i in np.nonzero(share > 0.01)[0]:
    v = me.vertices[int(i)]; s = float(share[i]); w = {gr.group: gr.weight for gr in v.groups}; tot = sum(w.values()) or 1.0
    w = {k: x / tot * (1 - s) for k, x in w.items()}; w[g.index] = s
    keep = sorted(w, key=lambda k: -w[k])[:4]; tot = sum(w[k] for k in keep)
    for k in list(w):
        if k in keep and w[k] / tot > 1e-4: groups[k].add([int(i)], w[k] / tot, 'REPLACE')
        elif k != g.index or k not in keep: groups[k].remove([int(i)])
    n += 1
me.update()
print("BONE %s added under the hips, at (%.2f %.2f %.2f); %d cloak points ride it (%d fully); the armature has %d bones" % (NAME, *HINGE, n, int((share > 0.99).sum()), len(rig.data.bones)))
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
