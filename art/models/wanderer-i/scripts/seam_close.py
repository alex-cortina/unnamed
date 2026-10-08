# The seam between the right shoulder's cloak and the cloak under it closed: the shoulder cloak's edge points next to
# the other cloak's edge are moved onto it and take its weights there, so the two edges meet and move together. The
# cloak under it is not changed.
# Why: the user, 2026-10-08: light dots on the cloak by his right arm, held out after the dash attack ("fill pls").
# Measured in the game: real holes (the sand showed through, with the texture only and the mipmaps off); a debug
# export with each point coloured by its rest place put their edges on this seam, where the two cloaks' edges run
# side by side 4-14 mm apart (no small holes inside either piece there: fill_holes.py closed those, no change).
# How: the pieces are found from points on them (A_SEED: the shoulder cloak; B_SEED: the cloak under it; the nearest
# point on a piece of PIECE points or more). Each border point of A within GAP of B's border edges goes to the
# nearest point on them, and takes B's weights there (at most 4 bones). Its light normals stay.
#   blender -b wanderer-i.blend --python seam_close.py -- OUT.blend
import bpy, sys, numpy as np
from collections import Counter
ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
A_SEED = (-0.36, -0.03, 1.32)   # the shoulder cloak over the right arm (mesh space, rest)
B_SEED = (-0.27, 0.10, 1.30)    # the cloak under it, at the seam
# Tried on two more seams of the same shoulder cloak (its front-lower edge, 9-10 mm from pieces 74073 and 72975):
# not used, the edge moved up to 16 mm and the cloth crumpled into jagged shapes in the dash attack.
if len(ARGS) > 1: B_SEED = tuple(float(v) for v in ARGS[1].split(","))
PIECE = 300
GAP = 0.016     # m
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
def piece_at(s, bigger=PIECE): d = np.linalg.norm(co - np.array(s), axis=1); d[np.array([size[int(r)] < bigger for r in root])] = 1e9; return int(root[int(d.argmin())])
A = piece_at(A_SEED)
B = piece_at(B_SEED, 100 if len(ARGS) > 1 else PIECE) if len(ARGS) < 3 else int(ARGS[2])   # (a piece number, as gaps measures print it)
if B == A: raise SystemExit("B is the shoulder cloak itself: give a point on the other piece")
print("A (shoulder cloak) piece %d: %d points; B (under it) piece %d: %d points" % (A, size[A], B, size[B]))
ec = Counter()
for p in me.polygons:
    r = root[p.vertices[0]]
    if r != A and r != B: continue
    vs = list(p.vertices)
    for k in range(len(vs)): ec[tuple(sorted((vs[k], vs[(k + 1) % len(vs)])))] += 1
bord = [e for e, c in ec.items() if c == 1]
a_pts = sorted({v for e in bord for v in e if root[v] == A})
b_edges = np.array([e for e in bord if root[e[0]] == B])
P0 = co[b_edges[:, 0]]; P1 = co[b_edges[:, 1]]; D = P1 - P0; DD = np.maximum((D * D).sum(1), 1e-12)
G = len(m.vertex_groups); W = np.zeros((nv, G))
for v in me.vertices:
    for g in v.groups: W[v.index, g.group] = g.weight
W /= np.maximum(W.sum(1, keepdims=True), 1e-12)
moved = []; dist = []
for i in a_pts:
    t = np.clip(((co[i] - P0) * D).sum(1) / DD, 0, 1); q = P0 + D * t[:, None]; d = np.linalg.norm(q - co[i], axis=1); k = int(d.argmin())
    if d[k] > GAP: continue
    w = W[b_edges[k, 0]] * (1 - t[k]) + W[b_edges[k, 1]] * t[k]
    moved.append((i, q[k], w)); dist.append(d[k])
for i, q, w in moved:
    me.vertices[i].co = q
    k4 = np.argsort(-w)[:4]; s4 = w[k4].sum()
    for c in range(G): m.vertex_groups[c].remove([int(i)])
    for c in k4:
        if w[c] > 1e-4: m.vertex_groups[int(c)].add([int(i)], float(w[c] / s4), 'REPLACE')
# (moving points changes the corner normals Blender works out; keep the old light normals as they were)
me.update()
print("SEAM: A's border points %d; within %.0f mm of B's edge, moved onto it: %d (they moved %.1f mm on average, %.1f at most)" % (
    len(a_pts), GAP * 1000, len(moved), np.mean(dist) * 1000 if dist else 0, np.max(dist) * 1000 if dist else 0))
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
