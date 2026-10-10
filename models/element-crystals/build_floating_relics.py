"""Approved floating relic sheet, hand-shaped in Blender, in metres.
Blender --background --python build_floating_relics.py [-- --earth-only]
The old construction scripts are retained as history, not part of this build.
"""
import bpy, bmesh, math, random, sys, json
from pathlib import Path
from mathutils import Vector
from mathutils.geometry import tessellate_polygon

HERE=Path(__file__).resolve().parent
OUT=HERE.parents[1]/'game/assets/props/element-crystals'
OUT.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)

# Silhouettes traced by eye from the approved front/three-quarter concept, clockwise.
# x,z in metres relative to the hovering center. Wider at the shoulders, asymmetric tips.
SILHOUETTES={
 'earth':[(-.06,.61),(.10,.57),(.20,.44),(.23,.23),(.32,.05),(.23,-.15),(.16,-.39),(.03,-.61),(-.17,-.39),(-.19,-.20),(-.32,-.07),(-.25,.15),(-.22,.36),(-.17,.52)],
 'fire':[(.015,.62),(.09,.42),(.15,.30),(.14,.16),(.25,.03),(.17,-.12),(.15,-.38),(.035,-.60),(-.095,-.40),(-.21,-.28),(-.17,-.08),(-.25,.10),(-.12,.35)],
 'water':[(.12,.62),(.23,.51),(.21,.32),(.28,.14),(.22,-.08),(.19,-.34),(.015,-.60),(-.12,-.39),(-.23,-.23),(-.24,-.04),(-.18,.20),(-.11,.40)],
 'cold':[(-.08,.60),(.13,.51),(.18,.30),(.29,.07),(.20,-.18),(.10,-.43),(-.035,-.60),(-.18,-.34),(-.23,-.16),(-.29,.08),(-.20,.31),(-.20,.48)],
 'lightning':[(.11,.62),(.24,.43),(.25,.16),(.17,-.03),(.17,-.28),(.02,-.61),(-.10,-.35),(-.12,-.13),(-.20,.01),(-.11,.22),(-.09,.46)],
 'life':[(.15,.61),(.21,.37),(.26,.14),(.22,-.13),(.11,-.36),(.015,-.59),(-.13,-.39),(-.24,-.16),(-.25,.07),(-.19,.34),(-.04,.47)],
 'holy':[(.15,.61),(.18,.42),(.24,.24),(.27,.05),(.20,-.19),(.10,-.43),(-.005,-.60),(-.20,-.34),(-.22,-.11),(-.30,.08),(-.19,.34)],
 'arcane':[(-.085,.61),(.095,.45),(.19,.32),(.27,.10),(.20,-.12),(.19,-.30),(.015,-.61),(-.17,-.40),(-.22,-.17),(-.29,-.03),(-.24,.21),(-.19,.39)],
 'ice':[(.11,.61),(.24,.41),(.18,.05),(.10,-.30),(.01,-.56),(-.14,-.36),(-.22,-.07),(-.17,.24)],
 'poison':[(.03,.61),(.17,.43),(.19,.22),(.26,.03),(.19,-.23),(.18,-.36),(.025,-.61),(-.15,-.38),(-.23,-.17),(-.26,.07),(-.19,.37)]}
COLORS={'earth':(0.30,.14,.035),'fire':(.42,.065,.022),'water':(.022,.105,.24),'cold':(.31,.43,.51),'lightning':(.24,.035,.43),'life':(.16,.22,.035),'holy':(.53,.36,.16),'arcane':(.36,.042,.046),'ice':(.105,.25,.43),'poison':(.52,.62,.008)}
GLOW={'earth':(1,.42,.035),'fire':(1,.23,.025),'water':(.045,.48,1),'cold':(.35,.78,1),'lightning':(.69,.16,1),'life':(.39,.78,.11),'holy':(1,.75,.24),'arcane':(1,.13,.18),'ice':(.28,.66,1),'poison':(.82,1,.025)}

