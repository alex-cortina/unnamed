# blender -b --python convert.py -- OUT.blend : FBX -> meter-scale armature 'wanderer_rig', mesh 'wanderer', action 'idle' (orig weights)
import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix
out = sys.argv[sys.argv.index("--")+1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mixamo", "wanderer-idle.fbx"))
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
mesh = [o for o in bpy.data.objects if o.type == 'MESH'][0]
# unparent mesh keeping world transform, bake it into the mesh data
mw = mesh.matrix_world.copy()
mesh.parent = None
mesh.matrix_world = mw
bpy.ops.object.select_all(action='DESELECT')
for o in (mesh, arm):
    o.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
s = 0.01
act = arm.animation_data.action
act.name = "idle"
act.use_fake_user = True
for sl in act.slots: sl.name_display = "wanderer_rig"
from bpy_extras import anim_utils
cb = anim_utils.action_get_channelbag_for_slot(act, act.slots[0])
nloc = 0
for fc in cb.fcurves:
    if fc.data_path.endswith(".location"):
        nloc += 1
        for k in fc.keyframe_points:
            k.co.y *= s; k.handle_left.y *= s; k.handle_right.y *= s
print("LOCCURVES", nloc, [fc.data_path for fc in cb.fcurves if fc.data_path.endswith('.location')][:6])
mesh.parent = arm
mesh.matrix_parent_inverse = Matrix.Identity(4)
for m in mesh.modifiers:
    if m.type == 'ARMATURE': m.object = arm
arm.name = "wanderer_rig"; arm.data.name = "wanderer_rig"
mesh.name = "wanderer"; mesh.data.name = "wanderer"
for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
sc = bpy.context.scene
sc.render.fps = 30
sc.frame_start = 1; sc.frame_end = int(act.frame_range[1])
for img in bpy.data.images:
    if img.packed_file is None:
        try: img.pack()
        except Exception as e: print("PACKERR", img.name, e)
print("ARM", arm.matrix_world, arm.data.bones['mixamorig:Hips'].head_local)
print("MESH", mesh.matrix_world)
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
