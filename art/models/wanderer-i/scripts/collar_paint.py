# The cloak's collar (the dish the hood sits in, back and sides of the neck) repainted in the cloak's own green.
# Why: Meshy's texture has the hood's dark brown painted onto the cloak there (a dark ring and blob under the hood,
# a tan band beside it, and small blocks of stray colour); it is in Meshy's own file (meshy-hooded-wanderer.glb, the
# same texture pixel for pixel), not from our build. Seen from the game camera it reads as black bleeding onto the
# cloak (the user's report, 2026-10-03).
# How: every texel of the collar region gets its place on the body. Of the texels that can be seen from outside
# (rays from 17 directions), the hood is the dark patch connected to the hood's top; the stain is everything
# connected to the dark blob at the back that is darker than the cloak (BAD_SHARE of its brightness) and is not the
# hood, plus a small margin (the speckled border). The stain is filled with the colours of the clean cloak around it,
# spread smoothly over the surface (a harmonic fill on a 2 mm grid). Nothing else in the texture changes.
# A few small faces there have stray UVs (they show hood colour from elsewhere in the texture): they are pointed at
# a repainted texel.
# MODE specks (run after the first repair, and after uv_gutters.py, which gave every face its own texels): the small
# dark spots still left in the repaired collar (faces that had borrowed the hood's texels) are painted the same way:
# every dark patch in the collar (SPECK_BOX) that can be seen and is not the hood.
#   blender -b wanderer-i.blend --python collar_paint.py -- MODE [OUT.blend] [PICTURES_DIR]
#   MODE: debug | fix | before | specksdebug | specks
import bpy, numpy as np, sys, math, time
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
args = sys.argv[sys.argv.index("--") + 1:]
MODE = args[0]; OUT = args[1] if len(args) > 1 else ""
SCR = args[2] if len(args) > 2 else ""          # (a folder for check pictures)
BAD_SHARE = float(args[3]) if len(args) > 3 else 0.87   # the stain: darker than this share of the cloak's brightness
VOX = 0.0015         # metres: the grid the patches are connected on
FILLVOX = 0.002
MARGIN = 0.010       # metres the stain is grown by (its speckled border, and the pale patches inside it)
HID_MARGIN = 0.003   # ... and for texels that cannot be seen (beside the hood they may be the hood's)
STRAY_LUM = 0.015    # a stray face (its texels belong to another place on the body) is moved when its colour is this far from the fill
STRAY_FAR = 0.006    # metres from the face to the place its texel belongs to: further is "another place"
Y_MIN = float(args[4]) if len(args) > 4 else -0.12   # only behind this (the back and sides of the neck)
SEED_PIX = (800, 560)   # in the back view (38 degrees down): the middle of the dark blob
HOOD_Z = 1.68
VIEW_C = Vector((0.0, 0.045, 1.59)); VIEW_S = 0.45; RW, RH = 1600, 1200

m = bpy.data.objects["wanderer"]; me = m.data
rig = bpy.data.objects["wanderer_rig"]
if rig.animation_data: rig.animation_data.action = None
for pb in rig.pose.bones:
    pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
bpy.context.view_layer.update()
MW = np.array(m.matrix_world)
nv = len(me.vertices); co = np.empty(nv * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3) @ MW[:3, :3].T + MW[:3, 3]
me.calc_loop_triangles(); nt = len(me.loop_triangles)
tv = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("vertices", tv); tv = tv.reshape(-1, 3).astype(np.int64)
tl = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("loops", tl); tl = tl.reshape(-1, 3).astype(np.int64)
uv = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
img = bpy.data.images["texture_0.001"]; W, H = img.size
px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)
LW = np.array([0.2126, 0.7152, 0.0722])

# ---- texel -> surface
t0 = time.time()
P = co[tv]; U = uv[tl] * [W, H]; cen = P.mean(1)
sel = np.nonzero((cen[:, 2] > 1.40) & (cen[:, 2] < 1.74) & (cen[:, 1] > -0.14) & (np.abs(cen[:, 0]) < 0.30))[0]
TY, TX, POS, INS, TRI = [], [], [], [], []
for t in sel:
    a, b, c = U[t]
    x0, x1 = int(np.floor(min(a[0], b[0], c[0]) - 1)), int(np.ceil(max(a[0], b[0], c[0]) + 1))
    y0, y1 = int(np.floor(min(a[1], b[1], c[1]) - 1)), int(np.ceil(max(a[1], b[1], c[1]) + 1))
    d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if x1 - x0 > 600 or y1 - y0 > 600 or abs(d) < 1e-9: continue
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
    w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
    w2 = 1 - w0 - w1
    e = 1.5 / max(1e-6, np.sqrt(abs(d)))   # (also the texels within about a texel of the triangle: the sampler reaches them)
    near = (w0 > -e) & (w1 > -e) & (w2 > -e)
    if not near.any(): continue
    w = np.stack([w0[near], w1[near], w2[near]], 1)
    INS.append(w.min(1) >= 0)
    w = np.clip(w, 0, 1); w /= w.sum(1, keepdims=True)
    TY.append(gy[near].astype(np.int64)); TX.append(gx[near].astype(np.int64)); POS.append(w @ P[t]); TRI.append(np.full(int(near.sum()), t))
