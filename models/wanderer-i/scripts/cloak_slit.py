# The inner cloak seen through a slit in the outer cloak, on the back of his left shoulder: lit and painted as the
# outer cloak there. The shape is not changed.
# Why: the user, 2026-10-07: "do you see this black spot on his arm?" (the back of his left shoulder, in the game).
# Measured: a small loose strip (STRIP: 32 points, 3 x 8 cm) floats about 2 cm off the cloak there. Behind it, the
# outer cloak has a slit, and through it the inner layer shows (HOST); it gapes wider when he runs. In the game the
# slit was black: the inner layer's light normals point in, toward his body, and the game lights both sides of
# cloth by them (lit.gdshaderinc, GLTF). Shown in the game: with the texture only (no light) the black was gone; a
# debug export with each piece its own colour named the pieces under the black pixels (the inner layer, the strip's
# edge, small slivers at the slit). Tried first (not used): the strip removed (the whole slit showed); the paint alone
# (no change in the game); the faces turned round (closer, but specks stayed).
# How: the light normals (see below), and the paint: the inner layer's whole island is painted pale grey-green, so
# its texels within NEAR of the strip each take the colour of the nearest place on the outer cloak over it (other
# pieces near the strip, at least OUT further out than the inner layer), so the slit matches the cloak round it.
# The gutter next to them takes their colour too.
#   blender -b wanderer-i.blend --python cloak_slit.py -- OUT.blend [X,Y,Z]   (X,Y,Z: another strip's place)
import bpy, sys, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc
ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
SEED = (0.28, 0.06, 1.37)   # the strip (mesh space, rest): the left shoulder's
if len(ARGS) > 1: SEED = tuple(float(x) for x in ARGS[1].split(","))   # the right shoulder's: -0.334,-0.066,1.344 (the user, 2026-10-08: "rips in his fabric" in the dash attack)
LIGHT_NEAR = float(ARGS[2]) if len(ARGS) > 2 else None   # m: the light normals' reach round the strip (else NEAR; the right shoulder's slits run 15 cm)
NEAR = 0.04     # m
OUT_GAP = 0.002 # m
PAD = 4         # texels
SLIVER = 100    # points: a small piece at the slit
PIECE_BIG = 300 # points: the outer cloak's pieces are this big or bigger
REACH = 0.04    # m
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
small = np.array([size[int(r)] < 100 for r in root])
d = np.linalg.norm(co - np.array(SEED), axis=1); d[~small] = 1e9; STRIP = int(root[int(d.argmin())])
me.calc_loop_triangles(); nt = len(me.loop_triangles)
tv = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("vertices", tv); tv = tv.reshape(-1, 3)
tl = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("loops", tl); tl = tl.reshape(-1, 3)
uv = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
tr = root[tv[:, 0]]; tri = co[tv]; cen = tri.mean(1)
nrm = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]); nrm /= np.maximum(np.linalg.norm(nrm, axis=1), 1e-12)[:, None]
sv = co[root == STRIP]; st = np.nonzero(tr == STRIP)[0]
print("STRIP piece %d: %d points, %.1f mm from the seed; mean (%+.3f %+.3f %.3f)" % (STRIP, size[STRIP], d.min() * 1000, *sv.mean(0)))
# the inner layer: what rays from the strip's faces, inwards, meet first
others = np.nonzero(tr != STRIP)[0]
bvh = BVHTree.FromPolygons([Vector(p) for p in co], [tuple(int(i) for i in tv[t]) for t in others])
hosts = {}
for t in st:
    h = bvh.ray_cast(Vector(cen[t] - nrm[t] * 5e-4), Vector(-nrm[t]), 0.05)
    if h[0] is not None: r = int(tr[others[h[2]]]); hosts[r] = hosts.get(r, 0) + 1
HOST = max(hosts, key=hosts.get)
outward = nrm[st].mean(0); outward /= np.linalg.norm(outward)   # (the strip's faces face out)
dist = lambda c: np.linalg.norm(sv[None, :, :] - c[:, None, :], axis=2).min(1)
ht = np.nonzero(tr == HOST)[0]; near = ht[dist(cen[ht]) < NEAR]
print("HOST piece %d (%d points): %d faces, %d within %.0f cm of the strip" % (HOST, size[HOST], len(ht), len(near), NEAR * 100))
# the outer cloak round the slit: faces of other pieces near the strip, further out than the inner layer
hb = BVHTree.FromPolygons([Vector(p) for p in co], [tuple(int(i) for i in tv[t]) for t in near])
cand = np.nonzero((tr != STRIP) & (tr != HOST) & (dist(cen) < NEAR * 1.5))[0]
outer = []
for t in cand:
    loc = hb.find_nearest(Vector(cen[t]))[0]
    if loc is not None and np.dot(cen[t] - np.array(loc), outward) > OUT_GAP: outer.append(t)
