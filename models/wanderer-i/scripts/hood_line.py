# The hood's dark paint below its rim, on the cloak, repainted in the cloak's green (the user's report, 2026-10-16: "I
# just painted the black texture too low and it seeps into the cloak. Below the blue line that I drew should actually be
# green instead of black"). collar_paint.py cleaned the stain under the hood, but took this band for the hood itself:
# it is dark and joins the hood's dark, so only the line can tell them apart. The line is the hood's rim at the back of
# his neck: a height on the body (RIM_Z, measured in MODE look, against the user's picture; it may tilt with x and y:
# RIM_TILT).
# How: every texel near the rim gets its place on the body (as collar_paint.py). The ones below the line, behind his
# neck (Y_MIN), that can be seen from outside and are darker than the cloak (BAD_SHARE of its brightness), are the band;
# grown by MARGIN for its soft edge; filled with the clean cloak's colours around it (collar_paint.py's harmonic fill).
# Nothing above the line, and nothing else in the texture, changes.
#   blender -b wanderer-i.blend --python hood_line.py -- MODE PICS_DIR [OUT.blend]
#   MODE: plain | look (pictures with height stripes: 1 cm white, 5 cm red, the line blue) | debug (the band to paint, in
#   magenta) | fix
import bpy, numpy as np, sys, math, time, os
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
args = sys.argv[sys.argv.index("--") + 1:]
MODE, SCR = args[0], args[1]
OUT = args[2] if len(args) > 2 else ""
RIM_Z = 1.665         # metres: nothing above this height is touched (the hood's rim, facing back, is at 1.655 to 1.69)
RIM_TILT = (0.0, 0.0)  # (the stripes' tilt in MODE look)
NZ_CLOAK = 0.42       # see below
Y_MIN = -0.17         # only behind this (the back and sides of the neck; his neck is at y -0.16, he faces -y)
BAND = 0.05           # metres below RIM_Z looked at (the band is 1.63 to 1.655; lower, small dark specks in the cloak stay)
BAD_SHARE = 0.80      # the band: darker than this share of the cloak's brightness
MARGIN = 0.004
FILLVOX = 0.002
VIEW_C = Vector((0.0, 0.06, 1.64)); VIEW_S = 0.6; RW, RH = 1600, 1200
os.makedirs(SCR, exist_ok=True)

m = bpy.data.objects["wanderer"]; me = m.data
rig = bpy.data.objects["wanderer_rig"]
kept_action = rig.animation_data.action if rig.animation_data else None   # (put back before saving)
kept_pose = [(pb.location.copy(), pb.rotation_quaternion.copy(), pb.scale.copy()) for pb in rig.pose.bones]
if rig.animation_data: rig.animation_data.action = None
for pb in rig.pose.bones:
    pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
bpy.context.view_layer.update()
MW = np.array(m.matrix_world)
nv = len(me.vertices); co = np.empty(nv * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3) @ MW[:3, :3].T + MW[:3, 3]
me.calc_loop_triangles(); nt = len(me.loop_triangles)
tv = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("vertices", tv); tv = tv.reshape(-1, 3).astype(np.int64)
tl = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("loops", tl); tl = tl.reshape(-1, 3).astype(np.int64)
uv = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
img = bpy.data.images["texture_0.001"]; W, H = img.size
px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)
LW = np.array([0.2126, 0.7152, 0.0722])


def rim(p):
    """The line's height above (x, y)."""
    return RIM_Z + RIM_TILT[0] * np.abs(p[..., 0]) + RIM_TILT[1] * (-p[..., 1])


# ---- texel -> surface (collar_paint.py's)
t0 = time.time()
P = co[tv]; U = uv[tl] * [W, H]; cen = P.mean(1)
sel = np.nonzero((cen[:, 2] > RIM_Z - 0.25) & (cen[:, 2] < RIM_Z + 0.15) & (cen[:, 1] > Y_MIN - 0.08) & (np.abs(cen[:, 0]) < 0.30))[0]
TY, TX, POS, INS, TRI = [], [], [], [], []
for t in sel:
    a, b, c = U[t]
    x0, x1 = int(np.floor(min(a[0], b[0], c[0]) - 1)), int(np.ceil(max(a[0], b[0], c[0]) + 1))
    y0, y1 = int(np.floor(min(a[1], b[1], c[1]) - 1)), int(np.ceil(max(a[1], b[1], c[1]) + 1))
    d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if x1 - x0 > 600 or y1 - y0 > 600 or abs(d) < 1e-9: continue
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
    w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
    w2 = 1 - w0 - w1
    e = 1.5 / max(1e-6, np.sqrt(abs(d)))
    near = (w0 > -e) & (w1 > -e) & (w2 > -e)
    if not near.any(): continue
    w = np.stack([w0[near], w1[near], w2[near]], 1)
    INS.append(w.min(1) >= 0)
    w = np.clip(w, 0, 1); w /= w.sum(1, keepdims=True)
    TY.append(gy[near].astype(np.int64)); TX.append(gx[near].astype(np.int64)); POS.append(w @ P[t])
    TRI.append(np.full(int(near.sum()), t))
