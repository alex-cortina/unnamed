"""Blender source for the owner's elementalpickups-concept.png family.
Run with Blender --background --python this_file. Metres, +Z up, front -Y.
Geometry/materials only: runtime supplies hover, lights and atmosphere.
"""
import bpy, math, random
from pathlib import Path
from mathutils import Vector
from mathutils.geometry import tessellate_polygon

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'game/assets/props/element-crystals'
OUT.mkdir(parents=True, exist_ok=True)
random.seed(2944)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
COLORS = dict(earth='e49a30', fire='ff4909', water='007fff', cold='8eeaff', lightning='a51aff', life='60c51c', holy='ffe3a1', arcane='df1538', ice='80c9ff', poison='bacd13')

def rgb(h):
    return tuple(int(h[i:i+2],16)/255 for i in (0,2,4))

def mat(name, color, glow=0, rough=.4, metal=0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=(*color,1)
    p.inputs['Roughness'].default_value=rough; p.inputs['Metallic'].default_value=metal
    p.inputs['Emission Color'].default_value=(*color,1); p.inputs['Emission Strength'].default_value=glow
    return m

STONE=[mat('Basalt_%02d'%i,tuple(v*(.75+i*.095) for v in (.16,.145,.125)),rough=.88) for i in range(7)]
TRIM=mat('Worn_bronze',(.36,.255,.14),rough=.56,metal=.4)
ROCK=[mat('Earth_rock_%02d'%i,tuple(v*(.55+i*.18) for v in (.24,.16,.095)),rough=.92) for i in range(7)]

def mesh(name,verts,faces,mats,parent=None,bevel=0):
    data=bpy.data.meshes.new(name); data.from_pydata(verts,[],faces); data.update()
    o=bpy.data.objects.new(name,data); bpy.context.collection.objects.link(o)
    for m in mats: data.materials.append(m)
    for p in data.polygons: p.material_index=random.randrange(len(mats))
    o.parent=parent
    if bevel:
        bpy.context.view_layer.objects.active=o; o.select_set(True)
        b=o.modifiers.new('Chipped_edges','BEVEL'); b.width=bevel; b.segments=1
        bpy.ops.object.modifier_apply(modifier=b.name); o.select_set(False)
    return o

def tube(name,pts,r,m,parent):
    cu=bpy.data.curves.new(name,'CURVE'); cu.dimensions='3D'; cu.resolution_u=1
    cu.bevel_depth=r; cu.bevel_resolution=1
    s=cu.splines.new('POLY'); s.points.add(len(pts)-1)
    for p,co in zip(s.points,pts): p.co=(*co,1)
    o=bpy.data.objects.new(name,cu); bpy.context.collection.objects.link(o); o.parent=parent; cu.materials.append(m)
    bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.convert(target='MESH'); o.select_set(False)
    return o

def wedge(name,a,b,inner,outer,z0,z1,mats,parent):
    v=[((r+(.022 if z==z0 and r==outer else 0))*math.cos(t),(r+(.022 if z==z0 and r==outer else 0))*math.sin(t),z+random.uniform(-.006,.006)) for z in (z0,z1) for r in (inner,outer) for t in (a,b)]
    return mesh(name,v,[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)],mats,parent,.012)

def pedestal(parent,glow):
    # Eight individually cut voussoirs, staggered joints, recessed luminous well.
    for layer in range(2):
        for i in range(8):
            a=i*math.tau/8+layer*math.pi/8+.018; b=a+math.tau/8-.036
            wedge('Basalt_ring',a,b,.16 if layer else .08,.4 if layer==0 else .365,.025+layer*.135,.155+layer*.135,STONE,parent)
    bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=.172,depth=.018,location=(0,0,.231))
    o=bpy.context.object; o.name='Recessed_element_well'; o.data.materials.append(glow); o.parent=parent; o.select_set(False)
    for i in range(4):
        a=math.pi/4+i*math.pi/2
        pts=[]
        for r,t,z in [(.369,a-.12,.29),(.414,a,.08),(.369,a+.12,.29)]: pts.append((r*math.cos(t),r*math.sin(t),z))
        tube('Bronze_inlay',pts,.007,TRIM,parent)

