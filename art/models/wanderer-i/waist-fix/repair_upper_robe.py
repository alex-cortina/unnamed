"""Candidate: restore raw sculpt locally, retaining the surrounding rest-pose offset."""
import bpy,numpy as np,json
from pathlib import Path
from mathutils.kdtree import KDTree
P=Path('C:/dev/unnamed/art/models/wanderer-i/waist-fix')
bpy.ops.wm.open_mainfile(filepath=str(P/'runtime-original.blend'))
m=bpy.data.objects['wanderer'];data=np.load(P/'source-mapping.npz');xyz=data['xyz'];raw=data['target'];d=xyz-raw
# The opposite robe side supplies only a small rest-pose displacement field.
# Original right-side sculpt/creases remain the target geometry.
good=(raw[:,0]>.06)&(raw[:,0]<.27)&(raw[:,2]>.90)&(raw[:,2]<1.22)&(raw[:,1]<-.04)&(np.linalg.norm(d,axis=1)<.04)
inds=np.where(good)[0];kd=KDTree(len(inds))
for i in inds:kd.insert(raw[i],int(i))
kd.balance()
def ramp(v,a,b):
    t=np.clip((v-a)/(b-a),0,1);return t*t*(3-2*t)
w=ramp(raw[:,0],-.255,-.21)*ramp(-raw[:,0],.075,.12)*ramp(raw[:,2],.945,.985)*ramp(-raw[:,2],-1.175,-1.125)*ramp(-raw[:,1],.09,.11)*ramp(raw[:,1],-.19,-.165)
chosen=np.where(w>1e-8)[0];out=xyz.copy()
for i in chosen:
    q=raw[i].copy();q[0]*=-1
    near=kd.find_n(q,16);ii=[v[1] for v in near];dd=np.array([v[2] for v in near]);ww=1/np.maximum(dd,.004)**2
    off=np.average(d[ii],axis=0,weights=ww);off[0]*=-1
    out[i]=xyz[i]*(1-w[i])+(raw[i]+off)*w[i]
for i in chosen:m.data.vertices[int(i)].co=out[i]
m.data.update()
# Clear stored imported custom normals to obtain geometry-consistent local normals.
if m.data.has_custom_normals:
    bpy.context.view_layer.objects.active=m
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
bpy.context.view_layer.update()
norm=np.array([v.normal[:] for v in m.data.vertices])
np.savez(P/'geometry-patch.npz',xyz=xyz,uv=data['uv'],out=out,normals=norm,changed=chosen,blend=w)
report={'changed_vertices':len(chosen),'max_move_m':float(np.linalg.norm(out-xyz,axis=1).max()),'bounds_min':xyz[chosen].min(axis=0).tolist(),'bounds_max':xyz[chosen].max(axis=0).tolist()}
(P/'geometry-patch-report.json').write_text(json.dumps(report,indent=2));print(report)
bpy.ops.wm.save_as_mainfile(filepath=str(P/'geometry-candidate.blend'))
