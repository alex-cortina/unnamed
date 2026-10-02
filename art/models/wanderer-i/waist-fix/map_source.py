import bpy,numpy as np,json
from pathlib import Path
from mathutils.kdtree import KDTree
P=Path('C:/dev/unnamed/art/models/wanderer-i/waist-fix')
bpy.ops.wm.open_mainfile(filepath=str(P/'runtime-original.blend'))
m=bpy.data.objects['wanderer']; before=set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=str(P.parent/'meshy-hooded-wanderer.glb'))
s=max((o for o in bpy.data.objects if o not in before and o.type=='MESH'),key=lambda o:len(o.data.vertices))
srcxyz=np.array([s.matrix_world@v.co for v in s.data.vertices])
xyz=np.array([m.matrix_world@v.co for v in m.data.vertices])
srcuv=np.zeros((len(srcxyz),2));uv=np.zeros((len(xyz),2))
for ob,out in [(s,srcuv),(m,uv)]:
    for lp in ob.data.loops:out[lp.vertex_index]=ob.data.uv_layers.active.data[lp.index].uv[:]
kd=KDTree(len(srcuv))
for i,(u,v) in enumerate(srcuv):kd.insert((u,v,0),i)
kd.balance()
srcxyz[:,2]+=xyz[:,2].min()-srcxyz[:,2].min()
matches=[]
for i,(u,v) in enumerate(uv):
    options=kd.find_range((u,v,0),1e-7)
    matches.append(min((r[1] for r in options),key=lambda k:np.linalg.norm(srcxyz[k]-xyz[i])))
matches=np.array(matches);target=srcxyz[matches]
# Fit map on clearly unaffected central hip cloth and chest.
d=xyz-target
print('UV ERROR',np.max(np.linalg.norm(srcuv[matches]-uv,axis=1)))
for x0,x1 in [(-.30,-.1),(-.1,.1),(.1,.3)]:
  for z0,z1 in [(.85,.95),(.95,1.05),(1.05,1.15),(1.15,1.25)]:
    sel=(xyz[:,0]>x0)&(xyz[:,0]<x1)&(xyz[:,2]>z0)&(xyz[:,2]<z1)&(xyz[:,1]<-.02)
    if np.any(sel):print('REGION',x0,x1,z0,z1,'N',sel.sum(),'median',np.median(d[sel],axis=0),'range',d[sel].min(axis=0),d[sel].max(axis=0))
parents=np.arange(len(srcxyz))
def find(a):
    while parents[a]!=a:
        parents[a]=parents[parents[a]];a=parents[a]
    return a
def union(a,b):parents[find(a)]=find(b)
for e in s.data.edges:union(int(e.vertices[0]),int(e.vertices[1]))
same={}
for i,q in enumerate(srcxyz):
    key=tuple(np.round(q,5))
    if key in same:union(i,same[key])
    else:same[key]=i
components=np.array([find(i) for i in range(len(srcxyz))]);mapped=components[matches]
seed=int(np.argmin(np.linalg.norm(raw if False else srcxyz-np.array([-.16,-.13,1.05]),axis=1)))
print('COMPONENTS',len(set(components)),'SEED',seed,int(components[seed]),'COUNT',int((mapped==components[seed]).sum()))
for c in set(mapped[(xyz[:,0]<-.08)&(xyz[:,0]>-.28)&(xyz[:,2]>.94)&(xyz[:,2]<1.18)]):
    pts=target[mapped==c];print('COMP',int(c),len(pts),pts.min(axis=0),pts.max(axis=0))
np.savez(P/'source-mapping.npz',xyz=xyz,target=target,uv=uv,matches=matches,components=mapped,robe_component=components[seed])
sel=(xyz[:,0]>-.29)&(xyz[:,0]<-.13)&(xyz[:,2]>.96)&(xyz[:,2]<1.12)&(xyz[:,1]<-.02)
ii=np.where(sel)[0]
for i in ii[np.argsort(np.linalg.norm(d[ii],axis=1))[-20:]]:print('WARP',i,xyz[i],target[i],d[i],uv[i])
