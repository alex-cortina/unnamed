# The cloak is set free from the forearm: it hangs from the upper arm, and the forearm moves under it.
# Why: the cloak on his right arm "gets stuck in place and warps around" when he moves (the user's report,
# 2026-10-03). Measured: the big sheet in the run is not stretched cloth. It is the cloak's flap that rides the forearm
# (weights 0.45 to 0.97): when the elbow bends it turns with the forearm like a stiff wing, and its tips swing to the
# belt. Real cloth keeps hanging from the upper arm. Meshy's shell also joins the cloak to the arm at the elbow (the
# two share points there), so cloth that lets go of the forearm was pulled into shards.
# Tried first, all worse or no better: weights smoothed where it tears; cloth on the arm copying the arm under it; the
# chest strip on the chest only; the faces that tear cut out, or not drawn; the cloak trimmed off the forearm. The
# paint test for "cloak" then also missed the cloak's yellow rim (red over green up to 1.2): its tips stayed on the
# forearm. Measured now: the wraps have blue/green 0.89 and up, the cloak 0.82 and down.
# How, for each side in SIDES:
#   1. Cloak faces = the cloak's paint (blue under 0.86 of green, red under 1.3 of green) on half or more of 9
#      samples; a lone face among faces of the other kind takes their kind.
#      A cloak-painted face that rides the forearm more than INNER, with nothing between it and the arm's bone, is
#      the arm's own surface: it is not cloak.
#   2. A point used by cloak faces and by other faces, that rides the forearm or the hand, is split in two: the cloak
#      takes a copy, the arm keeps its own. No face is deleted, so no hole opens in the cloak.
#   3. Every cloak point of that side gives its forearm, hand and finger weight to the upper arm.
#   4. The changed cloak points and the cloak within RING edges of them are smoothed (PASSES passes), over the cloak's
#      edges and between layers of cloak that lie on each other (within TIE at rest).
#   blender -b wanderer-i.blend --python cloak_free.py -- OUT.blend [Right,Left] [key=value ...]
import bpy, bmesh, numpy as np, sys
from collections import defaultdict
from mathutils import Vector
from mathutils.kdtree import KDTree
args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]; KN = dict(a.split("=", 1) for a in args[1:] if "=" in a)
SIDES = ([a for a in args[1:] if "=" not in a] or ["Right"])[0].split(",")
def kn(k, d): return type(d)(KN.get(k, d))
RING, PASSES, TIE, SPLIT, INNER = kn("ring", 3), kn("passes", 10), kn("tie", 0.010), kn("split", 0.02), kn("inner", 0.3)
m = bpy.data.objects["wanderer"]; me = m.data; rig = bpy.data.objects["wanderer_rig"]; sc = bpy.context.scene
MW = np.array(m.matrix_world)
img = bpy.data.images["texture_0.001"]; TW, TH = img.size
px = np.empty(TW * TH * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(TH, TW, 4)
gi = {g.name.replace("mixamorig:", ""): g.index for g in m.vertex_groups}
fore_g = {s: sorted(i for n, i in gi.items() if n.startswith(s + "ForeArm") or n.startswith(s + "Hand")) for s in SIDES}
assert all(len(p.vertices) == 3 for p in me.polygons)
nf = len(me.polygons)

def read():
    nv = len(me.vertices); rest = np.empty(nv * 3); me.vertices.foreach_get("co", rest); rest = rest.reshape(-1, 3)
    pv = np.empty(nf * 3, np.int32); me.polygons.foreach_get("vertices", pv); pv = pv.reshape(-1, 3)
    Wt = np.zeros((nv, len(m.vertex_groups)), np.float32)
    for v in me.vertices:
        for g in v.groups: Wt[v.index, g.group] = g.weight
    Wt /= np.maximum(Wt.sum(1, keepdims=True), 1e-9)
    ed = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get("vertices", ed)
    return nv, rest, pv, Wt, ed.reshape(-1, 2)

# 1. cloak faces
nv, rest, pv, Wt, ed = read()
uv = np.empty(nf * 6); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 3, 2)
def paint(c): return (c[..., 1] > 0.15) & (c[..., 2] < c[..., 1] * 0.86) & (c[..., 0] < c[..., 1] * 1.3)
B = np.array([[1 / 3, 1 / 3, 1 / 3], [0.6, 0.2, 0.2], [0.2, 0.6, 0.2], [0.2, 0.2, 0.6], [0.45, 0.45, 0.1], [0.45, 0.1, 0.45], [0.1, 0.45, 0.45], [0.8, 0.1, 0.1], [0.1, 0.8, 0.1]])
q = np.einsum("sk,tkc->tsc", B, uv * [TW, TH])
fcloak = paint(px[np.clip(q[..., 1].astype(int), 0, TH - 1), np.clip(q[..., 0].astype(int), 0, TW - 1), :3]).mean(1) >= 0.5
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
co = rest @ MW[:3, :3].T + MW[:3, 3]