def material(name,color,emission=0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF'); p.inputs['Base Color'].default_value=(*color,1)
    p.inputs['Roughness'].default_value=.74
    p.inputs['Emission Color'].default_value=(*color,1); p.inputs['Emission Strength'].default_value=emission
    return m

def objmesh(name,vertices,faces,mats,parent):
    m=bpy.data.meshes.new(name); m.from_pydata(vertices,[],faces); m.update()
    o=bpy.data.objects.new(name,m); bpy.context.collection.objects.link(o); o.parent=parent
    for mat in mats:m.materials.append(mat)
    for f in m.polygons:f.material_index=random.randrange(len(mats))
    return o

def stone(name,outline,parent,palette,depth=.19):
    # Broad broken mineral planes; no repeated prism bands or high-contrast triangle mosaic.
    n=len(outline); verts=[]
    for x,z in outline:verts.append((x,random.uniform(-.03,.025),z))
    for x,z in outline:
        factor=random.uniform(.66,.85)
        verts.append((x*factor,-depth+random.uniform(-.023,.023)+z*.11,z*factor))
    for x,z in outline:verts.append((x*.70,depth*random.uniform(.68,1.03),z*.90))
    verts.append((-.015,-depth-.036,.025)); center=len(verts)-1
    verts.append((.01,depth*.95,0)); back=len(verts)-1
    faces=[]
    for i in range(n):
        j=(i+1)%n
        faces.extend([(i,j,n+j),(i,n+j,n+i),(n+i,n+j,center),(j,i,2*n+i),(j,2*n+i,2*n+j),(2*n+j,2*n+i,back)])
    obj=objmesh(name,verts,faces,palette,parent)
    # Normals outward even around non-convex chips.
    bm=bmesh.new();bm.from_mesh(obj.data);bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    # Shallow chips within the broad planes give the mineral a broken, quarried surface.
    original=set(bm.verts)
    bmesh.ops.subdivide_edges(bm,edges=list(bm.edges),cuts=1,use_grid_fill=True)
    bm.normal_update()
    for v in bm.verts:
        if v not in original:v.co+=v.normal*random.uniform(-.013,.009)
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces);bm.to_mesh(obj.data);bm.free()
    return obj

def small_shard(name,parent,palette,position,size,lean=0):
    outline=[(.03,.51),(.24,.18),(.17,-.27),(-.035,-.52),(-.22,-.11),(-.19,.25)]
    o=stone(name,outline,parent,palette,.13)
    o.location=position;o.scale=(size,size,size);o.rotation_euler=(.08,lean,random.uniform(-.15,.15))
    return o

def projected(body,x,z,clearance=.002):
    hit,point,normal,face=body.ray_cast(Vector((x,-2,z)),Vector((0,1,0)))
    return (x,point.y-clearance,z) if hit else (x,-.235,z)

def curve(name,points,radius,mat,parent,body=None):
    if body:
        sampled=[]
        for a,b in zip(points,points[1:]):
            count=max(1,int((Vector(b)-Vector(a)).length/.007))
            for j in range(count):sampled.append(tuple(Vector(a).lerp(Vector(b),j/count)))
        sampled.append(points[-1]);points=sampled
    cu=bpy.data.curves.new(name,'CURVE');cu.dimensions='3D';cu.bevel_depth=radius;cu.bevel_resolution=2
    sp=cu.splines.new('POLY');sp.points.add(len(points)-1)
    for p,co in zip(sp.points,points):p.co=(*(projected(body,*co) if body else co),1)
    o=bpy.data.objects.new(name,cu);bpy.context.collection.objects.link(o);o.parent=parent;cu.materials.append(mat)
    bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o.select_set(False)
    return o

def bez(start,segments):
    points=[start];a=Vector(start)
    for c1,c2,end in segments:
        b,c,d=Vector(c1),Vector(c2),Vector(end)
        for j in range(1,19):
            t=j/18;points.append(tuple((1-t)**3*a+3*(1-t)**2*t*b+3*(1-t)*t*t*c+t**3*d))
        a=d
    return points

