# The wanderer's texture atlas re-packed with a gutter around every UV island, and the three textures (colour,
# normal, metallic-roughness) moved to the new layout.
# Why: Meshy packed the islands touching each other (no gutter): the hood's dark island lies right against tan, green
# and skin islands, so along the island's edge the sampler mixes in the neighbour's colour (bilinear, and more with
# every mipmap). In the game it shows as thin light-brown lines on the back of the hood (the user's report,
# 2026-10-03; measured: the faces under the lines are ordinary hood faces whose UV edge is the island's edge, and the
# texels 1-3 texels past that edge are light, brightness 0.40-0.50 against the hood's 0.16).
# How: Blender packs the islands again (same shapes, no rotation, one common scale) with MARGIN around each. Every
# texel of the new atlas inside a face takes the old textures' value at the same place on the face (bilinear); next
# to an island's edge the old sample point is held INSET old texels inside the island, so the old bleed is not copied.
# The gutters are then filled with the nearest island texel (edge padding), so mipmaps stay clean too.
#   blender -b wanderer-i.blend --python uv_gutters.py -- OUT.blend [MARGIN]
import bpy, numpy as np, sys, time
args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]
MARGIN = float(args[1]) if len(args) > 1 else 0.0025  # of the atlas, around each island (10 texels at 4096: islands keep 0.907 of their size; 0.004 costs 0.795)
INSET = 1.0                                           # old texels
IMAGES = ["texture_0.001", "normal.001", "texture_0_metallic_roughness"]

m = bpy.data.objects["wanderer"]; me = m.data
nl = len(me.loops)
uv0 = np.empty(nl * 2); me.uv_layers[0].data.foreach_get("uv", uv0); uv0 = uv0.reshape(-1, 2).copy()
me.calc_loop_triangles(); nt = len(me.loop_triangles)
tv = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("vertices", tv); tv = tv.reshape(-1, 3).astype(np.int64)
tl = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("loops", tl); tl = tl.reshape(-1, 3).astype(np.int64)

# ---- which face edges are an island's edge (in the old layout): no other face has the same edge with the same UVs
q = np.round(uv0 * (1 << 22)).astype(np.int64)
ea, eb = tl, np.roll(tl, -1, 1)                      # edge i: corner i -> corner i+1 (the corner opposite it is i+2)
va, vb = tv, np.roll(tv, -1, 1)
swap = va > vb
k = np.stack([np.where(swap, vb, va), np.where(swap, va, vb),
              np.where(swap, q[eb][..., 0], q[ea][..., 0]), np.where(swap, q[eb][..., 1], q[ea][..., 1]),
              np.where(swap, q[ea][..., 0], q[eb][..., 0]), np.where(swap, q[ea][..., 1], q[eb][..., 1])], -1).reshape(-1, 6)
_, inv, cnt = np.unique(k, axis=0, return_inverse=True, return_counts=True)
border = (cnt[inv.ravel()] == 1).reshape(-1, 3)
print("FACES %d, island-edge edges %d" % (nt, border.sum()))

# ---- pack again, with a gutter
bpy.context.view_layer.objects.active = m
for o in bpy.data.objects: o.select_set(o == m)
bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT')
t0 = time.time()
bpy.ops.uv.pack_islands(udim_source='CLOSEST_UDIM', rotate=False, scale=True, merge_overlap=False, margin_method='ADD', margin=MARGIN, shape_method='CONCAVE')
bpy.ops.object.mode_set(mode='OBJECT')
uv1 = np.empty(nl * 2); me.uv_layers[0].data.foreach_get("uv", uv1); uv1 = uv1.reshape(-1, 2).copy()
img0 = bpy.data.images[IMAGES[0]]; W, H = img0.size
U0 = uv0[tl] * [W, H]; U1 = uv1[tl] * [W, H]
def area(u): return 0.5 * np.abs(np.cross(u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]))
a0, a1 = area(U0), area(U1)
big = a0 > 4.0
scale = float(np.median(np.sqrt(a1[big] / a0[big])))
print("PACKED in %.1fs: islands at %.3f of their size (%.1f%% of the atlas used, was %.1f%%); bounds %s %s" % (time.time() - t0, scale, 100 * a1.sum() / (W * H), 100 * a0.sum() / (W * H), np.round(uv1.min(0), 4), np.round(uv1.max(0), 4)))

