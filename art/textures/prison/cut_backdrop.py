# blender -b --python cut_backdrop.py -- PAINTED.png GUIDE.png OUT.png [APRON.png ROWS]
# Cuts a painted backdrop piece (ChatGPT: the world outside painted into a guide's magenta, its grey shapes left
# grey) for the game: kept where the guide was magenta (so it meets our walls exactly), and where ChatGPT painted grey
# there anyway (its walls redrawn a little bigger), filled from the painted colours round the gap.
import bpy, sys
import numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
def load(p):
    im = bpy.data.images.load(p)
    W, H = im.size
    px = np.empty(W * H * 4, np.float32); im.pixels.foreach_get(px)
    return px.reshape(H, W, 4)[::-1, :, :3].astype(np.float64), W, H
paint, W, H = load(a[0])
guide, gw, gh = load(a[1])
# the guide, to the painting's size (nearest)
ys = (np.arange(H) * gh / H).astype(int); xs = (np.arange(W) * gw / W).astype(int)
guide = guide[ys][:, xs]
magenta = (guide[..., 0] > 0.8) & (guide[..., 2] > 0.8) & (guide[..., 1] < 0.3)
spread = paint.max(axis=2) - paint.min(axis=2)
grey = spread < 0.04
known = magenta & ~grey
rgb = paint.copy()
todo = magenta & ~known
print("GAP", int(todo.sum()), "of", int(magenta.sum()))
for _ in range(400):
    if not todo.any():
        break
    acc = np.zeros_like(rgb); n = np.zeros((H, W))
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        sk = np.roll(known, (dy, dx), (0, 1)); sr = np.roll(rgb, (dy, dx), (0, 1))
        acc += sr * sk[..., None]; n += sk
    grow = todo & (n > 0)
    rgb[grow] = acc[grow] / n[grow][:, None]
    known = known | grow; todo = todo & ~grow
alpha = magenta.astype(np.float64)
o = bpy.data.images.new("out", W, H, alpha=True)
o.pixels.foreach_set(np.dstack([rgb, alpha])[::-1].astype(np.float32).ravel())
o.filepath_raw = a[2]; o.file_format = 'PNG'; o.save()

# optional: its top ROWS rows with every gap (its walls too) filled from the painted colours round it, all opaque:
# the strip the game mirrors over the piece's top, where the view can reach past it
if len(a) > 4:
    rows = int(a[4])
    top = rgb[:rows].copy(); k = magenta[:rows].copy(); t = ~k
    for _ in range(1500):
        if not t.any():
            break
        acc = np.zeros_like(top); n = np.zeros(k.shape)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sk = np.roll(k, (dy, dx), (0, 1)); sr = np.roll(top, (dy, dx), (0, 1))
            if dy == 1: sk[0] = False
            if dy == -1: sk[-1] = False
            if dx == 1: sk[:, 0] = False
            if dx == -1: sk[:, -1] = False
            acc += sr * sk[..., None]; n += sk
        grow = t & (n > 0)
        top[grow] = acc[grow] / n[grow][:, None]
        k = k | grow; t = t & ~grow
    o = bpy.data.images.new("apron", W, rows, alpha=True)
    o.pixels.foreach_set(np.dstack([top, np.ones((rows, W))])[::-1].astype(np.float32).ravel())
    o.filepath_raw = a[3]; o.file_format = 'PNG'; o.save()
    print("APRON", rows)
