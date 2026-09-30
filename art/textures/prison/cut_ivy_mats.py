# blender -b --python cut_ivy_mats.py -- SHEET.png OUT_PREFIX
# Cuts a sheet of ivy mats (ChatGPT: long mats seen from above, standing upright side by side on flat magenta) into
# one PNG each (OUT_PREFIX_0.png ... from the left), as cut_ivy.py does one piece: alpha from how magenta each pixel
# is, colour un-mixed from the magenta at the edges, cropped to the mat, its edge colours bled out under the clear
# part. The mats are told apart by the clear columns between them. Prints MAT: each one's size.
import bpy, sys
import numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
src, prefix = a[0], a[1]
img = bpy.data.images.load(src)
W, H = img.size
px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px)
px = px.reshape(H, W, 4)[::-1, :, :3].astype(np.float64)
r, g, b = px[..., 0], px[..., 1], px[..., 2]
m = np.minimum(r, b) - g
alpha = np.clip(1.0 - (m - 0.08) / 0.42, 0.0, 1.0)
col = (px - (1.0 - alpha)[..., None] * np.array([1.0, 0.0, 1.0])) / np.maximum(alpha, 1e-3)[..., None]
col = np.clip(col, 0.0, 1.0)
col[..., 2] = np.minimum(col[..., 2], col[..., 1])
used = (alpha > 0.5).sum(axis=0) > 3
runs, i = [], 0
while i < W:
    if used[i]:
        j = i
        while j < W and (used[j] or (j + 8 < W and used[j:j + 8].any())):
            j += 1
        if j - i > 40:
            runs.append((i, j))
        i = j
    else:
        i += 1
print("RUNS", runs)
for k, (x0, x1) in enumerate(runs):
    al = alpha[:, x0:x1]
    ys = np.where((al > 0.5).any(axis=1))[0]
    pad = 6
    y0, y1 = max(ys.min() - pad, 0), min(ys.max() + pad + 1, H)
    xa, xb = max(x0 - pad, 0), min(x1 + pad, W)
    c, al = col[y0:y1, xa:xb], alpha[y0:y1, xa:xb]
    known = al > 0.02
    rgb = c.copy()
    for _ in range(24):
        acc = np.zeros_like(rgb); n = np.zeros(al.shape)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sk = np.roll(known, (dy, dx), (0, 1)); sr = np.roll(rgb, (dy, dx), (0, 1))
            acc += sr * sk[..., None]; n += sk
        grow = (~known) & (n > 0)
        rgb[grow] = acc[grow] / n[grow][:, None]
        known = known | grow
    h, w = al.shape
    o = bpy.data.images.new("mat%d" % k, w, h, alpha=True)
    o.pixels.foreach_set(np.dstack([rgb, al])[::-1].astype(np.float32).ravel())
    o.filepath_raw = "%s_%d.png" % (prefix, k); o.file_format = 'PNG'; o.save()
    print("MAT %d: %d x %d" % (k, w, h))
