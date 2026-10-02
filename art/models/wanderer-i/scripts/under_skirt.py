# Green cloak cloth that hangs under the dark skirt (the cape's side panels and front strips at the thighs) moves as the
# skirt over it does: it takes the weights of the dark cloth straight out from it (within REACH m, the place the ray
# meets). Before, the two followed the thighs differently and the green came out through the skirt when a thigh swung
# (running 172 points a frame, the dash up to 309; measured 2026-10-02). The change fades out over FADE edge steps into
# the green beside it, so the cloak does not tear where it comes out from under the skirt.
#   blender -b ../wanderer-i.blend --python under_skirt.py -- OUT.blend [REACH] [FADE]
import bpy, sys, colorsys, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc
args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]; REACH = float(args[1]) if len(args) > 1 else 0.10; FADE = int(args[2]) if len(args) > 2 else 6
arm = bpy.data.objects["wanderer_rig"]; mesh = bpy.data.objects["wanderer"]; me = mesh.data
nv = len(me.vertices); co = np.array([v.co[:] for v in me.vertices]); polys = [tuple(p.vertices) for p in me.polygons]
img = None
for nd in me.materials[0].node_tree.nodes:
    if nd.type == 'TEX_IMAGE' and nd.image and 'normal' not in nd.image.name.lower() and 'metal' not in nd.image.name.lower(): img = nd.image
tw, th = img.size; px = np.array(img.pixels[:], np.float32).reshape(th, tw, 4)[:, :, :3]
uv = np.zeros(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
lv = np.zeros(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", lv)
col = np.zeros((nv, 3)); cnt = np.zeros(nv)
x = np.clip((uv[:, 0] % 1) * tw, 0, tw - 1).astype(int); y = np.clip((uv[:, 1] % 1) * th, 0, th - 1).astype(int)
np.add.at(col, lv, px[y, x]); np.add.at(cnt, lv, 1); col /= np.maximum(cnt, 1)[:, None]
hsv = np.array([colorsys.rgb_to_hsv(*c) for c in col])
olive = (hsv[:, 0] * 360 >= 48) & (hsv[:, 0] * 360 < 95) & (hsv[:, 1] > 0.08)
dark_polys = [k for k, p in enumerate(polys) if olive[list(p)].mean() <= 0.5]
gn = [g.name for g in mesh.vertex_groups]
W = np.zeros((nv, len(gn)))
for v in me.vertices:
    for g in v.groups: W[v.index, g.group] = g.weight
hipxy = np.array(arm.data.bones["mixamorig:Hips"].head_local)[:2]
bvh = BVHTree.FromPolygons([Vector(p) for p in co], [polys[k] for k in dark_polys])
target = W.copy(); hidden = np.zeros(nv, bool)
for i in np.nonzero(olive & (co[:, 2] > 0.3) & (co[:, 2] < 1.1))[0]:
    d = co[i, :2] - hipxy; n = np.linalg.norm(d)
    if n < 1e-4: continue
    o = Vector((d[0] / n, d[1] / n, 0.0))
    hit = bvh.ray_cast(Vector(co[i]) + o * 0.002, o, REACH)
    if hit[0] is None: continue
    p = polys[dark_polys[hit[2]]]
    bw = poly_3d_calc([Vector(co[j]) for j in p], hit[0])
    target[i] = sum(b * W[j] for j, b in zip(p, bw)); hidden[i] = True
# how much each point takes: 1 where hidden, fading over FADE edge steps into the olive beside it
E = np.array([e.vertices[:] for e in me.edges])
k = hidden.astype(float); delta = (target - W) * k[:, None]
for _ in range(FADE):   # (spread the change outward, halving each step, only onto olive cloth that is not hidden)
    acc = np.zeros_like(delta); c_ = np.zeros(nv)
    np.add.at(acc, E[:, 0], delta[E[:, 1]]); np.add.at(c_, E[:, 0], (np.abs(delta[E[:, 1]]).sum(1) > 0))
    np.add.at(acc, E[:, 1], delta[E[:, 0]]); np.add.at(c_, E[:, 1], (np.abs(delta[E[:, 0]]).sum(1) > 0))
    grow = olive & ~hidden & (np.abs(delta).sum(1) == 0) & (c_ > 0)
    delta[grow] = 0.5 * acc[grow] / c_[grow, None]
    hidden = hidden | grow
Wn = np.maximum(W + delta, 0)
key = np.round(co / 1e-4).astype(np.int64); _, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.ravel()
S_ = np.zeros((inv.max() + 1, len(gn))); np.add.at(S_, inv, Wn); Wn = S_[inv] / np.bincount(inv)[inv][:, None]
Wn /= np.maximum(Wn.sum(1, keepdims=True), 1e-12)
changed = 0
for i in np.nonzero(np.abs(Wn - W).max(1) > 1e-5)[0].tolist():
    row = Wn[i]; k4 = np.argsort(-row)[:4]; s4 = row[k4].sum()
    for c in range(len(gn)): mesh.vertex_groups[c].remove([i])
    for c in k4:
        if row[c] > 1e-4: mesh.vertex_groups[int(c)].add([i], float(row[c] / s4), 'REPLACE')
    changed += 1
print("UNDERSKIRT green under the skirt %d points (reach %.2f m), faded over %d steps; changed %d" % (int(k.sum()), REACH, FADE, changed))
bpy.ops.wm.save_as_mainfile(filepath=out)
