# blender -b --python remove_specks.py -- IN.png OUT.png [--preview P.png]
# Paints out the small flowers in a seamless ground texture (ground_grass.png, after make_tile.py): the white ones
# (bright specks: lightness over WHITE_MIN and WHITE_LIFT above the area around them; the pebbles are duller) and the
# purple ones (bluer than green: blue - green over PURPLE_MIN; the rest of the ground is olive and brown), each grown
# by GROW px for its rim. Each speck is filled from the ground SHIFT px away, the first way (of several) that has no
# speck there, blended in over a soft edge; everything wraps round, so the texture stays seamless.
# Prints SPECKS: the share of the texture painted over. --preview writes before and after, side by side, of a part.
import bpy, sys
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]
preview = args[args.index('--preview') + 1] if '--preview' in args else None
WHITE_MIN, WHITE_LIFT = 0.74, 0.15
PURPLE_MIN = 0.03
GROW = 3
SHIFT = 16

im = bpy.data.images.load(src)
W, H = im.size
px = np.empty(W * H * 4, dtype=np.float32)
im.pixels.foreach_get(px)
img = px.reshape(H, W, 4).astype(np.float64)
rgb = img[:, :, :3]


def box(a, n):
    acc = np.zeros_like(a)
    for dy in range(-n, n + 1):
        for dx in range(-n, n + 1):
            acc += np.roll(a, (dy, dx), axis=(0, 1))
    return acc / (2 * n + 1) ** 2


def grow(m, n):
    for _ in range(n):
        m = m | np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)
    return m


lum = rgb.mean(axis=2)
white = (lum > WHITE_MIN) & (lum - box(lum, 7) > WHITE_LIFT)
purple = (rgb[:, :, 2] - rgb[:, :, 1] > PURPLE_MIN) & (rgb[:, :, 0] > rgb[:, :, 1])
speck = grow(white | purple, GROW)
print("SPECKS %.2f%% of the texture (white %d px, purple %d px, before growing)" % (100 * speck.mean(), white.sum(), purple.sum()))

fill = rgb.copy()
todo = speck.copy()
ways = [(0, SHIFT), (SHIFT, 0), (0, -SHIFT), (-SHIFT, 0), (SHIFT, SHIFT), (-SHIFT, SHIFT), (SHIFT, -SHIFT), (-SHIFT, -SHIFT),
        (0, 2 * SHIFT), (2 * SHIFT, 0), (0, -2 * SHIFT), (-2 * SHIFT, 0)]
for dy, dx in ways:
    there = np.roll(speck, (dy, dx), axis=(0, 1))
    ok = todo & ~there
    fill[ok] = np.roll(rgb, (dy, dx), axis=(0, 1))[ok]
    todo &= ~ok
print("LEFT %d px with no clear ground near them" % todo.sum())
soft = np.clip(box(speck.astype(np.float64), 2) * 1.6, 0.0, 1.0)[:, :, None]
result = rgb * (1.0 - soft) + fill * soft
img[:, :, :3] = result

res = bpy.data.images.new("ground", W, H, alpha=True)
res.pixels.foreach_set(img.astype(np.float32).ravel())
res.filepath_raw = out
res.file_format = 'PNG'
res.save()
print("DONE", out)

if preview:
    a = rgb[H - 428:H - 300, 300:428]
    b = result[H - 428:H - 300, 300:428]
    both = np.repeat(np.repeat(np.concatenate([a, b], axis=1), 5, 0), 5, 1)
    h, w = both.shape[:2]
    p = bpy.data.images.new("pv", w, h)
    p.pixels.foreach_set(np.concatenate([both, np.ones((h, w, 1))], axis=2).astype(np.float32).ravel())
    p.filepath_raw = preview
    p.file_format = 'PNG'
    p.save()
