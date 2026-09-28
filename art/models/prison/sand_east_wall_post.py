"""Flatten the small protrusions at the east wall's raised post onto its stone ledge."""
from pathlib import Path
import importlib.util
import json
import shutil
import sys
import bpy
import numpy as np

ART=Path(__file__).resolve().parent
ROOT=ART.parents[2]
OUT=Path(r'C:\Users\User1\.codex\visualizations\2026\09\28\01a0e6eb-5c17-7343-ae36-a76c6d97691b')


def sand_post_foot(wall):
    mesh=wall.data
    original=np.array([v.co[:] for v in mesh.vertices],dtype=np.float64)
    x,y,z=original.T
    def ramp(a,b,t):
        t=np.clip((t-a)/(b-a),0,1);return t*t*(3-2*t)
    weight=(ramp(-4.66,-4.605,x)*(1-ramp(-4.46,-4.39,x))*
            ramp(-.43,-.32,y)*(1-ramp(.31,.41,y))*
            (1-ramp(2.36,2.43,z)))
    # Downward-only flatten brush: the adjoining ledge is at 2.277 m. Mortar
    # below that plane stays recessed, and the upright post above 2.43 m is pinned.
    movement=np.maximum(z-2.277,0)*weight
    selected=np.flatnonzero(movement>1e-7)
    assert movement.max()<.14, 'Brush reached beyond the intended post foot'
    for i in selected:mesh.vertices[int(i)].co.z-=float(movement[i])
    mesh.update()
    report={'changed_vertices':len(selected),'max_sanding_metres':float(movement.max()),
            'ledge_plane_z':2.277,'outside_brush_change':float(movement[weight==0].max()),
            'post_above_2_43_change':float(movement[z>=2.43].max())}
    (OUT/'east-wall-post-sanding.json').write_text(json.dumps(report,indent=2))
    print('POST_SANDING',json.dumps(report))


def render_close(label):
    script=(OUT/'inspect_wall_patch.py').read_text()
    script=script.replace("bpy.ops.wm.open_mainfile(filepath=r'C:\\dev\\unnamed\\art\\models\\prison\\reused-front-walls.blend')",'')
    script=script.replace('(-3.4,0,2.04)','(-4.56,0,2.32)').replace('ortho_scale=2.6','ortho_scale=1.4')
    script=script.replace('wall-patch-', 'wall-post-')
    # Diagnostic ray coordinates in the reused helper belong to the old framing.
    script=script[:script.index('from mathutils.bvhtree')] + script[script.index('scene.render.filepath'):]
    sys.argv=['review','--',label]
    exec(compile(script,str(OUT/'inspect_wall_patch.py'),'exec'))


if __name__=='__main__':
    candidate=OUT/'wall-post-sanded-candidate.blend'
    if '--install' in sys.argv:
        bpy.ops.wm.open_mainfile(filepath=str(candidate))
        wall=bpy.data.objects['front_wall_east_reused']
        spec=importlib.util.spec_from_file_location('wall_export',ART/'smooth_east_wall.py')
        module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
        module.export_wall(wall)
        bpy.ops.wm.save_as_mainfile(filepath=str(ART/'reused-front-walls.blend'))
    else:
        backup=OUT/'wall-post-sanding-originals';backup.mkdir(exist_ok=True)
        files=[ART/'reused-front-walls.blend',ART/'front_wall_east_reused-master.glb',ROOT/'game/assets/props/prison/front_wall_east_reused.glb']
        for path in files:
            if not (backup/path.name).exists():shutil.copy2(path,backup/path.name)
        bpy.ops.wm.open_mainfile(filepath=str(backup/'reused-front-walls.blend'))
        render_close('before')
        # Reload to discard the emission-only review material and camera.
        bpy.ops.wm.open_mainfile(filepath=str(backup/'reused-front-walls.blend'))
        sand_post_foot(bpy.data.objects['front_wall_east_reused'])
        bpy.ops.wm.save_as_mainfile(filepath=str(candidate))
        render_close('sanded')
