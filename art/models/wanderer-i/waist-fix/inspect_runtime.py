import bpy, json, numpy as np
from pathlib import Path
P=Path('C:/dev/unnamed/art/models/wanderer-i/waist-fix')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(P/'runtime-original.glb'))
report={}
for o in bpy.data.objects:
    print('OBJECT',o.name,o.type,tuple(o.location),tuple(o.scale))
    if o.type=='MESH':
        xyz=np.array([v.co[:] for v in o.data.vertices])
        W=np.zeros((len(xyz),len(o.vertex_groups)))
        for v in o.data.vertices:
            for g in v.groups: W[v.index,g.group]=g.weight
        np.savez(P/(o.name+'.npz'),xyz=xyz,weights=W,faces=np.array([p.vertices[:] for p in o.data.polygons]),names=np.array([g.name for g in o.vertex_groups]))
        print('MESH',len(xyz),xyz.min(axis=0),xyz.max(axis=0))
    if o.type=='ARMATURE':
        report['bones']={b.name: {'head':b.head_local[:],'tail':b.tail_local[:]} for b in o.data.bones}
report['actions']={a.name:list(a.frame_range) for a in bpy.data.actions}
(P/'runtime-info.json').write_text(json.dumps(report,indent=2))
bpy.ops.wm.save_as_mainfile(filepath=str(P/'runtime-original.blend'))
