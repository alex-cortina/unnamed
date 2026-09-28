# blender -b --python match_stone.py -- IN.png SLABS.png REF.glb OUT.png [--lift L]
# Recolours a paving texture (sandstone_paving.png, from make_tile.py) so its slabs are the stone of a wall model
# (REF.glb: plain_wall.glb, from wall_module.py): the mean and spread of lightness and of each colour axis (CIE Lab)
# over its slab tops (SLABS.png, from slab_map.py: pixels well inside a slab) are moved to those of the wall's stone
# (its surface's texels, by area, but for its moss: olive-green ones), the whole texture moved the same way (its joints
# and moss keep their place against the stone). --lift L: L more lightness (Lab, 0..100) on top (default 0).
# Prints MATCH: the slab tops' colour before and after, and the stone's.
import bpy, sys
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, slabs_path, ref, out = args[0], args[1], args[2], args[3]
LIFT = float(args[args.index('--lift') + 1]) if '--lift' in args else 0.0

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
    return "rgb (%d, %d, %d), saturation %d" % (m[0], m[1], m[2], (c.max(axis=1) - c.min(axis=1)).mean() * 255)


# the wall's stone: its texels, by area over its surface, not its moss
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=ref)
me = [o for o in bpy.data.objects if o.type == 'MESH'][0].data
img = [l.from_node.image for l in me.materials[0].node_tree.links
       if l.to_socket.name == 'Base Color' and l.from_node.type == 'TEX_IMAGE'][0]
me.calc_loop_triangles()
uvl = me.uv_layers.active.data
area = np.array([t.area for t in me.loop_triangles])
uvs = np.array([[uvl[l].uv[:] for l in t.loops] for t in me.loop_triangles])
rng = np.random.default_rng(1)
pick = rng.choice(len(area), 200000, p=area / area.sum())
r = rng.random((200000, 2))
s = np.sqrt(r[:, 0])
p = (uvs[pick] * np.stack([1 - s, s * (1 - r[:, 1]), s * r[:, 1]], axis=1)[:, :, None]).sum(axis=1)
w, h = img.size
wp = np.empty(w * h * 4, dtype=np.float32)
img.pixels.foreach_get(wp)
wp = wp.reshape(h, w, 4)
stone = wp[(np.floor(p[:, 1] % 1.0 * h)).astype(int).clip(0, h - 1), (np.floor(p[:, 0] % 1.0 * w)).astype(int).clip(0, w - 1), :3].astype(np.float64)
lab = to_lab(stone)
hue = np.degrees(np.arctan2(lab[:, 2], lab[:, 1]))
moss = (hue > 84.0) & (np.hypot(lab[:, 1], lab[:, 2]) > 12.0)
stone_lab = lab[~moss]

# the paving's slab tops
pave = bpy.data.images.load(src)
W, H = pave.size
px = np.empty(W * H * 4, dtype=np.float32)
pave.pixels.foreach_get(px)
px = px.reshape(-1, 4)
sl = bpy.data.images.load(slabs_path)
sl.colorspace_settings.name = 'Non-Color'
sp = np.empty(W * H * 4, dtype=np.float32)
sl.pixels.foreach_get(sp)
tops = sp.reshape(-1, 4)[:, 3] > 0.6
all_lab = to_lab(px[:, :3].astype(np.float64))
mu, sd = all_lab[tops].mean(axis=0), all_lab[tops].std(axis=0)
ref_mu, ref_sd = stone_lab.mean(axis=0), stone_lab.std(axis=0)
gain = np.clip(ref_sd / np.maximum(sd, 1e-3), 0.5, 1.5)
moved = (all_lab - mu) * gain + ref_mu + np.array([LIFT, 0.0, 0.0])
before = px[tops, :3].astype(np.float64)
px[:, :3] = from_lab(moved).astype(np.float32)
res = bpy.data.images.new("paving", W, H, alpha=True)
res.pixels.foreach_set(px.ravel())
res.filepath_raw = out
res.file_format = 'PNG'
res.save()
print("MATCH slab tops before: " + describe(before))
print("MATCH slab tops after:  " + describe(px[tops, :3].astype(np.float64)))
print("MATCH the wall's stone: " + describe(from_lab(stone_lab)) + " (%d%% of its surface moss)" % (100 * moss.mean()))
