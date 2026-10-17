# blender -b --python fit_fbx_piece.py -- IN.fbx TEXTURE_PREFIX OUT.glb --height H [--tris N]
# fit_piece.py for a Meshy FBX download: imports the FBX, gives it Meshy's textures (TEXTURE_PREFIX + ".png" the
# colour, "_normal.png", "_metallic_roughness.png" or "_metallic.png" and "_roughness.png"), then fits it to the game as fit_piece.py does: scaled so it stands
# H metres tall, centred on its width, its foot at 0, its front face (Meshy's front, Blender -Y: the game's +Z) at 0;
# decimated to about N triangles (default: none). Prints FIT: its size in metres and its triangles.
import bpy, sys
a = sys.argv[sys.argv.index("--") + 1:]
src, tex, out = a[0], a[1], a[2]
H = float(a[a.index('--height') + 1])
N = int(a[a.index('--tris') + 1]) if '--tris' in a else 0
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
meshes = [x for x in bpy.data.objects if x.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for m in meshes:
    m.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
for e in [x for x in bpy.data.objects if x != o]:
    bpy.data.objects.remove(e)
o.parent = None
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# the material: Meshy's textures, as the glTF exporter reads them
mat = bpy.data.materials.new("wall")
mat.use_nodes = True
nt = mat.node_tree
bsdf = nt.nodes["Principled BSDF"]
def image(path, colour):
    n = nt.nodes.new("ShaderNodeTexImage")
    n.image = bpy.data.images.load(path)
    n.image.colorspace_settings.name = "sRGB" if colour else "Non-Color"
    return n
base = image(tex + ".png", True)
nt.links.new(base.outputs["Color"], bsdf.inputs["Base Color"])
normal_map = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(image(tex + "_normal.png", False).outputs["Color"], normal_map.inputs["Color"])
nt.links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
import os
if os.path.exists(tex + "_metallic_roughness.png"):  # (some downloads have the two in one texture ...)
    mr = image(tex + "_metallic_roughness.png", False)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(mr.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
else:  # (... others as two)
    nt.links.new(image(tex + "_roughness.png", False).outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(image(tex + "_metallic.png", False).outputs["Color"], bsdf.inputs["Metallic"])
o.data.materials.clear()
o.data.materials.append(mat)

v = [x.co.copy() for x in o.data.vertices]
mn = [min(p[i] for p in v) for i in range(3)]; mx = [max(p[i] for p in v) for i in range(3)]
print("RAW size %.3f x %.3f x %.3f (x, y, z)" % (mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]))
s = H / (mx[2] - mn[2])
cx = (mn[0] + mx[0]) / 2
for x in o.data.vertices:
    x.co.x = (x.co.x - cx) * s; x.co.y = (x.co.y - mn[1]) * s; x.co.z = (x.co.z - mn[2]) * s
o.data.update()
tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
if N and tris > N:
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = N / tris
    bpy.ops.object.modifier_apply(modifier='d')
print("FIT size %.3f x %.3f x %.3f m (wide, deep, tall), %d triangles" % ((mx[0] - mn[0]) * s, (mx[1] - mn[1]) * s, H,
    sum(len(p.vertices) - 2 for p in o.data.polygons)))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB')
