"""Project the approved concept's painted mineral surfaces onto real 3D geometry.
Keeps opaque geometry, real depth, shadows and individually moving satellite shards.
"""
import bpy,bmesh,math,sys
from pathlib import Path
from mathutils import Vector
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
bpy.ops.wm.open_mainfile(filepath=str(HERE/'floating_relics.blend'))
image=bpy.data.images.load(str(ROOT/'art/concepts/elemental-relics-floating-approved.png'),check_existing=True)
W,H=image.size
image.pack()
pixels=list(image.pixels)
def paint_span(left,top,right,bottom,row):
    y=max(top,min(bottom-1,row))
    values=[]
    for x in range(left,right):
        i=((H-1-y)*W+x)*4
        r,g,b=pixels[i:i+3]
        # The concept background is a dark desaturated blue. Exclude it from edge UVs.
        if max(r,g,b)>.22 or (r>g*1.3 and r>.10) or (g>b*1.8 and g>.10):values.append(x)
    if not values:return ((left+right)/2-1,(left+right)/2+1)
    return (min(values)+1,max(values)-1)
# Bounds of the main mineral only in the 1584x992 approved sheet (satellites excluded).
REGIONS={'earth':(124,96,268,341),'fire':(435,97,572,342),'water':(737,92,845,341),'cold':(1040,95,1164,342),'lightning':(1330,83,1455,340),'life':(127,511,255,767),'holy':(439,510,562,767),'arcane':(736,518,865,768),'ice':(997,520,1194,789),'poison':(1343,519,1450,768)}

for element,box in REGIONS.items():
    if '--earth-only' in sys.argv and element!='earth':continue
    root=bpy.data.objects[element];gem=next(o for o in root.children if o.name.startswith('Gem'))
    body=next(o for o in gem.children if o.type=='MESH' and not o.name.startswith('Satellite'))
    # The reference supplies the actual carved mark and luminous cracks, avoiding doubled icons.
    bm=bmesh.new();bm.from_mesh(body.data)
    remove=[f for f in bm.faces if any(s in body.data.materials[f.material_index].name for s in ('rune_light','rune_recess','Moss_'))]
    bmesh.ops.delete(bm,geom=remove,context='FACES');bm.to_mesh(body.data);bm.free()
    mat=bpy.data.materials.new(element+'_painted_concept');mat.use_nodes=True
    p=mat.node_tree.nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=.8
    tex=mat.node_tree.nodes.new('ShaderNodeTexImage');tex.image=image
    mat.node_tree.links.new(tex.outputs['Color'],p.inputs['Base Color'])
    body.data.materials.append(mat);slot=len(body.data.materials)-1
    # Body is joined with transforms baked; x/z remain local to the original hovering center.
    xvals=[v.co.x for v in body.data.vertices];zvals=[v.co.z for v in body.data.vertices]
    xmin,xmax=min(xvals),max(xvals);zmin,zmax=min(zvals),max(zvals)
    uv=body.data.uv_layers.new(name='ConceptProjection')
    uv.active_render=True
    body.data.uv_layers.active=uv
    coords=mat.node_tree.nodes.new('ShaderNodeUVMap');coords.uv_map=uv.name
    mat.node_tree.links.new(coords.outputs['UV'],tex.inputs['Vector'])
    left,top,right,bottom=box
    def body_span(z):
        xs=[]
        for edge in body.data.edges:
            a,b=[body.data.vertices[i].co for i in edge.vertices]
            if min(a.z,b.z)<=z<=max(a.z,b.z) and abs(a.z-b.z)>.00001:
                xs.append(a.x+(b.x-a.x)*(z-a.z)/(b.z-a.z))
        return (min(xs),max(xs)) if xs else (xmin,xmax)
    for face in body.data.polygons:
        # Project front and shallow side planes; rear remains a fully shaded mineral material.
        if face.normal.y < .28:face.material_index=slot
        for loop in face.loop_indices:
            co=body.data.vertices[body.data.loops[loop].vertex_index].co
            lo,hi=body_span(co.z)
            u=(co.x-lo)/max(.001,hi-lo);v=(co.z-zmin)/(zmax-zmin)
            u=.5+(u-.5)*.92;v=.5+(v-.5)*.97
            row=bottom-v*(bottom-top)
            start,end=paint_span(left,top,right,bottom,int(row))
            uv.data[loop].uv=((start+u*(end-start))/W,1-row/H)
    position=root.location.copy();root.location=(0,0,0)
    bpy.ops.object.select_all(action='DESELECT')
    for o in [root]+list(root.children_recursive):o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(ROOT/'game/assets/props/element-crystals'/f'{element}.glb'),use_selection=True,export_format='GLB',export_yup=True)
    root.location=position
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'floating_relics_textured.blend'))
print('CONCEPT_TEXTURES: exported')
