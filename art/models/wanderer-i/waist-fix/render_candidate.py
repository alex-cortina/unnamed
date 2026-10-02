"""Read-only visual check of exact GLB; each image is Blender-rendered."""
import bpy,sys
from pathlib import Path
from mathutils import Vector
P=Path('C:/dev/unnamed/art/models/wanderer-i/waist-fix')
args=sys.argv[sys.argv.index('--')+1:]
filename=args[0]
bpy.ops.wm.read_factory_settings(use_empty=True)
if filename.endswith('.blend'):bpy.ops.wm.open_mainfile(filepath=str(P/filename))
else:bpy.ops.import_scene.gltf(filepath=str(P/filename))
meshes=[o for o in bpy.data.objects if o.type=='MESH']
mesh=max(meshes,key=lambda o:len(o.data.vertices))
for o in meshes:
    if o!=mesh:bpy.data.objects.remove(o,do_unlink=True)
rig=next((o for o in bpy.data.objects if o.type=='ARMATURE'),None)
if rig: rig.animation_data_clear();rig.animation_data_create()
if not rig:
    low=min((mesh.matrix_world@v.co).z for v in mesh.data.vertices)
    high=max((mesh.matrix_world@v.co).z for v in mesh.data.vertices)
    print('RAW BOUNDS',low,high)
    mesh.location.z-=low
sc=bpy.context.scene
sc.render.engine='BLENDER_WORKBENCH'
sc.render.resolution_x=900;sc.render.resolution_y=900;sc.render.resolution_percentage=100
sc.world=bpy.data.worlds.new('Diagnostic World');sc.world.color=(0.35,0.35,0.35)
sh=sc.display.shading
sh.light='STUDIO';sh.color_type='TEXTURE';sh.show_shadows=True;sh.show_cavity=True;sh.cavity_type='BOTH';sh.background_type='WORLD'
bpy.ops.object.camera_add(location=(-0.12,-3,1.05))
cam=bpy.context.object;cam.rotation_euler=(Vector((-0.12,0,1.05))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=.75;sc.camera=cam
checks=[('idle',31),('running',9),('walking',14),('slash_1',25),('slash_heavy',30)]
if len(args)>1: checks=[('idle',31)]
if not rig: checks=[('raw',1)]
for name,frame in checks:
    if rig:
        rig.animation_data.action=bpy.data.actions[name];rig.animation_data.action_slot=bpy.data.actions[name].slots[0]
    sc.frame_set(frame);bpy.context.view_layer.update()
    sc.render.filepath=str(P/(Path(filename).stem+'-'+name+'.png'));bpy.ops.render.render(write_still=True)