ty, tx, pos, ins, tri = np.concatenate(TY), np.concatenate(TX), np.concatenate(POS), np.concatenate(INS), np.concatenate(TRI)
ok = (ty >= 0) & (ty < H) & (tx >= 0) & (tx < W); ty, tx, pos, ins, tri = ty[ok], tx[ok], pos[ok], ins[ok], tri[ok]
# one surface point per texel: the triangle that really covers it, else a neighbour's (edge padding)
order = np.argsort(~ins, kind="stable"); ty, tx, pos, ins, tri = ty[order], tx[order], pos[order], ins[order], tri[order]
_, first = np.unique(ty * W + tx, return_index=True); ty, tx, pos, ins, tri = ty[first], tx[first], pos[first], ins[first], tri[first]
col = px[ty, tx, :3].astype(np.float64); lum = col @ LW
print("TEXELS %d (%d inside a triangle)  %.1fs" % (len(ty), ins.sum(), time.time() - t0))

# ---- what can be seen from outside
bvh = BVHTree.FromPolygons([Vector(v) for v in co], [tuple(int(i) for i in t) for t in tv])
dirs = [Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p))) for p in (math.radians(38), math.radians(62)) for y in [k * math.pi / 4 for k in range(8)]] + [Vector((0, 0, 1))]
t0 = time.time(); vis = np.zeros(len(pos), bool)
for d in dirs:
    todo = np.nonzero(~vis)[0]; dn = np.array(d)
    org = pos[todo] + dn * 0.0006
    for i, o in zip(todo, org):
        if bvh.ray_cast(Vector(o), d)[0] is None: vis[i] = True
print("VISIBLE %d of %d  %.1fs" % (vis.sum(), len(vis), time.time() - t0))

# ---- thresholds, measured: the cloak's brightness (the mantle below the collar), the hood's, the tan band's
def pix_ray(u, v):
    d = Vector((0, math.cos(math.radians(38)), math.sin(math.radians(38))))
    q = (-d).to_track_quat('-Z', 'Y'); r = q @ Vector((1, 0, 0)); up = q @ Vector((0, 1, 0))
    o = VIEW_C + d * 4 + r * ((u - RW / 2) * VIEW_S / RW) + up * ((RH / 2 - v) * VIEW_S / RW)
    return np.array(bvh.ray_cast(o, -d)[0])
tree = KDTree(len(pos))
for i, p in enumerate(pos): tree.insert(Vector(p), i)
tree.balance()
def lum_at(u, v, r=0.004):
    h = pix_ray(u, v); idx = [i for (_, i, _) in tree.find_range(Vector(h), r)]
    return float(np.median(lum[idx])), h
cloak = np.median([lum_at(u, v)[0] for (u, v) in ((700, 900), (300, 600), (1300, 600), (900, 950), (500, 900))])
hood = np.median([lum_at(u, v)[0] for (u, v) in ((800, 150), (600, 120), (1000, 120))])
tan = np.median([lum_at(u, v)[0] for (u, v) in ((700, 380), (750, 400), (1150, 330))])
blob, seed = lum_at(*SEED_PIX)
LUM_BAD = cloak * BAD_SHARE
LUM_HOOD = (max(hood, blob) + tan) / 2
SPECKS = MODE.startswith("specks")
SPECK_BOX = (np.array([-0.19, -0.15, 1.505]), np.array([0.19, 0.035, 1.67]))   # the collar repaired by MODE fix, and a little more
if SPECKS:   # (the stain is gone, so its measures are too: the first repair's numbers)
    LUM_BAD, LUM_HOOD, MARGIN = 0.28, 0.226, 0.004
print("LUM cloak %.3f hood %.3f tan band %.3f blob %.3f -> stain below %.3f, dark below %.3f; seed %s" % (cloak, hood, tan, blob, LUM_BAD, LUM_HOOD, np.round(seed, 3)))

