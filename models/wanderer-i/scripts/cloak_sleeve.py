# The cloak over each upper arm moves with the arm, as a sleeve does: it takes the weights of the arm's skin under it.
# Why: the user, 2026-10-09: in the dash attack (the sword arm straight forward) the cloak on the arm "gets all weird",
# and it should follow the arm "in every move". Measured (arm straight forward, before and after shoulder_lift.py, the
# same): the cloak over the upper arm followed the arm only about a third, so the arm lifted part of it and the rest
# stayed with the body: folds and dents round the shoulder.
# How, for each side:
#   1. Cloak faces = the cloak's paint (as cloak_free.py). Only cloak points not shared with other cloth change.
#   2. A cloak point near the upper arm (its nearest point on the arm's bone at least CUT of the way from the shoulder
#      joint, within REACH m) sends a ray to that point. Where the ray meets the arm's own surface within GAP0 m, the
#      point takes the weights at that place (fully); by GAP1 m, not at all (a smooth fade).
#      The forearm and hand share of what it takes goes to the upper arm (the cloak hangs from the upper arm and the
#      forearm moves under it: cloak_free.py).
#   3. The changed points and the cloak within RING edges of them are smoothed (PASSES passes), over the cloak's edges
#      and between layers of cloak lying on each other (within TIE at rest): a soft bend into the cloth that follows
#      the back, not a crease.
#   4. The stretch of the cloak round the shoulders is measured before and after: in every clip (every 2nd frame), and
#      in TEST poses with one arm straight out (forward, forward and out, to the side, up in front).
#   blender -b wanderer-i.blend --python cloak_sleeve.py -- OUT.blend [key=value ...]
import bpy, bmesh, sys
import numpy as np
from collections import defaultdict
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]; KN = dict(a.split("=", 1) for a in args[1:] if "=" in a)
def kn(k, d): return type(d)(KN.get(k, d))
CUT, REACH, GAP0, GAP1 = kn("cut", 0.0), kn("reach", 0.22), kn("gap0", 0.08), kn("gap1", 0.16)
RING, PASSES, TIE = kn("ring", 6), kn("passes", 12), kn("tie", 0.010)
DRY = kn("dry", 0)
m = bpy.data.objects["wanderer"]; me = m.data; rig = bpy.data.objects["wanderer_rig"]; sc = bpy.context.scene
MW = np.array(m.matrix_world)
img = bpy.data.images["texture_0.001"]; TW, TH = img.size
px = np.empty(TW * TH * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(TH, TW, 4)
gi = {g.name.replace("mixamorig:", ""): g.index for g in m.vertex_groups}
SIDES = ("Left", "Right")
low_g = {s: sorted(i for n, i in gi.items() if n.startswith(s + "ForeArm") or n.startswith(s + "Hand")) for s in SIDES}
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


# 1. cloak faces (the paint test of cloak_free.py)
nv, rest, pv, Wt, ed = read()
assert all(len(p.vertices) == 3 for p in me.polygons)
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
vcloak = np.zeros(nv, bool); vcloak[pv[fcloak].ravel()] = True
vother = np.zeros(nv, bool); vother[pv[~fcloak].ravel()] = True
pure = vcloak & ~vother
J = {s: [np.array(rig.matrix_world @ rig.data.bones["mixamorig:" + s + b].head_local) for b in ("Arm", "ForeArm")] for s in SIDES}


# 4. (the measure) the stretch of the cloak round the shoulders: in the clips, and in test poses
def aim(name, d):
    pb = rig.pose.bones[name]
    cur = pb.matrix.to_3x3().normalized()
    qq = cur.col[1].rotation_difference(Vector(d).normalized())
    pb.matrix = Matrix.Translation(pb.matrix.translation) @ (qq.to_matrix() @ cur).to_4x4()
    bpy.context.view_layer.update()


def to_rest():
    for pb in rig.pose.bones: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)


TESTS = {"forward": (0, -1, 0), "forward_out": (0.5, -1, 0), "side": (1, 0, 0.1), "up_front": (0.2, -1, 0.8)}


def shape():
    dg = bpy.context.evaluated_depsgraph_get(); ev = m.evaluated_get(dg); em = ev.to_mesh()
    c = np.empty(len(me.vertices) * 3); em.vertices.foreach_get("co", c); ev.to_mesh_clear()
    return c.reshape(-1, 3)


def length(c, e): return np.linalg.norm(c[e[:, 0]] - c[e[:, 1]], axis=1)


