# blender -b --python slab_map.py -- IN.png OUT.png [--preview PREVIEW.png]
# Makes a slab map for a seamless texture of rows of slabs (sandstone_paving.png, from make_tile.py --crop-y: its top
# and bottom edges on the middle of a joint line), so the game can treat each slab as a whole (drop it, tint it):
# the joint lines are found (rows: the darkest lines across; in each row, the darkest lines down it), and each slab
# is the box between them, out to the middle of its joints; a slab over the left/right edge wraps round.
# Each pixel of OUT (RGBA, 8 bits, the same size as IN, read raw) holds its slab's:
#   R, G: centre, in the game's texture space (u right; v up, the texture's rows flipped, as the game's shader samples
#         it), relative to the pixel's own repeat of the texture, as (value + 0.25) * 170 (-0.25 to 1.25: whole
#         repeats are exactly 170 apart, so every pixel of a slab gives the same centre);
#   B:    a random number (0 to 255), one per slab;
#   A:    how far in from its edge the pixel is: 16 at the edge (the middle of a joint) to 255 at EDGE px or more.
# Prints ROWS (the rows' joint lines, px from the top) and SLABS (each row's joint lines down it). --preview writes IN
# with the found boxes drawn on it.
import bpy, sys
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]
preview = args[args.index('--preview') + 1] if '--preview' in args else None
EDGE = 24  # px


def smooth(a, n=5):
    return sum(np.roll(a, k) for k in range(-(n // 2), n // 2 + 1)) / n


def minima(profile, gap, depth, wrap):
    """The deepest local minima of profile, at least `gap` apart, each at least `depth` below the median."""
    p = smooth(profile) if wrap else np.convolve(profile, np.ones(5) / 5, mode='same')
    floor = np.median(p) - depth
    order = np.argsort(p)
    found = []
    for i in order:
        if p[i] > floor:
            break
        n = len(p)
        near = [abs(i - j) if not wrap else min(abs(i - j), n - abs(i - j)) for j in found]
        if all(d >= gap for d in near):
            found.append(int(i))
    return sorted(found)


im = bpy.data.images.load(src)
W, H = im.size
px = np.empty(W * H * 4, dtype=np.float32)
im.pixels.foreach_get(px)
img = px.reshape(H, W, 4)[::-1]  # (rows from the top)
lum = img[:, :, :3].mean(axis=2)

# rows: the joint lines across (the top and bottom edges are joints already)
rows = [y for y in minima(lum.mean(axis=1), gap=int(H * 0.09), depth=0.03, wrap=False) if 30 < y < H - 30]
edges = [0] + rows + [H]
print("ROWS", edges)

# in each row, the joint lines down it
out_px = np.zeros((H, W, 4), dtype=np.float32)
rng = np.random.default_rng(11)
boxes = []
xs_all = np.arange(W) + 0.5
for b in range(len(edges) - 1):
    y0, y1 = edges[b], edges[b + 1]
    inner = lum[y0 + (y1 - y0) // 4:y1 - (y1 - y0) // 4]
    cols = minima(inner.mean(axis=0), gap=int(W * 0.09), depth=0.12, wrap=True)  # (cracks: 0.06 to 0.09 deep; joints 0.17 or more)
    print("SLABS row %d (%d-%d px): %s" % (b, y0, y1, cols))
    cuts = cols + [cols[0] + W]
    for k in range(len(cols)):
        x0, x1 = cuts[k], cuts[k + 1]
        cx, cy = (x0 + x1) / 2.0, (y0 + y1) / 2.0
        rnd = int(rng.integers(0, 256))
        boxes.append((x0, x1, y0, y1))
        ux = np.where(xs_all < x0, xs_all + W, xs_all)  # (each column, unwrapped into this box's span)
        inside = (ux >= x0) & (ux < x1)
        wrapped = ux >= W
        ys = np.arange(y0, y1) + 0.5
        du = np.minimum(ux - x0, x1 - ux)
        dv = np.minimum(ys - y0, y1 - ys)
        dist = np.minimum(du[None, :], dv[:, None])
        u = cx / W - wrapped.astype(np.float32)  # (its centre, from each pixel's own repeat)
        v = 1.0 - cy / H
        eu = np.round((u + 0.25) * 170.0)
        ev = round((v + 0.25) * 170.0)
        assert eu[inside].min() >= 0 and eu[inside].max() <= 255 and 0 <= ev <= 255
        region = out_px[y0:y1]
        region[:, inside, 0] = (eu[inside] / 255.0)[None, :]
        region[:, inside, 1] = ev / 255.0
        region[:, inside, 2] = rnd / 255.0
        region[:, inside, 3] = np.round(16.0 + 239.0 * np.clip(dist[:, inside] / EDGE, 0.0, 1.0)) / 255.0
print("SLABS %d in all" % len(boxes))

res = bpy.data.images.new("slabs", W, H, alpha=True)
res.colorspace_settings.name = 'Non-Color'
res.pixels.foreach_set(out_px[::-1].ravel())
res.filepath_raw = out
res.file_format = 'PNG'
res.save()
# (read back: the bytes must be exactly the values set)
back = bpy.data.images.load(out)
back.colorspace_settings.name = 'Non-Color'
bp = np.empty(W * H * 4, dtype=np.float32)
back.pixels.foreach_get(bp)
err = np.abs(np.round(bp * 255.0) - np.round(out_px[::-1].ravel() * 255.0)).max()
print("DONE %s (%d x %d px; read back, largest byte error %d)" % (out, W, H, err))

if preview:
    pv = img.copy()
    for x0, x1, y0, y1 in boxes:
        for x in (x0, x1):
            pv[y0:y1, x % W, :3] = (1.0, 0.1, 0.1)
        pv[y0, :, :3] = (1.0, 0.1, 0.1)
    p = bpy.data.images.new("pv", W, H)
    p.pixels.foreach_set(pv[::-1].ravel())
    p.filepath_raw = preview
    p.file_format = 'PNG'
    p.save()