# ---- connected patches on a grid
def components(mask, vox):
    """Labels per texel (-1 outside mask): texels in the same or touching grid cells are one patch."""
    idx = np.nonzero(mask)[0]; key = np.floor(pos[idx] / vox).astype(np.int64)
    cells, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.ravel()
    look = {tuple(c): k for k, c in enumerate(cells.tolist())}
    par = list(range(len(cells)))
    def find(a):
        while par[a] != a:
            par[a] = par[par[a]]; a = par[a]
        return a
    offs = [(i, j, k) for i in (-1, 0, 1) for j in (-1, 0, 1) for k in (-1, 0, 1) if (i, j, k) > (0, 0, 0)]
    for k, c in enumerate(cells.tolist()):
        for o in offs:
            j = look.get((c[0] + o[0], c[1] + o[1], c[2] + o[2]))
            if j is not None:
                a, b = find(k), find(j)
                if a != b: par[b] = a
    root = np.array([find(k) for k in range(len(cells))])
    lab = np.full(len(pos), -1, np.int64); lab[idx] = root[inv]
    return lab
t0 = time.time()
dark = vis & (lum < LUM_HOOD)
dl = components(dark, VOX)
hood_labs = np.unique(dl[dark & (pos[:, 2] > HOOD_Z)])
is_hood = np.isin(dl, hood_labs) & dark
near_seed = [i for (_, i, _) in tree.find_range(Vector(seed), 0.006)]
seed_labs = np.unique(dl[near_seed]); seed_labs = seed_labs[seed_labs >= 0]
print("DARK patches %d; hood %d texels; the blob's patch is %s the hood's  %.1fs" % (len(np.unique(dl)) - 1, is_hood.sum(), "PART OF" if np.isin(seed_labs, hood_labs).any() else "apart from", time.time() - t0))
cand = vis & ~is_hood & (lum < LUM_BAD) & (pos[:, 1] > Y_MIN)
cl = components(cand, VOX)
sl = np.unique(cl[near_seed]); sl = sl[sl >= 0]
bad = np.isin(cl, sl) & cand
if SPECKS:
    bad = cand & (pos >= SPECK_BOX[0]).all(1) & (pos <= SPECK_BOX[1]).all(1)
    for lab in np.unique(cl[bad]):
        one = bad & (cl == lab)
        print("SPECK %5d texels at %s, brightness %.2f" % (one.sum(), np.round(pos[one].mean(0), 3), lum[one].mean()))
if not bad.any():
    if MODE != "before": sys.exit("no stain found")
    bad[near_seed[:1]] = True   # (MODE before only makes pictures; the steps below need one texel)
print("STAIN %d texels, bbox %s %s" % (bad.sum(), np.round(pos[bad].min(0), 3), np.round(pos[bad].max(0), 3)))
# grow by MARGIN (the speckled border; hidden texels beside the stain too), never into the hood
bt = KDTree(int(bad.sum()))
for k, i in enumerate(np.nonzero(bad)[0]): bt.insert(Vector(pos[i]), k)
bt.balance()
ht = KDTree(max(1, int(is_hood.sum())))
for k, i in enumerate(np.nonzero(is_hood)[0]): ht.insert(Vector(pos[i]), k)
ht.balance()
lo, hi = pos[bad].min(0) - MARGIN, pos[bad].max(0) + MARGIN
box = np.nonzero(~bad & ~is_hood & (pos >= lo).all(1) & (pos <= hi).all(1))[0]
grow = np.zeros(len(pos), bool)
for i in box:
    p = Vector(pos[i]); d = bt.find(p)[2]
    if (d < MARGIN and vis[i]) or (d < HID_MARGIN and ht.find(p)[2] > 2 * HID_MARGIN): grow[i] = True
bad2 = bad | grow
print("GROWN to %d texels" % bad2.sum())