ty, tx, pos, ins, tri = np.concatenate(TY), np.concatenate(TX), np.concatenate(POS), np.concatenate(INS), np.concatenate(TRI)
ok = (ty >= 0) & (ty < H) & (tx >= 0) & (tx < W); ty, tx, pos, ins, tri = ty[ok], tx[ok], pos[ok], ins[ok], tri[ok]
order = np.argsort(~ins, kind="stable"); ty, tx, pos, ins, tri = ty[order], tx[order], pos[order], ins[order], tri[order]
_, first = np.unique(ty * W + tx, return_index=True); ty, tx, pos, ins, tri = ty[first], tx[first], pos[first], ins[first], tri[first]
fn = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
nz = fn[tri, 2]   # (each texel's face: how much it faces up)
col = px[ty, tx, :3].astype(np.float64); lum = col @ LW
print("TEXELS %d  %.1fs" % (len(ty), time.time() - t0))

# ---- what can be seen from outside
bvh = BVHTree.FromPolygons([Vector(v) for v in co], [tuple(int(i) for i in t) for t in tv])
dirs = [Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p))) for p in (math.radians(38), math.radians(62)) for y in [k * math.pi / 4 for k in range(8)]] + [Vector((0, 0, 1))]
vis = np.zeros(len(pos), bool)
for d in dirs:
    todo = np.nonzero(~vis)[0]
    for i, o in zip(todo, pos[todo] + np.array(d) * 0.0006):
        if bvh.ray_cast(Vector(o), d)[0] is None: vis[i] = True
print("VISIBLE %d" % vis.sum())

# below the line: the cloak, which slopes up under the hood (its face turned up more than NZ_CLOAK); the hood's rim
# above it faces back and down (measured at the back of the neck: the rim's faces n.z -0.25 to 0.28, the cloak's 0.55
# to 0.85), so the line is where one meets the other, whatever its height
below = (pos[:, 2] < RIM_Z) & (nz > NZ_CLOAK)
behind = pos[:, 1] > Y_MIN
# the cloak's brightness: the clean mantle well below the line, behind him
mantle = vis & behind & (pos[:, 2] < rim(pos) - 0.10) & (pos[:, 2] > rim(pos) - 0.25)
cloak = float(np.median(lum[mantle]))
cand = vis & below & behind & (pos[:, 2] > rim(pos) - BAND) & (lum < cloak * BAD_SHARE)
_z = vis & behind & (pos[:, 2] > RIM_Z - BAND) & (pos[:, 2] < RIM_Z)
_d = _z & (lum < cloak * BAD_SHARE)
print("CHECK near the rim: %d seen texels, %d dark; dark ones' face n.z: %s" % (_z.sum(), _d.sum(),
    np.round(np.percentile(nz[_d], [5, 25, 50, 75, 95]), 2) if _d.any() else "-"))
print("CHECK dark texels' y %s, z %s" % (np.round(np.percentile(pos[_d, 1], [5, 50, 95]), 3) if _d.any() else "-",
    np.round(np.percentile(pos[_d, 2], [5, 50, 95]), 3) if _d.any() else "-"))
_all = vis & behind & (lum < cloak * BAD_SHARE)
for zb in np.arange(1.52, 1.76, 0.01):
    _b = _all & (pos[:, 2] >= zb) & (pos[:, 2] < zb + 0.01)
    _s = vis & behind & (pos[:, 2] >= zb) & (pos[:, 2] < zb + 0.01)
    print("CHECK z %.2f: %6d seen, %6d dark; dark n.z>%.2f: %6d; dark y %s" % (zb, _s.sum(), _b.sum(), NZ_CLOAK,
        (_b & (nz > NZ_CLOAK)).sum(), np.round(np.percentile(pos[_b, 1], [5, 95]), 3) if _b.any() else "-"))
print("LUM cloak %.3f -> band below %.3f; %d dark texels below the line" % (cloak, cloak * BAD_SHARE, cand.sum()))
if cand.any():
    print("BAND bbox %s %s" % (np.round(pos[cand].min(0), 3), np.round(pos[cand].max(0), 3)))
# grow by MARGIN, never above the line
bad = cand.copy()
if cand.any() and MARGIN > 0:
    bt = KDTree(int(cand.sum()))
    for k, i in enumerate(np.nonzero(cand)[0]): bt.insert(Vector(pos[i]), k)
    bt.balance()
    lo, hi = pos[cand].min(0) - MARGIN, pos[cand].max(0) + MARGIN
    for i in np.nonzero(~cand & below & behind & (pos >= lo).all(1) & (pos <= hi).all(1))[0]:
        if bt.find(Vector(pos[i]))[2] < MARGIN: bad[i] = True
print("TO PAINT %d texels" % bad.sum())