def play(tag):
    nv, rest, pv, Wt, ed = read(); l0 = np.maximum(length(rest, ed), 1e-6)
    w = rest @ MW[:3, :3].T + MW[:3, 3]; mid = (w[ed[:, 0]] + w[ed[:, 1]]) / 2
    sel = vcloak[ed[:, 0]] & vcloak[ed[:, 1]] & (mid[:, 2] > 1.15) & (mid[:, 2] < 1.65)
    worst_clip = np.ones(len(ed)); squash_clip = np.ones(len(ed)); n = 0
    for a in bpy.data.actions:
        rig.animation_data.action = a; rig.animation_data.action_slot = a.slots[0]
        f0, f1 = [int(round(x)) for x in a.frame_range]
        for fr in range(f0, f1 + 1, 2):
            sc.frame_set(fr); r = length(shape(), ed) / l0
            worst_clip = np.maximum(worst_clip, r); squash_clip = np.minimum(squash_clip, r); n += 1
    rig.animation_data.action = None
    # holes: points held twice at one place (rest) that come more than 2 mm apart
    kd2 = KDTree(nv)
    for i in range(nv): kd2.insert(Vector(rest[i]), i)
    kd2.balance(); tw = []
    for i in np.nonzero((w[:, 2] > 1.15) & (w[:, 2] < 1.65))[0]:
        for _, j, _ in kd2.find_range(Vector(rest[i]), 0.0001):
            if j > i: tw.append((i, j))
    tw = np.array(tw)
    sel = sel & (l0 > 0.0005)
    out = {}
    for name, d in TESTS.items():
        for s in SIDES:
            to_rest(); bpy.context.view_layer.update()
            dd = (d[0] if s == "Left" else -d[0], d[1], d[2])
            aim("mixamorig:%sArm" % s, dd); aim("mixamorig:%sForeArm" % s, dd)
            c = shape(); r = length(c, ed) / l0
            holes = (np.linalg.norm(c[tw[:, 0]] - c[tw[:, 1]], axis=1) > 0.002).sum()
            out[(name, s)] = (r[sel] > 1.5).sum(), (r[sel] > 2.5).sum(), (r[sel] < 0.5).sum(), r[sel].max(), holes
    to_rest(); sc.frame_set(1); bpy.context.view_layer.update()
    print("%s clips (%d frames): cloak edges round the shoulders %d: stretched over 1.5x %d, over 2.5x %d, squashed under 0.5x %d, max %.1fx"
          % (tag, n, sel.sum(), (worst_clip[sel] > 1.5).sum(), (worst_clip[sel] > 2.5).sum(), (squash_clip[sel] < 0.5).sum(), worst_clip[sel].max()))
    for (name, s), (a1, a2, a3, mx, h) in out.items():
        print("%s pose %-11s %-5s arm: over 1.5x %5d, over 2.5x %5d, under 0.5x %5d, max %.1fx, twin points apart %d" % (tag, name, s, a1, a2, a3, mx, h))


play("BEFORE")
if DRY:
    sys.exit(0)

# 2. the sleeve: each cloak point near an upper arm takes the weights of the arm's skin under it
bvh = BVHTree.FromPolygons([Vector(v) for v in co], [tuple(int(i) for i in f) for f in pv[~fcloak]])
other_faces = np.nonzero(~fcloak)[0]
W0 = Wt.copy(); K = np.zeros(nv); WB = Wt.copy()
for s in SIDES:
    a, b = J[s]; ab = b - a
    upper = gi[s + "Arm"]
    for i in np.nonzero(pure)[0]:
        p = co[i]; u = (p - a) @ ab / (ab @ ab)
        if u < CUT or u > 1.0:
            continue
        c = a + u * ab; d = c - p; L = float(np.linalg.norm(d))
        if L > REACH or L < 1e-4:
            continue
        # (only the arm's outer side: not the chest beside it)
        if np.hypot(p[0], p[1] - a[1]) < np.hypot(c[0], c[1] - a[1]) - 0.03:
            continue
        hit = bvh.ray_cast(Vector(p), Vector(d / L), L)
        if hit[0] is None:
            continue
        gap = (Vector(p) - hit[0]).length
        k = 1.0 - min(1.0, max(0.0, (gap - GAP0) / (GAP1 - GAP0))); k = k * k * (3 - 2 * k)
        if k <= K[i]:
            continue
        f = other_faces[hit[2]]; tri = [Vector(co[j]) for j in pv[f]]
        from mathutils.interpolate import poly_3d_calc
        bw = poly_3d_calc(tri, hit[0])
        w = sum(bb * Wt[j] for j, bb in zip(pv[f], bw))
        w[upper] += w[low_g[s]].sum(); w[low_g[s]] = 0
        K[i] = k; WB[i] = w / max(w.sum(), 1e-9)
Wt = (1 - K)[:, None] * Wt + K[:, None] * WB
for s in SIDES:
    side = (co[:, 0] > 0) if s == "Left" else (co[:, 0] < 0)
    t = (K > 0) & side
    print("SLEEVE %s: %d cloak points take the arm's skin (fully %d); their upper-arm share %.2f -> %.2f" % (
        s, t.sum(), (K[t] > 0.99).sum(), W0[t, gi[s + "Arm"]].mean() if t.any() else 0, Wt[t, gi[s + "Arm"]].mean() if t.any() else 0))

# 3. smooth into the cloth round it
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
for _ in range(PASSES):
    acc = np.zeros_like(Wt); cnt = np.zeros(nv, np.float32)
    np.add.at(acc, ze[:, 0], Wt[ze[:, 1]]); np.add.at(cnt, ze[:, 0], 1); np.add.at(acc, ze[:, 1], Wt[ze[:, 0]]); np.add.at(cnt, ze[:, 1], 1)
    ok = zone & (cnt > 0); Wt[ok] = 0.5 * Wt[ok] + 0.5 * acc[ok] / cnt[ok, None]
# (cloak points held twice at one place, split at texture seams, get one set of weights: their mean. Smoothed over
# the mesh's edges, each copy has other neighbours, and the copies came apart: holes at the shoulder, try 1)
twin = KDTree(nv)
for i in np.nonzero(pure)[0]: twin.insert(Vector(rest[i]), int(i))
twin.balance(); groups_of = {}
for i in np.nonzero(zone)[0]:
    g = sorted(j for _, j, _ in twin.find_range(Vector(rest[i]), 0.0001))
    if len(g) > 1: groups_of[tuple(g)] = True
for g in groups_of:
    Wt[list(g)] = Wt[list(g)].mean(0)
print("TWINS %d places where cloak points are held twice or more get one set of weights" % len(groups_of))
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
