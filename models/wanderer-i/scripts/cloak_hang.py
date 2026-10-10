# The cloak hangs from the shoulders, as a cape does: the arm moves under it and comes out from under it.
# Why: the user, 2026-10-09: in the dash attack (the sword arm straight forward) the cloak on the arm "doesn't look
# right" (a stiff flap over the arm, thin threads down to the belt). Measured (slash_dash, frame 31, cloak edges round
# the right shoulder): over 2.5x their length 704 before cloak_sleeve.py, 2018 after it. The cloak rode the upper arm
# (about half) and the back (the rest), so the arm pulled it apart. The user chose a cape that hangs from the shoulder.
# Tried first: part of the arm kept (0.5, 0.2): less stretch than now, more than none (f31 over 2.5x: 1173, 594, 330).
# How:
#   1. Cloak faces = the cloak's paint (as cloak_free.py). Every point used only by cloak faces gives all its arm
#      weight (upper arm, forearm, hand) to the collarbone (Shoulder) of its side.
#   2. The sword arm's sleeve strips: small loose pieces (under PIECE points, at most CLOAK of them cloak-painted, above
#      Z m on average) on the right side that ride the arm between ARM0 and ARM1 (the tunic's sleeve, sewn to the body:
#      the flap used to hide them; after step 1 they showed as a dark web from the arm to the belt). Each point of them
#      takes the weights of the arm's own skin nearest it (faces riding the arm over SKIN). Only the right side: on the
#      left the same strips, on the arm, stuck out as scraps from the raised arm in cast_quick; untouched they do not.
#   3. The stretch of the cloak round the shoulders is measured before and after: in slash_dash and in every clip.
#   blender -b wanderer-i.blend --python cloak_hang.py -- OUT.blend
import bpy, sys
import numpy as np
from collections import defaultdict
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc
OUT = sys.argv[sys.argv.index("--") + 1]
PIECE, CLOAK, Z, ARM0, ARM1, SKIN = 1500, 0.3, 0.95, 0.3, 0.9, 0.9
m = bpy.data.objects["wanderer"]; me = m.data; rig = bpy.data.objects["wanderer_rig"]; sc = bpy.context.scene
MW = np.array(m.matrix_world)
img = bpy.data.images["texture_0.001"]; TW, TH = img.size
px = np.empty(TW * TH * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(TH, TW, 4)
gi = {g.name.replace("mixamorig:", ""): g.index for g in m.vertex_groups}
SIDES = ("Left", "Right")
nv = len(me.vertices); nf = len(me.polygons)
rest = np.empty(nv * 3); me.vertices.foreach_get("co", rest); rest = rest.reshape(-1, 3)
pv = np.empty(nf * 3, np.int32); me.polygons.foreach_get("vertices", pv); pv = pv.reshape(-1, 3)
ed = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get("vertices", ed); ed = ed.reshape(-1, 2)
co = rest @ MW[:3, :3].T + MW[:3, 3]
def arm_groups(s): return [i for n, i in gi.items() if n == s + "Arm" or n.startswith(s + "ForeArm") or n.startswith(s + "Hand")]


# 1. cloak faces (the paint test of cloak_free.py)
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
vcloak = np.zeros(nv, bool); vcloak[pv[fcloak].ravel()] = True
vother = np.zeros(nv, bool); vother[pv[~fcloak].ravel()] = True
pure = vcloak & ~vother


# 3. (the measure) the stretch of the cloak round the shoulders
def shape():
    dg = bpy.context.evaluated_depsgraph_get(); ev = m.evaluated_get(dg); em = ev.to_mesh()
    c = np.empty(nv * 3); em.vertices.foreach_get("co", c); ev.to_mesh_clear()
    return c.reshape(-1, 3)


l0 = np.maximum(np.linalg.norm(rest[ed[:, 0]] - rest[ed[:, 1]], axis=1), 1e-6)
mid = (co[ed[:, 0]] + co[ed[:, 1]]) / 2
sel = vcloak[ed[:, 0]] & vcloak[ed[:, 1]] & (mid[:, 2] > 1.0) & (mid[:, 2] < 1.65) & (l0 > 0.0005)
selR = sel & (mid[:, 0] < -0.05)


def play(tag):
    worst = np.ones(len(ed)); n = 0; dash = []
    for a in bpy.data.actions:
        for pb in rig.pose.bones: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
        rig.animation_data.action = a; rig.animation_data.action_slot = a.slots[0]
        f0, f1 = [int(round(x)) for x in a.frame_range]
        for fr in range(f0, f1 + 1, 3):
            sc.frame_set(fr); r = np.linalg.norm(np.diff(shape()[ed], axis=1)[:, 0], axis=1) / l0
            worst = np.maximum(worst, r); n += 1
            if a.name == "slash_dash" and fr in (28, 31, 34): dash.append("f%d %d" % (fr, (r[selR] > 2.5).sum()))
    rig.animation_data.action = None
    for pb in rig.pose.bones: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
    sc.frame_set(1)
    print("%s slash_dash, right shoulder, cloak edges over 2.5x: %s" % (tag, ", ".join(dash)))
    print("%s all clips (%d frames), both shoulders, cloak edges ever over 1.5x %d, over 2.5x %d" % (
        tag, n, (worst[sel] > 1.5).sum(), (worst[sel] > 2.5).sum()))


play("BEFORE")
groups = list(m.vertex_groups)
Wt = np.zeros((nv, len(groups)), np.float32)
for v in me.vertices:
    for g in v.groups: Wt[v.index, g.group] = g.weight
Wt /= np.maximum(Wt.sum(1, keepdims=True), 1e-9)
W0 = Wt.copy()

# 1. the cloak gives its arm weight to the collarbone
for s in SIDES:
    ag = arm_groups(s); sh = gi[s + "Shoulder"]
    give = Wt[:, ag].sum(1) * pure
    Wt[:, sh] += give; Wt[np.ix_(pure, ag)] = 0
    print("CLOAK %s: %d cloak points give their arm weight (mean %.2f) to the collarbone" % (s, (give > 1e-4).sum(), give[give > 1e-4].mean()))

# 2. the sword arm's sleeve strips take the arm's skin
par = np.arange(nv)
def find(x):
    while par[x] != x: par[x] = par[par[x]]; x = par[x]
    return x
for a, b in ed:
    ra, rb = find(a), find(b)
    if ra != rb: par[ra] = rb
root = np.array([find(i) for i in range(nv)])
s = "Right"; ag = arm_groups(s); share = Wt[:, ag].sum(1)   # (after step 1)
strips = []
for rt in np.unique(root[~vcloak & (co[:, 0] < -0.15)]):
    vs = np.nonzero(root == rt)[0]
    if len(vs) <= PIECE and vcloak[vs].mean() <= CLOAK and ARM0 < share[vs].mean() < ARM1 and co[vs, 2].mean() > Z:
        strips.append(rt)
inc = np.isin(root, strips)
skinf = np.nonzero((share[pv] > SKIN).all(1) & ~fcloak & ~inc[pv].any(1))[0]
bvh = BVHTree.FromPolygons([Vector(v) for v in rest], [tuple(int(i) for i in pv[f]) for f in skinf])
for i in np.nonzero(inc)[0]:
    hit = bvh.find_nearest(Vector(rest[i]))
    f = skinf[hit[2]]; bw = poly_3d_calc([Vector(rest[j]) for j in pv[f]], hit[0])
    Wt[i] = sum(bb * W0[j] for j, bb in zip(pv[f], bw))
print("STRIPS %s: %d pieces (%s points) take the arm skin's weights" % (s, len(strips), ", ".join(str((root == rt).sum()) for rt in strips)))

# write back: at most 4 bones a point
chg = np.nonzero(np.abs(Wt - W0).max(1) > 1e-4)[0]
for i in chg:
    w = Wt[i]; keep = np.argsort(-w)[:4]; w2 = np.zeros_like(w); w2[keep] = w[keep]; w2 /= w2.sum()
    for g in np.nonzero((w2 > 0) | (W0[i] > 0))[0]:
        if w2[g] > 1e-4: groups[g].add([int(i)], float(w2[g]), 'REPLACE')
        else: groups[g].remove([int(i)])
me.update()
print("CHANGED %d points" % len(chg))
play("AFTER ")
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
