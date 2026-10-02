# How much a body's mesh tears as it moves: every clip played on it, sampled at STEPS frames each, and every mesh edge
# measured against its rest length. Stretched edges are the strands, threads and tears the eye sees.
#   blender -b BODY.blend --python stretch.py
# Prints, per clip and in all: how many edges stretch past 1.5x and 2.5x of their rest length (counted over the
# samples, per 1000 edges), the worst stretch, and how many seam pairs (points on two pieces touching at rest) come
# apart (per 1000 pairs).
import bpy
import numpy as np

STEPS = 8
arm = bpy.data.objects["wanderer_rig"]
mesh = [o for o in bpy.data.objects if o.type == 'MESH' and any(m.type == 'ARMATURE' for m in o.modifiers)][0]
edges = np.array([e.vertices[:] for e in mesh.data.edges])


def positions(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    ev.to_mesh_clear()
    return co.reshape(-1, 3)


if arm.animation_data is None:
    arm.animation_data_create()
arm.animation_data.action = None
for pb in arm.pose.bones:
    pb.location = (0, 0, 0)
    pb.rotation_quaternion = (1, 0, 0, 0)
    pb.rotation_euler = (0, 0, 0)
    pb.scale = (1, 1, 1)
bpy.context.view_layer.update()
rest = positions(mesh)
rest_len = np.linalg.norm(rest[edges[:, 0]] - rest[edges[:, 1]], axis=1)
ok = rest_len > 1e-5
# Seams: the mesh is many separate pieces; pairs of points on different pieces that touch at rest (within SEAM m) must
# stay together. A pair drifting apart by more than GAP m is a piece coming off (a hand off its arm, a panel off a leg).
SEAM, GAP = 0.006, 0.03
parent_ = list(range(len(rest)))


def find(x):
    while parent_[x] != x:
        parent_[x] = parent_[parent_[x]]
        x = parent_[x]
    return x


for a_, b_ in edges:
    ra, rb = find(a_), find(b_)
    if ra != rb:
        parent_[ra] = rb
island = np.array([find(i) for i in range(len(rest))])
from mathutils.kdtree import KDTree
kd = KDTree(len(rest))
for i, c in enumerate(rest):
    kd.insert(c, i)
kd.balance()
pairs = []
for i in range(0, len(rest), 3):
    for c, j, d in kd.find_range(rest[i], SEAM):
        if island[j] != island[i]:
            pairs.append((i, j))
            break
pairs = np.array(pairs) if pairs else np.zeros((0, 2), int)
print("SEAMS %d pairs between pieces" % len(pairs))
tot15 = tot25 = totg = n = 0
worst_all = 0.0
for act in sorted(bpy.data.actions, key=lambda a: a.name):
    arm.animation_data.action = act
    if act.slots:
        arm.animation_data.action_slot = act.slots[0]
    f0, f1 = act.frame_range
    c15 = c25 = gaps = 0
    worst = 0.0
    for f in np.linspace(f0, f1, STEPS):
        bpy.context.scene.frame_set(int(round(f)))
        p = positions(mesh)
        ratio = np.linalg.norm(p[edges[:, 0]] - p[edges[:, 1]], axis=1)[ok] / rest_len[ok]
        c15 += int((ratio > 1.5).sum())
        c25 += int((ratio > 2.5).sum())
        worst = max(worst, float(ratio.max()))
        if len(pairs):
            gaps += int((np.linalg.norm(p[pairs[:, 0]] - p[pairs[:, 1]], axis=1) > GAP).sum())
    per = 1000.0 / (ok.sum() * STEPS)
    gper = 1000.0 / (max(1, len(pairs)) * STEPS)
    print("STRETCH %-16s >1.5x %7.2f  >2.5x %7.2f  worst %6.1fx  apart %7.2f" % (act.name, c15 * per, c25 * per, worst, gaps * gper))
    tot15 += c15
    tot25 += c25
    totg += gaps
    n += STEPS
    worst_all = max(worst_all, worst)
per = 1000.0 / (ok.sum() * n)
gper = 1000.0 / (max(1, len(pairs)) * n)
print("STRETCH ALL              >1.5x %7.2f  >2.5x %7.2f  worst %6.1fx  apart %7.2f" % (tot15 * per, tot25 * per, worst_all, totg * gper))