outer = np.array(outer); op = {}
for t in outer: op[int(tr[t])] = op.get(int(tr[t]), 0) + 1
print("OUTER faces %d, by piece %s" % (len(outer), {k: (v, size[k]) for k, v in sorted(op.items(), key=lambda x: -x[1])}))
ob = BVHTree.FromPolygons([Vector(p) for p in co], [tuple(int(i) for i in tv[t]) for t in outer])
im = bpy.data.images["texture_0.001"]; W, H = im.size; px = np.empty(W * H * 4, np.float32); im.pixels.foreach_get(px); px = px.reshape(H, W, 4)
def sample(u, v):   # bilinear
    x = u * W - 0.5; y = v * H - 0.5; x0 = int(np.floor(x)); y0 = int(np.floor(y)); fx = x - x0; fy = y - y0
    g = lambda yy, xx: px[min(max(yy, 0), H - 1), min(max(xx, 0), W - 1)]
    return (g(y0, x0) * (1 - fx) + g(y0, x0 + 1) * fx) * (1 - fy) + (g(y0 + 1, x0) * (1 - fx) + g(y0 + 1, x0 + 1) * fx) * fy
new = px.copy(); done = np.zeros((H, W), bool); far = []
for t in near:
    p = uv[tl[t]] * [W, H] - 0.5
    x0, x1 = max(int(np.floor(p[:, 0].min())), 0), min(int(np.ceil(p[:, 0].max())), W - 1)
    y0, y1 = max(int(np.floor(p[:, 1].min())), 0), min(int(np.ceil(p[:, 1].max())), H - 1)
    A, B, C = p; den = (B[1] - C[1]) * (A[0] - C[0]) + (C[0] - B[0]) * (A[1] - C[1])
    if abs(den) < 1e-12: continue
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            l0 = ((B[1] - C[1]) * (x - C[0]) + (C[0] - B[0]) * (y - C[1])) / den; l1 = ((C[1] - A[1]) * (x - C[0]) + (A[0] - C[0]) * (y - C[1])) / den
            if min(l0, l1, 1 - l0 - l1) < -0.02: continue
            pos = tri[t, 0] * l0 + tri[t, 1] * l1 + tri[t, 2] * (1 - l0 - l1)
            loc, _, fi, dd = ob.find_nearest(Vector(pos)); far.append(dd)
            q = outer[fi]; w = poly_3d_calc([Vector(c) for c in tri[q]], loc); u2 = sum(uv[tl[q, k]] * w[k] for k in range(3))
            new[y, x, :3] = sample(u2[0], u2[1])[:3]; done[y, x] = True
print("TEXELS painted %d; the outer cloak was %.1f mm away (median), %.1f mm at most" % (done.sum(), np.median(far) * 1000, np.max(far) * 1000))
# the gutter: texels on no face, next to painted ones, take the painted colour (so the edges do not bleed pale)
anyf = np.zeros((H, W), bool)
ys, xs = np.nonzero(done); bx0, bx1, by0, by1 = xs.min() - PAD - 2, xs.max() + PAD + 3, ys.min() - PAD - 2, ys.max() + PAD + 3
tb = uv[tl] * [W, H]
box = np.nonzero((tb[:, :, 0].max(1) >= bx0) & (tb[:, :, 0].min(1) <= bx1) & (tb[:, :, 1].max(1) >= by0) & (tb[:, :, 1].min(1) <= by1))[0]
for t in box:
    p = tb[t] - 0.5
    x0, x1 = max(int(np.floor(p[:, 0].min())), 0), min(int(np.ceil(p[:, 0].max())), W - 1)
    y0, y1 = max(int(np.floor(p[:, 1].min())), 0), min(int(np.ceil(p[:, 1].max())), H - 1)
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
    A, B, C = p; den = (B[1] - C[1]) * (A[0] - C[0]) + (C[0] - B[0]) * (A[1] - C[1])
    if abs(den) < 1e-12: continue
    l0 = ((B[1] - C[1]) * (gx - C[0]) + (C[0] - B[0]) * (gy - C[1])) / den; l1 = ((C[1] - A[1]) * (gx - C[0]) + (A[0] - C[0]) * (gy - C[1])) / den
    ins = (l0 >= -0.02) & (l1 >= -0.02) & (1 - l0 - l1 >= -0.02); anyf[gy[ins], gx[ins]] = True
known = done.copy(); g = 0
for _ in range(PAD):
    ys, xs = np.nonzero(~known & ~anyf & (np.roll(known, 1, 0) | np.roll(known, -1, 0) | np.roll(known, 1, 1) | np.roll(known, -1, 1)))
    for y, x in zip(ys.tolist(), xs.tolist()):
        nb = [(y + a, x + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)) if known[y + a, x + b]]
        new[y, x, :3] = np.mean([new[a, b, :3] for a, b in nb], 0)
    known[ys, xs] = True; g += len(ys)
