# The right leg's cloth (trousers and the skirt layers round the right thigh) takes the weights of the mirrored place on
# the clean left leg, Left and Right swapped: the right trouser leg's inner side was tied 44-64% to the LEFT thigh (the
# left one's to the right thigh: 0-1%), so in the lunges the left leg dragged it across into a sheet (the dash attack;
# measured 2026-10-02). The user's rule: copy the good side.
#   blender -b ../wanderer-i.blend --python mirror_leg.py -- OUT.blend [REACH] [TOL]
import bpy, sys, numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree
args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]; REACH = float(args[1]) if len(args) > 1 else 0.17; TOL = float(args[2]) if len(args) > 2 else 0.02
P = "mixamorig:"
arm = bpy.data.objects["wanderer_rig"]; mesh = bpy.data.objects["wanderer"]; me = mesh.data
nv = len(me.vertices); co = np.array([v.co[:] for v in me.vertices])
gn = [g.name for g in mesh.vertex_groups]
W = np.zeros((nv, len(gn)))
for v in me.vertices:
    for g in v.groups: W[v.index, g.group] = g.weight
swap = lambda n: n.replace("Left", "@").replace("Right", "Left").replace("@", "Right")
perm = [gn.index(swap(n)) if swap(n) in gn else c for c, n in enumerate(gn)]
b = arm.data.bones[P + "RightUpLeg"]; h = np.array(b.head_local); t = np.array(b.tail_local); d = t - h
k = ((co - h) @ d) / (d @ d)
dist = np.linalg.norm(co - (h + np.clip(k, 0, 1)[:, None] * d), axis=1)
zone = (co[:, 0] < -0.005) & (k > -0.25) & (k < 1.05) & (dist < REACH)
kd = KDTree(nv)
for i in range(nv): kd.insert(co[i], i)
kd.balance()
Wn = W.copy(); done = 0; miss = 0
for i in np.nonzero(zone)[0]:
    q = co[i].copy(); q[0] = -q[0]
    c_, j, dd = kd.find(Vector(q))
    if dd > TOL:
        miss += 1; continue
    Wn[i] = W[j][perm]; done += 1
key = np.round(co / 1e-4).astype(np.int64); _, inv = np.unique(key, axis=0, return_inverse=True); inv = inv.ravel()
S_ = np.zeros((inv.max() + 1, len(gn))); np.add.at(S_, inv, Wn); Wn = S_[inv] / np.bincount(inv)[inv][:, None]
changed = 0
for i in np.nonzero(np.abs(Wn - W).max(1) > 1e-5)[0].tolist():
    row = Wn[i]; k4 = np.argsort(-row)[:4]; s4 = row[k4].sum()
    for c in range(len(gn)): mesh.vertex_groups[c].remove([i])
    for c in k4:
        if row[c] > 1e-4: mesh.vertex_groups[int(c)].add([i], float(row[c] / s4), 'REPLACE')
    changed += 1
print("MIRROR right leg zone %d points: copied from the left %d, no mirror within %.0f mm %d; changed %d" % (zone.sum(), done, TOL * 1000, miss, changed))
bpy.ops.wm.save_as_mainfile(filepath=out)
