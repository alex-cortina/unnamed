# The wanderer for Uthana (text-to-motion): the body and its Mixamo skeleton, no clips, textures inside the file.
#   blender -b wanderer-i.blend --python scripts/export_uthana.py
import bpy, os
out = os.path.join(os.path.dirname(bpy.data.filepath), "uthana", "wanderer-for-uthana.fbx")
rig = bpy.data.objects["wanderer_rig"]
rig.animation_data_clear() if rig.animation_data else None
rig.data.pose_position = 'REST'
# (Uthana takes under 30 MB: the colour texture at 2K, the normal map left out; only to preview motion)
for mat in bpy.data.objects["wanderer"].data.materials:
    for node in list(mat.node_tree.nodes):
        if node.type == 'TEX_IMAGE' and node.image:
            if node.image.colorspace_settings.name == 'Non-Color':
                mat.node_tree.nodes.remove(node)
            else:
                node.image.scale(2048, 2048)
                node.image.pack()
bpy.ops.object.select_all(action='DESELECT')
for name in ("wanderer", "wanderer_rig"):
    bpy.data.objects[name].select_set(True)
bpy.ops.export_scene.fbx(filepath=out, use_selection=True, object_types={'ARMATURE', 'MESH'}, add_leaf_bones=False,
                         bake_anim=False, path_mode='COPY', embed_textures=True, mesh_smooth_type='FACE')
print("EXPORTED", out, os.path.getsize(out))