def length(c, e): return np.linalg.norm(c[e[:, 0]] - c[e[:, 1]], axis=1)
def play(tag):
    nv, rest, pv, Wt, ed = read(); l0 = np.maximum(length(rest, ed), 1e-6); worst = np.ones(len(ed)); n = 0
    for a in bpy.data.actions:
        rig.animation_data.action = a; rig.animation_data.action_slot = a.slots[0]
        f0, f1 = [int(round(x)) for x in a.frame_range]
        for fr in range(f0, f1 + 1, 2):
            sc.frame_set(fr); dg = bpy.context.evaluated_depsgraph_get(); ev = m.evaluated_get(dg); em = ev.to_mesh()
            c = np.empty(nv * 3); em.vertices.foreach_get("co", c); ev.to_mesh_clear(); worst = np.maximum(worst, length(c.reshape(-1, 3), ed) / l0); n += 1
    rig.animation_data.action = None
    for pb in rig.pose.bones: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
    sc.frame_set(1)
    vc = np.zeros(nv, bool); vc[pv[fcloak].ravel()] = True; w = rest @ MW[:3, :3].T + MW[:3, 3]; mid = (w[ed[:, 0]] + w[ed[:, 1]]) / 2
    for side in SIDES:
        s = vc[ed[:, 0]] & vc[ed[:, 1]] & ((mid[:, 0] < -0.04) if side == "Right" else (mid[:, 0] > 0.04)) & (mid[:, 2] > 1.0) & (mid[:, 2] < 1.5)
        print("%s %s cloak edges, z 1.0-1.5: %d; worst over %d clips, %d frames: over 1.5x %d, over 2.5x %d, over 5x %d, max %.1fx" % (tag, side, s.sum(), len(bpy.data.actions), n, (worst[s] > 1.5).sum(), (worst[s] > 2.5).sum(), (worst[s] > 5).sum(), worst[s].max()))
play("BEFORE")

# 2. split the points that the cloak shares with the arm
stored = np.empty(nf * 9, np.float32); me.corner_normals.foreach_get("vector", stored); stored = stored.reshape(-1, 3)
fore = np.zeros(nv)
for s in SIDES: fore += Wt[:, fore_g[s]].sum(1)
# (the arm's own surface is in places painted as cloak: Meshy's shell runs the arm's tube into the cloak. A
# cloak-painted face that rides the forearm, with nothing between it and the arm's bone, is the innermost surface
# there: the arm itself. It stays with the arm. Taken for cloak, it left the forearm open at the elbow: a black crack,
# and a hole when the forearm turned.)
from mathutils.bvhtree import BVHTree
bvh = BVHTree.FromPolygons([Vector(v) for v in co], [tuple(int(i) for i in f) for f in pv])
cen = co[pv].mean(1); inner = 0
for side in SIDES:
    J = [np.array(rig.matrix_world @ rig.data.bones["mixamorig:" + side + b].head_local) for b in ("Arm", "ForeArm", "Hand")]
    f = Wt[:, fore_g[side]].sum(1)[pv].mean(1)
    for t in np.nonzero(fcloak & (f > INNER))[0]:
        best = None
        for a, b in ((J[0], J[1]), (J[1], J[2])):
            ab = b - a; u = float(np.clip((cen[t] - a) @ ab / (ab @ ab), 0, 1)); q = a + u * ab
            if best is None or np.linalg.norm(cen[t] - q) < np.linalg.norm(cen[t] - best): best = q
        d = best - cen[t]; L = float(np.linalg.norm(d))
        if L < 1e-4 or L > 0.12: continue
        d /= L; hit = bvh.ray_cast(Vector(cen[t] + d * 0.001), Vector(d), L - 0.001)
        if hit[0] is None: fcloak[t] = False; inner += 1
print("ARM surface painted as cloak (nothing between the face and the arm's bone): %d faces stay with the arm" % inner)
# (a cloak-painted face whose three points are all shared with the arm is paint on the arm's own surface: it stays
# with the arm. Split off, it was a loose chip at the elbow, and the forearm had a hole there.)
onarm = 0
while True:
    vcloak = np.zeros(nv, bool); vcloak[pv[fcloak].ravel()] = True
    vother = np.zeros(nv, bool); vother[pv[~fcloak].ravel()] = True
    sh = vcloak & vother & (fore > SPLIT); allsh = fcloak & sh[pv].all(1)
    if not allsh.any(): break
    fcloak[allsh] = False; onarm += int(allsh.sum())
