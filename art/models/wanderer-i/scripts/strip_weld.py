# The small strip across the slit on the back of his left shoulder sewn to the cloak round it: each edge point of the
# strip within GAP of the cloak's slit edge goes onto that edge and takes the cloak's weights there, so no crack opens
# between them. The cloak is not changed.
# Why: the user, 2026-10-08: "these black stitches on his cloak ... They expand and turn into the holes"; "try 1".
# Measured in the game (standing, from behind his left side): with the texture only the lines were gone; the red
# back-lit test marked them; a debug export with each piece its own colour showed the strip and the inner layer round
# them and the outer cloak (105927) under them, seen from its back: thin cracks between the strip's edge and the
# cloak's slit edge (the strip lies level with the cloak, its points 0-8 mm from the cloak's; the inner layer is 2-3 cm
# behind). cloak_slit.py lit and painted the inner layer; this closes the cracks.
# How: the strip is found from SEED (the nearest point on a piece of SMALL points or fewer). Its border points (edges
# used by one face) within GAP of a border edge of the cloak (CLOAK: the biggest piece with a border edge in reach)
# move to the nearest point on it, and take the cloak's weights there (at most 4 bones).
#   blender -b wanderer-i.blend --python strip_weld.py -- OUT.blend [X,Y,Z]
import bpy, sys, numpy as np
from collections import Counter
ARGS = sys.argv[sys.argv.index("--") + 1:]; OUT = ARGS[0]
SEED = tuple(float(v) for v in ARGS[1].split(",")) if len(ARGS) > 1 else (0.277, 0.063, 1.366)
SMALL = 100     # points
GAP = 0.010     # m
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
d = np.linalg.norm(co - np.array(SEED), axis=1); d[np.array([size[int(r)] > SMALL for r in root])] = 1e9; S = int(root[int(d.argmin())])
ec = Counter()
for p in me.polygons:
    vs = list(p.vertices)
    for k in range(len(vs)): ec[tuple(sorted((vs[k], vs[(k + 1) % len(vs)])))] += 1
bord = np.array([e for e, c in ec.items() if c == 1])
s_pts = np.unique(bord[root[bord[:, 0]] == S].ravel())
c0 = co[s_pts].mean(0)
near_b = bord[(root[bord[:, 0]] != S) & (np.linalg.norm(co[bord[:, 0]] - c0, axis=1) < 0.12)]
cand = Counter(int(root[e[0]]) for e in near_b)
C = max(cand, key=lambda r: size[r] if size[r] > 300 else 0)
cb = near_b[root[near_b[:, 0]] == C]
P0 = co[cb[:, 0]]; D = co[cb[:, 1]] - P0; DD = np.maximum((D * D).sum(1), 1e-12)
G = len(m.vertex_groups); W = np.zeros((nv, G))
for v in me.vertices:
    for g in v.groups: W[v.index, g.group] = g.weight
W /= np.maximum(W.sum(1, keepdims=True), 1e-12)
moved = []
for i in s_pts:
    t = np.clip(((co[i] - P0) * D).sum(1) / DD, 0, 1); q = P0 + D * t[:, None]; dd = np.linalg.norm(q - co[i], axis=1); k = int(dd.argmin())
    if dd[k] > GAP: continue
    moved.append((int(i), q[k], W[cb[k, 0]] * (1 - t[k]) + W[cb[k, 1]] * t[k], dd[k]))
for i, q, w, _ in moved:
    me.vertices[i].co = q
    k4 = np.argsort(-w)[:4]; s4 = w[k4].sum()
    for c in range(G): m.vertex_groups[c].remove([i])
    for c in k4:
        if w[c] > 1e-4: m.vertex_groups[int(c)].add([i], float(w[c] / s4), 'REPLACE')
me.update()
dm = [x[3] for x in moved]
print("STRIP piece %d (%d points), border points %d; the cloak round it: piece %d (%d points); within %.0f mm, sewn on: %d (moved %.1f mm on average, %.1f at most)" % (
    S, size[S], len(s_pts), C, size[C], GAP * 1000, len(moved), np.mean(dm) * 1000 if dm else 0, np.max(dm) * 1000 if dm else 0))
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
