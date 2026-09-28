# Fits the Meshy ruins to the game: turned so its gate wall is the west and its cell wall the north, its yard (from
# the back walls' inner faces, measured: raw +y at 0.80, raw +x at 0.76, to the front edges) 11 m across, centred,
# its floor at 0; decimated.
import bpy, sys
a = sys.argv[sys.argv.index("--") + 1:]
src, out, ratio = a[0], a[1], float(a[2])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = [x for x in bpy.data.objects if x.type == 'MESH'][0]
FLOOR = -0.3086
west, east, south, north = -0.80, 0.951, -0.952, 0.76   # (after the turn: x' = -y, y' = x)
s = 11.0 / (((east - west) + (north - south)) / 2)
cx, cy = (west + east) / 2, (south + north) / 2
for v in o.data.vertices:
    x, y, z = v.co
    v.co = ((-y - cx) * s, (x - cy) * s, (z - FLOOR) * s)
o.data.update()
print("SCALE", round(s, 3))
if ratio < 1:
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = ratio
    bpy.ops.object.modifier_apply(modifier='d')
print("TRIS", len(o.data.polygons))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_materials='EXPORT' if o.data.materials else 'NONE')
