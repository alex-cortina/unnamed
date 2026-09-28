# blender -b --python split_segments.py -- IN.glb OUT.glb --count N
# Cuts a fitted wall (fit_piece.py: its length along x, centred) into N slices of equal length across x, each its own
# object (seg_00 ... from its -x end), nothing moved: so each slice can fade on its own in the game where it hides the
# player (the near walls). The cut faces are left open: the slices always stand side by side. Keeps UVs and materials.
import bpy, bmesh, sys
a = sys.argv[sys.argv.index("--") + 1:]
src, out = a[0], a[1]
N = int(a[a.index('--count') + 1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = [x for x in bpy.data.objects if x.type == 'MESH'][0]
xs = [v.co.x for v in o.data.vertices]
x0, x1 = min(xs), max(xs)
for i in range(N):
    lo = x0 + (x1 - x0) * i / N
    hi = x0 + (x1 - x0) * (i + 1) / N
    s = o.copy(); s.data = o.data.copy(); s.name = "seg_%02d" % i
    bpy.context.scene.collection.objects.link(s)
    bm = bmesh.new(); bm.from_mesh(s.data)
    for co, no, keep_above in ((lo, (1, 0, 0), True), (hi, (1, 0, 0), False)):
        if (co <= x0 + 1e-6 and keep_above) or (co >= x1 - 1e-6 and not keep_above):
            continue
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-7, plane_co=(co, 0, 0), plane_no=no,
                               clear_inner=keep_above, clear_outer=not keep_above)
    bm.to_mesh(s.data); bm.free()
    print("SEG", s.name, "x %.3f..%.3f" % (lo, hi), len(s.data.polygons), "faces")
bpy.data.objects.remove(o)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB')
