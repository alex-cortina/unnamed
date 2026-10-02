import bpy,math
from pathlib import Path
from mathutils import Vector
P=Path('C:/dev/unnamed/art/models/wanderer-i/waist-fix/side-pass')
for label,path in [('original',P.parent/'runtime-original.glb'),('current',P.parent/'geometry-candidate.glb'),('source',P.parent.parent/'meshy-hooded-wanderer.glb')]:
    bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(path))
    mesh=max((o for o in bpy.data.objects if o.type=='MESH'),key=lambda o:len(o.data.vertices))
    for o in list(bpy.data.objects):
        if o.type=='MESH' and o!=mesh:
            bpy.data.objects.remove(o,do_unlink=True);continue
        if o.type=='ARMATURE':o.animation_data_clear();o.data.pose_position='REST'
    if label=='source':mesh.location.z-=min((mesh.matrix_world@v.co).z for v in mesh.data.vertices)
    sc=bpy.context.scene;sc.render.engine='BLENDER_WORKBENCH';sc.render.resolution_x=1000;sc.render.resolution_y=1000;sc.render.resolution_percentage=100
    sc.world=bpy.data.worlds.new('Diagnostic World');sc.world.color=(.35,.35,.35)
    sh=sc.display.shading;sh.light='STUDIO';sh.color_type='TEXTURE';sh.show_shadows=True;sh.show_cavity=True;sh.cavity_type='BOTH';sh.background_type='WORLD'
    bpy.ops.object.camera_add();cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=.6;sc.camera=cam
    target=Vector((-.15,0,1.1))
    for angle in [40,80,120,160]:
        a=math.radians(angle);cam.location=target+Vector((-3*math.sin(a),-3*math.cos(a),.15));cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath=str(P/f'{label}-{angle}.png');bpy.ops.render.render(write_still=True)