# ---- every new texel inside a face -> its place in the old textures
t0 = time.time()
TY, TX, OU = [], [], []
elen0 = np.linalg.norm(U0 - np.roll(U0, -1, 1), axis=2)          # old edge i (texels)
for t in range(nt):
    a, b, c = U1[t]
    d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(d) < 1e-9: continue
    x0, x1 = int(np.floor(min(a[0], b[0], c[0]))), int(np.ceil(max(a[0], b[0], c[0])))
    y0, y1 = int(np.floor(min(a[1], b[1], c[1]))), int(np.ceil(max(a[1], b[1], c[1])))
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
    w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
    w2 = 1 - w0 - w1
    ins = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4)
    if not ins.any(): continue
    w = np.clip(np.stack([w0[ins], w1[ins], w2[ins]], 1), 0, 1)
    for e in range(3):                                # (edge e is opposite corner e+2)
        if border[t, e]:
            kk = (e + 2) % 3; h = 2 * a0[t] / max(elen0[t, e], 1e-9)   # the corner's height over that edge, old texels
            wmin = min(INSET / max(h, 1e-9), 1 / 3)
            low = w[:, kk] < wmin
            if low.any():
                rest = 1 - w[low, kk]; w[low] *= ((1 - wmin) / np.maximum(rest, 1e-9))[:, None]; w[low, kk] = wmin
    w /= w.sum(1, keepdims=True)
    TY.append(gy[ins].astype(np.int32)); TX.append(gx[ins].astype(np.int32)); OU.append((w @ U0[t]).astype(np.float32))
ty, tx, ou = np.concatenate(TY), np.concatenate(TX), np.concatenate(OU)
ok = (ty >= 0) & (ty < H) & (tx >= 0) & (tx < W); ty, tx, ou = ty[ok], tx[ok], ou[ok]
cover = np.zeros((H, W), bool); cover[ty, tx] = True
# faces too small to hold a texel centre (and the faces with one-point UVs): the texel under each of their corners
small = []
for t in np.nonzero(a1 < 2.0)[0]:
    for c in range(3):
        x, y = int(U1[t, c, 0]), int(U1[t, c, 1])
        if 0 <= x < W and 0 <= y < H and not cover[y, x]:
            cover[y, x] = True; small.append((y, x, U0[t, c, 0], U0[t, c, 1]))
if small:
    s = np.array(small); ty = np.concatenate([ty, s[:, 0].astype(np.int32)]); tx = np.concatenate([tx, s[:, 1].astype(np.int32)]); ou = np.concatenate([ou, s[:, 2:].astype(np.float32)])
print("TEXELS covered %d (%.1f%%), %d from tiny faces  %.1fs" % (cover.sum(), 100 * cover.mean(), len(small), time.time() - t0))

# ---- gutters: each empty texel takes the nearest covered one (spread outward a ring at a time)
t0 = time.time()
src = np.full((H, W), -1, np.int32); src[ty, tx] = ty.astype(np.int32) * W + tx
for it in range(400):
    empty = src < 0
    if not empty.any(): break
    new = src.copy()
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
        sh = np.full((H, W), -1, np.int32)
        ys, yd = (slice(0, H - dy), slice(dy, H)) if dy >= 0 else (slice(-dy, H), slice(0, H + dy))
        xs, xd = (slice(0, W - dx), slice(dx, W)) if dx >= 0 else (slice(-dx, W), slice(0, W + dx))
        sh[yd, xd] = src[ys, xs]
        take = empty & (new < 0) & (sh >= 0); new[take] = sh[take]
    src = new
print("GUTTERS filled in %d rings, %d texels left empty  %.1fs" % (it, int((src < 0).sum()), time.time() - t0))

# ---- move the three textures
fx, fy = ou[:, 0] - 0.5, ou[:, 1] - 0.5
x0 = np.clip(np.floor(fx).astype(np.int32), 0, W - 1); y0 = np.clip(np.floor(fy).astype(np.int32), 0, H - 1)
x1 = np.clip(x0 + 1, 0, W - 1); y1 = np.clip(y0 + 1, 0, H - 1)
ax = np.clip(fx - x0, 0, 1)[:, None].astype(np.float32); ay = np.clip(fy - y0, 0, 1)[:, None].astype(np.float32)
for name in IMAGES:
    img = bpy.data.images[name]
    assert tuple(img.size) == (W, H), name
    px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)
    val = (px[y0, x0] * (1 - ax) + px[y0, x1] * ax) * (1 - ay) + (px[y1, x0] * (1 - ax) + px[y1, x1] * ax) * ay
    new = np.zeros((H, W, 4), np.float32); new[ty, tx] = val
    flat = new.reshape(-1, 4); filled = src.ravel() >= 0
    out = np.zeros_like(flat); out[filled] = flat[src.ravel()[filled]]; out[:, 3] = 1.0
    img.pixels.foreach_set(out.ravel()); img.update(); img.pack()
    print("MOVED", name)
me.update()
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
