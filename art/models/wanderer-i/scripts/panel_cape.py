# The green side panel under the skirt on his left hip no longer rides the cloak's swing bone: its points' CapeSwing
# share goes to their other bones (in their own proportion). The shape is not changed.
# Why: the user, 2026-10-08: "When my guy is running there's this crazy bit of expanded cloth here". Measured in the
# game (running left, the game camera's angle): the sheet was there before today too; position colours put it on this
# panel (rest x +0.15..+0.22, z 0.64-0.75); its bottom rode CapeSwing (0.60 at z 0.65-0.70, 0.42 at 0.70-0.75) while
# its middle rode the left thigh (0.54-0.65), so when the run swung the cloak far back (swing_cape) the bottom went with
# it and the cloth between stretched (edges up to 12.8x in the clip).
# How: the panel is found from SEED (the nearest point on a piece of PIECE points or more), with the small pieces lying
# on it (within TOUCH, as skirt_flaps.py). Each of their points loses its CapeSwing share; the rest is scaled back to 1.
#   blender -b wanderer-i.blend --python panel_cape.py -- OUT.blend
import bpy, sys, numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree
OUT = sys.argv[sys.argv.index("--") + 1]
SEED = (0.15, 0.03, 0.80)   # mesh space, rest
PIECE = 300
TOUCH = 0.004
m = bpy.data.objects["wanderer"]; me = m.data
nv = len(me.vertices); co = np.empty(nv * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
ed = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get("vertices", ed); ed = ed.reshape(-1, 2)
par = np.arange(nv)
def fnd(x):
    while par[x] != x: par[x] = par[par[x]]; x = par[x]
    return x
for p_, q_ in ed.tolist():
    rp, rq = fnd(p_), fnd(q_)
    if rp != rq: par[rp] = rq
root = np.array([fnd(i) for i in range(nv)]); ids, cnt = np.unique(root, return_counts=True); size = dict(zip(ids.tolist(), cnt.tolist()))
big = np.array([size[int(r)] >= PIECE for r in root])
d = np.linalg.norm(co - np.array(SEED), axis=1); d[~big] = 1e9; P = int(root[int(d.argmin())])
pts = np.nonzero(root == P)[0]
kd = KDTree(len(pts))
for k, j in enumerate(pts): kd.insert(Vector(co[j]), k)
kd.balance(); patches = set()
c0 = co[pts].mean(0)
for j in np.nonzero(np.linalg.norm(co - c0, axis=1) < 0.3)[0]:
    if size[int(root[j])] < PIECE and kd.find(Vector(co[j]))[2] < TOUCH: patches.add(int(root[j]))
allp = np.concatenate([pts, np.nonzero(np.isin(root, list(patches)))[0]]) if patches else pts
cs = m.vertex_groups["CapeSwing"]; G = len(m.vertex_groups)
changed = 0; before = []
for i in allp.tolist():
    v = me.vertices[i]; w = {g.group: g.weight for g in v.groups}
    c = w.get(cs.index, 0.0)
    if c <= 1e-6: continue
    before.append(c / max(sum(w.values()), 1e-9))
    rest = {k: x for k, x in w.items() if k != cs.index}; tot = sum(rest.values())
    cs.remove([i])
    if tot <= 1e-6: continue
    for k, x in rest.items(): m.vertex_groups[k].add([i], x / tot, 'REPLACE')
    changed += 1
me.update()
print("PANEL piece %d (%d points) and %d patches on it (%d points): points with a CapeSwing share %d (it was %.2f on average, %.2f at most), now none" % (
    P, size[P], len(patches), len(allp) - len(pts), changed, np.mean(before) if before else 0, np.max(before) if before else 0))
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
