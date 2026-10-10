# Fixes what the user marked on the zombie (Blender 5.2, headless).
# blender -b ../zombie-marks.blend --python fix_marks.py -- IN.glb OUT.glb
# IN is the raw Meshy model (zombie-meshy.glb). The marks come from the open .blend.
# 1. Flowers: finds them by color (as noflowers.py does), plus any flower bits left
#    inside the marks, and fills each spot by copying a nearby patch of paint whose
#    edge matches the spot's edge (a clone), so moss stays leafy, not a grey smear.
#    The normal and roughness maps get the same patch.
# 2. Extra finger: the thin finger sticking out sideways from his left hand
#    (the mark on the hand) folds into its base ring, then the spot is smoothed.
import bpy, bmesh, heapq, sys, numpy as np
from mathutils import Vector

args = sys.argv[sys.argv.index('--') + 1:]
IN, OUT = args[0], args[1]
rng = np.random.default_rng(7)

# ---- the marks, from the open .blend, before it is replaced by IN
strokes = [[p.co.copy() for p in s.points]
           for s in bpy.data.annotations[0].layers[0].frames[0].strokes]
flower_marks = strokes[:3]
finger_mark = strokes[3]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=IN)
obj = next(o for o in bpy.data.objects if o.type == 'MESH')
me = obj.data


def pixels(im):
    w, h = im.size
    return np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)


def grow(m, n):
    for _ in range(n):
        g = m.copy()
        g[1:] |= m[:-1]; g[:-1] |= m[1:]; g[:, 1:] |= m[:, :-1]; g[:, :-1] |= m[:, 1:]
        m = g
    return m


def mark_mask(pts, W, H):
    # texture pixels of the faces inside one mark (a loop drawn on the surface)
    uv = me.uv_layers[0].data
    c = sum(pts, Vector()) / len(pts)
    r = max((p - c).length for p in pts) + 0.04
    m = np.zeros((H, W), bool)
    for p in me.polygons:
        if (p.center - c).length >= r:
            continue
        t = [np.array(uv[li].uv) * [W, H] for li in p.loop_indices]
        for k in range(1, len(t) - 1):
            a, b, cc = t[0], t[k], t[k + 1]
            x0, x1 = int(min(a[0], b[0], cc[0])), int(max(a[0], b[0], cc[0])) + 1
            y0, y1 = int(min(a[1], b[1], cc[1])), int(max(a[1], b[1], cc[1])) + 1
            ys, xs = np.mgrid[y0:y1 + 1, x0:x1 + 1]
            v0, v1 = b - a, cc - a
            d = v0[0] * v1[1] - v1[0] * v0[1]
            if abs(d) < 1e-9:
                continue
            px, py = xs + .5 - a[0], ys + .5 - a[1]
            l1 = (px * v1[1] - v1[0] * py) / d
            l2 = (v0[0] * py - px * v0[1]) / d
            ins = (l1 >= -.02) & (l2 >= -.02) & (l1 + l2 <= 1.02)
            m[ys[ins].clip(0, H - 1), xs[ins].clip(0, W - 1)] = True
    return m


def components(mask):
    # connected spots of the mask, as lists of (y, x) arrays
    lab = np.zeros(mask.shape, np.int32); out = []
    for y0, x0 in zip(*np.nonzero(mask)):
        if lab[y0, x0]:
            continue
        n = len(out) + 1; lab[y0, x0] = n; st = [(y0, x0)]; ys = []; xs = []
        while st:
            y, x = st.pop(); ys.append(y); xs.append(x)
            for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= yy < mask.shape[0] and 0 <= xx < mask.shape[1] and mask[yy, xx] and not lab[yy, xx]:
                    lab[yy, xx] = n; st.append((yy, xx))
        out.append((np.array(ys), np.array(xs)))
    return out