new[..., 3] = px[..., 3]
print("GUTTER texels %d" % g)
im.pixels.foreach_set(new.ravel()); im.update(); im.pack()
# the light normals: each corner of the inner layer (and of the small pieces at the slit: SLIVER points or fewer,
# within NEAR of the strip, the strip too) that is lit facing in (its light normal toward the nearest bone; the
# others keep theirs: a small piece lit right showed a new dark line when it changed) takes the light normal of
# the outer cloak straight out over it (a ray
# along its own light normal, the way away from the nearest bone, to the first face of another big piece within REACH; the corner normals
# there, by where the ray meets; when the ray meets none, the nearest place on it). The game lights both sides of
# cloth by these normals, so the slit is lit as the cloak round it. Corners with no outer cloak in reach, or whose
# place there is lit facing in too (its normal toward the nearest bone), keep theirs.
nl = len(me.loops); stored = np.empty(nl * 3, np.float32); me.corner_normals.foreach_get("vector", stored); stored = stored.reshape(-1, 3)
lv = np.empty(nl, np.int32); me.loops.foreach_get("vertex_index", lv)
ls = np.empty(len(me.polygons), np.int32); me.polygons.foreach_get("loop_start", ls)
lt = np.empty(len(me.polygons), np.int32); me.polygons.foreach_get("loop_total", lt)
pr = root[lv[ls]]
rig = bpy.data.objects["wanderer_rig"]; MI = np.array(m.matrix_world.inverted()) @ np.array(rig.matrix_world)
segs = [(MI[:3, :3] @ np.array(b.head_local) + MI[:3, 3], MI[:3, :3] @ np.array(b.tail_local) + MI[:3, 3]) for b in rig.data.bones if b.use_deform and b.name.startswith("mixamorig:")]
H0 = np.array([s_[0] for s_ in segs]); D0 = np.array([s_[1] - s_[0] for s_ in segs])
def axis_point(c):
    k = np.clip(((c - H0) * D0).sum(1) / np.maximum((D0 * D0).sum(1), 1e-12), 0, 1); q = H0 + D0 * k[:, None]
    return q[np.argmin(np.linalg.norm(c - q, axis=1))]
near_v = np.linalg.norm(sv[None, :, :] - co[:, None, :], axis=2).min(1) < (LIGHT_NEAR or NEAR)
movers = set([HOST, STRIP]) | set(hosts) | set(int(r) for r in np.unique(root[near_v]) if size[int(r)] <= SLIVER)   # (every piece seen behind the strip)
bigp = np.nonzero(np.array([size[int(r)] >= PIECE_BIG and int(r) != HOST for r in pr]))[0]
cen_all = np.empty(len(me.polygons) * 3); me.polygons.foreach_get("center", cen_all); cen_all = cen_all.reshape(-1, 3)
hc = co[root == HOST]; bigp = bigp[np.linalg.norm(cen_all[bigp] - hc.mean(0), axis=1) < np.linalg.norm(hc - hc.mean(0), axis=1).max() + REACH]
tb = BVHTree.FromPolygons([Vector(p) for p in co], [tuple(me.polygons[int(p)].vertices) for p in bigp])
newn = stored.copy(); took = 0; kept = 0; got = {}; near_used = 0
for li in np.nonzero(np.isin(root[lv], list(movers)))[0]:
    p0 = Vector(co[lv[li]]); n0 = Vector(stored[li])
    if np.dot(stored[li], co[lv[li]] - axis_point(co[lv[li]])) > 0: continue   # (lit facing out already: kept)
    sg = -1   # (out: away from the nearest bone)
    best = tb.ray_cast(p0 + n0 * sg * 5e-4, n0 * sg, REACH)
    if best[0] is None:
        nb = tb.find_nearest(p0, REACH)   # (no outer cloak straight out: the nearest place on it)
        if nb[0] is None: kept += 1; continue
        best = (nb[0], nb[1], nb[2], nb[3]); near_used += 1
    q = int(bigp[best[2]]); qs = range(ls[q], ls[q] + lt[q]); w = poly_3d_calc([Vector(co[lv[k]]) for k in qs], best[0])
    n = sum((Vector(stored[k]) * wk for k, wk in zip(qs, w)), Vector())
    if np.dot(np.array(n), co[lv[li]] - axis_point(co[lv[li]])) <= 0:   # (that place is lit facing in too: no help)
        kept += 1; continue
    newn[li] = np.array(n.normalized()); took += 1
    got[int(pr[q])] = got.get(int(pr[q]), 0) + 1
me.normals_split_custom_set([tuple(n) for n in newn]); me.update()
print("LIGHT NORMALS: pieces %s; %d corners took the outer cloak's (%d from the nearest place; from pieces %s), %d kept theirs" % (sorted(movers), took, near_used, got, kept))
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)