# ---- fill: the clean cloak's colours spread over the stain (harmonic, on a grid)
src = vis & ~bad2 & ~is_hood & (lum >= LUM_BAD) & (pos >= lo - 0.02).all(1) & (pos <= hi + 0.02).all(1)
keyb = np.floor(pos[bad2] / FILLVOX).astype(np.int64); cb = np.unique(keyb, axis=0)
keys = np.floor(pos[src] / FILLVOX).astype(np.int64); cs, invs = np.unique(keys, axis=0, return_inverse=True); invs = invs.ravel()
scol = np.zeros((len(cs), 3)); np.add.at(scol, invs, col[src]); scol /= np.bincount(invs, minlength=len(cs))[:, None]
look = {tuple(c): k for k, c in enumerate(cb.tolist())}
slook = {tuple(c): k for k, c in enumerate(cs.tolist()) if tuple(c) not in look}
offs = [(i, j, k) for i in (-1, 0, 1) for j in (-1, 0, 1) for k in (-1, 0, 1) if (i, j, k) != (0, 0, 0)]
NB = np.full((len(cb), 26), -1, np.int64); FIX = np.zeros((len(cb), 3)); NF = np.zeros(len(cb))
for k, c in enumerate(cb.tolist()):
    for n, o in enumerate(offs):
        q = (c[0] + o[0], c[1] + o[1], c[2] + o[2])
        j = look.get(q)
        if j is not None: NB[k, n] = j
        else:
            s = slook.get(q)
            if s is not None: FIX[k] += scol[s]; NF[k] += 1
val = np.tile(np.median(col[src], 0), (len(cb), 1)); has = NB >= 0; cnt = has.sum(1) + NF
t0 = time.time()
for it in range(4000):
    new = (np.where(has[:, :, None], val[np.clip(NB, 0, None)], 0).sum(1) + FIX) / np.maximum(cnt, 1)[:, None]
    new[cnt == 0] = val[cnt == 0]
    delta = np.abs(new - val).max(); val = new
    if delta < 2e-5: break
print("FILL %d cells, %d with clean cloak beside them, %d sweeps, last step %.6f  %.1fs" % (len(cb), int((NF > 0).sum()), it + 1, delta, time.time() - t0))
ft = KDTree(len(cb))
for k, c in enumerate(cb): ft.insert(Vector((c + 0.5) * FILLVOX), k)
ft.balance()
newcol = np.empty((int(bad2.sum()), 3))
for n, i in enumerate(np.nonzero(bad2)[0]):
    f = ft.find_n(Vector(pos[i]), 8)
    w = np.array([1.0 / (d * d + 1e-8) for (_, _, d) in f]); newcol[n] = (w[:, None] * val[[k for (_, k, _) in f]]).sum(0) / w.sum()
print("NEW colour mean %s (cloak around it %s; the stain was %s)" % (np.round(newcol.mean(0), 3), np.round(np.median(col[src], 0), 3), np.round(col[bad2].mean(0), 3)))

out = px.copy()
if MODE == "before":
    pass
elif MODE in ("debug", "specksdebug"):
    out[ty[is_hood], tx[is_hood], :3] = [0, 1, 1]
    out[ty[grow], tx[grow], :3] = [1, 1, 0]
    out[ty[bad], tx[bad], :3] = [1, 0, 1]
else:
    out[ty[bad2], tx[bad2], :3] = newcol
if MODE == "specks":
    # whole faces that still show dark (some lie right on top of another face, so the rays above took them for hidden):
    # every texel of such a face takes the clean cloak's colour beside it
    si = np.nonzero(src)[0]; st = KDTree(len(si))
    for k, i in enumerate(si): st.insert(Vector(pos[i]), k)
    st.balance()
    B12 = np.random.default_rng(0).dirichlet((1, 1, 1), 12); nface = 0
    for t in sel[(cen[sel] >= SPECK_BOX[0]).all(1) & (cen[sel] <= SPECK_BOX[1]).all(1)]:
        q = B12 @ U[t]; l = out[np.clip(q[:, 1].astype(int), 0, H - 1), np.clip(q[:, 0].astype(int), 0, W - 1), :3] @ LW
        if (l < LUM_BAD).mean() < 0.15: continue
        c = Vector(cen[t])
        if ht.find(c)[2] < 0.004: continue                                   # (the hood's edge)
        if not any(bvh.ray_cast(c + d * 0.002, d)[0] is None for d in dirs): continue
        near = st.find_n(c, 24)
        if not near or near[0][2] > 0.02: continue
        fill = col[si[[k for (_, k, _) in near]]].mean(0)
        a_, b_, c_ = U[t]
        x0, x1 = int(np.floor(min(a_[0], b_[0], c_[0]) - 1)), int(np.ceil(max(a_[0], b_[0], c_[0]) + 1))
        y0, y1 = int(np.floor(min(a_[1], b_[1], c_[1]) - 1)), int(np.ceil(max(a_[1], b_[1], c_[1]) + 1))
        dd = (b_[1] - c_[1]) * (a_[0] - c_[0]) + (c_[0] - b_[0]) * (a_[1] - c_[1])
        if abs(dd) < 1e-9: continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        w0 = ((b_[1] - c_[1]) * (gx - c_[0]) + (c_[0] - b_[0]) * (gy - c_[1])) / dd
        w1 = ((c_[1] - a_[1]) * (gx - c_[0]) + (a_[0] - c_[0]) * (gy - c_[1])) / dd
        e = 2.0 / max(1e-6, np.sqrt(abs(dd)))
        near_t = (w0 > -e) & (w1 > -e) & (1 - w0 - w1 > -e)
        yy, xx = gy[near_t].astype(int), gx[near_t].astype(int); okk = (yy >= 0) & (yy < H) & (xx >= 0) & (xx < W)
        out[yy[okk], xx[okk], :3] = fill; nface += 1
        print("DARK FACE %d at %s (%d%% dark) painted %s" % (t, np.round(cen[t], 3), 100 * (l < LUM_BAD).mean(), np.round(fill, 2)))
    print("DARK faces painted whole: %d" % nface)
