# The foot wraps carried round under the soles.
# Why: on top and on the sides each foot is wrapped in grey bands, but Meshy painted the sole with one grey band, a
# stretch of bare skin and one flat tan band, so the wraps do not go round the foot. It shows whenever a sole turns up
# to the camera (the run; the user's report, 2026-10-03).
# How: every texel of a sole (faces looking down, near the ground, in the rest pose) looks straight up through the
# foot to the foot's top. Where the top is wrap there, the sole takes that colour, a little darker (SHADE): each band
# then meets itself at both edges of the foot, like a band looped round it. Where the top is skin (the toes), a
# sole texel that was a band takes the sole's skin colour beside it; skin stays skin. The heel and the arch (up to
# WRAP_FROM in front of the ankle) are left as Meshy painted them: a bare heel and one band under the arch.
#   blender -b wanderer-i.blend --python sole_wrap.py -- OUT.blend [debug]
import bpy, numpy as np, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]; DEBUG = "debug" in args
FOOT_TOP = 0.15      # metres: the feet are below this (rest pose, he stands on z = 0)
SOLE_TOP = 0.045     # a sole face is below this ...
SOLE_DOWN = -0.5     # ... and its normal points down at least this much
SHADE = 0.88         # the wraps under the foot, against the same wraps on top
WRAP_CHROMA = 0.16   # red minus blue: the wraps are grey-brown (below this), skin and the tan band are not
WRAP_FROM = 0.06     # metres forward of the ankle that the new wraps start. Behind it the sole is left as Meshy painted
                     # it: the bare heel, and one clean band under the arch (0 to 0.06 m; measured below). Over those the way
                     # up ends in the ankle's wraps, which painted rings and torn arcs there.

m = bpy.data.objects["wanderer"]; me = m.data
MW = np.array(m.matrix_world)
nv = len(me.vertices); co = np.empty(nv * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3) @ MW[:3, :3].T + MW[:3, 3]
me.calc_loop_triangles(); nt = len(me.loop_triangles)
tv = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("vertices", tv); tv = tv.reshape(-1, 3).astype(np.int64)
tl = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("loops", tl); tl = tl.reshape(-1, 3).astype(np.int64)
uv = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
img = bpy.data.images["texture_0.001"]; W, H = img.size
px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)
P = co[tv]; U = uv[tl] * [W, H]; cen = P.mean(1)
fn = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
foot = np.nonzero(P[:, :, 2].max(1) < FOOT_TOP)[0]
sole_t = foot[(cen[foot][:, 2] < SOLE_TOP) & (fn[foot][:, 2] < SOLE_DOWN)]
print("FOOT faces %d, sole faces %d" % (len(foot), len(sole_t)))

# ---- texel -> place on the sole
TY, TX, POS, INS = [], [], [], []
for t in sole_t:
    a, b, c = U[t]
    d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(d) < 1e-9: continue
    x0, x1 = int(np.floor(min(a[0], b[0], c[0]) - 1)), int(np.ceil(max(a[0], b[0], c[0]) + 1))
    y0, y1 = int(np.floor(min(a[1], b[1], c[1]) - 1)), int(np.ceil(max(a[1], b[1], c[1]) + 1))
    if x1 - x0 > 600 or y1 - y0 > 600: continue
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
    w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
    w2 = 1 - w0 - w1; e = 1.5 / max(1e-6, np.sqrt(abs(d)))   # (and the texels within about a texel of the face: the sampler reaches them)
    near = (w0 > -e) & (w1 > -e) & (w2 > -e)
    if not near.any(): continue
    w = np.stack([w0[near], w1[near], w2[near]], 1); INS.append(w.min(1) >= 0)
    w = np.clip(w, 0, 1); w /= w.sum(1, keepdims=True)
    TY.append(gy[near].astype(np.int64)); TX.append(gx[near].astype(np.int64)); POS.append(w @ P[t])
ty, tx, pos, ins = np.concatenate(TY), np.concatenate(TX), np.concatenate(POS), np.concatenate(INS)
ok = (ty >= 0) & (ty < H) & (tx >= 0) & (tx < W); ty, tx, pos, ins = ty[ok], tx[ok], pos[ok], ins[ok]
order = np.argsort(~ins, kind="stable"); ty, tx, pos = ty[order], tx[order], pos[order]
_, first = np.unique(ty * W + tx, return_index=True); ty, tx, pos = ty[first], tx[first], pos[first]
col = px[ty, tx, :3].astype(np.float64)
print("SOLE texels %d" % len(ty))