def crystal(name,parent,mats,width=.65,height=1.2):
    verts=[(0,0,-height/2)]; rings=7; seg=12
    profile=[.34,.66,.91,1,.88,.62,.34]
    for j in range(rings):
        z=(-.38+j*.125)*height
        for k in range(seg):
            a=math.tau*k/seg+(j%2)*.14
            r=width/2*profile[j]*random.uniform(.89,1.09)
            verts.append((math.cos(a)*r,math.sin(a)*r*.77,z+random.uniform(-.016,.016)))
    verts.append((0,0,height/2)); faces=[]
    for k in range(seg): faces.append((0,1+(k+1)%seg,1+k))
    for j in range(rings-1):
        for k in range(seg):
            a=1+j*seg+k; b=1+j*seg+(k+1)%seg; c=a+seg; d=b+seg
            faces.extend([(a,b,c),(b,d,c)] if (k+j)%2 else [(a,b,d),(a,d,c)])
    for k in range(seg): faces.append((1+(rings-1)*seg+k,1+(rings-1)*seg+(k+1)%seg,len(verts)-1))
    return mesh(name,verts,faces,mats,parent)

def glyph(parent,element,material):
    # Emblems are actual raised geometry on the face presented to the game camera.
    front=.31 if element=='earth' else .274
    def line(pts,r=.009):
        for side in (-1,): tube('Sigil_'+element,[(x,side*(front-.10*abs(z)),z+.07) for x,z in pts],r,material,parent)
    def poly(pts):
        vs=[Vector((x,z,0)) for x,z in pts]
        tris=tessellate_polygon([vs])
        for side in (-1,):
            vertices=[(x,side*(front+.004-.10*abs(z)),z+.07) for x,z in pts]
            faces=[tuple(v if isinstance(v,int) else min(range(len(vs)),key=lambda j:(vs[j]-v).length) for v in tri) for tri in tris]
            if side==1: faces=[tuple(reversed(f)) for f in faces]
            mesh('Sigil_'+element,vertices,faces,[material],parent)
    def circle(cx,cz,r): line([(cx+math.cos(t*math.tau/64)*r,cz+math.sin(t*math.tau/64)*r) for t in range(65)],.007)
    if element=='earth':
        poly([(-.20,-.09),(-.075,.105),(-.035,.065),(.025,.20),(.195,-.09),(.035,.09),(-.03,-.005),(-.07,.025)])
        line([(-.13,-.13),(0,-.03),(.135,-.13)],.011)
    elif element=='lightning':
        poly([(.055,.29),(-.17,-.045),(-.025,-.01),(-.085,-.28),(.18,.075),(.02,.025)])
    elif element=='cold':
        for k in range(6):
            a=k*math.tau/6; d=Vector((math.sin(a),math.cos(a))); n=Vector((d.y,-d.x))
            line([tuple(d*-.02),tuple(d*.245)],.009)
            for t in (.11,.185): line([tuple(d*(t-.045)+n*.045),tuple(d*t),tuple(d*(t-.045)-n*.045)],.006)
    elif element=='holy':
        circle(0,0,.088)
        for k in range(8):
            a=k*math.tau/8; d=Vector((math.sin(a),math.cos(a))); n=Vector((d.y,-d.x))
            poly([tuple(d*.117+n*.03),tuple(d*.22),tuple(d*.117-n*.03)])
    elif element=='life':
        line([(0,-.23),(0,-.09),(-.04,.035),(-.1,.11)],.009)
        line([(0,-.1),(.035,.03),(.12,.14)],.009)
        for s in (-1,1):
            poly([(s*.018,-.015),(s*.025,.10),(s*.075,.165),(s*.18,.215),(s*.165,.10),(s*.09,.025)])
    elif element=='fire':
        # Sample a flowing Bezier outline rather than an angular fire icon.
        anchors=[(0,-.24),(-.13,-.18),(-.14,-.045),(-.09,.13),(-.095,-.02),(-.02,.095),(.035,.27),(.068,.14),(.047,.04),(.14,.13),(.12,-.02),(.17,-.10),(.105,-.215)]
        smooth=[]
        for i in range(len(anchors)):
            a,b,c,d=[Vector(anchors[j%len(anchors)]) for j in (i-1,i,i+1,i+2)]
            for j in range(5):
                t=j/5; p=.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t)
                smooth.append(tuple(p))
        poly(smooth)
        # Dark inset leaves the familiar hollow flame silhouette.
        dark=mat('Flame_cutout',(.35,.018,.002),.12)
        for side in (-1,):
            pts=[(0,-.18),(-.057,-.115),(-.015,-.035),(.019,.06),(.065,-.07),(.064,-.14)]
            mesh('Flame_inner',[(x,side*(.286-.10*abs(z)),z+.07) for x,z in pts],[(0,1,2,3,4,5)],[dark],parent)
    elif element=='water':
        for k in range(3):
            pts=[]
            for j in range(65):
                t=j/64; x=-.205+.41*t
                z=.10*math.sin(t*math.tau-1.5)-k*.065+.08
                pts.append((x,z))
            line(pts,.014-k*.0025)
        line([(.12+math.cos(t*.085)*(.08-t*.001),.045+math.sin(t*.085)*(.08-t*.001)) for t in range(62)],.013)
    elif element=='arcane':
        for k in range(3):
            a=k*math.tau/3; pts=[]
            for j in range(65):
                t=j*math.tau/64; x=.09*math.sin(t); z=.12+.15*math.cos(t)
                pts.append((x*math.cos(a)-z*math.sin(a),x*math.sin(a)+z*math.cos(a)))
            line(pts,.007)
    elif element=='ice':
        poly([(0,.30),(-.055,.16),(0,.095),(.055,.16)])
        poly([(0,-.30),(-.055,-.16),(0,-.095),(.055,-.16)])
        line([(-.12,.12),(.08,-.11),(0,-.20)],.009)
        line([(.12,.12),(-.08,-.11),(0,-.20)],.009)
    elif element=='poison':
        circle(0,-.04,.083)
        line([(-.076,-.01),(0,.205),(.076,-.01)],.02)
        for x in (-.055,0,.055): line([(x,-.1),(x,-.18 if x==0 else -.155)],.012)

