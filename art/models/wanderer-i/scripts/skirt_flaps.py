# Two helper bones for the skirt's two top front flaps: "SkirtFlapL" and "SkirtFlapR", hinged at the belt. The game
# turns each with its thigh (WandererRig.swing_flaps), so the flap lies on the thigh and does not stay behind.
# Why: the user, 2026-10-07: when he runs, "the very first two top flaps" should "extend and just stay on his thigh".
# Measured: the two flaps are pieces of mesh of their own (632 and 733 points, about 14 cm wide, from under the belt
# down to z 0.75), and they ride the hips (0.68 and 0.70). Tried first (not used): the whole skirt front riding the
# thigh more (it turns about the hip joint, 18 cm behind the flaps: their tops lifted off the belt and tore), and
# all of the skirt's front on hinge bones that only kept clear of the thigh (no clear gain).
# How: each flap is found from a point on it (SEEDS, rest pose: the nearest point on a piece of PIECE points or more),
# with the small loose pieces that lie on it (Meshy's flaps hold patches of their own cloth as pieces of their own).
# Its bone hangs from the flap's top edge at the belt line (HINGE_Z, the flap's frontmost y there), a child of the
# hips, so at no swing the flap moves as it did. The flap's points below the belt give the bone a share of their
# weights: none at HINGE_Z, all of it RAMP lower. No vertex moves.
#   blender -b wanderer-i.blend --python skirt_flaps.py -- OUT.blend
import bpy, sys, numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree
OUT = sys.argv[sys.argv.index("--") + 1]
SEEDS = {"Left": (0.08, -0.40, 0.80), "Right": (-0.08, -0.40, 0.80)}
NAMES = {"Left": "SkirtFlapL", "Right": "SkirtFlapR"}
PIECE = 300
TOUCH = 0.004   # m
HINGE_Z = 0.93
RAMP = 0.05
LENGTH = 0.2
m = bpy.data.objects["wanderer"]; me = m.data; rig = bpy.data.objects["wanderer_rig"]
MW = np.array(m.matrix_world)
for n in NAMES.values():
    if n in rig.data.bones: raise SystemExit("the bones are there already")
nv = len(me.vertices); rest = np.empty(nv * 3); me.vertices.foreach_get("co", rest); co = rest.reshape(-1, 3) @ MW[:3, :3].T + MW[:3, 3]
ed = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get("vertices", ed); ed = ed.reshape(-1, 2)
par = np.arange(nv)
def find(x):
    while par[x] != x: par[x] = par[par[x]]; x = par[x]
    return x
for p, q in ed.tolist():
    rp, rq = find(p), find(q)
    if rp != rq: par[rp] = rq
root = np.array([find(i) for i in range(nv)]); ids, cnt = np.unique(root, return_counts=True); size = dict(zip(ids.tolist(), cnt.tolist()))
big = np.array([size[int(r)] >= PIECE for r in root])
flap = {}
for side, s in SEEDS.items():
    d = np.linalg.norm(co - np.array(s), axis=1); d[~big] = 1e9; i = int(d.argmin())
    pts = np.nonzero(root == root[i])[0]
    # the small loose pieces that lie on the flap (patches of its own cloth, within TOUCH of it) go with it: left
    # behind, they showed as black holes in the flap when it swung (the user, 2026-10-07)
    kd = KDTree(len(pts))
    for k, j in enumerate(pts): kd.insert(Vector(co[j]), k)
    kd.balance(); patches = set()
    for j in np.nonzero((np.abs(co[:, 0] - co[pts, 0].mean()) < 0.15) & (np.abs(co[:, 2] - co[pts, 2].mean()) < 0.3))[0]:
        if size[int(root[j])] < PIECE and kd.find(Vector(co[j]))[2] < TOUCH: patches.add(int(root[j]))
    if patches: pts = np.concatenate([pts, np.nonzero(np.isin(root, list(patches)))[0]])
    print("   %s: %d small patches lie on it (%d points)" % (side, len(patches), sum(size[r] for r in patches)))
    flap[side] = pts
    band = pts[np.abs(co[pts, 2] - HINGE_Z) < 0.02]
    hy = co[band, 1].min() if len(band) else co[pts, 1].min()
    flap[side + "_hinge"] = Vector((float(co[pts, 0].mean()), float(hy), HINGE_Z))
    print("FLAP %s: %d points (the nearest %.1f mm from the seed); x %+.2f..%+.2f, z %.2f..%.2f; hinge at (%+.3f %+.3f %.2f)" % (
        side, len(pts), d[i] * 1000, co[pts, 0].min(), co[pts, 0].max(), co[pts, 2].min(), co[pts, 2].max(), *flap[side + "_hinge"]))
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='EDIT')
inv = rig.matrix_world.inverted()
for side, n in NAMES.items():
    h = flap[side + "_hinge"]; eb = rig.data.edit_bones.new(n)
    eb.head = inv @ h; eb.tail = inv @ (h - Vector((0, 0, LENGTH))); eb.roll = 0.0
    eb.parent = rig.data.edit_bones["mixamorig:Hips"]; eb.use_connect = False; eb.use_deform = True
bpy.ops.object.mode_set(mode='OBJECT')
def smooth(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
for side, n in NAMES.items():
    g = m.vertex_groups.new(name=n); groups = list(m.vertex_groups); k = 0
    for i in flap[side]:
        s = float(smooth(HINGE_Z - co[i, 2], 0.0, RAMP))
        if s <= 0.01: continue
        v = me.vertices[int(i)]; w = {gr.group: gr.weight for gr in v.groups}; tot = sum(w.values()) or 1.0
        w = {kk: x / tot * (1 - s) for kk, x in w.items()}; w[g.index] = s
        keep = [kk for kk in sorted(w, key=lambda kk: -w[kk])[:4] if w[kk] > 1e-4]; tot = sum(w[kk] for kk in keep)
        for kk in list(w):
            if kk in keep: groups[kk].add([int(i)], w[kk] / tot, 'REPLACE')
            elif kk != g.index: groups[kk].remove([int(i)])
        k += 1
    print("   %s: %d points ride it" % (n, k))
me.update()
print("ARMATURE has %d bones" % len(rig.data.bones))
bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
print("SAVED", OUT)
