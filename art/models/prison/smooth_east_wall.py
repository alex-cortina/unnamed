"""Buff the small knobbly join on the east wall in Blender, preserving its UVs."""
from pathlib import Path
import json
import shutil
import sys
import bpy
import bmesh
import numpy as np
from mathutils import Vector

ART=Path(__file__).resolve().parent
ROOT=ART.parents[2]
OUT=Path(r'C:\Users\User1\.codex\visualizations\2026\09\28\01a0e6eb-5c17-7343-ae36-a76c6d97691b')


def smooth_join(wall):
    mesh=wall.data
    original=np.array([v.co[:] for v in mesh.vertices],dtype=np.float64)
    def ramp(a,b,t):
        t=np.clip((t-a)/(b-a),0,1);return t*t*(3-2*t)
    x,y,z=original.T
    weight=(ramp(-3.79,-3.68,x)*(1-ramp(-3.53,-3.42,x))*
            ramp(1.66,1.81,z)*(1-ramp(2.07,2.21,z))*
            ramp(-.48,-.36,y)*(1-ramp(.41,.51,y)))
    # The upright face belongs to the larger raised block, not the little knobs.
    weight*=1-ramp(2.075,2.13,z)*(1-ramp(-3.69,-3.64,x))
    selected=np.flatnonzero(weight>1e-5)
    adjacency=[[] for _ in mesh.vertices]
    for edge in mesh.edges:
        a,b=edge.vertices;adjacency[a].append(b);adjacency[b].append(a)
    # Fixed surrounding vertices anchor the large block edges. The small brush
    # relaxes only the selected lumpy strip, with a smooth falloff at its edge.
    positions=original.copy()
    for iteration in range(55):
        average=np.array([positions[adjacency[i]].mean(axis=0) for i in selected])
        positions[selected]+=(average-positions[selected])*(.35*weight[selected,None])
    delta=positions-original
    distance=np.linalg.norm(delta,axis=1)
    positions=original+delta*np.minimum(1,.055/np.maximum(distance,1e-10))[:,None]
    displacement=np.linalg.norm(positions-original,axis=1)
    assert displacement.max()<.05501, 'Unexpectedly large sculpt movement'
    for i in selected: mesh.vertices[int(i)].co=positions[i]
    mesh.update()
    report={'affected_vertices':int(np.sum(displacement>1e-6)),
            'max_displacement_metres':float(displacement.max()),
            'outside_brush_max_displacement':float(displacement[weight==0].max()),
            'vertex_count':len(mesh.vertices),'polygon_count':len(mesh.polygons)}
    (OUT/'east-wall-smoothing.json').write_text(json.dumps(report,indent=2))
    print('WALL_SMOOTH',json.dumps(report))


def select_only(objects):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:obj.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]


def export_wall(wall):
    old_location=wall.location.copy();wall.location=(0,0,0)
    select_only([wall])
    bpy.ops.export_scene.gltf(filepath=str(ART/'front_wall_east_reused-master.glb'),export_format='GLB',use_selection=True)
    sections=[];length=12.505
    for i in range(8):
        bm=bmesh.new();bm.from_mesh(wall.data)
        for value,above in [(-length/2+length*i/8,True),(-length/2+length*(i+1)/8,False)]:
            if (i==0 and above) or (i==7 and not above):continue
            bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
                                  dist=1e-7,plane_co=(value,0,0),plane_no=(1,0,0),
                                  clear_inner=above,clear_outer=not above)
        for v in bm.verts:v.co/=1.5
        mesh=bpy.data.meshes.new(wall.name+f'_seg_{i:02d}');bm.to_mesh(mesh);bm.free();mesh.update()
        for material in wall.data.materials:mesh.materials.append(material)
        section=bpy.data.objects.new(mesh.name,mesh);bpy.context.scene.collection.objects.link(section);sections.append(section)
    select_only(sections)
    bpy.ops.export_scene.gltf(filepath=str(ROOT/'game/assets/props/prison/front_wall_east_reused.glb'),export_format='GLB',use_selection=True)
    for obj in sections:bpy.data.objects.remove(obj,do_unlink=True)
    wall.location=old_location


if __name__=='__main__':
    backup=OUT/'wall-smoothing-originals';backup.mkdir(exist_ok=True)
    files=[ART/'reused-front-walls.blend',ART/'front_wall_east_reused-master.glb',ROOT/'game/assets/props/prison/front_wall_east_reused.glb']
    for path in files:
        if not (backup/path.name).exists():shutil.copy2(path,backup/path.name)
    bpy.ops.wm.open_mainfile(filepath=str(backup/'reused-front-walls.blend'))
    wall=bpy.data.objects['front_wall_east_reused']
    smooth_join(wall)
    if '--install' in sys.argv:
        export_wall(wall)
        bpy.ops.wm.save_as_mainfile(filepath=str(ART/'reused-front-walls.blend'))
    else:
        bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'wall-smoothing-candidate.blend'))
    # Reuse the exact close-up camera for comparison, without saving review lights.
    script=(OUT/'inspect_wall_patch.py').read_text()
    script=script.replace("bpy.ops.wm.open_mainfile(filepath=r'C:\\dev\\unnamed\\art\\models\\prison\\reused-front-walls.blend')",'')
    sys.argv=['review','--','smoothed']
    exec(compile(script,str(OUT/'inspect_wall_patch.py'),'exec'))