out = px.copy()
if MODE == "look":
    # height stripes: every centimetre a thin line, every 5 cm a thick one; the line itself (RIM_Z) in blue
    zc = pos[:, 2] * 100.0
    thin = (np.abs(zc - np.round(zc)) < 0.06) & (np.abs(pos[:, 2] - RIM_Z) < 0.08)
    thick = (np.abs(zc / 5.0 - np.round(zc / 5.0)) < 0.02)
    line = np.abs(pos[:, 2] - rim(pos)) < 0.0012
    out[ty[thin], tx[thin], :3] = [1, 1, 1]
    out[ty[thick], tx[thick], :3] = [1, 0.2, 0.2]
    out[ty[line], tx[line], :3] = [0.1, 0.5, 1.0]
elif MODE == "plain":
    pass
elif MODE == "debug":
    out[ty[bad], tx[bad], :3] = [1, 0, 1]
elif MODE == "fix" and bad.any():
    src = vis & behind & ~bad & (lum >= cloak * BAD_SHARE) & below
    lo, hi = pos[bad].min(0) - 0.03, pos[bad].max(0) + 0.03
    src &= (pos >= lo).all(1) & (pos <= hi).all(1)
    keyb = np.floor(pos[bad] / FILLVOX).astype(np.int64); cb = np.unique(keyb, axis=0)
    keys = np.floor(pos[src] / FILLVOX).astype(np.int64); cs, invs = np.unique(keys, axis=0, return_inverse=True); invs = invs.ravel()
    scol = np.zeros((len(cs), 3)); np.add.at(scol, invs, col[src]); scol /= np.bincount(invs, minlength=len(cs))[:, None]
    look = {tuple(c): k for k, c in enumerate(cb.tolist())}
    slook = {tuple(c): k for k, c in enumerate(cs.tolist()) if tuple(c) not in look}
    offs = [(i, j, k) for i in (-1, 0, 1) for j in (-1, 0, 1) for k in (-1, 0, 1) if (i, j, k) != (0, 0, 0)]
    NB = np.full((len(cb), 26), -1, np.int64); FIX = np.zeros((len(cb), 3)); NF = np.zeros(len(cb))
    for k, c in enumerate(cb.tolist()):
        for n, o in enumerate(offs):
            q = (c[0] + o[0], c[1] + o[1], c[2] + o[2])
            j = look.get(q)
            if j is not None: NB[k, n] = j
            else:
                s = slook.get(q)
                if s is not None: FIX[k] += scol[s]; NF[k] += 1
    val = np.tile(np.median(col[src], 0), (len(cb), 1)); has = NB >= 0; cnt = has.sum(1) + NF
    for it in range(4000):
        new = (np.where(has[:, :, None], val[np.clip(NB, 0, None)], 0).sum(1) + FIX) / np.maximum(cnt, 1)[:, None]
        new[cnt == 0] = val[cnt == 0]
        delta = np.abs(new - val).max(); val = new
        if delta < 2e-5: break
    ft = KDTree(len(cb))
    for k, c in enumerate(cb): ft.insert(Vector((c + 0.5) * FILLVOX), k)
    ft.balance()
    newcol = np.empty((int(bad.sum()), 3))
    for n, i in enumerate(np.nonzero(bad)[0]):
        f = ft.find_n(Vector(pos[i]), 8)
        w = np.array([1.0 / (d * d + 1e-8) for (_, _, d) in f]); newcol[n] = (w[:, None] * val[[k for (_, k, _) in f]]).sum(0) / w.sum()
    print("FILL %d cells, %d sweeps; new colour mean %s (the cloak around %s; the band was %s)" % (len(cb), it + 1,
        np.round(newcol.mean(0), 3), np.round(np.median(col[src], 0), 3), np.round(col[bad].mean(0), 3)))
    out[ty[bad], tx[bad], :3] = newcol
print("CHANGED texels %d of %d" % (int((np.abs(out - px).max(2) > 0).sum()), W * H))
img.pixels.foreach_set(out.ravel()); img.update()
if OUT and MODE == "fix":   # (saved before the pictures' camera and world are made: only the texture changes)
    img.pack()
    if rig.animation_data: rig.animation_data.action = kept_action
    for pb, (l, r, sc_) in zip(rig.pose.bones, kept_pose):
        pb.location, pb.rotation_quaternion, pb.scale = l, r, sc_
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
    print("SAVED", OUT)
    if rig.animation_data: rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)

sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
sh = sc.display.shading; sc.display.render_aa = '8'; sh.light = 'FLAT'; sh.color_type = 'TEXTURE'
sc.render.resolution_x = RW; sc.render.resolution_y = RH
sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.8, 0.7, 0.5)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'
def shoot(name, center, scale, pitch, yaw):
    p, y = math.radians(pitch), math.radians(yaw)
    d = Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p)))
    cam.data.ortho_scale = scale; cam.location = center + d * 4
    cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = "%s/%s_%s.png" % (SCR, MODE, name); bpy.ops.render.render(write_still=True)
for name, (p, y) in {"back25": (25, 180), "back38": (38, 180), "left60": (30, 120), "right60": (30, 240),
                     "left90": (30, 90), "right90": (30, 270)}.items():
    shoot(name, VIEW_C, VIEW_S, p, y)
