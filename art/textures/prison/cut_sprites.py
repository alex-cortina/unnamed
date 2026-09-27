# blender -b --python cut_sprites.py -- SHEET.png OUT_PREFIX [--grid 3x2] [--pad PX] [--despill-all]
#     [--match 'REF_*.png'] [--row] [--preview P.png]
# Cuts a sheet of sprites on a flat magenta background (ChatGPT's grass-sprites-chatgpt.png: 3 x 2 clumps) into one
# PNG each, OUT_PREFIX_0.png, _1, ... (row by row), with a see-through background:
#  - alpha from how magenta each pixel is (min(red, blue) - green: about 1 on the background, 0 or less on the
#    plants; 0.3 or less opaque, 0.9 or more clear), and the magenta taken back out of the part-clear edge pixels;
#    within EDGE px of the background, what is left of it too (red and blue brought down to green: no pink rims);
#    with --despill-all, everywhere (for sprites with no purple in them, like leaves: no pink specks in small gaps);
#  - each cut to its plant's box (its rows and columns with at least 2 pixels over half opaque; the sheet's outer
#    2 px left out: stray pixels), plus --pad px (default 8) clear on every side (the game's cards wrap their texture);
#  - the colour of the clear pixels spread out from the plant, so filtering and mipmaps blend to its own colours
#    instead of magenta or black.
# Prints SPRITE: each one's size, and its plant's height against the second one's (the game's medium clump).
# --row: the sprites stand in one row, unevenly spaced (the ivy curtains): each is a run of columns with plant in it,
# the runs split where 12 or more columns in a row are clear (instead of the --grid's equal cells).
# --match 'REF_*.png' (a glob): recolours the sprites so their colours match the REF sprites' (the grass's, for the
# leaves: one palette): the mean and spread of lightness and of each colour axis (CIE Lab), over their opaque pixels,
# moved to REF's (the spread by at most double or half; each colour axis's by at most 1.25, so faint reddish edges
# and twigs do not turn pink). Prints MATCH: the average colour and lightness before and after, and REF's.
import bpy, sys, glob
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, prefix = args[0], args[1]
cols, rows = (int(v) for v in (args[args.index('--grid') + 1] if '--grid' in args else '3x2').split('x'))
PAD = int(args[args.index('--pad') + 1]) if '--pad' in args else 8
preview = args[args.index('--preview') + 1] if '--preview' in args else None

im = bpy.data.images.load(src)
W, H = im.size
px = np.empty(W * H * 4, dtype=np.float32)
im.pixels.foreach_get(px)
img = px.reshape(H, W, 4)[::-1, :, :3].astype(np.float64)  # (rows from the top)

key = np.array([1.0, 0.0, 1.0])
m = np.minimum(img[:, :, 0], img[:, :, 2]) - img[:, :, 1]
alpha = np.clip((0.9 - m) / 0.6, 0.0, 1.0)
a = np.maximum(alpha, 1e-3)[:, :, None]
colour = np.clip((img - (1.0 - a) * key) / a, 0.0, 1.0)  # (the magenta taken back out)
EDGE = 4
near = alpha < 0.9
for _ in range(EDGE):
    near = near | np.roll(near, 1, 0) | np.roll(near, -1, 0) | np.roll(near, 1, 1) | np.roll(near, -1, 1)
spill = np.maximum(np.minimum(colour[:, :, 0], colour[:, :, 2]) - colour[:, :, 1], 0.0) * (1.0 if '--despill-all' in args else near)
colour[:, :, 0] -= spill
colour[:, :, 2] -= spill
alpha[:2] = alpha[-2:] = 0.0
alpha[:, :2] = alpha[:, -2:] = 0.0
print("BACKGROUND magenta-ness %.2f (median), %d%% of the sheet clear" % (np.median(m), 100 * (alpha == 0).mean()))


def spread(rgb, opaque, passes=24):
    """Fills the clear pixels' colour from their opaque neighbours, outwards."""
    rgb = rgb.copy()
    known = opaque.copy()
    for _ in range(passes):
        acc = np.zeros_like(rgb)
        n = np.zeros(known.shape)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            k = np.roll(known, (dy, dx), axis=(0, 1))
            acc += np.roll(rgb, (dy, dx), axis=(0, 1)) * k[:, :, None]
            n += k
        fill = (~known) & (n > 0)
        rgb[fill] = acc[fill] / n[fill][:, None]
        known = known | fill
    rgb[~known] = rgb[known].mean(axis=0)
    return rgb


# ----- colour matching (CIE Lab, D65; the colours are sRGB)
WHITE = np.array([0.95047, 1.0, 1.08883])
TO_XYZ = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750],
                   [0.0193339, 0.1191920, 0.9503041]])
E = 6.0 / 29.0


def to_lab(c):
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    t = (lin @ TO_XYZ.T) / WHITE
    f = np.where(t > E ** 3, np.cbrt(t), t / (3 * E * E) + 4.0 / 29.0)
    return np.stack([116 * f[:, 1] - 16, 500 * (f[:, 0] - f[:, 1]), 200 * (f[:, 1] - f[:, 2])], axis=1)


