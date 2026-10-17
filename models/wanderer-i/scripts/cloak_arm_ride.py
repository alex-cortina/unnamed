# The loose cloak flap in front of the left upper arm rides the arm, like a sleeve (the user, 2026-10-17: with the
# casting arm raised, the cloth they circled "is stuck to the middle of the character's mesh ... unstick it so the whole
# cloth follows the arm"; they picked "all the way with the arm"). Measured: the flap (cloak_arm_ride_flap.npy, an
# edge-island of 1253 points, rest x 0.17-0.35, z 1.12-1.54, plus the points at the same place: 1517) moved 0% with
# the arm at its tip, so the tip stayed at the belt. Its points ride LeftArm by SHARE, the rest Spine2; within D of where it is joined to
# other cloth (its outer edge, the sleeve, and its top corner, sewn to the chest) the weights blend harmonically into
# that cloth's. Points at one place (seams) get one value, so the seams stay closed.
# In the game: SHARE 0.5 (the user, 2026-10-17: "it looks better"). SHARE 1 (all the way) made a sharp spike up
# along the arm when it is raised over his head (the fireball charge): measured, then reverted.
#   blender -b wanderer-i.blend --python scripts/cloak_arm_ride.py -- SCRIPTS_DIR OUT.blend [D] [SHARE]
import bpy, numpy as np, sys, heapq
A = sys.argv[sys.argv.index("--") + 1:]
SD, OUT = A[0], A[1]
D = float(A[2]) if len(A) > 2 else 0.05
SHARE = float(A[3]) if len(A) > 3 else 1.0  # of the flap on the upper arm; the rest on the upper chest (Spine2)
ob = bpy.data.objects["wanderer"]; me = ob.data; nv = len(me.vertices)
isl = np.load(SD + "/cloak_arm_ride_flap.npy")
R = np.empty(nv * 3); me.vertices.foreach_get("co", R); R = R.reshape(-1, 3)
E = np.empty(len(me.edges) * 2, np.int64); me.edges.foreach_get("vertices", E); E = E.reshape(-1, 2)
_, node = np.unique(np.round(R / 2e-5).astype(np.int64), axis=0, return_inverse=True); node = node.ravel()
nn = node.max() + 1
F = np.zeros(nn, bool); F[node[isl]] = True
groups = [g.name for g in ob.vertex_groups]; G = len(groups)
gi = {n: i for i, n in enumerate(groups)}
W = np.zeros((nv, G))
for v in me.vertices:
    for g in v.groups: W[v.index, g.group] = g.weight
W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
# node weights: mean of its vertices (twins should already agree)
NW = np.zeros((nn, G)); cnt = np.zeros(nn)
np.add.at(NW, node, W); np.add.at(cnt, node, 1); NW /= cnt[:, None]
NP = np.zeros((nn, 3)); np.add.at(NP, node, R); NP /= cnt[:, None]
dis = np.abs(W - NW[node]).max(1)
print("TWINS disagree before: %d vertices over 0.01 (worst %.3f) in the flap" % ((dis[F[node]] > 0.01).sum(), dis[F[node]].max()))
na, nb = node[E[:, 0]], node[E[:, 1]]
keep = na != nb
na, nb = na[keep], nb[keep]
pairs = np.unique(np.sort(np.stack([na, nb], 1), 1), axis=0)
adj = {}
for a, b in pairs:
    if F[a] or F[b]:
        l = float(np.linalg.norm(NP[a] - NP[b]))
        adj.setdefault(a, []).append((b, l)); adj.setdefault(b, []).append((a, l))
join_out = set(); join_in = set()
for a, b in pairs:
    if F[a] != F[b]:
        if F[a]: join_in.add(a); join_out.add(b)
        else: join_in.add(b); join_out.add(a)
# geodesic distance inside the flap from its joins
dist = {n: 0.0 for n in join_in}; hq = [(0.0, n) for n in join_in]
while hq:
    d, n = heapq.heappop(hq)
    if d > dist.get(n, 1e9): continue
    for m, l in adj.get(n, []):
        if F[m] and d + l < dist.get(m, 1e9):
            dist[m] = d + l; heapq.heappush(hq, (d + l, m))
ARM = np.zeros(G); ARM[gi["mixamorig:LeftArm"]] = SHARE; ARM[gi["mixamorig:Spine2"]] += 1.0 - SHARE
flap = np.nonzero(F)[0]
fixed_arm = [n for n in flap if dist.get(n, 1e9) >= D]
free = [n for n in flap if dist.get(n, 1e9) < D]
X = NW.copy()
for n in fixed_arm: X[n] = ARM
for n in free: X[n] = ARM * 0.5 + NW[n] * 0.5
print("FLAP nodes %d: %d ride the arm fully, %d blend (within %.0f cm of a join); joins: %d outside nodes" % (len(flap), len(fixed_arm), len(free), D * 100, len(join_out)))
for it in range(800):   # harmonic: each free node the 1/length-weighted mean of its neighbours
    for n in free:
        s = np.zeros(G); t = 0.0
        for m, l in adj[n]:
            w = 1.0 / max(l, 1e-4); s += X[m] * w; t += w
        X[n] = s / t
# at most 4 bones, no tiny weights, sum 1
for n in flap:
    x = X[n].copy(); top = np.argsort(-x)[:4]; y = np.zeros(G); y[top] = x[top]; y[y < 0.01] = 0; X[n] = y / y.sum()
armi = [gi[g] for g in ("mixamorig:LeftShoulder", "mixamorig:LeftArm", "mixamorig:LeftForeArm", "mixamorig:LeftHand") if g in gi]
for z0 in np.arange(1.1, 1.6, 0.05):
    s = flap[(NP[flap, 2] >= z0) & (NP[flap, 2] < z0 + 0.05)]
    if len(s): print("   z %.2f: %4d nodes, arm share before %.2f -> after %.2f" % (z0, len(s), NW[s][:, armi].sum(1).mean(), X[s][:, armi].sum(1).mean()))
# write back to every vertex of the flap's nodes (twins the same)
vs = np.nonzero(F[node])[0]
for vi in vs:
    v = me.vertices[int(vi)]
    for g in list(v.groups): ob.vertex_groups[g.group].remove([int(vi)])
    x = X[node[vi]]
    for j in np.nonzero(x)[0]: ob.vertex_groups[int(j)].add([int(vi)], float(x[j]), 'REPLACE')
print("WROTE %d vertices" % len(vs))
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
print("SAVED", OUT)
