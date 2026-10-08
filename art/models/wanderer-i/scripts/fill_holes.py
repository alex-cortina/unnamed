# Small holes in the green cloak closed. Everything round them stays as it was.
# Why: the user, 2026-10-08: "I still see a little there" (light dots on the cloak by his right arm, held out after
# the dash attack); "fill pls". Measured in the game: the dots stayed with the texture only and with the mipmaps off,
# and were the colour of the sand: real holes. The shoulder cloak over his right arm has small holes in it (Meshy's
# ragged cloth; loops of 5-6 cm), with his body behind them most of the time; with the arm out, the sand showed.
# How: in each green piece (its faces' texture olive, as under_skirt.py) of PIECE points or more, a loop of border
# edges shorter than MAXLEN is a hole. It is closed by a fan of faces round one new point in its middle: the new point
# has the mean place, the mean bone weights (at most 4 bones) of the loop; each new face takes the UVs of the cloth
# next to it at the loop and the mean of them in the middle, and is wound as that cloth is (so it faces the same
# way); its corners take the loop's light normals (the middle, their mean). A hole whose loop crosses a UV seam
# (UVs spread more than UV_SPREAD) is left open, and listed.
#   blender -b wanderer-i.blend --python fill_holes.py -- OUT.blend
import bpy, bmesh, sys, colorsys, numpy as np
from collections import defaultdict
OUT = sys.argv[sys.argv.index("--") + 1]
PIECE = 300        # points
MAXLEN = 0.08      # m: a border loop shorter than this is a hole
UV_SPREAD = 0.02   # of the atlas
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
nl = len(me.loops)
cn = np.empty(nl * 3, np.float32); me.corner_normals.foreach_get("vector", cn); cn = cn.reshape(-1, 3)
uvl = me.uv_layers.active; uv = np.empty(nl * 2, np.float32); uvl.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
lv = np.empty(nl, np.int32); me.loops.foreach_get("vertex_index", lv)
npoly = len(me.polygons); ls = np.empty(npoly, np.int32); me.polygons.foreach_get("loop_start", ls); lt = np.empty(npoly, np.int32); me.polygons.foreach_get("loop_total", lt)
# green faces
img = None
for nd in me.materials[0].node_tree.nodes:
    if nd.type == 'TEX_IMAGE' and nd.image and 'normal' not in nd.image.name.lower() and 'metal' not in nd.image.name.lower(): img = nd.image
tw, th = img.size; px = np.empty(tw * th * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(th, tw, 4)[:, :, :3]
x = np.clip((uv[:, 0] % 1) * tw, 0, tw - 1).astype(int); y = np.clip((uv[:, 1] % 1) * th, 0, th - 1).astype(int)
hsv = np.array([colorsys.rgb_to_hsv(*c) for c in px[y, x]])
olive = (hsv[:, 0] * 360 >= 48) & (hsv[:, 0] * 360 < 95) & (hsv[:, 1] > 0.08)
lp = np.repeat(np.arange(npoly), lt); fol = np.zeros(npoly); np.add.at(fol, lp, olive); green_face = fol / lt > 0.5
pr = root[lv[ls]]
gpieces = {int(r) for r in np.unique(pr[green_face]) if size[int(r)] >= PIECE and green_face[pr == r].mean() > 0.5}
# border edges of those pieces: (u, v) in the order its one face uses it, and the loops at u and v in that face
border = {}
cntE = defaultdict(int); info = {}
for p in range(npoly):
    if int(pr[p]) not in gpieces: continue
    for k in range(lt[p]):
        a_, b_ = ls[p] + k, ls[p] + (k + 1) % lt[p]; u, v = int(lv[a_]), int(lv[b_])
        key = (min(u, v), max(u, v)); cntE[key] += 1; info[key] = (u, v, a_, b_)
adj = defaultdict(list)
for key, c in cntE.items():
    if c == 1: u, v, a_, b_ = info[key]; adj[u].append(key); adj[v].append(key)
seen = set(); holes = []; skipped = []
for s in list(adj):
    if s in seen: continue
    comp = set(); st = [s]
    while st:
        q = st.pop()
        if q in comp: continue
        comp.add(q)
        for key in adj[q]: st.extend(key)
    seen |= comp
    keys = {key for q in comp for key in adj[q]}
    L = sum(np.linalg.norm(co[a] - co[b]) for a, b in keys)
    if L >= MAXLEN: continue
    loopsuv = np.array([uv[info[k][2]] for k in keys] + [uv[info[k][3]] for k in keys])
    if np.ptp(loopsuv, 0).max() > UV_SPREAD: skipped.append((L, co[list(comp)].mean(0))); continue
    holes.append((L, keys, comp))
print("GREEN pieces: %d; holes (border loops < %.0f cm): %d to fill, %d left open (cross a UV seam)" % (len(gpieces), MAXLEN * 100, len(holes), len(skipped)))
for L, c in skipped[:10]: print("   left open: loop %.1f cm at (%+.3f %+.3f %.3f)" % (L * 100, *c))
G = len(m.vertex_groups); Wt = np.zeros((nv, G), np.float32)
for v in me.vertices:
    for g in v.groups: Wt[v.index, g.group] = g.weight
# keep every old corner's normal (by face and point), then add the fans
old = {(int(p), int(lv[li])): cn[li] for p in range(npoly) for li in range(ls[p], ls[p] + lt[p])}
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
uvb = bm.loops.layers.uv.active; dl = bm.verts.layers.deform.verify()
fills = []   # (new face, its corners' light normals)
added = 0
for L, keys, comp in holes:
    comp = list(comp); c = co[comp].mean(0)
    w = Wt[comp].mean(0); k4 = np.argsort(-w)[:4]; s4 = w[k4].sum()
    nvtx = bm.verts.new(c); bm.verts.index_update(); bm.verts.ensure_lookup_table()
    for g in k4:
        if w[g] > 1e-4: nvtx[dl][int(g)] = float(w[g] / s4)
    cuv = np.mean([uv[info[k][2]] for k in keys] + [uv[info[k][3]] for k in keys], 0)
    cnorm = np.mean([cn[info[k][2]] for k in keys] + [cn[info[k][3]] for k in keys], 0); cnorm /= max(np.linalg.norm(cnorm), 1e-9)
    for k in keys:
        u, v, a_, b_ = info[k]
        f = bm.faces.new((bm.verts[v], bm.verts[u], nvtx))   # (the cloth uses u->v; the new face v->u: wound alike)
        f.loops[0][uvb].uv = tuple(uv[b_]); f.loops[1][uvb].uv = tuple(uv[a_]); f.loops[2][uvb].uv = tuple(cuv)
        f.material_index = 0; f.smooth = True
        fills.append((f, (cn[b_], cn[a_], cnorm))); added += 1
bm.faces.index_update()
cmap = {f.index: ns for f, ns in fills}
bm.to_mesh(me); bm.free(); me.update()
# the light normals: old corners as they were, new corners from the loop
nl2 = len(me.loops); out = np.zeros((nl2, 3), np.float32)
for p in me.polygons:
    if p.index in cmap:
        for k, li in enumerate(p.loop_indices): out[li] = cmap[p.index][k]
    else:
        for li in p.loop_indices: out[li] = old[(p.index, me.loops[li].vertex_index)]
me.normals_split_custom_set([tuple(n) for n in out]); me.update()
print("FILLED %d holes with %d faces; the mesh now %d points, %d faces" % (len(holes), added, len(me.vertices), len(me.polygons)))
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
