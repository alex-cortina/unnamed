# blender -b --python cut_ivy.py -- IN.png OUT.png
# Cuts one painted ivy piece (ChatGPT, on flat magenta) out for the game: alpha from how magenta each pixel is, the
# colour un-mixed from the magenta at the edges (no pink fringe), cropped to the piece, and its edge colours bled out
# under the clear part (so mipmaps do not darken its edges). Prints SIZE: the cropped size.
import bpy, sys
import numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
src, out = a[0], a[1]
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
ys, xs = np.where(alpha > 0.5)
pad = 6
y0, y1 = max(ys.min() - pad, 0), min(ys.max() + pad + 1, H)
x0, x1 = max(xs.min() - pad, 0), min(xs.max() + pad + 1, W)
col, alpha = col[y0:y1, x0:x1], alpha[y0:y1, x0:x1]
known = alpha > 0.02
rgb = col.copy()
for _ in range(24):
    acc = np.zeros_like(rgb); n = np.zeros(alpha.shape)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        sk = np.roll(known, (dy, dx), (0, 1)); sr = np.roll(rgb, (dy, dx), (0, 1))
        acc += sr * sk[..., None]; n += sk
    grow = (~known) & (n > 0)
    rgb[grow] = acc[grow] / n[grow][:, None]
    known = known | grow
h, w = alpha.shape
o = bpy.data.images.new("ivy", w, h, alpha=True)
o.pixels.foreach_set(np.dstack([rgb, alpha])[::-1].astype(np.float32).ravel())
o.filepath_raw = out; o.file_format = 'PNG'; o.save()
print("SIZE %d x %d" % (w, h))
