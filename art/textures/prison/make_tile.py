# blender -b --python make_tile.py -- IN.png OUT.png [--overlap PX] [--size PX] [--crop-y Y0:Y1]
# Makes a seamless tile from a nearly tiling image (ChatGPT's textures): each axis's last --overlap px (default 48) are
# laid over its first ones, cross-faded, and cut off, so the edges join; then it is scaled to --size px (default 1024).
# It prints SEAM: the colour jump across the wrap against the one between neighbouring pixels, before and after.
# --crop-y Y0:Y1 (px from the top): for rows of slabs, instead of the cross-fade across y (which ghosts a thin row
# where the edge rows overlap), only rows Y0 to Y1 are kept: both on the middle of a joint line, the tile wraps on a
# joint. It is then --size wide and as tall as keeps its shape (prints ASPECT: its height over its width).
import bpy, sys
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]


def opt(name, default):
    return int(args[args.index(name) + 1]) if name in args else default


O = opt('--overlap', 48)
SIZE = opt('--size', 1024)
CROP = [int(v) for v in args[args.index('--crop-y') + 1].split(':')] if '--crop-y' in args else None


def seam(a):
    h, w = a.shape[:2]
    wrap = (np.abs(a[:, 0] - a[:, -1]).mean() + np.abs(a[0] - a[-1]).mean()) / 2.0
    inner = (np.abs(a[:, w // 2] - a[:, w // 2 - 1]).mean() + np.abs(a[h // 2] - a[h // 2 - 1]).mean()) / 2.0
    return wrap * 255.0, inner * 255.0


im = bpy.data.images.load(src)
w, h = im.size
a = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
if CROP:  # (Blender's rows run from the bottom)
    a = a[h - CROP[1]:h - CROP[0]].copy()
    h = a.shape[0]
print("SEAM before: across the wrap %.1f, between neighbours %.1f" % seam(a[:, :, :3]))
t = np.linspace(0.0, 1.0, O, dtype=np.float32)
t = t * t * (3.0 - 2.0 * t)
# across x: the last O columns over the first O
b = a[:, :w - O].copy()
b[:, :O] = a[:, w - O:] * (1.0 - t)[None, :, None] + a[:, :O] * t[None, :, None]
# across y
w2 = b.shape[1]
if CROP:
    c = b
else:
    c = b[:h - O].copy()
    c[:O] = b[h - O:] * (1.0 - t)[:, None, None] + b[:O] * t[:, None, None]
print("SEAM after: across the wrap %.1f, between neighbours %.1f" % seam(c[:, :, :3]))
n = c.shape[0]
res = bpy.data.images.new("tile", w2, n, alpha=True)
res.pixels[:] = c.ravel()
size_y = int(round(SIZE * n / w2)) if CROP else SIZE
res.scale(SIZE, size_y)
if CROP:
    print("ASPECT %.4f (%d x %d px)" % (size_y / SIZE, SIZE, size_y))
res.filepath_raw = out
res.file_format = 'PNG'
res.save()
print("DONE %s (%d px, from %dx%d)" % (out, SIZE, w2, n))
