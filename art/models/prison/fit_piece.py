# blender -b --python fit_piece.py -- IN.glb OUT.glb --height H [--tris N]
# Fits a Meshy kit piece to the game as it is (no recolouring): scaled so it stands H metres tall, centred on its
# width, its foot at 0, its front face (Meshy's front, Blender -Y: the game's +Z) at 0, so it stands back from where
# it is placed; decimated to about N triangles (default 150000), keeping its UVs and its own textures.
# Prints FIT: its size in metres and its triangles.
import bpy, sys
a = sys.argv[sys.argv.index("--") + 1:]
src, out = a[0], a[1]
H = float(a[a.index('--height') + 1])
N = int(a[a.index('--tris') + 1]) if '--tris' in a else 150000
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = [x for x in bpy.data.objects if x.type == 'MESH'][0]
bpy.context.view_layer.objects.active = o
bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
v = [x.co.copy() for x in o.data.vertices]
mn = [min(p[i] for p in v) for i in range(3)]; mx = [max(p[i] for p in v) for i in range(3)]
s = H / (mx[2] - mn[2])
cx = (mn[0] + mx[0]) / 2
for x in o.data.vertices:
    x.co.x = (x.co.x - cx) * s; x.co.y = (x.co.y - mn[1]) * s; x.co.z = (x.co.z - mn[2]) * s
o.data.update()
tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
if tris > N:
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = N / tris
    bpy.ops.object.modifier_apply(modifier='d')
print("FIT size %.3f x %.3f x %.3f m (wide, deep, tall), %d triangles" % ((mx[0] - mn[0]) * s, (mx[1] - mn[1]) * s, H,
    sum(len(p.vertices) - 2 for p in o.data.polygons)))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB')