print("CHANGED texels %d of %d" % (int((np.abs(out - px).max(2) > 0).sum()), W * H))
# ---- faces with stray UVs: a few small faces in the stain take their colour from somewhere else in the texture
# (Meshy's unwrap; those texels belong to another part, so they cannot be painted). They get the UV of the nearest
# repainted texel instead (one flat colour: they are a few millimetres across).
if MODE == "fix":
    b2 = np.nonzero(bad2)[0]; b2t = KDTree(len(b2))
    for k, i in enumerate(b2): b2t.insert(Vector(pos[i]), k)
    b2t.balance()
    zone = np.nonzero((cen[sel] >= lo).all(1) & (cen[sel] <= hi).all(1))[0]
    uvs = uv.copy(); stray = 0
    texidx = np.full((H, W), -1, np.int64); texidx[ty, tx] = np.arange(len(ty))
    # (a face whose corners sit in different parts of the texture smears a streak of it: far more texels along an edge
    # than its size on the body has elsewhere)
    e3 = np.linalg.norm(P[sel] - np.roll(P[sel], 1, 1), axis=2); eu = np.linalg.norm(U[sel] - np.roll(U[sel], 1, 1), axis=2)
    dens = eu / np.maximum(e3, 1e-9); med = np.median(dens)
    smear = dict(zip(sel.tolist(), (dens.max(1) > 3 * med).tolist()))
    nsmear = 0
    for t in sel[zone]:
        c = Vector(cen[t]); _, k, d = b2t.find(c)
        if d > 0.012: continue
        if not any(bvh.ray_cast(c + dd * 0.0006, dd)[0] is None for dd in dirs): continue
        q = uv[tl[t]].mean(0); here = out[min(H - 1, int(q[1] * H)), min(W - 1, int(q[0] * W)), :3] @ LW
        own = texidx[min(H - 1, int(q[1] * H)), min(W - 1, int(q[0] * W))]
        if smear[int(t)]:
            uvs[tl[t]] = [(tx[b2[k]] + 0.5) / W, (ty[b2[k]] + 0.5) / H]; stray += 1; nsmear += 1; continue
        if own >= 0 and np.linalg.norm(pos[own] - cen[t]) < STRAY_FAR: continue   # (its own texel: painted above, or the hood's)
        if abs(here - newcol[k] @ LW) > STRAY_LUM:
            uvs[tl[t]] = [(tx[b2[k]] + 0.5) / W, (ty[b2[k]] + 0.5) / H]; stray += 1
    me.uv_layers[0].data.foreach_set("uv", uvs.ravel()); me.update()
    print("STRAY faces given a repainted texel: %d (%d of them smeared; texels per metre, median %.0f)" % (stray, nsmear, med))
img.pixels.foreach_set(out.ravel()); img.update()

if SCR:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sc.display.render_aa = '8'; sh.light = 'FLAT'; sh.color_type = 'TEXTURE'
    sc.render.resolution_x = RW; sc.render.resolution_y = RH
    sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.8, 0.7, 0.5)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'
    def shoot(name, center, scale, pitch, yaw):
        p, y = math.radians(pitch), math.radians(yaw)
        d = Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p)))
        cam.data.ortho_scale = scale; cam.location = center + d * 4
        cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = "%s/%s_%s.png" % (SCR, MODE, name); bpy.ops.render.render(write_still=True)
    for name, (p, y) in {"back38": (38, 180), "back65": (65, 180), "left45": (45, 135), "right45": (45, 225)}.items():
        shoot(name, VIEW_C, VIEW_S, p, y)
    for k in range(8): shoot("yaw%d" % k, Vector((0, -0.03, 1.42)), 0.9, 38, k * 45)
if OUT and MODE in ("fix", "specks"):
    img.pack()
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
    print("SAVED", OUT)
