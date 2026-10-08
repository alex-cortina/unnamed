# Cloak pieces lit from the wrong side turned round: a piece of the upper body that the cameras see from its back
# (against its light normals) in more than BACK_SHARE of the views gets all its corner normals turned round. The
# shape is not changed.
# Why: the user, 2026-10-07: dark marks on the cloak over his right arm, "when he runs, you can see it really badly".
# Measured in the game: a debug material showing red where a surface is lit from its back (the game lights both
# sides of cloth by the corner normals: lit.gdshaderinc, GLTF) put red ticks there, and a debug export with each
# piece its own colour (the colour grade hidden) named the pieces under them. The front piece of the right shoulder
# cloak (764 faces) is seen from its back in 93% of the views: its normals point in. Tried first (not used): every
# green corner near the shoulder whose normal points toward the nearest bone turned out (half the cloak counted as
# "in", and two of three views got more red).
# How: in the VIEW clips (every 8th frame), rays from each face of the pieces above Z_MIN toward cameras all round (8
# directions, looking down 38 and 10 degrees) that meet nothing see it from its front or its back (by its light
# normal). Pieces seen from both sides about evenly (cloth that shows both its faces) stay. Then Meshy's small
# patches that lie on bigger cloth (as on the skirt flaps, skirt_flaps.py) and are lit against it take its light:
# tiny dark ticks on the lit cloak.
#   blender -b wanderer-i.blend --python cloak_light.py -- OUT.blend
import bpy, sys, math, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
OUT = sys.argv[sys.argv.index("--") + 1]
Z_MIN = 1.0          # m: pieces whose middle is higher (the shoulders, the hood, the cloak's top)
MIN_POINTS = 20
BACK_SHARE = 0.8
MIN_BACK = 500       # views
VIEW = ("idle", "running", "walking", "slash_dash")
PATCH = 100          # points
TINY = 8             # points
PIECE_BIG = 300      # points
TOUCH = 0.004        # m
m = bpy.data.objects["wanderer"]; me = m.data; rig = bpy.data.objects["wanderer_rig"]; sc = bpy.context.scene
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
polys = [tuple(p.vertices) for p in me.polygons]; npoly = len(polys)
ls = np.empty(npoly, np.int32); me.polygons.foreach_get("loop_start", ls); lt = np.empty(npoly, np.int32); me.polygons.foreach_get("loop_total", lt)
pr = root[[p[0] for p in polys]]
want = [int(r) for r in ids if size[int(r)] >= MIN_POINTS and co[root == r][:, 2].mean() > Z_MIN]
# small patches (PATCH points or fewer, at least half of their points within TOUCH of a piece of PIECE_BIG points or
# more), looked at too
from mathutils.interpolate import poly_3d_calc
big = np.array([size[int(r)] >= PIECE_BIG for r in root])
bigf = np.nonzero(big[[p[0] for p in polys]])[0]
bb = BVHTree.FromPolygons([Vector(p) for p in co], [polys[k] for k in bigf])
host = {}
for i in np.nonzero(~big)[0]:
    loc, _, fi, d = bb.find_nearest(Vector(co[i]), TOUCH)
    if loc is not None: host[int(i)] = (int(bigf[fi]), loc)
