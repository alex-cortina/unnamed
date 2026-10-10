# Paints the flowers off the zombie's texture (Blender 5.2, headless).
# blender -b --python noflowers.py -- IN.glb OUT.glb [DEBUG_DIR]
# The flowers are only paint (no shapes). It finds them by color (purple,
# white petals, yellow centers), grows that area a little to take the whole
# flower, and fills it from the paint around it. The normal map gets the same
# fill, so no flower bumps stay behind.
import bpy, sys, numpy as np

args = sys.argv[sys.argv.index('--') + 1:]
IN, OUT = args[0], args[1]
DBG = args[2] if len(args) > 2 else None
GROW = 7  # pixels

def pixels(im):
    w, h = im.size
    return np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)

def grow(m, n):
    for _ in range(n):
        g = m.copy()
        g[1:] |= m[:-1]; g[:-1] |= m[1:]; g[:, 1:] |= m[:, :-1]; g[:, :-1] |= m[:, 1:]
        m = g
    return m

def fill(img, hole, valid):
    # push-pull: average the good pixels down a pyramid, then pull back up.
    w = valid & ~hole
    levels = []
    c = img * w[..., None]; wt = w.astype(np.float32)
    while min(c.shape[:2]) > 1:
        levels.append((c, wt))
        h2, w2 = c.shape[0] // 2 * 2, c.shape[1] // 2 * 2
        c = c[:h2, :w2].reshape(h2 // 2, 2, w2 // 2, 2, -1).sum((1, 3))
        wt = wt[:h2, :w2].reshape(h2 // 2, 2, w2 // 2, 2).sum((1, 3))
    est = c / np.maximum(wt, 1e-6)[..., None]
    for c, wt in reversed(levels):
        up = np.repeat(np.repeat(est, 2, 0), 2, 1)
        up = np.pad(up, ((0, c.shape[0] - up.shape[0]), (0, c.shape[1] - up.shape[1]), (0, 0)), mode='edge')
        own = c / np.maximum(wt, 1e-6)[..., None]
        a = np.clip(wt, 0, 1)[..., None]
        est = own * a + up * (1 - a)
    out = img.copy()
    out[hole] = est[hole]
    return out

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=IN)
tex = bpy.data.images['texture_0']; nrm = bpy.data.images['normal']
a = pixels(tex); rgb = a[..., :3]
r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
mx = rgb.max(-1); mn = rgb.min(-1)
purple = (b > r + 0.06) & (b > g + 0.08)
white = (mn > 0.72) & (mx - mn < 0.10) & (b > r - 0.06)
yellow = (r > 0.5) & (g > 0.42) & (r - b > 0.22) & (g - b > 0.18) & (mx - mn > 0.25)
seed = purple | white | yellow
# near a flower, also take the shaded petal edges: pale and grey, or bluish
near = grow(seed, 16)
petal = near & (((mx - mn < 0.13) & (mn > 0.42)) | ((b > r - 0.01) & (mn > 0.3)))
hole = grow(seed | petal, GROW)
valid = mx > 0.03  # the black gaps between UV islands are not paint
hole &= valid
print("FLOWERS purple", int(purple.sum()), "white", int(white.sum()), "yellow", int(yellow.sum()), "filled", int(hole.sum()))

# keep the fine grain: add the high detail from paint a little way off
filled = fill(a, hole, valid)
sh = np.roll(a, (23, 17), (0, 1)); ok = np.roll(valid & ~hole, (23, 17), (0, 1))
low = fill(sh, ~ok, np.ones_like(ok))
blur = sum(np.roll(low, (dy, dx), (0, 1)) for dy in (-3, 0, 3) for dx in (-3, 0, 3)) / 9
detail = (low - blur) * ok[..., None]
filled[hole, :3] += detail[hole, :3] * 0.8
filled = np.clip(filled, 0, 1); filled[..., 3] = a[..., 3]
tex.pixels.foreach_set(filled.ravel())

n = pixels(nrm)
nf = fill(n, hole, valid); nf[..., 3] = n[..., 3]
nrm.pixels.foreach_set(nf.ravel())
for im in (tex, nrm):
    im.pack()

if DBG:
    for name, arr in (("tex_before", a), ("tex_after", filled)):
        im = bpy.data.images.new(name, arr.shape[1], arr.shape[0], alpha=True)
        im.pixels.foreach_set(arr.ravel()); im.filepath_raw = f"{DBG}/{name}.png"; im.file_format = 'PNG'; im.save()

bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB')
print("SAVED", OUT)