def from_lab(lab):
    fy = (lab[:, 0] + 16) / 116
    f = np.stack([fy + lab[:, 1] / 500, fy, fy - lab[:, 2] / 200], axis=1)
    t = np.where(f > E, f ** 3, 3 * E * E * (f - 4.0 / 29.0)) * WHITE
    lin = np.clip(t @ np.linalg.inv(TO_XYZ).T, 0.0, 1.0)
    return np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)


def describe(c):
    m = c.mean(axis=0) * 255
    return "rgb (%d, %d, %d), lightness %d" % (m[0], m[1], m[2], c.mean(axis=1).mean() * 255)


sprites = []
cells = []  # (row0, row1, col0, col1) of each sprite's part of the sheet
if '--row' in args:
    used = np.nonzero((alpha > 0.5).sum(axis=0) >= 2)[0]
    start = used[0]
    for a, b in zip(used[:-1], used[1:]):
        if b - a > 12:
            cells.append((0, H, start, a + 1))
            start = b
    cells.append((0, H, start, used[-1] + 1))
else:
    cw, ch = W // cols, H // rows
    for r in range(rows):
        for c in range(cols):
            cells.append((r * ch, (r + 1) * ch, c * cw, (c + 1) * cw))
for r0, r1, c0, c1 in cells:
    if True:
        cell = alpha[r0:r1, c0:c1] > 0.5
        ys = np.nonzero(cell.sum(axis=1) >= 2)[0]
        xs = np.nonzero(cell.sum(axis=0) >= 2)[0]
        y0, y1, x0, x1 = ys.min() + r0, ys.max() + 1 + r0, xs.min() + c0, xs.max() + 1 + c0
        h, w = y1 - y0 + 2 * PAD, x1 - x0 + 2 * PAD
        out = np.zeros((h, w, 4))
        out[PAD:-PAD, PAD:-PAD, :3] = colour[y0:y1, x0:x1]
        out[PAD:-PAD, PAD:-PAD, 3] = alpha[y0:y1, x0:x1]
        out[:, :, :3] = spread(out[:, :, :3], out[:, :, 3] > 0.5)
        sprites.append((out, y1 - y0))
if '--match' in args:
    refs = []
    for path in sorted(glob.glob(args[args.index('--match') + 1])):
        ref = bpy.data.images.load(path)
        rp = np.empty(ref.size[0] * ref.size[1] * 4, dtype=np.float32)
        ref.pixels.foreach_get(rp)
        rp = rp.reshape(-1, 4)
        refs.append(rp[rp[:, 3] > 0.9, :3].astype(np.float64))
    ref_lab = to_lab(np.concatenate(refs))
    ours = np.concatenate([o[:, :, :3][o[:, :, 3] > 0.9] for o, _ in sprites])
    lab = to_lab(ours)
    mu, sd = lab.mean(axis=0), lab.std(axis=0)
    gain = np.clip(ref_lab.std(axis=0) / np.maximum(sd, 1e-3), 0.5, [2.0, 1.25, 1.25])
    print("MATCH gain (lightness, green-red, blue-yellow): %.2f %.2f %.2f; means %s -> %s" % (
        gain[0], gain[1], gain[2], np.round(mu, 1), np.round(ref_lab.mean(axis=0), 1)))
    for o, _ in sprites:
        flat = o[:, :, :3].reshape(-1, 3)
        o[:, :, :3] = from_lab((to_lab(flat) - mu) * gain + ref_lab.mean(axis=0)).reshape(o.shape[0], o.shape[1], 3)
    print("MATCH before: " + describe(ours))
    print("MATCH after:  " + describe(np.concatenate([o[:, :, :3][o[:, :, 3] > 0.9] for o, _ in sprites])))
    print("MATCH ref:    " + describe(from_lab(ref_lab)))
for k, (out, plant_h) in enumerate(sprites):
    h, w = out.shape[:2]
    res = bpy.data.images.new("sprite%d" % k, w, h, alpha=True)
    res.pixels.foreach_set(out[::-1].astype(np.float32).ravel())
    path = "%s_%d.png" % (prefix, k)
    res.filepath_raw = path
    res.file_format = 'PNG'
    res.save()
    print("SPRITE %d: %d x %d px (aspect %.3f), plant %.3f of sprite 1's height; pad %.4f of its height -> %s"
          % (k, w, h, w / h, plant_h / sprites[1][1], PAD / h, path))

if preview:  # (each sprite over grey, side by side)
    gap = 16
    pw = sum(s[0].shape[1] for s in sprites) + gap * (len(sprites) + 1)
    ph = max(s[0].shape[0] for s in sprites) + 2 * gap
    pv = np.full((ph, pw, 3), 0.45)
    x = gap
    for out, _ in sprites:
        h, w = out.shape[:2]
        a = out[:, :, 3:4]
        pv[ph - gap - h:ph - gap, x:x + w] = out[:, :, :3] * a + pv[ph - gap - h:ph - gap, x:x + w] * (1 - a)
        x += w + gap
    p = bpy.data.images.new("pv", pw, ph)
    rgba = np.concatenate([pv, np.ones((ph, pw, 1))], axis=2)
    p.pixels.foreach_set(rgba[::-1].astype(np.float32).ravel())
    p.filepath_raw = preview
    p.file_format = 'PNG'
    p.save()
