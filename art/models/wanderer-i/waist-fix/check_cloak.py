import bpy,numpy as np
from pathlib import Path
from mathutils import Vector
P=Path('C:/dev/unnamed/art/models/wanderer-i/waist-fix')
bpy.ops.wm.open_mainfile(filepath=str(P/'geometry-candidate.blend'))
rig=bpy.data.objects['wanderer_rig'];rig.animation_data_clear();rig.animation_data_create();rig.animation_data.action=bpy.data.actions['idle'];rig.animation_data.action_slot=bpy.data.actions['idle'].slots[0];bpy.context.scene.frame_set(31)
m=bpy.data.objects['wanderer']; ev=m.evaluated_get(bpy.context.evaluated_depsgraph_get());D=np.load(P/'geometry-patch.npz')
for px,py in [(325,410),(325,400),(330,403),(333,400),(320,417)]:
    x=-.12+(px-450)*.75/900;z=1.05+(450-py)*.75/900
    ok,loc,no,fi=ev.ray_cast(Vector((x,-3,z)),Vector((0,1,0)))
    if ok:
        ii=list(m.data.polygons[fi].vertices)
        print('RAY',px,py,loc[:],ii,'WEIGHTS',D['blend'][ii],'MOVE',np.linalg.norm(D['out'][ii]-D['xyz'][ii],axis=1))