# ---- straight up through the foot: the colour of the foot's top over each sole texel
bvh = BVHTree.FromPolygons([Vector(v) for v in co], [tuple(int(i) for i in t) for t in tv])
def sample(t, loc):
    a, b, c = P[t]; v0, v1, v2 = b - a, c - a, np.array(loc) - a
    d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1
    den = d00 * d11 - d01 * d01
    if abs(den) < 1e-18: return None
    w1 = (d11 * d20 - d01 * d21) / den; w2 = (d00 * d21 - d01 * d20) / den
    q = (1 - w1 - w2) * U[t][0] + w1 * U[t][1] + w2 * U[t][2]
    fx, fy = q[0] - 0.5, q[1] - 0.5; x0, y0 = int(np.floor(fx)), int(np.floor(fy)); ax, ay = fx - x0, fy - y0
    x0, x1, y0, y1 = np.clip([x0, x0 + 1], 0, W - 1).tolist() + np.clip([y0, y0 + 1], 0, H - 1).tolist()
    return (px[y0, x0, :3] * (1 - ax) + px[y0, x1, :3] * ax) * (1 - ay) + (px[y1, x0, :3] * (1 - ax) + px[y1, x1, :3] * ax) * ay
up = Vector((0, 0, 1)); top = np.full((len(pos), 3), np.nan); hit_z = np.full(len(pos), np.nan)
for i, p in enumerate(pos):
    o = Vector(p) + up * 0.002
    for k in range(6):                                   # (the last surface on the way up that is still foot)
        loc, n, t, dist = bvh.ray_cast(o, up)
        if loc is None or loc.z > FOOT_TOP: break
        c = sample(t, loc)
        if c is not None: top[i] = c; hit_z[i] = loc.z
        o = loc + up * 0.0005
got = np.isfinite(top[:, 0])
def is_wrap(c): return (c[:, 0] - c[:, 2] < WRAP_CHROMA) & (c @ np.array([0.2126, 0.7152, 0.0722]) < 0.6)
sole_wrap = is_wrap(col); sole_skin = ~sole_wrap & (col[:, 0] - col[:, 2] > 0.30)   # (the tan band is neither)
# how far along its foot each sole texel is (0 at the ankle, forward to the toes)
rig = bpy.data.objects["wanderer_rig"]; along = np.zeros(len(pos))
for side, sel_side in (("Left", pos[:, 0] > 0), ("Right", pos[:, 0] <= 0)):
    ankle = np.array(rig.matrix_world @ rig.data.bones["mixamorig:%sFoot" % side].head_local)
    toe = np.array(rig.matrix_world @ rig.data.bones["mixamorig:%sToeBase" % side].head_local)
    ax = (toe - ankle)[:2]; ax /= np.linalg.norm(ax)
    along[sel_side] = (pos[sel_side][:, :2] - ankle[:2]) @ ax
for lo in np.arange(-0.10, 0.22, 0.02):
    s_ = (along >= lo) & (along < lo + 0.02)
    if s_.any(): print("  along %+.2f..%+.2f m: %5d texels; now wrap %3d%% skin %3d%% tan %3d%%; top found %3d%%, top height median %.3f" % (lo, lo + 0.02, s_.sum(), 100 * sole_wrap[s_].mean(), 100 * sole_skin[s_].mean(), 100 * (~sole_wrap & ~sole_skin)[s_].mean(), 100 * got[s_].mean(), np.nanmedian(hit_z[s_]) if np.isfinite(hit_z[s_]).any() else 0))
got &= along > WRAP_FROM
wrap_above = got & is_wrap(np.nan_to_num(top))
print("TOP found over %d sole texels (height of the top there: median %.3f m); wrap above %d, skin above %d" % (got.sum(), np.nanmedian(hit_z), wrap_above.sum(), (got & ~wrap_above).sum()))
print("SOLE now: wrap %d, skin %d, other (the tan band) %d texels" % (sole_wrap.sum(), sole_skin.sum(), (~sole_wrap & ~sole_skin).sum()))

new = col.copy()
new[wrap_above] = top[wrap_above] * SHADE
to_skin = got & ~wrap_above & ~sole_skin                 # a band on the sole where the top is bare: the sole's skin
if to_skin.any() and sole_skin.any():
    si = np.nonzero(sole_skin & ~wrap_above)[0]; kd = KDTree(len(si))
    for k, i in enumerate(si): kd.insert(Vector(pos[i]), k)
    kd.balance()
    for i in np.nonzero(to_skin)[0]:
        f = kd.find_n(Vector(pos[i]), 16); w = np.array([1.0 / (d * d + 1e-6) for (_, _, d) in f])
        new[i] = (w[:, None] * col[si[[k for (_, k, _) in f]]]).sum(0) / w.sum()
print("PAINTED: wrap from the top %d texels, band -> skin %d texels, unchanged %d" % (wrap_above.sum(), to_skin.sum(), (~wrap_above & ~to_skin).sum()))
out = px.copy()
if DEBUG:
    out[ty[wrap_above], tx[wrap_above], :3] = [1, 0, 1]; out[ty[to_skin], tx[to_skin], :3] = [0, 1, 1]
else:
    out[ty, tx, :3] = new
img.pixels.foreach_set(out.ravel()); img.update(); img.pack()
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
