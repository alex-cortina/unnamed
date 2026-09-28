# blender -b --python ivy_atlas.py -- SHEET.png OUT.png [--preview P.png]
# Cuts the ivy leaf sheet (ChatGPT: a 4 x 4 grid of leaves and vine stems on flat magenta) into a 4 x 4 atlas for the
# game's ivy (IvyGrower): each piece keyed off the magenta (its alpha from how magenta a pixel is; its colour
# un-mixed from the magenta at its edges, so no pink fringe), then laid in its own 512 px cell, its bottom middle
# (a leaf's stalk end) at the cell's bottom middle. All the leaves (rows 1 to 3) share one scale, so their sizes stay
# true to each other (row 3's small to very large); the stems (row 4) their own. Prints PIECE: each one's size.
import bpy, sys
import numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
src, out = a[0], a[1]
prev = a[a.index('--preview') + 1] if '--preview' in a else None
CELL = 512
img = bpy.data.images.load(src)
W, H = img.size
px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px)
px = px.reshape(H, W, 4)[::-1, :, :3].astype(np.float64)   # (top row first)
r, g, b = px[..., 0], px[..., 1], px[..., 2]
m = np.minimum(r, b) - g                                     # how magenta: about 1 on the background
alpha = np.clip(1.0 - (m - 0.08) / 0.42, 0.0, 1.0)
M = np.array([1.0, 0.0, 1.0])
col = (px - (1.0 - alpha)[..., None] * M) / np.maximum(alpha, 1e-3)[..., None]
col = np.clip(col, 0.0, 1.0)
col[..., 2] = np.minimum(col[..., 2], col[..., 1])           # (no magenta left: blue never above green)
def runs(mask, want):
    """the runs of True in a 1-D mask, merged across gaps under 6 px, the `want` longest, in order"""
    idx = np.where(mask)[0]
    segs = []
    for i in idx:
        if segs and i - segs[-1][1] <= 6:
            segs[-1][1] = i
        else:
            segs.append([i, i])
    segs = sorted(sorted(segs, key=lambda s: s[0] - s[1])[:want])
    assert len(segs) == want, "found %d runs, not %d" % (len(segs), want)
    return [(s[0], s[1] + 1) for s in segs]


solid = alpha > 0.5
pieces = []
for row, (y0, y1) in enumerate(runs(solid.any(axis=1), 4)):       # (the rows: split at the real gaps between them)
    for c, (x0, x1) in enumerate(runs(solid[y0:y1].any(axis=0), 4)):
        al = alpha[y0:y1, x0:x1]
        ys, xs = np.where(al > 0.5)
        by0, by1, bx0, bx1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        pad = 3
        by0, bx0 = max(by0 - pad, 0), max(bx0 - pad, 0)
        by1, bx1 = min(by1 + pad, y1 - y0), min(bx1 + pad, x1 - x0)
        pieces.append((row, c, np.dstack([col[y0:y1, x0:x1], al])[by0:by1, bx0:bx1]))
leaf_max = max(max(p[2].shape[0], p[2].shape[1]) for p in pieces if p[0] < 3)
stem_max = max(max(p[2].shape[0], p[2].shape[1]) for p in pieces if p[0] == 3)
atlas = np.zeros((4 * CELL, 4 * CELL, 4))
for row, c, p in pieces:
    s = (CELL - 16) / (leaf_max if row < 3 else stem_max)
    h, w = p.shape[0], p.shape[1]
    nh, nw = max(1, int(round(h * s))), max(1, int(round(w * s)))
    # resample (bilinear) with premultiplied colour, so the edges stay clean
    yy = (np.arange(nh) + 0.5) / s - 0.5
    xx = (np.arange(nw) + 0.5) / s - 0.5
    y0 = np.clip(np.floor(yy).astype(int), 0, h - 1); y1 = np.clip(y0 + 1, 0, h - 1); fy = np.clip(yy - y0, 0, 1)[:, None, None]
    x0 = np.clip(np.floor(xx).astype(int), 0, w - 1); x1 = np.clip(x0 + 1, 0, w - 1); fx = np.clip(xx - x0, 0, 1)[None, :, None]
    pm = np.dstack([p[..., :3] * p[..., 3:4], p[..., 3:4]])
    q = (pm[y0][:, x0] * (1 - fy) * (1 - fx) + pm[y0][:, x1] * (1 - fy) * fx + pm[y1][:, x0] * fy * (1 - fx) + pm[y1][:, x1] * fy * fx)
    q[..., :3] = q[..., :3] / np.maximum(q[..., 3:4], 1e-4)
    cy0 = row * CELL + (CELL - 4 - nh)          # (its bottom 4 px above the cell's bottom)
    cx0 = c * CELL + (CELL - nw) // 2
    atlas[cy0:cy0 + nh, cx0:cx0 + nw] = q
    print("PIECE %d,%d %dx%d px in its cell (%.0f%% of it)" % (row, c, nw, nh, 100.0 * max(nw, nh) / CELL))
# edge colours bled outward under zero alpha (so mipmaps do not darken the edges)
rgb = atlas[..., :3].copy(); al = atlas[..., 3]
known = al > 0.02
for _ in range(24):
    acc = np.zeros_like(rgb); n = np.zeros(al.shape)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        sk = np.roll(known, (dy, dx), (0, 1)); sr = np.roll(rgb, (dy, dx), (0, 1))
        acc += sr * sk[..., None]; n += sk
    grow = (~known) & (n > 0)
    rgb[grow] = acc[grow] / n[grow][:, None]
    known = known | grow
atlas[..., :3] = rgb
o = bpy.data.images.new("atlas", 4 * CELL, 4 * CELL, alpha=True)
o.pixels.foreach_set(atlas[::-1].astype(np.float32).ravel())
o.filepath_raw = out; o.file_format = 'PNG'; o.save()
if prev:
    bg = np.zeros_like(atlas[..., :3]); bg[...] = (0.35, 0.33, 0.3)
    pv = atlas[..., :3] * atlas[..., 3:4] + bg * (1 - atlas[..., 3:4])
    q = bpy.data.images.new("prev", 4 * CELL, 4 * CELL)
    q.pixels.foreach_set(np.dstack([pv, np.ones(al.shape)])[::-1].astype(np.float32).ravel())
    q.filepath_raw = prev; q.file_format = 'PNG'; q.save()
print("DONE")
