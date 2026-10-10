# Layers at the thighs that lie under other cloth (the trousers under the skirt flaps, the skin under the trousers)
# move as the cloth over them. Before, the hidden layer followed the thigh bone more than the cloth over it (the skirt
# follows the hips more), so it came out through the skirt when a thigh lifted: in the run-stop brake, the dash and the
# run (measured 2026-10-02: weight gap 0.23 on the points that came through, 0.03 on the rest).
# Each point with a dark or skin surface straight out over it (out from its thigh bone, within REACH, on the same leg)
# takes the weights of the place the ray meets; passes repeat, so a layer under two layers ends up with the outermost
# one's weights. The cloth over (the points the rays meet) never changes. Around the hidden points the change fades
# smoothly to nothing over FADE edge steps (each point the average of its neighbours).
#   blender -b IN.blend --python cover.py -- OUT.blend [REACH] [FADE] [PASSES]
import bpy, sys, colorsys, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc
args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]; REACH = float(args[1]) if len(args) > 1 else 0.08; FADE = int(args[2]) if len(args) > 2 else 12
PASSES = int(args[3]) if len(args) > 3 else 3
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
green = (hsv[:, 0] * 360 >= 48) & (hsv[:, 0] * 360 < 95) & (hsv[:, 1] > 0.08)
outer_polys = [k for k, p in enumerate(polys) if green[list(p)].mean() <= 0.5]   # (the green cloak swings free: not used)
gn = [g.name for g in mesh.vertex_groups]
W = np.zeros((nv, len(gn)))
for v in me.vertices:
    for g in v.groups: W[v.index, g.group] = g.weight
bvh = BVHTree.FromPolygons([Vector(p) for p in co], [polys[k] for k in outer_polys])
legs = [(np.array(arm.data.bones[P + s + "UpLeg"].head_local), np.array(arm.data.bones[P + s + "UpLeg"].tail_local)) for s in ("Left", "Right")]
def nearest_leg(p, clamp):
    best = None
    for s, (h, t) in enumerate(legs):
        d = t - h; k = np.dot(p - h, d) / np.dot(d, d)
        if not clamp and (k < 0.0 or k > 1.0): continue
        c = h + d * np.clip(k, 0, 1); L = np.linalg.norm(p - c)
        if best is None or L < best[2]: best = (s, c, L)
    return best
hits = {}
for i in range(nv):
    b = nearest_leg(co[i], False)
    if b is None or b[2] > 0.16 or b[2] < 1e-4: continue
    o = Vector((co[i] - b[1]) / b[2])
    hit = bvh.ray_cast(Vector(co[i]) + o * 0.003, o, REACH)
    if hit[0] is None: continue
    q = polys[outer_polys[hit[2]]]
    if i in q or nearest_leg(np.array(hit[0]), True)[0] != b[0]: continue   # (not across to the other leg)
    hits[i] = (q, poly_3d_calc([Vector(co[j]) for j in q], hit[0]))
target = W.copy()
for _ in range(PASSES):
    nt = target.copy()
    for i, (q, bw) in hits.items(): nt[i] = sum(b * target[j] for j, b in zip(q, bw))
    target = nt
hidden = np.zeros(nv, bool); hidden[list(hits)] = True
over = np.zeros(nv, bool)
for q, bw in hits.values(): over[list(q)] = True
over &= ~hidden
E = np.array([e.vertices[:] for e in me.edges])
# the fade zone: points within FADE edge steps of a hidden point (not the cloth over)
dist = np.where(hidden, 0, 10 ** 6)
for s in range(1, FADE + 1):
    near = np.zeros(nv, bool); near[E[:, 0][dist[E[:, 1]] == s - 1]] = True; near[E[:, 1][dist[E[:, 0]] == s - 1]] = True
    dist[near & (dist > s) & ~over] = s
free = (dist > 0) & (dist <= FADE)
delta = (target - W) * hidden[:, None]
deg = np.zeros(nv); np.add.at(deg, E[:, 0], 1); np.add.at(deg, E[:, 1], 1)
for _ in range(4 * FADE * FADE):   # (relax: each free point the average of its neighbours; the rest stay fixed)
    acc = np.zeros_like(delta); np.add.at(acc, E[:, 0], delta[E[:, 1]]); np.add.at(acc, E[:, 1], delta[E[:, 0]])
    delta[free] = acc[free] / np.maximum(deg[free], 1)[:, None]
Wn = np.maximum(W + delta, 0); Wn[over] = W[over]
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
print("COVER points under other cloth %d (reach %.2f m, %d passes), fade zone %d points over %d steps; changed %d" % (len(hits), REACH, PASSES, int(free.sum()), FADE, changed))
bpy.ops.wm.save_as_mainfile(filepath=out)
