# blender -b --python flatten_top.py -- IN.glb OUT.glb --from Z0 --full Z1
# Flattens a kit piece's sloping top (Meshy made the gate arch's caps rise toward the back: measured 2026-10-10, 0.45 m
# over its depth): every point is lowered by the top's slope times how far back it is, fully above Z1, not at all below
# Z0, eased between (so the stone below is untouched). The slope is measured from the top itself (rays down at the
# front and the back). Prints its top's height before and after, at the front and the back.
import bpy, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
a = sys.argv[sys.argv.index("--") + 1:]
src, out = a[0], a[1]
z0 = float(a[a.index('--from') + 1]); z1 = float(a[a.index('--full') + 1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = [x for x in bpy.data.objects if x.type == 'MESH'][0]
def tops():
    tree = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())
    v = [o.matrix_world @ x.co for x in o.data.vertices]
    x0, x1 = min(p.x for p in v), max(p.x for p in v); y0, y1 = min(p.y for p in v), max(p.y for p in v)
    def h(y):
        hs = [tree.ray_cast(Vector((x0 + (x1 - x0) * (i + 0.5) / 9, y, 50)), Vector((0, 0, -1)), 100)[0] for i in range(9)]
        hs = sorted(p.z for p in hs if p)
        return hs[len(hs) // 2]
    yf, yb = y0 + (y1 - y0) * 0.1, y0 + (y1 - y0) * 0.9
    return yf, yb, h(yf), h(yb)
yf, yb, hf, hb = tops()
print("FLAT before: top %.3f at the front (y %.2f), %.3f at the back (y %.2f)" % (hf, yf, hb, yb))
slope = (hb - hf) / (yb - yf)
for vtx in o.data.vertices:
    z = vtx.co.z
    w = 0.0 if z <= z0 else (1.0 if z >= z1 else (z - z0) / (z1 - z0))
    w = w * w * (3 - 2 * w)
    vtx.co.z = z - slope * (vtx.co.y - yf) * w
o.data.update()
yf, yb, hf, hb = tops()
print("FLAT after: top %.3f at the front, %.3f at the back" % (hf, hb))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB')
