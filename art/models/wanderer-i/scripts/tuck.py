# Hidden layers at the thighs tucked a little deeper: a point with another surface straight out over it (out from the
# thigh bone, within REACH) moves inward toward the bone by min(TUCK, the gap to that surface times SHARE), so the
# inner layer has more room before it reaches the cloth over it (they came through 1-2.5 cm deep in the run, the stop
# and the special; measured 2026-10-02). Only points that are covered move, so nothing seen at rest changes; the motion
# (the weights) is untouched. Points that touch another piece move with it (or not at all), so no seam opens. CLASSES picks what moves: "skin" (the skin under the trousers), "all".
#   blender -b ../wanderer-i.blend --python tuck.py -- OUT.blend [TUCK] [SHARE] [CLASSES]
import bpy, sys, colorsys, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]; TUCK = float(args[1]) if len(args) > 1 else 0.015; SHARE = float(args[2]) if len(args) > 2 else 0.8
CLASSES = args[3] if len(args) > 3 else "all"; REACH = 0.08
P = "mixamorig:"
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
skin = (hsv[:, 0] * 360 < 40) & (hsv[:, 1] > 0.35) & (hsv[:, 2] > 0.35)
bvh = BVHTree.FromPolygons([Vector(p) for p in co], polys)
legs = [(np.array(arm.data.bones[P + s + "UpLeg"].head_local), np.array(arm.data.bones[P + s + "UpLeg"].tail_local)) for s in ("Left", "Right")]
move = np.zeros((nv, 3)); n = 0
for i in range(nv):
    if CLASSES == "skin" and not skin[i]: continue
    p = co[i]; best = None
    for h, t in legs:
        d = t - h; k = np.dot(p - h, d) / np.dot(d, d)
        if k < 0.0 or k > 1.0: continue
        c = h + d * k; L = np.linalg.norm(p - c)
        if L < 0.16 and (best is None or L < best[1]): best = (c, L)
    if best is None or best[1] < 0.03: continue
    o = (p - best[0]) / best[1]
    hit = bvh.ray_cast(Vector(p) + Vector(o) * 0.003, Vector(o), REACH)
    if hit[0] is None or i in polys[hit[2]]: continue
    t_ = min(TUCK, SHARE * hit[3], best[1] - 0.03)
    if t_ > 0: move[i] = -o * t_; n += 1
# points that must stay together move together, by the smallest move among them (so nothing seen moves and no seam
# opens): copies of one point (texture seams), and points on two pieces that touch at rest (within SEAM)
SEAM = 0.006
E = np.array([e.vertices[:] for e in me.edges]); par = np.arange(nv)
def root(a):
    while par[a] != a: par[a] = par[par[a]]; a = par[a]
    return a
for a, b in E:
    ra, rb = root(a), root(b)
    if ra != rb: par[ra] = rb
island = np.array([root(i) for i in range(nv)])
from mathutils.kdtree import KDTree
kd = KDTree(nv)
for i, c in enumerate(co): kd.insert(c, i)
kd.balance()
grp = np.arange(nv)
def groot(a):
    while grp[a] != a: grp[a] = grp[grp[a]]; a = grp[a]
    return a
for i in np.nonzero(np.linalg.norm(move, axis=1) > 0)[0]:
    for c, j, d in kd.find_range(co[i], SEAM):
        if j != i and (island[j] != island[i] or d < 1e-4):
            ri, rj = groot(i), groot(j)
            if ri != rj: grp[ri] = rj
g = np.array([groot(i) for i in range(nv)])
mag = np.linalg.norm(move, axis=1); small = {}
for i in np.nonzero(g != np.arange(nv))[0].tolist() + [int(x) for x in set(g[g != np.arange(nv)])]:
    k = g[i]
    if k not in small or mag[i] < mag[small[k]]: small[k] = i
for k, i in small.items():
    move[g == k] = move[i]
new = co + move
me.vertices.foreach_set("co", new.astype(np.float32).ravel()); me.update()
print("TUCK %s: points tucked %d (mean %.1f mm, max %.1f mm)" % (CLASSES, int((np.linalg.norm(move, axis=1) > 0).sum()), 1000 * np.linalg.norm(move, axis=1)[np.linalg.norm(move, axis=1) > 0].mean(), 1000 * np.linalg.norm(move, axis=1).max()))
bpy.ops.wm.save_as_mainfile(filepath=out)
