# The tail of the shoulder flap on his right front moves with the flap.
# Why: after the cloak was freed from the forearm (cloak_free.py), one tip still "got stuck" at the belt in the walk
# (the user's report, 2026-10-03). Measured with rays in that pose (walking, frame 17, from his right): the slanted
# band from the flap down to the belt is two small pieces of mesh of their own (334 and 159 points; Meshy's cloak
# is many loose pieces; a third piece that the rays hit there is a part of the belt, and stays). They lie under the lower front of the flap and rode the chest (Spine2 0.60 to 0.64).
# The flap over them rides the upper arm; when the arm swings back the flap goes and they stay.
# Tried first: the first piece alone on the chest only, then alone with the flap: no change, the second still showed.
# How: each piece is found from a point of it (SEEDS, rest pose); small cloak pieces that touch them (slivers of the
# rim) go with them. The whole tail takes one blend of weights: the mean of what the flap rides next to each point
# (the NEAR nearest cloak points outside the tail that ride the upper arm more than FLAP, nearer ones counting more).
# The hidden layer copies the cloth over it: the cloth clipping rule.
#   blender -b wanderer-i.blend --python chest_strip.py -- OUT.blend
import bpy, numpy as np, sys
from mathutils import Vector
from mathutils.kdtree import KDTree
args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]; side = "Right"
NEAR, FLAP, SLIVER, TOUCH = 6, 0.3, 150, 0.005
SEEDS = [(-0.193, -0.319, 1.144), (-0.197, -0.306, 1.134)]
m = bpy.data.objects["wanderer"]; me = m.data; MW = np.array(m.matrix_world)
nv = len(me.vertices); rest = np.empty(nv * 3); me.vertices.foreach_get("co", rest); co = rest.reshape(-1, 3) @ MW[:3, :3].T + MW[:3, 3]
ed = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get("vertices", ed); ed = ed.reshape(-1, 2)
par = np.arange(nv)
def find(a):
    while par[a] != a: par[a] = par[par[a]]; a = par[a]
    return a
for a, b in ed.tolist():
    ra, rb = find(a), find(b)
    if ra != rb: par[ra] = rb
root = np.array([find(i) for i in range(nv)])
groups = list(m.vertex_groups); NG = len(groups)
Wt = np.zeros((nv, NG), np.float32)
for v in me.vertices:
    for g in v.groups: Wt[v.index, g.group] = g.weight
Wt /= np.maximum(Wt.sum(1, keepdims=True), 1e-9); W0 = Wt.copy()
# the cloak's paint, by point (blue under 0.86 of green, red under 1.3 of green: see cloak_free.py)
img = bpy.data.images["texture_0.001"]; TW, TH = img.size
px = np.empty(TW * TH * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(TH, TW, 4)
uv = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
lv = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", lv)
vuv = np.zeros((nv, 2)); vuv[lv] = uv
c = px[np.clip((vuv[:, 1] * TH).astype(int), 0, TH - 1), np.clip((vuv[:, 0] * TW).astype(int), 0, TW - 1), :3]
cloak = (c[:, 1] > 0.15) & (c[:, 2] < c[:, 1] * 0.86) & (c[:, 0] < c[:, 1] * 1.3)
arm = [g.index for g in groups if g.name == "mixamorig:" + side + "Arm"][0]
pieces = []; ins = np.zeros(nv, bool)
for t in SEEDS:
    d = np.linalg.norm(co - np.array(t), axis=1); v = int(d.argmin()); s = np.nonzero(root == root[v])[0]
    w = W0[s].mean(0); top = np.argsort(-w)[:5]
    print("PIECE at (%.3f %.3f %.3f): the nearest point is %.1f mm away; %d points; x %.2f..%.2f, y %.2f..%.2f, z %.2f..%.2f; it rode: %s" % (
        *t, d[v] * 1000, len(s), co[s, 0].min(), co[s, 0].max(), co[s, 1].min(), co[s, 1].max(), co[s, 2].min(), co[s, 2].max(),
        ", ".join("%s %.2f" % (groups[i].name.replace("mixamorig:", ""), w[i]) for i in top if w[i] > 0.03)))
    if d[v] > 0.01 or not 100 <= len(s) <= 1000 or co[s, 0].max() > 0 or co[s, 2].min() < 1.0 or ins[s].any() or cloak[s].mean() < 0.7:
        print("   NOT a tail piece (too far, the wrong size or place, taken already, or not cloak paint): left as it is"); continue
    pieces.append(s); ins[s] = True
# the slivers: small cloak pieces that touch the tail (a point within TOUCH of it) go with it
tk = KDTree(int(ins.sum())); ti = np.nonzero(ins)[0]
for k, i in enumerate(ti): tk.insert(Vector(co[i]), k)
tk.balance(); ids, cnt = np.unique(root, return_counts=True); size = dict(zip(ids.tolist(), cnt.tolist())); extra = set()
for i in np.nonzero(cloak & ~ins & (co[:, 0] < 0) & (co[:, 2] > 1.0) & (co[:, 2] < 1.6))[0]:
    if size[int(root[i])] <= SLIVER and tk.find(Vector(co[i]))[2] < TOUCH: extra.add(int(root[i]))
for r in extra:
    s = np.nonzero(root == r)[0]; pieces.append(s); ins[s] = True
print("SLIVERS: %d small cloak pieces (up to %d points each) touch the tail; %d points in all now" % (len(extra), SLIVER, ins.sum()))
# (cloak-painted points that still ride the forearm are the arm's own surface near the elbow, see cloak_free.py: for
# the blend their forearm share counts as upper arm, as it does for the cloak)
fg = [g.index for g in groups if g.name.startswith("mixamorig:" + side + "ForeArm") or g.name.startswith("mixamorig:" + side + "Hand")]
W0[:, arm] += W0[:, fg].sum(1); W0[:, fg] = 0
over = np.nonzero(cloak & ~ins & (W0[:, arm] > FLAP) & (co[:, 0] < 0))[0]; kd = KDTree(len(over))
for k, i in enumerate(over): kd.insert(Vector(co[i]), k)
kd.balance(); tail = np.nonzero(ins)[0]; acc = np.zeros(NG); far = 0.0
for i in tail:
    near = kd.find_n(Vector(co[i]), NEAR); ww = np.array([1.0 / max(dd, 1e-3) for _, _, dd in near]); ww /= ww.sum()
    acc += ww @ W0[[over[k] for _, k, _ in near]]; far = max(far, near[0][2])
# one blend for the whole tail (the mean of what the flap rides next to each point): it moves as one piece. With a
# blend of its own for each point the two layers of the strip came apart at the rim.
w = acc / acc.sum(); keep = np.argsort(-w)[:4]; w2 = np.zeros_like(w); w2[keep] = w[keep]; w = w2 / w2.sum()
for i in tail:
    for g in list(me.vertices[int(i)].groups): groups[g.group].remove([int(i)])
for g in np.nonzero(w > 0)[0]: groups[g].add([int(i) for i in tail], float(w[g]), 'REPLACE')
print("TAIL: %d points now ride one blend, the flap's (the furthest copy from %.1f cm): %s" % (len(tail), far * 100, ", ".join("%s %.2f" % (groups[g].name.replace("mixamorig:", ""), w[g]) for g in np.argsort(-w) if w[g] > 0)))
me.update()
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
