# The knees: wrong paint is painted out. The shape is not changed.
# Why: his knees are bare (the concept: torn trousers above, wraps below). Meshy's texture has paint in the wrong
# place there (the user's report, 2026-10-03: "his knees are really busted"). Measured with rays from the camera:
#   MARKS  - a grey and dark-brown mark in the bare knee's skin, one on each knee (the trouser hem and its shadow,
#            painted on the skin under it). The faces under it are the knee's own skin (the body is 5 cm thick there).
#   CHIPS  - skin colour on the tips of the trouser hem and on the top of the wraps' cuff (his right knee). Those
#            faces are cloth: a thin shell, with its own back side about 1 cm behind.
# Tried first, and wrong: all dark paint near the knee made skin (pink flaps over the cuff), and the faces that
# stretch in the clips deleted (the gash did not change; it does not stretch).
# How: the texels of the faces near the knees. A group of not-skin texels on the thick body, with skin over more
# than half of the body within 3 cm of it, is a MARK: it takes the colours of the skin round it. With "chips": a skin texel on a thin shell is a
# CHIP: it takes the colours of the cloth next to it. The normal and roughness maps take the same fill under a mark.
#   blender -b wanderer-i.blend --python knee_skin.py -- OUT.blend [chips] [debug]
import bpy, sys, numpy as np
from collections import deque
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]; DEBUG = "debug" in args; CHIPS = "chips" in args
NEAR = 0.20          # metres from a knee joint (rest pose) that a face counts as "near the knee"
THIN = 0.025         # metres: a face with its own back side nearer than this behind it is cloth, not body
MARK_MIN = 12        # texels: smaller groups are noise
MARK_NEAR = 0.08     # metres from the knee joint: the bare knee. Further up, dark paint on the body is trousers
VOX = 0.005          # metres: the side of a box of the grid
MARK_WIN = 6         # boxes: the window round a texel is this many boxes to each side (3 cm)
MARK_RING = 0.5      # the share of that window that is skin, for a mark
GROW = 10            # texels: a mark's soft edge and the pale ring round it are repainted too
SMOOTH = 12          # passes: the new paint is smoothed (the fill leaves streaks)
PAD = 4              # texels: the gutter next to repainted texels takes their colour
LW = np.array([0.2126, 0.7152, 0.0722])

m = bpy.data.objects["wanderer"]; me = m.data; rig = bpy.data.objects["wanderer_rig"]
MW = np.array(m.matrix_world)
nv = len(me.vertices); rest = np.empty(nv * 3); me.vertices.foreach_get("co", rest); rest = rest.reshape(-1, 3)
me.calc_loop_triangles(); nt = len(me.loop_triangles)
tv = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("vertices", tv); tv = tv.reshape(-1, 3)
tl = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("loops", tl); tl = tl.reshape(-1, 3)
uv = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
def pixels(name):
    im = bpy.data.images[name]; a = np.empty(im.size[0] * im.size[1] * 4, np.float32); im.pixels.foreach_get(a)
    return im, a.reshape(im.size[1], im.size[0], 4)
img, px = pixels("texture_0.001"); W, H = img.size
world = rest @ MW[:3, :3].T + MW[:3, 3]; tri = world[tv]; cen = tri.mean(1)
knees = [np.array(rig.matrix_world @ rig.data.bones["mixamorig:%sLeg" % s].head_local) for s in ("Left", "Right")]
dk = np.stack([np.linalg.norm(cen - k, axis=1) for k in knees], 1)
near = np.nonzero(dk.min(1) < NEAR)[0]

# how thick is the thing under each face: a ray from the face, inwards, to the next face
bvh = BVHTree.FromPolygons([Vector(v) for v in world], [tuple(int(i) for i in t) for t in tv])
nrm = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]); nrm /= np.maximum(np.linalg.norm(nrm, axis=1), 1e-12)[:, None]
thick = np.full(nt, 1.0)
for t in near:
    ds = []
    for w in ((1 / 3, 1 / 3, 1 / 3), (0.6, 0.2, 0.2), (0.2, 0.6, 0.2), (0.2, 0.2, 0.6)):
        p = tri[t, 0] * w[0] + tri[t, 1] * w[1] + tri[t, 2] * w[2]
        hit = bvh.ray_cast(Vector(p - nrm[t] * 1e-4), Vector(-nrm[t]), 0.3)
        ds.append(hit[3] if hit[0] is not None else 1.0)
    thick[t] = float(np.median(ds))

def raster(tris, into, bary=None):
    for t in tris:
        p = uv[tl[t]] * [W, H] - 0.5
        x0, x1 = max(int(np.floor(p[:, 0].min())), 0), min(int(np.ceil(p[:, 0].max())), W - 1)
        y0, y1 = max(int(np.floor(p[:, 1].min())), 0), min(int(np.ceil(p[:, 1].max())), H - 1)
        if x1 < x0 or y1 < y0: continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        a, b, c = p; den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-12: continue
        l0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den; l1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        ins = (l0 >= -0.02) & (l1 >= -0.02) & (1 - l0 - l1 >= -0.02)
        into[gy[ins], gx[ins]] = t
        if bary is not None: bary[0][gy[ins], gx[ins]] = l0[ins]; bary[1][gy[ins], gx[ins]] = l1[ins]
