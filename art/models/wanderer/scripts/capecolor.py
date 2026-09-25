# blender -b IN.blend --python capecolor.py -- OUT.blend [--export GLB] [--dry] [--debug DIR]
# The mantle (the short torn cape over his upper back and shoulders) has a dark V painted on its back,
# right under the hood, in the hood's charcoal: it reads as the hood running down onto the cloak. This
# repaints that V as the mantle's olive cloth and keeps its painted detail (folds, creases, wear).
#  - Where: texels (texture_0) on the outside of the mantle, behind the neck, below the hood's rim
#    (RIM_Z) and above BOTTOM_Z. "Outside": a ray from the texel backwards (or along its normal) leaves
#    the body, so the hood's own shell inside the mantle, and the cape under it, are left alone.
#    Near the rim (above NECK_Z) a texel must also see the sky and lie behind RIM_Y, which keeps the
#    hood's lip and the collar in the gap between hood and mantle out.
#    Each texel's 3D point comes from its triangle (UV to 3D), so the work happens on the surface:
#    fields are blurred in 3D, which is the same on both sides of a UV seam (no seams).
#  - How dark: the texels' Lab lightness, blurred in 3D (LOW_SIGMA m), against the cloth beside the V
#    (L_cloth) and the hood (L_hood). Fully hood-dark = 1, cloth-light = 0. Kept only where it joins the
#    rim (the V), so small dark blotches elsewhere on the cloth stay.
#  - The fix, per texel (Lab): the low-frequency color moves to the cloth's mean by that weight; the
#    detail (texel minus its blurred value) is kept and scaled by the cloth's spread over the V's
#    spread, so the V keeps its folds with the cloth's contrast. The change is carried a few texels
#    into the empty gutter around each UV island, so mipmaps and filtering see no edge.
#  - The hood (above the rim) and the front are not touched (the front mantle flaps have no V).
# Idempotent: the first run stores the untouched texture in the blend as "texture_0_orig" (fake user,
# not exported); every run works from it. Without it, a texture that already looks fixed is refused.
import bpy, sys, os, tempfile
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]
export = args[args.index('--export') + 1] if '--export' in args else None
debug = args[args.index('--debug') + 1] if '--debug' in args else None
dry = '--dry' in args

RIM_Z = (1.562, 1.573)    # m: the hood's rim at the back; full fix below the first, none above the second
BOTTOM_Z = (1.36, 1.40)   # m: none below the first (the cape under the mantle hem), full above the second
BACK_Y = (-0.01, 0.04)    # m: behind the neck only (none in front of the first)
NECK_Z = 1.55             # m: above this, a texel must also see the sky (see `outer`) and lie behind RIM_Y
RIM_Y = (0.045, 0.065)    # m: the hood's lip is in front of this (y), the mantle's top edge behind it
LOW_SIGMA = 0.012         # m: the blur that splits color (low) from painted detail (high)
FEATHER = 0.004           # m: extra blur of the weight, for a soft edge
VOX = 0.004               # m: the voxel size of the 3D fields
GUTTER = 6                # texels the change is carried into the empty space around each UV island
N = 2048

me_obj = bpy.data.objects['wanderer']
me = me_obj.data
img = bpy.data.images['texture_0']

# ---- the source texture: the stored original, or the current one (stored on the first real run)
orig_img = bpy.data.images.get('texture_0_orig')
first = orig_img is None
src_img = img if first else orig_img
assert tuple(src_img.size) == (N, N)
px = np.empty(N * N * 4, np.float32)
src_img.pixels.foreach_get(px)
px = px.reshape(N, N, 4)  # rows bottom-up: row = v * N
rgb = px[..., :3].astype(np.float64)


def lab(c):
    sh = c.shape
    c = c.reshape(-1, 3)
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    xyz = lin @ M_RGB.T / WHITE
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[:, 1] - 16, 500 * (f[:, 0] - f[:, 1]), 200 * (f[:, 1] - f[:, 2])], 1).reshape(sh)