# ---- 1. flowers
tex = bpy.data.images['texture_0']; nrm = bpy.data.images['normal']
mr = bpy.data.images['texture_0_metallic_roughness']
a = pixels(tex); n = pixels(nrm); m4 = pixels(mr)
H, W = a.shape[:2]
rgb = a[..., :3]; r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
mx = rgb.max(-1); mn = rgb.min(-1)
valid = mx > 0.03  # the black gaps between UV islands are not paint

purple = (b > r + 0.06) & (b > g + 0.08)
white = (mn > 0.72) & (mx - mn < 0.10) & (b > r - 0.06)
yellow = (r > 0.5) & (g > 0.42) & (r - b > 0.22) & (g - b > 0.18) & (mx - mn > 0.25)
seed = purple | white | yellow
near = grow(seed, 16)
petal = near & (((mx - mn < 0.13) & (mn > 0.42)) | ((b > r - 0.01) & (mn > 0.3)))
hole = grow(seed | petal, 9)

# inside the marks, also take faint flower bits: dull blue-grey paint that is not
# moss (moss is greener than blue) and not flesh (flesh is redder than blue)
marked = np.zeros((H, W), bool)
for pts in flower_marks:
    marked |= mark_mask(pts, W, H)
faint = (b >= g - 0.01) & (mx > 0.28) & (r - b < 0.12)
hole |= marked & grow(faint, 5)
hole &= valid
print("FLOWER PX", int(hole.sum()), "marked px", int(marked.sum()))

good = valid & ~hole
# grain: how much the paint varies in a 5x5 box around each pixel
lum = a[..., :3].mean(-1)
box_mean = sum(np.roll(lum, (dy, dx), (0, 1)) for dy in range(-2, 3) for dx in range(-2, 3)) / 25
box_sq = sum(np.roll(lum * lum, (dy, dx), (0, 1)) for dy in range(-2, 3) for dx in range(-2, 3)) / 25
grain = np.sqrt(np.maximum(box_sq - box_mean * box_mean, 0))
RING = 6
spots = components(hole)
print("SPOTS", len(spots))
for ys, xs in spots:
    sm = np.zeros((H, W), bool); sm[ys, xs] = True
    y0, y1 = max(ys.min() - RING - 1, 0), min(ys.max() + RING + 2, H)
    x0, x1 = max(xs.min() - RING - 1, 0), min(xs.max() + RING + 2, W)
    box = sm[y0:y1, x0:x1]
    ring = grow(box, RING) & ~box & good[y0:y1, x0:x1]
    need = grow(box, RING)
    ry, rx = np.nonzero(ring)
    ring_grain = float(grain[y0:y1, x0:x1][ring].mean()) if len(ry) else 0.05
    best, best_off = 1e9, None
    span = 60 + 2 * max(y1 - y0, x1 - x0)
    for _ in range(600):
        dy, dx = rng.integers(-span, span + 1, 2)
        if abs(dy) < (y1 - y0) and abs(dx) < (x1 - x0):
            continue  # the patch must not overlap the spot
        sy0, sx0 = y0 + dy, x0 + dx
        if sy0 < 0 or sx0 < 0 or sy0 + (y1 - y0) > H or sx0 + (x1 - x0) > W:
            continue
        if not good[sy0:sy0 + (y1 - y0), sx0:sx0 + (x1 - x0)][need].all():
            continue
        # match the spot's edge colors, and its grain: a flat source (the plain
        # padding around UV islands) would paste as a flat grey patch
        src_grain = float(grain[sy0:sy0 + (y1 - y0), sx0:sx0 + (x1 - x0)][need].mean())
        cost = 10 * (src_grain - ring_grain) ** 2
        if len(ry):
            d = a[y0 + ry, x0 + rx, :3] - a[sy0 + ry, sx0 + rx, :3]
            cost += float((d * d).sum()) / len(ry)
        if cost < best:
            best, best_off = cost, (dy, dx)
    if best_off is None:
        print("NO PATCH for spot at", int(ys.mean()), int(xs.mean()), "size", len(ys))
        continue
    dy, dx = best_off
    # feathered paste: full inside the spot, fading out over 2 px of the ring
    w = box.astype(np.float32)
    for k in (1, 2):
        w = np.maximum(w, grow(box, k).astype(np.float32) * (1 - k / 3))
    w *= valid[y0:y1, x0:x1]
    sl = (slice(y0, y1), slice(x0, x1)); ss = (slice(y0 + dy, y1 + dy), slice(x0 + dx, x1 + dx))
    for arr in (a, n):
        arr[sl][..., :3] = arr[sl][..., :3] * (1 - w[..., None]) + arr[ss][..., :3] * w[..., None]
    # roughness map is twice the size
    w2 = np.repeat(np.repeat(w, 2, 0), 2, 1)
    sl2 = (slice(2 * y0, 2 * y1), slice(2 * x0, 2 * x1)); ss2 = (slice(2 * (y0 + dy), 2 * (y1 + dy)), slice(2 * (x0 + dx), 2 * (x1 + dx)))
    m4[sl2][..., :3] = m4[sl2][..., :3] * (1 - w2[..., None]) + m4[ss2][..., :3] * w2[..., None]
    good[ys, xs] = True  # a filled spot can feed later spots

