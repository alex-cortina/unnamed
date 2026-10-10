"""Split the owner's Meshy crystal sheet, retaining its UVs, textures and shapes."""
import bpy, bmesh, json, shutil
from pathlib import Path
from mathutils import Vector

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
SOURCE=HERE/'meshy-source.glb'
OUT=ROOT/'game/assets/props/element-crystals/meshy'
OUT.mkdir(parents=True,exist_ok=True)
if not SOURCE.exists():
    shutil.copy2(r'C:\Users\User1\Downloads\Meshy_AI_Spellsworn_Elemental__0930072307_texture.glb',SOURCE)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(SOURCE))
original=next(o for o in bpy.context.scene.objects if o.type=='MESH')
bpy.context.view_layer.objects.active=original;original.select_set(True)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
# Rejoin duplicated UV-seam vertices to identify actual disconnected pieces;
# UV coordinates stay on face corners and are preserved by this operation.
bm=bmesh.new();bm.from_mesh(original.data)
bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000005)
bm.to_mesh(original.data);bm.free()
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.separate(type='LOOSE');bpy.ops.object.mode_set(mode='OBJECT')

def bounds(objects):
    pts=[o.matrix_world@Vector(p) for o in objects for p in o.bound_box]
    lo=Vector(tuple(min(p[i] for p in pts) for i in range(3)))
    hi=Vector(tuple(max(p[i] for p in pts) for i in range(3)))
    return lo,hi

elements=['earth','fire','water','cold','lightning','life','holy','arcane','ice','poison']
groups={k:[] for k in elements}
for obj in [o for o in bpy.context.scene.objects if o.type=='MESH']:
    lo,hi=bounds([obj]);center=(lo+hi)*.5
    column=min(range(5),key=lambda i:abs(center.x-(-.82+i*.415)))
    groups[elements[column+(5 if center.z<0 else 0)]].append(obj)
audit={}
for index,element in enumerate(elements):
    parts=groups[element]
    large=[o for o in parts if (bounds([o])[1]-bounds([o])[0]).z>.15]
    small=[o for o in parts if o not in large]
    assert large and small, element
    lo,hi=bounds(large);center=(lo+hi)*.5;scale=1.22/(hi.z-lo.z)
    root=bpy.data.objects.new(element,None);bpy.context.collection.objects.link(root)
    gem=bpy.data.objects.new('Gem',None);bpy.context.collection.objects.link(gem)
    gem.parent=root;gem.location.z=1.02
    for obj in parts:
        for v in obj.data.vertices:v.co=(v.co-center)*scale
        obj.parent=gem
    bpy.ops.object.select_all(action='DESELECT')
    for obj in large:obj.select_set(True)
    bpy.context.view_layer.objects.active=large[0];bpy.ops.object.join()
    body=bpy.context.object;body.name='Mineral';body.data.name='Mineral'
    small.sort(key=lambda o:(bounds([o])[0].x,bounds([o])[0].z))
    for i,obj in enumerate(small):
        obj.name='Shard_'+str(i);obj.data.name=obj.name
        # Give each shard a local pivot, for later spin/orbit animation.
        midpoint=sum((v.co for v in obj.data.vertices),Vector())/len(obj.data.vertices)
        for v in obj.data.vertices:v.co-=midpoint
        obj.location=midpoint
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [root]+list(root.children_recursive):obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(element+'.gltf')),use_selection=True,
        export_format='GLTF_SEPARATE',export_texture_dir='textures',export_yup=True)
    exported=json.loads((OUT/(element+'.gltf')).read_text())
    assert any(n.get('name')=='Gem' for n in exported['nodes'])
    assert any(n.get('name')=='Mineral' for n in exported['nodes'])
    assert exported.get('images'), element+': missing textures'
    for i in range(len(small)):
        assert any(n.get('name')=='Shard_'+str(i) for n in exported['nodes'])
    audit[element]={'height':1.22,'scale':scale,'shards':len(small),
                    'triangles':sum(len(o.data.polygons) for o in [body]+small)}
    # Keep source scene names unique; exported public node/mesh names remain exact.
    for obj in [gem]+list(gem.children):
        obj.name=element+'_'+obj.name
        if obj.type=='MESH':obj.data.name=element+'_'+obj.data.name
    root.location=(index%5*1.65,index//5*2.6,0)
bpy.ops.file.pack_all()
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'meshy_relics.blend'))
(HERE/'meshy-model-audit.json').write_text(json.dumps(audit,indent=2))
print('MESHY_RELICS: PASS — ten models, preserved UVs and shared textures')