onp = {}
for i in host: onp[int(root[i])] = onp.get(int(root[i]), 0) + 1
lying = {r for r, n in onp.items() if size[r] <= PATCH and n >= 0.5 * size[r]}
# and the tiny loose pieces of the upper body that lie on no cloth (TINY points or fewer: squares Meshy left in the
# shoulders' slits, light tear lines in the dash attack, the user 2026-10-08)
tiny = {int(r) for r in ids if size[int(r)] <= TINY and int(r) not in lying and co[root == r][:, 2].mean() > Z_MIN}
cand = np.nonzero(np.isin(pr, want) | np.isin(pr, list(lying)) | np.isin(pr, list(tiny)))[0]
dirs = [np.array([math.cos(math.radians(el)) * math.sin(2 * math.pi * k / 8), -math.cos(math.radians(el)) * math.cos(2 * math.pi * k / 8), math.sin(math.radians(el))]) for el in (38, 10) for k in range(8)]
F = np.zeros(npoly, np.int64); Bk = np.zeros(npoly, np.int64)
rig_at = rig.matrix_basis.copy()   # (slash_dash moves the rig object itself: put back after)
for an in VIEW:
    act = bpy.data.actions[an]; rig.animation_data.action = act; rig.animation_data.action_slot = act.slots[0]
    f0, f1 = [int(round(x)) for x in act.frame_range]
    for f in range(f0, f1 + 1, 8):
        sc.frame_set(f); dg = bpy.context.evaluated_depsgraph_get(); ev = m.evaluated_get(dg); em = ev.to_mesh()
        c = np.empty(nv * 3); em.vertices.foreach_get("co", c); c = c.reshape(-1, 3)
        cn = np.empty(len(em.loops) * 3, np.float32); em.corner_normals.foreach_get("vector", cn); cn = cn.reshape(-1, 3); ev.to_mesh_clear()
        eb = BVHTree.FromPolygons([Vector(p) for p in c], polys)
        for p in cand:
            ctr = c[list(polys[p])].mean(0); ln = cn[ls[p]:ls[p] + lt[p]].mean(0)
            for dv in dirs:
                h = eb.ray_cast(Vector(ctr + dv * 4e-4), Vector(dv), 3.0)
                if h[0] is None or h[2] == p:
                    if np.dot(dv, ln) > 0: F[p] += 1
                    else: Bk[p] += 1
rig.animation_data.action = None
for pb in rig.pose.bones: pb.matrix_basis.identity()
sc.frame_set(1); rig.matrix_basis = rig_at; bpy.context.view_layer.update()
nl = len(me.loops); stored = np.empty(nl * 3, np.float32); me.corner_normals.foreach_get("vector", stored); stored = stored.reshape(-1, 3)
turned = []
for r in want:
    fs = cand[pr[cand] == r]; f, b = int(F[fs].sum()), int(Bk[fs].sum())
    if b >= MIN_BACK and b > BACK_SHARE * (f + b):
        turned.append(r)
        for p in fs: stored[ls[p]:ls[p] + lt[p]] *= -1
        print("  TURNED piece %d (%d points, middle (%+.2f %+.2f %.2f)): seen from its front %d, from its back %d" % (r, size[r], *co[root == r].mean(0), f, b))
print("CLOAK LIGHT: %d pieces looked at, %d turned" % (len(want), len(turned)))
# the faces of the patches seen more from their back than their front: each corner lit against the cloth under it
# (its light normal the other way to the cloth's there) takes the cloth's. Face by face: a patch seen from its front
# can still show its rim's faces from their back (light tear lines on the right shoulder in the dash attack, the
# user, 2026-10-08). (Every patch lit against its cloth, seen or not, made new dark lines on the cloak's edges:
# patches there show both their sides.)
lv = np.empty(nl, np.int32); me.loops.foreach_get("vertex_index", lv)
pfaces = [p for p in cand if int(pr[p]) in lying and Bk[p] > F[p]]
seen_back = {int(pr[p]) for p in pfaces}
small_c = np.concatenate([np.arange(ls[p], ls[p] + lt[p]) for p in pfaces]) if pfaces else np.zeros(0, np.int64)
fixed = 0; pf = set()
for li in small_c:
    i = int(lv[li])
    if i not in host: continue
    q, loc = host[i]; qs = range(ls[q], ls[q] + lt[q]); w = poly_3d_calc([Vector(co[polys[q][k]]) for k in range(lt[q])], loc)
    n = np.array(sum((Vector(stored[k]) * wk for k, wk in zip(qs, w)), Vector()).normalized())
    if np.dot(n, stored[li]) < 0: stored[li] = n; fixed += 1; pf.add(int(root[i]))
print("PATCHES lying on bigger cloth: %d; their faces seen more from the back: %d (in %d patches); corners lit against the cloth, given its light: %d (in %d patches)" % (len(lying), len(pfaces), len(seen_back), fixed, len(pf)))
# the tiny loose pieces: each face seen more from its back than its front has its light turned round
tf = [p for p in cand if int(pr[p]) in tiny and Bk[p] > F[p]]
for p in tf: stored[ls[p]:ls[p] + lt[p]] *= -1
print("TINY loose pieces of the upper body: %d; faces seen more from the back, light turned round: %d (in %d pieces)" % (len(tiny), len(tf), len({int(pr[p]) for p in tf})))
me.normals_split_custom_set([tuple(n) for n in stored]); me.update()
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
