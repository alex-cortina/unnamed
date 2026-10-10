# Exports the wanderer's own file to the game's glb (the same settings the build used).
#   blender -b ../wanderer-i.blend --python export.py -- OUT.glb
import bpy, sys
out = sys.argv[sys.argv.index("--") + 1]
arm = bpy.data.objects["wanderer_rig"]
if arm.animation_data is None:
    arm.animation_data_create()
arm.animation_data.action = None
for pb in arm.pose.bones:
    pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                          export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                          export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("EXPORTED", out, len(bpy.data.actions), "clips")
