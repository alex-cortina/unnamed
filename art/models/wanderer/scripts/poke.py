# blender -b X.blend --python poke.py -- ACTION [frames]
# Arm poking out through the back cloth: an arm vertex counts when, looking along the chest's forward
# axis, back cloth lies in front of it (toward the chest) within 0.35 m but none lies behind it (it would
# show on top of the cape to a camera behind him). Per frame and side; also the visible arm length.
import bpy, sys, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
args = sys.argv[sys.argv.index("--") + 1:]
sc = bpy.context.scene
arm = bpy.data.objects['wanderer_rig']; mesh = bpy.data.objects['wanderer']
a = bpy.data.actions[args[0]]; arm.animation_data.action = a; arm.animation_data.action_slot = a.slots[0]
frames = [int(f) for f in args[1].split(',')] if len(args) > 1 else list(range(1, int(a.frame_range[1])))
names = [vg.name for vg in mesh.vertex_groups]
V = len(mesh.data.vertices)
W = np.zeros((V, len(names)))
for v in mesh.data.vertices:
    for g in v.groups: W[v.index, g.group] = g.weight
P0 = np.array([v.co for v in mesh.data.vertices])
def grp(side, parts):
    return [i for i, n in enumerate(names) if n.startswith('mixamorig:' + side) and any(p in n for p in parts)]
armw = {s: W[:, grp(s, ('Arm', 'Hand'))].sum(1) for s in ('Left', 'Right')}
upw = {s: W[:, grp(s, ('Arm',))].sum(1) - W[:, grp(s, ('ForeArm',))].sum(1) for s in ('Left', 'Right')}
polys = [tuple(p.vertices) for p in mesh.data.polygons]
anyarm = armw['Left'] + armw['Right']
back = [i for i, p in enumerate(polys) if anyarm[list(p)].max() < 0.5 and P0[list(p), 1].mean() > 0.04 and P0[list(p), 2].mean() > 0.6]
armv = {s: np.nonzero(armw[s] > 0.9)[0] for s in ('Left', 'Right')}
tot = {'Left': 0, 'Right': 0}
for f in frames:
    sc.frame_set(f)
    dg = bpy.context.evaluated_depsgraph_get()
    ev = mesh.evaluated_get(dg); me = ev.to_mesh()
    Pv = [v.co.copy() for v in me.vertices]
    ev.to_mesh_clear()
    ch = arm.pose.bones['mixamorig:Spine2'].matrix.to_3x3().normalized() @ arm.data.bones['mixamorig:Spine2'].matrix_local.to_3x3().inverted()
    bk = (ch @ Vector((0, 1, 0))).normalized()  # toward a camera behind him
    bvh = BVHTree.FromPolygons(Pv, [polys[i] for i in back])
    row = []
    for s in ('Left', 'Right'):
        n = 0
        for vi in armv[s][::2]:
            p = Pv[vi]
            fr = bvh.ray_cast(p - bk * 0.002, -bk, 0.35)
            if fr[0] is None:
                continue
            bh = bvh.ray_cast(p + bk * 0.002, bk, 1.0)
            if bh[0] is None:
                n += 1
        tot[s] += n
        row.append("%s %4d" % (s[0], n))
    print("F%3d  " % f + "  ".join(row))
print("TOTAL L %d R %d" % (tot['Left'], tot['Right']))