def unlab(L):
    sh = L.shape
    L = L.reshape(-1, 3)
    fy = (L[:, 0] + 16) / 116
    f = np.stack([fy + L[:, 1] / 500, fy, fy - L[:, 2] / 200], 1)
    xyz = np.where(f > 0.206893, f ** 3, (f - 16 / 116) / 7.787) * WHITE
    lin = np.clip(xyz @ np.linalg.inv(M_RGB).T, 0, 1)
    return np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055).reshape(sh)


M_RGB = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
WHITE = np.array([0.9505, 1.0, 1.089])


def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


# ---- mesh (rest pose), texel -> triangle + barycentrics
nl = len(me.loops)
lv = np.empty(nl, np.int32); me.loops.foreach_get('vertex_index', lv)
uv = np.empty(nl * 2, np.float32); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)
F = len(me.polygons)
ls = np.empty(F, np.int32); me.polygons.foreach_get('loop_start', ls)
lt = np.empty(F, np.int32); me.polygons.foreach_get('loop_total', lt)
assert (lt == 3).all()
P = np.array([me_obj.matrix_world @ v.co for v in me.vertices])
tri = lv[ls[:, None] + np.arange(3)]
fn = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]])
# smooth normals over welded positions (the mesh is split at UV seams)
key = np.round(P / 1e-5).astype(np.int64)
_u, weld = np.unique(key, axis=0, return_inverse=True)
weld = weld.ravel()
vn = np.zeros((weld.max() + 1, 3))
for k in range(3):
    np.add.at(vn, weld[tri[:, k]], fn)
vn /= np.maximum(np.linalg.norm(vn, axis=1), 1e-12)[:, None]

T = uv[ls[:, None] + np.arange(3)] * N
fid = -np.ones((N, N), np.int32)
bary = np.zeros((N, N, 3), np.float32)
for f in range(F):
    a, b, c = T[f]
    x0 = int(max(0, np.floor(min(a[0], b[0], c[0])))); x1 = int(min(N - 1, np.ceil(max(a[0], b[0], c[0]))))
    y0 = int(max(0, np.floor(min(a[1], b[1], c[1])))); y1 = int(min(N - 1, np.ceil(max(a[1], b[1], c[1]))))
    X, Y = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(d) < 1e-12:
        continue
    l1 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / d
    l2 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / d
    ins = (l1 >= -1e-6) & (l2 >= -1e-6) & (1 - l1 - l2 >= -1e-6)
    fid[y0:y1 + 1, x0:x1 + 1][ins] = f
    bary[y0:y1 + 1, x0:x1 + 1][ins] = np.stack([l1[ins], l2[ins], 1 - l1[ins] - l2[ins]], 1)
inside = fid >= 0
iy, ix = np.nonzero(inside)
tf = fid[iy, ix]
tb = bary[iy, ix].astype(np.float64)
tp = np.einsum('nk,nkj->nj', tb, P[tri[tf]])
tn = np.einsum('nk,nkj->nj', tb, vn[weld[tri[tf]]])
tn /= np.maximum(np.linalg.norm(tn, axis=1), 1e-12)[:, None]
tlab = lab(rgb[iy, ix])

# ---- candidates: behind the neck, in the mantle's height band; then outside only
x, y, z = tp.T
cand = (y > BACK_Y[0]) & (z > BOTTOM_Z[0]) & (z < RIM_Z[1] + 0.03) & (np.abs(x) < 0.35)
bvh = BVHTree.FromPolygons([Vector(p) for p in P], [tuple(t) for t in tri], all_triangles=True, epsilon=0.0)
outer = np.zeros(len(tp), bool)
back = Vector((0.0, 1.0, 0.0))
SKY = (Vector((0.0, 0.0, 1.0)), Vector((0.0, 0.5, 0.866)))
for i in np.nonzero(cand)[0]:
    p = Vector(tp[i]); n = Vector(tn[i])
    for dirn in (back, n):
        if dirn.dot(n) <= 0.05:
            continue
        hit = bvh.ray_cast(p + n * 0.002, dirn, 1.0)
        if hit[0] is None:
            outer[i] = True
            break
    if outer[i] and p.z > NECK_Z:
        # near the rim, also open to the sky: the hood's lip, and the collar in the gap between the
        # hood and the mantle's top edge, have the hood above them
        outer[i] = any(bvh.ray_cast(p + n * 0.002, s, 1.0)[0] is None for s in SKY)