def rune(element,body,gem,glow,dark):
    paths=[]
    def path(p):paths.append(p)
    def circle(r):path([(math.sin(t*math.tau/72)*r,math.cos(t*math.tau/72)*r) for t in range(73)])
    if element=='earth':
        path([(-.16,-.07),(-.063,.085),(-.011,-.005),(.055,.13),(.16,-.07),(-.16,-.07)])
        path([(-.076,-.07),(-.009,.035),(.043,-.07)])
    elif element=='fire':
        path(bez((0,-.18),[((-.16,-.065),(-.056,-.015),(-.075,.09)),((-.02,.065),(-.025,.015),(-.018,-.017)),((.064,.058),(-.004,.102),(.045,.195)),((.027,.068),(.163,-.066),(0,-.18))]))
        path(bez((0,-.18),[((-.04,-.10),(.005,-.07),(.016,-.015)),((.08,-.086),(.04,-.13),(0,-.18))]))
    elif element=='water':
        path(bez((-.17,-.045),[((-.068,-.065),(-.075,.095),(.035,.083)),((.155,.079),(.035,-.07),(.087,-.075)),((.128,-.097),(.17,-.059),(.171,-.04))]))
    elif element=='cold':
        for i in range(6):
            a=i*math.tau/6;d=Vector((math.sin(a),math.cos(a)));n=Vector((d.y,-d.x))
            path([(0,0),tuple(d*.165)])
            path([tuple(d*.08+n*.04),tuple(d*.12),tuple(d*.08-n*.04)])
    elif element=='lightning':path([(.048,.38),(-.055,.20),(.035,.12),(-.074,-.055),(.015,-.15),(-.024,-.36)])
    elif element=='life':
        path(bez((0,-.20),[((.015,-.09),(-.01,-.022),(0,.019))]))
        for side in (-1,1):
            p=bez((0,-.025),[((-.025,.071),(-.114,.115),(-.137,.125)),((-.131,.015),(-.063,-.038),(0,-.025))])
            path([(x*side,z) for x,z in p])
    elif element=='holy':
        circle(.071)
        for i in range(8):
            a=i*math.tau/8;path([(math.sin(a)*.105,math.cos(a)*.105),(math.sin(a)*.163,math.cos(a)*.163)])
    elif element=='arcane':
        p=bez((0,-.045),[((-.082,0),(-.063,.118),(0,.175)),((.063,.118),(.082,0),(0,-.045))])
        for i in range(3):
            a=i*math.tau/3;path([(x*math.cos(a)-z*math.sin(a),x*math.sin(a)+z*math.cos(a)) for x,z in p])
    elif element=='ice':path([(0,.125),(.064,0),(0,-.125),(-.064,0),(0,.125)])
    elif element=='poison':path(bez((0,.16),[((-.027,.08),(-.092,-.021),(-.088,-.062)),((-.079,-.143),(.079,-.143),(.088,-.062)),((.092,-.021),(.027,.08),(0,.16))]))
    for p in paths:
        # Resample straight paths so the engraving follows changes in the rock surface.
        points=[]
        for a,b in zip(p,p[1:]):
            for j in range(max(1,int((Vector(b)-Vector(a)).length/.009))):
                count=max(1,int((Vector(b)-Vector(a)).length/.009));points.append(tuple(Vector(a).lerp(Vector(b),j/count)))
        points.append(p[-1])
        # A dark inset edge with a narrow luminous center reads as an incised rune.
        outer=curve('Rune_recess',points,.012,dark,gem,body)
        inner=curve('Rune_light',points,.0048,glow,gem,body)
        inner.location.y=-.008

def merge(parent,name):
    meshes=[o for o in parent.children if o.type=='MESH']
    if not meshes:return
    bpy.ops.object.select_all(action='DESELECT')
    for o in meshes:o.select_set(True)
    bpy.context.view_layer.objects.active=meshes[0];bpy.ops.object.join();bpy.context.object.name=name
    bpy.ops.object.select_all(action='DESELECT')