for im, arr in ((tex, a), (nrm, n), (mr, m4)):
    im.pixels.foreach_set(arr.ravel()); im.pack()

# ---- 2. extra finger
corner_n = [Vector(v.vector) for v in me.corner_normals]
bm = bmesh.new(); bm.from_mesh(me)
cn_layer = bm.loops.layers.float_vector.new("keep_n")
for f in bm.faces:
    for l in f.loops:
        l[cn_layer] = corner_n[l.index]
tipc = finger_mark[0] if finger_mark[0].x < finger_mark[-1].x else finger_mark[-1]
local = [v for v in bm.verts if (v.co - tipc).length < 0.2]
bmesh.ops.remove_doubles(bm, verts=local, dist=1e-5)  # join UV-seam copies, here only
bm.verts.ensure_lookup_table()
tip = min((v for v in bm.verts if (v.co - tipc).length < 0.02), key=lambda v: v.co.x)
D = {tip: 0.0}; h = [(0.0, tip.index)]
while h:
    d, i = heapq.heappop(h); v = bm.verts[i]
    if d > D[v] or d > 0.2:
        continue
    for e in v.link_edges:
        o = e.other_vert(v); nd = d + e.calc_length()
        if nd < D.get(o, 9):
            D[o] = nd; heapq.heappush(h, (nd, o.index))
FINGER_LEN = 0.07  # where the finger meets the hand (its width jumps there)
finger = {v for v, d in D.items() if d <= FINGER_LEN}
base = {e.other_vert(v) for v in finger for e in v.link_edges} - finger
print("FINGER verts", len(finger), "base ring", len(base))
bmesh.ops.weld_verts(bm, targetmap={v: min(base, key=lambda q: (q.co - v.co).length) for v in finger})
bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges[:])
# smooth the healed spot and one step around it
bm.verts.ensure_lookup_table()
spot = [v for v in bm.verts if v.is_valid and D.get(v, 9) < 0.11]
for _ in range(6):
    new = {v: sum((e.other_vert(v).co for e in v.link_edges), Vector()) / len(v.link_edges)
           for v in spot if v.link_edges}
    for v, c in new.items():
        v.co = v.co * 0.5 + c * 0.5
changed = set(spot)
bm.normal_update()
normals = []
for f in bm.faces:
    for l in f.loops:
        normals.append(l.vert.normal.copy() if l.vert in changed else Vector(l[cn_layer]))
bm.loops.layers.float_vector.remove(cn_layer)
bm.to_mesh(me); bm.free()
me.normals_split_custom_set(normals)
print("MESH verts", len(me.vertices), "faces", len(me.polygons))

bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB')
print("SAVED", OUT)