print("PAINT on the arm: %d cloak-painted faces lie on the arm's own surface; they stay with the arm" % onarm)
shared = np.nonzero(sh)[0]
print("CLOAK faces %d of %d; points shared by the cloak and the arm that ride the forearm more than %.2f: %d" % (fcloak.sum(), nf, SPLIT, len(shared)))
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
made = 0; targetmap = {}
for v in [bm.verts[i] for i in shared.tolist()]:
    copies = []
    for f in list(v.link_faces):
        if fcloak[f.index]: copies.append(bmesh.utils.face_vert_separate(f, v))
    copies = [c for c in copies if c is not None and c != v]
    for c in copies[1:]: targetmap[c] = copies[0]
    made += 1 if copies else 0
bmesh.ops.weld_verts(bm, targetmap=targetmap)
bm.to_mesh(me); bm.free(); me.update()
assert len(me.polygons) == nf
me.normals_split_custom_set([tuple(n) for n in stored]); me.update()
print("SPLIT %d points; mesh now %d vertices (was %d), %d faces (the same)" % (made, len(me.vertices), nv, len(me.polygons)))

# 3. the cloak lets go of the forearm
nv, rest, pv, Wt, ed = read(); W0 = Wt.copy(); co = rest @ MW[:3, :3].T + MW[:3, 3]
vcloak = np.zeros(nv, bool); vcloak[pv[fcloak].ravel()] = True
vother = np.zeros(nv, bool); vother[pv[~fcloak].ravel()] = True
for side in SIDES:
    f = Wt[:, fore_g[side]].sum(1); s = vcloak & ~vother & (f > 0.001)
    s2 = vcloak & vother & (f > 0.001) & (f <= SPLIT)          # (a shared point with a trace of forearm: the trace goes too)
    for k in (s, s2): Wt[k, gi[side + "Arm"]] += f[k]; Wt[np.ix_(k, fore_g[side])] = 0
    print("SIDE %s: %d cloak points rode the forearm or hand (mean share %.2f, %d over 0.5); now the upper arm" % (side, s.sum(), f[s].mean() if s.any() else 0, (f[s] > 0.5).sum()))
# 4. smooth
pure = vcloak & ~vother
changed = np.abs(Wt - W0).max(1) > 0.02
cce = ed[pure[ed[:, 0]] & pure[ed[:, 1]]]; zone = changed & pure
for _ in range(RING):
    z = zone.copy(); z[cce[:, 0]] |= zone[cce[:, 1]]; z[cce[:, 1]] |= zone[cce[:, 0]]; zone = z
ze = cce[zone[cce[:, 0]] | zone[cce[:, 1]]]
zi = np.nonzero(zone)[0]; kd = KDTree(len(zi))
for k, i in enumerate(zi): kd.insert(Vector(rest[i]), k)
kd.balance(); pairs = []
for i in zi:
    for p, k, dd in kd.find_range(Vector(rest[i]), TIE):
        if zi[k] > i: pairs.append((int(i), int(zi[k])))
if pairs: ze = np.concatenate([ze, np.array(pairs, np.int32)])
allfore = sorted(set(sum(fore_g.values(), [])))
for _ in range(PASSES):
    acc = np.zeros_like(Wt); cnt = np.zeros(nv, np.float32)
    np.add.at(acc, ze[:, 0], Wt[ze[:, 1]]); np.add.at(cnt, ze[:, 0], 1); np.add.at(acc, ze[:, 1], Wt[ze[:, 0]]); np.add.at(cnt, ze[:, 1], 1)
    ok = zone & (cnt > 0); Wt[ok] = 0.5 * Wt[ok] + 0.5 * acc[ok] / cnt[ok, None]
chg = np.nonzero(np.abs(Wt - W0).max(1) > 1e-4)[0]
for i in chg:
    w = Wt[i]; keep = np.argsort(-w)[:4]; w2 = np.zeros_like(w); w2[keep] = w[keep]; Wt[i] = w2 / w2.sum()
groups = list(m.vertex_groups)
for i in chg:
    for g in np.nonzero((Wt[i] > 0) | (W0[i] > 0))[0]:
        if Wt[i, g] > 1e-4: groups[g].add([int(i)], float(Wt[i, g]), 'REPLACE')
        else: groups[g].remove([int(i)])
me.update()
print("SMOOTHED %d cloak points (%d ties between layers); %d points changed" % (len(zi), len(pairs), len(chg)))
play("AFTER ")
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