def build(element,index):
    random.seed(9100+index)
    root=bpy.data.objects.new(element,None);bpy.context.collection.objects.link(root)
    gem=bpy.data.objects.new('Gem',None);bpy.context.collection.objects.link(gem);gem.parent=root;gem.location.z=1.02
    c=COLORS[element]
    palette=[material(element+'_mineral_%d'%i,tuple(v*(.88+i*.045) for v in c),.015) for i in range(5)]
    glow=material(element+'_rune_light',GLOW[element],.85)
    glow.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(*(v*.035 for v in GLOW[element]),1)
    dark=material(element+'_rune_recess',tuple(v*.22 for v in c))
    body=stone('Mineral',SILHOUETTES[element],gem,palette,.22 if element=='earth' else .19)
    # Concept-specific side formations, separate from the hovering orbit fragments.
    if element=='fire':
        small_shard('Flame_splinter_L',gem,palette,(-.205,.015,-.09),.64,-.17)
        small_shard('Flame_splinter_R',gem,palette,(.18,.025,-.23),.52,.22)
    if element=='lightning':
        small_shard('Split_left',gem,palette,(-.245,.045,.115),.89,-.10)
    if element=='ice':
        for x,y,z,size,lean in [(-.26,.035,.015,.98,-.17),(.245,.045,-.18,.91,.25),(-.30,-.015,-.29,.60,-.65),(.335,.035,-.39,.44,.68)]:
            small_shard('Ice_branch',gem,palette,(x,y,z),size,lean)
    rune(element,body,gem,glow,dark)
    # Sparse luminous fault lines, hand placed clear of the central rune.
    if element in ('earth','fire','poison'):
        for p in [[(-.17,.37),(-.055,.32),(-.035,.20),(.035,.17)],[(.17,-.18),(.085,-.24),(.11,-.34),(.025,-.48)]]:
            if element=='fire':p=[(x*.8,z) for x,z in p]
            curve('Mineral_fault',p,.0034,glow,gem,body)
    if element=='life':
        moss=[material('Moss_%d'%i,(.10+i*.012,.145+i*.015,.019)) for i in range(3)]
        for j in range(28):
            z=random.choice([random.uniform(.35,.53),random.uniform(-.49,-.32)])
            x=random.uniform(-.12,.04);pos=projected(body,x,z,.007)
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=random.uniform(.02,.045))
            o=bpy.context.object;o.name='Moss_chip';o.parent=gem;o.location=pos;o.scale.y=.3;o.data.materials.append(random.choice(moss));o.select_set(False)
    merge(gem,'Mineral_and_rune')
    # Preserve these as independent children for gentle runtime floating motion.
    fragments=[(-.38,-.005,.34,.145,-.15),(-.395,.045,.10,.18,.23),(-.31,.065,-.28,.18,-.18),(-.23,-.015,-.53,.12,-.2),(.35,.04,.20,.18,.13),(.33,.075,-.17,.22,.35),(.205,.05,-.47,.115,.15)]
    if element=='ice':fragments=[(-.17,-.055,-.55,.09,.1),(.29,-.04,-.57,.06,.2)]
    for i,(x,y,z,size,lean) in enumerate(fragments):
        small_shard('Satellite_%02d'%i,gem,palette,(x,y,z),size,lean)
    bpy.ops.object.select_all(action='DESELECT')
    for o in [root]+list(root.children_recursive):o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(element+'.glb')),use_selection=True,export_format='GLB',export_yup=True)
    for o in [root]+list(root.children_recursive):o.select_set(False)
    root.location=(index%5*1.65,index//5*2.6,0)
    return root

elements=list(COLORS) if '--earth-only' not in sys.argv else ['earth']
for i,el in enumerate(elements):build(el,i)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/('floating_earth_study.blend' if len(elements)==1 else 'floating_relics.blend')))
print('FLOATING_RELICS_BUILT:',len(elements))