face = np.full((H, W), -1, np.int32); bary = (np.zeros((H, W), np.float32), np.zeros((H, W), np.float32)); raster(near, face, bary)
on = face >= 0
skin = (px[..., 0] - px[..., 2] > 0.25) & (px[..., :3] @ LW > 0.42)
thin = np.zeros((H, W), bool); thin[on] = thick[face[on]] < THIN
print("TEXELS on faces near the knees: %d (skin %d, not skin %d); thin-shell faces %d of %d" % (on.sum(), (on & skin).sum(), (on & ~skin).sum(), (thick[near] < THIN).sum(), len(near)))

def groups(mask):
    lab = np.zeros((H, W), bool); out = []
    ys, xs = np.nonzero(mask)
    for y, x in zip(ys.tolist(), xs.tolist()):
        if lab[y, x]: continue
        lab[y, x] = True; q = deque([(y, x)]); pts = []; ring = []
        while q:
            cy, cx = q.popleft(); pts.append((cy, cx))
            for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                if not (0 <= ny < H and 0 <= nx < W): ring.append(None); continue
                if mask[ny, nx]:
                    if not lab[ny, nx]: lab[ny, nx] = True; q.append((ny, nx))
                else: ring.append((ny, nx))
        out.append((np.array(pts), ring))
    return out
def where(pa):
    f = face[pa[:, 0], pa[:, 1]]; f = f[f >= 0]; pos = cen[f].mean(0); s = int(dk[f].mean(0).argmin())
    return "%s knee, %+.3f m above the joint, uv %.4f %.4f" % (("Left", "Right")[s], pos[2] - knees[s][2], (pa[:, 1].mean() + 0.5) / W, (pa[:, 0].mean() + 0.5) / H)
def grow(mask, n, allowed):
    for _ in range(n):
        g = mask.copy(); g[1:] |= mask[:-1]; g[:-1] |= mask[1:]; g[:, 1:] |= mask[:, :-1]; g[:, :-1] |= mask[:, 1:]
        mask = g & allowed
    return mask

# MARKS: not-skin paint on the thick body, with skin round it on the body (not in the texture: a mark can lie over
# a seam). The body's texels go into a grid of VOX boxes; a texel is in a mark when skin is more than MARK_RING of
# the body's texels in the boxes within MARK_WIN of it.
body = on & ~thin; body_skin = body & skin
by, bx = np.nonzero(body); f = face[by, bx]; l0 = np.clip(bary[0][by, bx], 0, 1)[:, None]; l1 = np.clip(bary[1][by, bx], 0, 1)[:, None]
pos = tri[f, 0] * l0 + tri[f, 1] * l1 + tri[f, 2] * (1 - l0 - l1)
lo = pos.min(0) - VOX * (MARK_WIN + 1); vi = ((pos - lo) / VOX).astype(np.int64); dim = vi.max(0) + MARK_WIN + 2
def boxsum(w):
    g = np.zeros(dim, np.float64); np.add.at(g, (vi[:, 0], vi[:, 1], vi[:, 2]), w)
    for ax in range(3):
        c = np.concatenate([np.zeros_like(np.take(g, [0], ax)), g.cumsum(ax)], ax); n = g.shape[ax]
        g = np.take(c, np.clip(np.arange(n) + MARK_WIN + 1, 0, n), ax) - np.take(c, np.clip(np.arange(n) - MARK_WIN, 0, n), ax)
    return g[vi[:, 0], vi[:, 1], vi[:, 2]]
sk = skin[by, bx]; ratio = boxsum(sk.astype(np.float64)) / np.maximum(boxsum(np.ones(len(by))), 1)
cand = np.zeros((H, W), bool); cand[by, bx] = ~sk & (ratio > MARK_RING)
mark = np.zeros((H, W), bool); k = 0
for pa, ring in sorted(groups(cand), key=lambda g: -len(g[0])):
    if len(pa) < MARK_MIN: continue
    if dk[face[pa[:, 0], pa[:, 1]]].mean(0).min() > MARK_NEAR: continue
    k += 1; mark[pa[:, 0], pa[:, 1]] = True
    print("  MARK %d: %d texels, %s, colour %s" % (k, len(pa), where(pa), np.round(px[pa[:, 0], pa[:, 1], :3].mean(0), 2)))
mark = grow(mark, GROW, body_skin | mark)
print("MARKS: %d, %d texels with their soft edge" % (k, mark.sum()))
# CHIPS: skin paint on a thin shell, with more cloth than body skin next to it (a chip next to the body's skin
# stays: painted from the cuff's dark edge it became a brown smear)
chip = np.zeros((H, W), bool)
if CHIPS:
    k = 0; n = 0
    for pa, ring in sorted(groups(on & skin & thin), key=lambda g: -len(g[0])):
        n += 1
        cloth = sum(1 for r in ring if r is not None and on[r] and thin[r] and not skin[r]); body = sum(1 for r in ring if r is not None and body_skin[r])
        if cloth <= body: continue
        k += 1; chip[pa[:, 0], pa[:, 1]] = True
        if k <= 12: print("  CHIP %d: %d texels, %s" % (k, len(pa), where(pa)))
    chip = grow(chip, 1, on & thin)
    print("CHIPS: %d of %d groups, %d texels" % (k, n, chip.sum()))

