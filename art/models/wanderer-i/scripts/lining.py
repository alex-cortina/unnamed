# The cloak's back lining moves as the outer cloak over it: each lining point takes the weights of the place on the
# outer cloak straight out over it. The shape is not changed; the outer cloak's weights are not changed.
# Why: the user, 2026-10-08: "sometimes when he's running, there's a black spot that clips into the top of his cape".
# Measured in the game: a debug material showing red where a surface is lit from its back put red spots there, and
# a debug export with each piece its own colour named the piece: the back lining (the biggest piece lit facing his
# body, 8858 points; it rides CapeSwing as the cloak does). From the waist down its weights match the cloak over it;
# from the shoulder blades up (z 1.1-1.4 m) they differ by 0.10-0.13 on average (about 340 points by more than 0.2),
# so the lining moved differently when his shoulders moved, came out through the cloak, and showed black. The same
# fix as the trousers under the skirt (cover.py): the hidden layer copies the cloth over it.
# How: the lining is found from a point on it (SEED, rest pose: the nearest point on a piece of PIECE points or
# more). A ray from each lining point, out (against its light normal, which points in), to the first face of another
# piece of PIECE points or more within REACH: the weights there, by where the ray meets. Points with no cloak over
# them take the change of their neighbours, fading out over FADE edge steps. At most 4 bones a point.
#   blender -b wanderer-i.blend --python lining.py -- OUT.blend
import bpy, sys, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc
OUT = sys.argv[sys.argv.index("--") + 1]
SEED = (0.01, 0.17, 0.85)   # m, mesh space at rest: the middle of the lining (behind his hips)
PIECE = 300     # points
REACH = 0.05    # m
FADE = 6        # edge steps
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
G = len(m.vertex_groups); W = np.zeros((nv, G))
for v in me.vertices:
    for g in v.groups: W[v.index, g.group] = g.weight
W /= np.maximum(W.sum(1, keepdims=True), 1e-12)
nl = len(me.loops); cn = np.empty(nl * 3, np.float32); me.corner_normals.foreach_get("vector", cn); cn = cn.reshape(-1, 3)
lv = np.empty(nl, np.int32); me.loops.foreach_get("vertex_index", lv)
vn = np.zeros((nv, 3)); np.add.at(vn, lv, cn); vn /= np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-12)
# the lining: the piece the light normals of the points nearest the seed point into (a big piece behind the cloak)
big = np.array([size[int(r)] >= PIECE for r in root])
d = np.linalg.norm(co - np.array(SEED), axis=1); d[~big] = 1e9
LINING = None
for i in np.argsort(d)[:200]:
    if np.dot(vn[i], np.array([0, -1, 0])) > 0.3: LINING = int(root[i]); break   # (lit facing forward, into his back)
pts = np.nonzero(root == LINING)[0]
print("LINING piece %d: %d points, z %.2f..%.2f" % (LINING, len(pts), co[pts, 2].min(), co[pts, 2].max()))
polys = [tuple(p.vertices) for p in me.polygons]
other = [k for k, p in enumerate(polys) if root[p[0]] != LINING and big[p[0]]]
bvh = BVHTree.FromPolygons([Vector(p) for p in co], [polys[k] for k in other])
target = W.copy(); hidden = np.zeros(nv, bool); over = {}
for i in pts:
    dv = Vector(-vn[i]); h = bvh.ray_cast(Vector(co[i]) + dv * 5e-4, dv, REACH)
    if h[0] is None: continue
    q = other[h[2]]; w = poly_3d_calc([Vector(co[j]) for j in polys[q]], h[0])
    target[i] = sum(W[j] * wk for j, wk in zip(polys[q], w)); hidden[i] = True; over[int(root[polys[q][0]])] = over.get(int(root[polys[q][0]]), 0) + 1
delta = target - W
before = np.abs(delta[hidden]).sum(1) / 2
# the fade: lining points with no cloak over them take their neighbours' change, less each step
E = ed[np.isin(ed[:, 0], pts) & np.isin(ed[:, 1], pts)]
free = np.zeros(nv, bool); free[pts] = True; free &= ~hidden
dist = np.where(hidden, 0, 10 ** 6)
for s in range(1, FADE + 1):
    nb = np.zeros(nv, bool); nb[E[:, 0][dist[E[:, 1]] == s - 1]] = True; nb[E[:, 1][dist[E[:, 0]] == s - 1]] = True
    dist[nb & (dist > s) & free] = s
fz = free & (dist <= FADE)
deg = np.zeros(nv); np.add.at(deg, E[:, 0], 1); np.add.at(deg, E[:, 1], 1)
for _ in range(4 * FADE * FADE):
    acc = np.zeros_like(delta); np.add.at(acc, E[:, 0], delta[E[:, 1]]); np.add.at(acc, E[:, 1], delta[E[:, 0]])
    delta[fz] = acc[fz] / np.maximum(deg[fz], 1)[:, None] * (1 - 1.0 / (FADE + 1))
Wn = np.maximum(W + delta, 0); Wn /= np.maximum(Wn.sum(1, keepdims=True), 1e-12)
changed = 0
for i in pts[np.abs(Wn[pts] - W[pts]).max(1) > 1e-5].tolist():
    row = Wn[i]; k4 = np.argsort(-row)[:4]; s4 = row[k4].sum()
    for c in range(G): m.vertex_groups[c].remove([i])
    for c in k4:
        if row[c] > 1e-4: m.vertex_groups[int(c)].add([i], float(row[c] / s4), 'REPLACE')
    changed += 1
print("LINING: %d points under cloak (over them: %s); their weights differed %.3f on average (>0.2: %d); fade %d points; changed %d" % (
    hidden.sum(), over, before.mean(), int((before > 0.2).sum()), int(fz.sum()), changed))
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