use = cand & outer
print("TEXELS candidates %d, outside %d" % (cand.sum(), use.sum()))

# ---- 3D fields on a voxel grid (normalized Gaussian blur of what the outer texels carry)
lo = tp[use].min(0) - 0.05
dims = np.ceil((tp[use].max(0) + 0.05 - lo) / VOX).astype(int) + 1
vi = np.floor((tp - lo) / VOX).astype(int)


def gblur(g, sigma):
    s = sigma / VOX
    r = int(np.ceil(3 * s))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / s) ** 2)
    k /= k.sum()
    for ax in range(3):
        pad = [(0, 0)] * 3; pad[ax] = (r, r)
        gp = np.pad(g, pad)
        n = g.shape[ax]
        g = sum(k[j] * np.take(gp, np.arange(j, j + n), axis=ax) for j in range(2 * r + 1))
    return g


def field(vals, sel, sigma):
    # blur vals (n, c) of the texels in sel; returns the blurred value at every texel in `use`
    c = vals.shape[1]
    acc = np.zeros(tuple(dims) + (c + 1,))
    idx = vi[sel]
    for j in range(c):
        np.add.at(acc[..., j], (idx[:, 0], idx[:, 1], idx[:, 2]), vals[sel, j])
    np.add.at(acc[..., c], (idx[:, 0], idx[:, 1], idx[:, 2]), 1.0)
    acc = np.stack([gblur(acc[..., j], sigma) for j in range(c + 1)], -1)
    # trilinear sample at the texel points (voxel centers at lo + (i + 0.5) * VOX)
    q = (tp[use] - lo) / VOX - 0.5
    q0 = np.clip(np.floor(q).astype(int), 0, dims - 2)
    fr = np.clip(q - q0, 0, 1)
    res = np.zeros((len(q), c + 1))
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                wgt = (fr[:, 0] if dx else 1 - fr[:, 0]) * (fr[:, 1] if dy else 1 - fr[:, 1]) * (fr[:, 2] if dz else 1 - fr[:, 2])
                res += wgt[:, None] * acc[q0[:, 0] + dx, q0[:, 1] + dy, q0[:, 2] + dz]
    return res[:, :c] / np.maximum(res[:, c:], 1e-9)


U = np.nonzero(use)[0]
low = field(tlab, use, LOW_SIGMA)          # low-frequency Lab at each outer texel
det = tlab[U] - low                         # painted detail
ux, uy, uz = tp[U].T
gate = ss(RIM_Z[1], RIM_Z[0], uz) * ss(BOTTOM_Z[0], BOTTOM_Z[1], uz) * ss(BACK_Y[0], BACK_Y[1], uy)
# near the rim, only behind the hood's lip (its lower edge hangs in front of RIM_Y behind the neck)
gate *= 1 - ss(NECK_Z, NECK_Z + 0.01, uz) * (1 - ss(RIM_Y[0], RIM_Y[1], uy))

# the hood's and the cloth's lightness: the hood above the rim, the cloth beside the V
hood = (z > 1.65) & inside[iy, ix]
L_hood = np.median(tlab[hood, 0])
side = (gate > 0.99) & (np.abs(ux) > 0.17) & (uz < 1.52)
L_cloth = np.median(low[side, 0])
dark = ss(0.0, 1.0, (L_cloth - low[:, 0]) / (L_cloth - L_hood) * 1.15)
w = gate * dark
# keep the dark region joined to the rim (the V): flood fill over voxels, from the rim band down
vm = np.zeros(tuple(dims), bool)
vw = vi[U]
vm[vw[w > 0.08, 0], vw[w > 0.08, 1], vw[w > 0.08, 2]] = True
seed = np.zeros_like(vm)
top = (w > 0.08) & (uz > RIM_Z[0] - 0.02)
seed[vw[top, 0], vw[top, 1], vw[top, 2]] = True
reach = seed.copy()
while True:
    grown = reach.copy()
    for ax in range(3):
        grown |= np.roll(reach, 1, ax) | np.roll(reach, -1, ax)
    grown &= vm
    if (grown == reach).all():
        break
    reach = grown