def fill(a, todo, src):
    """The texels of `todo` take the mean of their known neighbours, ring by ring, from `src` inwards."""
    a = a.copy(); known = src & ~todo; todo = todo.copy(); n = 0
    ys, xs = np.nonzero(todo)
    if not len(ys): return a, 0
    y0, y1, x0, x1 = max(ys.min() - 2, 0), min(ys.max() + 3, H), max(xs.min() - 2, 0), min(xs.max() + 3, W)
    while todo.any():
        ys, xs = np.nonzero(todo); acc = np.zeros((len(ys), a.shape[2]), np.float32); cnt = np.zeros(len(ys), np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            ny, nx = np.clip(ys + dy, 0, H - 1), np.clip(xs + dx, 0, W - 1); kn = known[ny, nx]
            acc += a[ny, nx] * kn[:, None]; cnt += kn
        ok = cnt > 0
        if not ok.any(): break
        a[ys[ok], xs[ok]] = acc[ok] / cnt[ok, None]; known[ys[ok], xs[ok]] = True; todo[ys[ok], xs[ok]] = False; n += int(ok.sum())
    return a, int(todo.sum())

# the gutter: texels on no face at all, next to a repainted texel
changed = mark | chip
ys, xs = np.nonzero(changed)
tb0 = (uv[tl] * [W, H]).min(1); tb1 = (uv[tl] * [W, H]).max(1)
box = np.zeros(nt, bool)
if len(ys):
    cells = np.unique(np.stack([ys // 64, xs // 64], 1), axis=0)
    for cy, cx in cells:
        box |= (tb1[:, 0] >= cx * 64 - PAD - 2) & (tb0[:, 0] <= cx * 64 + 64 + PAD + 2) & (tb1[:, 1] >= cy * 64 - PAD - 2) & (tb0[:, 1] <= cy * 64 + 64 + PAD + 2)
any_face = np.full((H, W), -1, np.int32); raster(np.nonzero(box)[0], any_face)
gutter = grow(changed, PAD, np.ones((H, W), bool)) & (any_face < 0)

if DEBUG:
    out = px.copy(); out[mark, :3] = [0, 1, 1]; out[chip, :3] = [1, 0, 1]
    img.pixels.foreach_set(out.ravel()); img.update(); img.pack()
else:
    for name in ("texture_0.001", "normal.001", "texture_0_metallic_roughness"):
        im, a = pixels(name)
        if im.size[0] != W or im.size[1] != H: print("SKIPPED", name, "size", tuple(im.size)); continue
        col = name == "texture_0.001"
        new, left = fill(a, mark, (body_skin if col else on & ~thin) & ~mark)
        if left:
            # a mark with no skin next to it in the texture (it fills its island): the skin nearest to it on the body
            lost = mark & (np.abs(new - a).sum(2) == 0); src = np.nonzero(sk & ~mark[by, bx])[0][::5]
            kd = KDTree(len(src))
            for j, i in enumerate(src): kd.insert(Vector(pos[i]), j)
            kd.balance(); at = np.full((H, W), -1, np.int64); at[by, bx] = np.arange(len(by))
            for y, x in zip(*np.nonzero(lost)):
                i = src[kd.find(Vector(pos[at[y, x]]))[1]]; new[y, x] = a[by[i], bx[i]]
            print("%s: %d mark texels took the nearest skin on the body" % (name, int(lost.sum())))
        # smooth the new paint: each mark texel takes the mean of its body neighbours, SMOOTH times
        ys, xs = np.nonzero(mark)
        for _ in range(SMOOTH):
            acc = new[ys, xs].copy(); cnt = np.ones(len(ys), np.float32)
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = np.clip(ys + dy, 0, H - 1), np.clip(xs + dx, 0, W - 1); ok = (on & ~thin)[ny, nx]
                acc += new[ny, nx] * ok[:, None]; cnt += ok
            new[ys, xs] = acc / cnt[:, None]
        print("%s: marks filled" % name)
        if col and CHIPS:
            new, left = fill(new, chip, on & thin & ~skin & ~chip); print("%s: chips filled, %d texels left" % (name, left))
            if left: new[chip & (np.abs(new - a).sum(2) == 0)] = a[chip & (np.abs(new - a).sum(2) == 0)]
        ch = mark | chip if col else mark
        gut = grow(ch, PAD, np.ones((H, W), bool)) & (any_face < 0)
        new, left = fill(new, gut, ch)
        new[..., 3] = a[..., 3]
        print("%s: %d texels changed, %d gutter texels" % (name, int((np.abs(new - a).sum(2) > 0).sum()), int(gut.sum())))
        im.pixels.foreach_set(new.ravel()); im.update(); im.pack()
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
