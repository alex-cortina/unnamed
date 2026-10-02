import bpy,sys,math
from pathlib import Path
from mathutils import Vector
P=Path('C:/dev/unnamed/art/models/wanderer-i/waist-fix')
bpy.ops.wm.open_mainfile(filepath=str(P/'runtime-original.blend'))
for o in list(bpy.data.objects):
    if o.type=='MESH' and o.name!='wanderer': bpy.data.objects.remove(o,do_unlink=True)
rig=bpy.data.objects['wanderer_rig']
rig.animation_data_clear()
rig.data.pose_position='REST'
label='rest'
if '--' in sys.argv:
    label=sys.argv[sys.argv.index('--')+1]
    if label=='idle':
        rig.data.pose_position='POSE';rig.animation_data_create();rig.animation_data.action=bpy.data.actions['idle'];rig.animation_data.action_slot=bpy.data.actions['idle'].slots[0]
        bpy.context.scene.frame_set(31)
sc=bpy.context.scene
sc.render.engine='BLENDER_WORKBENCH'
sc.render.resolution_x=1100;sc.render.resolution_y=1100;sc.render.resolution_percentage=100
sc.world=bpy.data.worlds.new('Diagnostic World');sc.world.color=(0.35,0.35,0.35)
sh=sc.display.shading
sh.light='STUDIO';sh.color_type='TEXTURE';sh.show_shadows=True;sh.show_cavity=True;sh.cavity_type='BOTH';sh.background_type='WORLD'
bpy.ops.object.camera_add(location=(0,-3,1.1))
cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,1.1))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=1.1;sc.camera=cam
sc.render.filepath=str(P/(label+'-front.png'));bpy.ops.render.render(write_still=True)
cam.location=(0,3,1.1);cam.rotation_euler=(Vector((0,0,1.1))-cam.location).to_track_quat('-Z','Y').to_euler()
sc.render.filepath=str(P/(label+'-back.png'));bpy.ops.render.render(write_still=True)