def build(element):
    root=bpy.data.objects.new(element,None); bpy.context.collection.objects.link(root)
    base=bpy.data.objects.new('Pedestal',None); bpy.context.collection.objects.link(base); base.parent=root
    color=rgb(COLORS[element]); glow=mat(element+'_radiance',tuple(min(1,c*.82+.18) for c in color),1.2)
    pedestal(base,mat(element+'_well',color,.8))
    gem=bpy.data.objects.new('Gem',None); bpy.context.collection.objects.link(gem); gem.parent=root; gem.location.z=1.02
    palette=[mat(element+'_facet_%02d'%i,tuple(min(1,c*(.35+i*.095)) for c in color),.08,.23) for i in range(12)]
    if element=='earth':
        core=crystal('Glowing_faults',gem,[mat('Earth_faults',color,.7)],.73)
        for v in core.data.vertices:
            v.co.x += random.uniform(-.023,.023)
            v.co.z += random.uniform(-.025,.025)
        core.data.update()
        # Fractured stone shell: fitted plates separated by hairline amber seams.
        for face in core.data.polygons:
            pts=[core.data.vertices[i].co.copy() for i in face.vertices]
            center=sum(pts,Vector())/3
            normal=face.normal
            frontpts=[center+(v-center)*.965+normal*random.uniform(.012,.025) for v in pts]
            mesh('Earth_plate',[tuple(v) for v in frontpts+pts],[(0,1,2),(0,3,4,1),(1,4,5,2),(2,5,3,0)],ROCK,gem,.002)
        # Layered flakes break the rock silhouette without covering its carved face.
        for i in range(22):
            a=random.uniform(0,math.tau); z=random.uniform(-.45,.46)
            r=.345*(1-abs(z/.63))**.5
            if math.sin(a)<-.65 and abs(z)<.3: continue
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=1)
            o=bpy.context.object; o.name='Stone_flake'; o.parent=gem
            o.location=(math.cos(a)*r,math.sin(a)*r*.77,z)
            o.scale=(.082,.055,random.uniform(.08,.13)); o.rotation_euler=(.3,.4,a)
            o.data.materials.append(ROCK[random.randrange(len(ROCK))]); o.select_set(False)
    elif element=='ice':
        crystal('Central_ice',gem,palette,.35,1.15)
        for i in range(8):
            a=i*math.tau/8
            shard=crystal('Ice_shard',gem,palette,.16,random.uniform(.55,.95))
            shard.location=(math.sin(a)*.21,math.cos(a)*.15,-.12)
            shard.rotation_euler=(math.cos(a)*.34,math.sin(a)*.34,0)
    else:
        crystal('Fractured_crystal',gem,palette)
    glyph(gem,element,glow)
    # Two batches per model retain an independent hovering gem while sharing materials.
    for group in (base,gem):
        bpy.ops.object.select_all(action='DESELECT')
        pieces=[o for o in group.children if o.type=='MESH']
        for o in pieces:o.select_set(True)
        bpy.context.view_layer.objects.active=pieces[0]
        bpy.ops.object.join()
        bpy.context.object.name=group.name+'_Mesh'
    bpy.ops.object.select_all(action='DESELECT')
    descendants=[root]+list(root.children_recursive)
    for o in descendants:o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(element+'.glb')),use_selection=True,export_format='GLB',export_yup=True)
    for o in descendants:o.select_set(False)
    root.location=(list(COLORS).index(element)%5*1.6,list(COLORS).index(element)//5*2.6,0)
    return root

for el in COLORS: build(el)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('element_crystals.blend')))
print('ELEMENT_CRYSTALS_BUILT: 10 models')
# Preserve the approved clean icon pass when rebuilding the family from scratch.
import runpy
runpy.run_path(str(Path(__file__).with_name('clean_icons.py')), run_name='__main__')
