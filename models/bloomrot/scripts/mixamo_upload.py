# Makes the Bloomrot's Mixamo upload (Blender 5.2, headless).
# blender -b --python mixamo_upload.py
# Reads the raw Meshy FBX in ../meshy/ and writes a plain OBJ with its colour texture
# (cut to 2048 px JPG, enough for Mixamo's preview) into ../mixamo-upload/, zipped as
# bloomrot-mixamo.zip. Mixamo refused the Shackled's FBX; a plain OBJ worked.
import bpy, os, zipfile
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'meshy', 'Meshy_AI_Bloomrot_Skeleton_1009225642_texture')
OUT = os.path.join(HERE, '..', 'mixamo-upload')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=SRC + '.fbx')
o = [x for x in bpy.data.objects if x.type == 'MESH'][0]
o.name = 'bloomrot'
bpy.context.view_layer.objects.active = o
o.select_set(True)
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
img = bpy.data.images.load(SRC + '.png')
img.scale(2048, 2048)
img.filepath_raw = os.path.join(OUT, 'bloomrot.jpg')
img.file_format = 'JPEG'
img.save()
m = bpy.data.materials.new('bloomrot')
m.use_nodes = True
t = m.node_tree.nodes.new('ShaderNodeTexImage')
t.image = img
m.node_tree.links.new(t.outputs['Color'], m.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
o.data.materials.clear()
o.data.materials.append(m)
obj = os.path.join(OUT, 'bloomrot.obj')
bpy.ops.wm.obj_export(filepath=obj, export_selected_objects=True, export_materials=True,
                      path_mode='STRIP', export_normals=True, export_uv=True)
with zipfile.ZipFile(os.path.join(OUT, 'bloomrot-mixamo.zip'), 'w', zipfile.ZIP_DEFLATED) as z:
    for f in ('bloomrot.obj', 'bloomrot.mtl', 'bloomrot.jpg'):
        z.write(os.path.join(OUT, f), f)
print('DIMS', [round(v, 2) for v in o.dimensions])
