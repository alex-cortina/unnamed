# blender -b IN.blend --python capearm.py -- OUT.blend [--amp A] [--reach M] [--export GLB] [--dry]
# Cape next to the arms: the cloth the arm runs into at the back of the "running" swing gets a small
# weight to that side's upper arm, so the arm carries the cape edge out with it instead of passing
# through it. Run it once, on weights that do not have it yet (the pipeline: sprint.py, then this).
#  - For each side, the frames of the back swing (the upper arm's angle behind the chest's down axis in
#    the top part of its range) are posed; every cloth vertex (little arm weight, outside the torso:
#    beside it or behind the back, in the rest pose) gets closeness = how near its posed position comes
#    to the arm's posed capsule (upper arm + forearm), 1 inside the arm's surface, 0 beyond `reach`.
#  - weight = amp * closeness (max over the frames), smoothed along the mesh, added to the upper arm
#    (the vertex's other weights scale down to make room), then top 4 influences, normalized.
import bpy, sys, math
import numpy as np
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]
AMP = float(args[args.index("--amp") + 1]) if "--amp" in args else 0.6
REACH = float(args[args.index('--reach') + 1]) if '--reach' in args else 0.08
export = args[args.index('--export') + 1] if '--export' in args else None
dry = '--dry' in args
P = 'mixamorig:'
BACK_TOP = 0.45   # of the swing's range: frames whose back angle is in this top part count
SMOOTH = 6        # mesh smoothing passes of the added weight

sc = bpy.context.scene
arm = bpy.data.objects['wanderer_rig']
mesh = bpy.data.objects['wanderer']
act = bpy.data.actions['running']


def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def seg_dist(Pts, a, b):
    d = b - a
    t = np.clip(((Pts - a) @ d) / (d @ d), 0, 1)
    return np.linalg.norm(Pts - (a + t[:, None] * d), axis=1)


# ---- weights, rest positions, mesh edges (over unique positions: the mesh has UV seams)
names = [vg.name for vg in mesh.vertex_groups]
V = len(mesh.data.vertices)
W = np.zeros((V, len(names)))
for v in mesh.data.vertices:
    for g in v.groups:
        W[v.index, g.group] = g.weight
P0 = np.array([v.co for v in mesh.data.vertices])
key = np.round(P0 / 1e-4).astype(np.int64)
_u, inv = np.unique(key, axis=0, return_inverse=True)
inv = inv.ravel()
nu = inv.max() + 1
e = np.array([ed.vertices[:] for ed in mesh.data.edges])
E = np.unique(np.sort(inv[e], axis=1), axis=0)
E = E[E[:, 0] != E[:, 1]]
deg = np.bincount(E.ravel(), minlength=nu).astype(np.float64)


def smooth_field(f, iters):
    for _ in range(iters):
        acc = np.bincount(E[:, 0], weights=f[E[:, 1]], minlength=nu) + np.bincount(E[:, 1], weights=f[E[:, 0]], minlength=nu)
        f = 0.5 * f + 0.5 * np.where(deg > 0, acc / np.maximum(deg, 1), f)
    return f


def side_groups(side):
    return [i for i, n in enumerate(names) if n.startswith(P + side) and ('Arm' in n or 'Hand' in n)]


armw = W[:, side_groups('Left') + side_groups('Right')].sum(1)
x, y, z = P0.T
# cloth outside the torso: beside it (|x| past the ribs) or behind the back; not the arms themselves
cloth = (1 - ss(0.3, 0.6, armw)) * ss(0.75, 0.85, z) * np.maximum(ss(0.15, 0.19, np.abs(x)), ss(0.07, 0.11, y))

arm.animation_data.action = act
arm.animation_data.action_slot = act.slots[0]
frames = list(range(1, int(act.frame_range[1])))


def arm_pitch(side):
    ch = arm.pose.bones[P + 'Spine2'].matrix.to_3x3().normalized() @ arm.data.bones[P + 'Spine2'].matrix_local.to_3x3().inverted()
    a = arm.pose.bones[P + side + 'Arm']
    d = ch.inverted() @ (a.tail - a.head).normalized()
    return math.degrees(math.atan2(d.y, -d.z))


pitch = {s: {} for s in ('Left', 'Right')}
for f in frames:
    sc.frame_set(f)
    for s in pitch:
        pitch[s][f] = arm_pitch(s)

add = {}
for side in ('Left', 'Right'):
    lo, hi = min(pitch[side].values()), max(pitch[side].values())
    back = [f for f in frames if pitch[side][f] >= hi - (hi - lo) * BACK_TOP]
    own = W[:, side_groups(side)].sum(1)
    close = np.zeros(V)
    for f in back:
        sc.frame_set(f)
        dg = bpy.context.evaluated_depsgraph_get()
        ev = mesh.evaluated_get(dg)
        me = ev.to_mesh()
        Pv = np.array([v.co for v in me.vertices])
        ev.to_mesh_clear()
        pb = arm.pose.bones
        segs = [(np.array(pb[P + side + 'Arm'].head), np.array(pb[P + side + 'ForeArm'].head)),
                (np.array(pb[P + side + 'ForeArm'].head), np.array(pb[P + side + 'Hand'].head))]
        d = np.minimum(*[seg_dist(Pv, a, b) for a, b in segs])
        r = np.median(d[own > 0.95])  # the arm's radius around its bones, this frame
        close = np.maximum(close, 1 - ss(r - 0.02, r + REACH, d))
    c = close * cloth * (x * (1 if side == 'Left' else -1) > 0.0)
    cu = np.zeros(nu)
    np.maximum.at(cu, inv, c)
    cu = smooth_field(cu, SMOOTH)
    add[side] = AMP * cu[inv] * (x * (1 if side == 'Left' else -1) > 0.0)
    print("SIDE %s back frames %s swing %.1f..%.1f; verts with added weight > 0.05: %d, > 0.2: %d, max %.3f" % (
        side, back, lo, hi, (add[side] > 0.05).sum(), (add[side] > 0.2).sum(), add[side].max()))

Wn = W.copy()
for side in ('Left', 'Right'):
    a = add[side]
    j = names.index(P + side + 'Arm')
    Wn *= (1 - a)[:, None]
    Wn[:, j] += a
idx = np.argsort(-Wn, axis=1)[:, 4:]
np.put_along_axis(Wn, idx, 0, axis=1)
Wn[Wn < 0.005] = 0
Wn /= Wn.sum(1, keepdims=True)
changed = np.nonzero(np.abs(Wn - W).max(1) > 1e-6)[0]
print("CHANGED verts", len(changed), "max influences", (Wn > 0).sum(1).max(), "sum", Wn.sum(1).min(), Wn.sum(1).max())
if dry:
    sys.exit(0)

groups = mesh.vertex_groups
for vi in changed.tolist():
    for j in range(len(names)):
        if W[vi, j] > 0 and Wn[vi, j] == 0:
            groups[j].remove([vi])
        elif Wn[vi, j] > 0:
            groups[j].add([vi], float(Wn[vi, j]), 'REPLACE')

idle = bpy.data.actions['idle']
arm.animation_data.action = idle
arm.animation_data.action_slot = idle.slots[0]
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
if export:
    bpy.ops.export_scene.gltf(filepath=export, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                              export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                              export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("DONE")