w = w * reach[vw[:, 0], vw[:, 1], vw[:, 2]]
wsel = np.zeros(len(tp), bool); wsel[U] = True
wfull = np.zeros((len(tp), 1)); wfull[U, 0] = w
w = np.clip(field(wfull, wsel, FEATHER)[:, 0], 0, 1)

core = w > 0.9
if core.sum() < 100:
    raise SystemExit("capecolor: no dark V found (already fixed?). Nothing done.")
cloth = side & (dark < 0.05)
mu_c = low[cloth].mean(0)
sd_c = det[cloth].std(0)
sd_v = det[core].std(0)
print("L hood %.1f, cloth %.1f; V core %d texels, low L %.1f; cloth Lab %s sd %s; V detail sd %s" % (
    L_hood, L_cloth, core.sum(), low[core, 0].mean(), np.round(mu_c, 2), np.round(sd_c, 2), np.round(sd_v, 2)))
if first and low[core, 0].mean() > (L_hood + L_cloth) / 2:
    raise SystemExit("capecolor: the V already looks like cloth and there is no texture_0_orig. Nothing done.")
gain = np.clip(sd_c / np.maximum(sd_v, 1e-6), 1.0, 2.0)
new_low = low + w[:, None] * (mu_c - low)
new_det = det * (1 + w[:, None] * (gain - 1))
new_rgb = unlab(new_low + new_det)
delta = np.zeros((N, N, 3))
delta[iy[U], ix[U]] = new_rgb - rgb[iy[U], ix[U]]
print("CHANGED texels > 1/255: %d, max %.3f" % ((np.abs(delta).max(-1) > 1 / 255).sum(), np.abs(delta).max()))

# ---- carry the change into the gutter (empty texels only), averaging the neighbours that have one
have = inside.copy()
for _ in range(GUTTER):
    acc = np.zeros_like(delta); cnt = np.zeros((N, N))
    for dy_, dx_ in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
        acc += np.roll(delta * have[..., None], (dy_, dx_), (0, 1))
        cnt += np.roll(have, (dy_, dx_), (0, 1))
    grow = ~have & (cnt > 0)
    delta[grow] = acc[grow] / cnt[grow][:, None]
    have |= grow
res = px.copy()
res[..., :3] = np.clip(rgb + delta, 0, 1)
res[..., :3] = np.round(res[..., :3] * 255) / 255

if debug:
    os.makedirs(debug, exist_ok=True)
    wm = np.zeros((N, N)); wm[iy[U], ix[U]] = w
    np.save(os.path.join(debug, 'w.npy'), wm.astype(np.float32))
    np.save(os.path.join(debug, 'new.npy'), res[..., :3].astype(np.float32))
    np.save(os.path.join(debug, 'orig.npy'), rgb.astype(np.float32))
    np.savez(os.path.join(debug, 'pts.npz'), p=tp[U], n=tn[U], w=w, lab=tlab[U], low=low, iy=iy[U], ix=ix[U])
if dry:
    sys.exit(0)

if first:
    # store the untouched texture, byte for byte, as texture_0_orig
    tmp = os.path.join(tempfile.gettempdir(), "texture_0_orig.png")
    with open(tmp, 'wb') as fh:
        fh.write(img.packed_file.data)
    orig_img = bpy.data.images.load(tmp)
    orig_img.name = 'texture_0_orig'
    orig_img.colorspace_settings.name = img.colorspace_settings.name
    orig_img.pack()
    orig_img.filepath = ''
    orig_img.use_fake_user = True
    os.remove(tmp)
img.pixels.foreach_set(res.astype(np.float32).ravel())
img.update()
img.pack()
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
if export:
    bpy.ops.export_scene.gltf(filepath=export, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                              export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                              export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("DONE")
