"""Replace only emblem faces in the existing Blender models; preserve all body geometry."""
import bpy, bmesh, math
from pathlib import Path
from mathutils import Vector

HERE=Path(__file__).resolve().parent
OUT=HERE.parents[1]/'game/assets/props/element-crystals'
bpy.ops.wm.open_mainfile(filepath=str(HERE/'element_crystals.blend'))

def glyph(parent,element,material):
    front=.338 if element=='earth' else .282
    def outline(points,holes=()):
        cu=bpy.data.curves.new('Emblem','CURVE'); cu.dimensions='2D'; cu.fill_mode='BOTH'
        for contour in [points]+list(holes):
            sp=cu.splines.new('POLY'); sp.points.add(len(contour)-1); sp.use_cyclic_u=True
            for p,(x,z) in zip(sp.points,contour):p.co=(x,z,0,1)
        o=bpy.data.objects.new('Sigil_'+element,cu); bpy.context.collection.objects.link(o)
        o.parent=parent; o.location=(0,-front,.07); o.rotation_euler.x=math.pi/2
        cu.materials.append(material)
        bpy.context.view_layer.objects.active=o; o.select_set(True)
        bpy.ops.object.convert(target='MESH'); o.select_set(False)
    def bez(start,segments):
        pts=[start]; a=Vector(start)
        for c1,c2,end in segments:
            b,c,d=Vector(c1),Vector(c2),Vector(end)
            for j in range(1,17):
                t=j/16; pts.append(tuple((1-t)**3*a+3*(1-t)**2*t*b+3*(1-t)*t*t*c+t**3*d))
            a=d
        return pts
    def disk(x,z,r):
        return [(x+r*math.cos(i*math.tau/64),z+r*math.sin(i*math.tau/64)) for i in range(64)]
    def stroke(pts,width=.015,closed=False):
        v=[Vector(p) for p in pts]
        if closed and (v[0]-v[-1]).length<.00001:v.pop()
        left=[]; right=[]
        for i,p in enumerate(v):
            before=v[(i-1)%len(v)] if closed or i>0 else p-(v[1]-p)
            after=v[(i+1)%len(v)] if closed or i<len(v)-1 else p+(p-v[i-1])
            d1=(p-before).normalized(); d2=(after-p).normalized()
            n1=Vector((-d1.y,d1.x)); n2=Vector((-d2.y,d2.x)); n=(n1+n2).normalized()
            offset=n*min(width*.9,width*.5/max(.55,n.dot(n2)))
            left.append(tuple(p+offset)); right.append(tuple(p-offset))
        if closed:outline(left,[list(reversed(right))])
        else:
            outline(left+list(reversed(right)))
            for p in (v[0],v[-1]):outline(disk(p.x,p.y,width*.5))
    if element=='earth':
        outline([(-.20,-.085),(-.065,.145),(-.023,.083),(.035,.235),(.20,-.085),(.041,.123),(-.015,.002),(-.062,.067)])
        outline([(-.135,-.13),(0,-.014),(.135,-.13),(0,-.068)])
    elif element=='lightning':
        outline([(.074,.26),(-.153,-.034),(-.016,-.01),(-.081,-.25),(.157,.076),(.024,.038)])
    elif element=='cold':
        for k in range(6):
            a=k*math.tau/6; d=Vector((math.sin(a),math.cos(a))); n=Vector((d.y,-d.x))
            stroke([(0,0),tuple(d*.215)],.016)
            for t in (.115,.178):stroke([tuple(d*(t-.045)+n*.043),tuple(d*t),tuple(d*(t-.045)-n*.043)],.012)
    elif element=='holy':
        outline(disk(0,0,.077))
        for k in range(8):
            a=k*math.tau/8; d=Vector((math.sin(a),math.cos(a))); n=Vector((d.y,-d.x))
            outline([tuple(d*.106+n*.022),tuple(d*.205),tuple(d*.106-n*.022)])
    elif element=='life':
        stroke(bez((0,-.205),[((-.015,-.07),(-.005,-.015),(.042,.061))]),.017)
        for side in (-1,1):
            leaf=bez((.011,-.014),[((.013,.092),(.075,.161),(.173,.189)),((.158,.078),(.102,.008),(.011,-.014))])
            outline([(x*side,z) for x,z in leaf])
    elif element=='fire':
        outer=bez((0,-.225),[
            ((-.145,-.225),(-.194,-.103),(-.119,.027)),
            ((-.097,.066),(-.075,.106),(-.084,.144)),
            ((-.015,.087),(-.06,.008),(-.023,-.022)),
            ((.072,.075),(-.035,.165),(.044,.256)),
            ((.026,.112),(.161,.075),(.100,-.007)),
            ((.131,.009),(.151,.048),(.145,.087)),
            ((.253,-.086),(.142,-.224),(0,-.225))])
        hole=bez((.007,-.174),[
            ((-.055,-.174),(-.071,-.117),(-.031,-.067)),
            ((-.013,-.04),(.006,-.014),(.006,.019)),
            ((.07,-.058),(.094,-.161),(.007,-.174))])
        outline(outer,[list(reversed(hole))])
    elif element=='water':
        outline(bez((-.225,-.026),[
            ((-.151,-.057),(-.125,.02),(-.069,.103)),
            ((.01,.217),(.17,.187),(.182,.058)),
            ((.158,.114),(.089,.136),(.036,.093)),
            ((-.033,.034),(-.055,-.079),(-.137,-.073)),
            ((-.175,-.07),(-.21,-.046),(-.225,-.026))]))
        outline(bez((.146,.071),[
            ((.059,.115),(.019,.034),(.035,-.045)),
            ((.046,-.121),(.116,-.165),(.202,-.122)),
            ((.116,-.153),(.004,-.104),(-.001,-.03)),
            ((-.005,.042),(.048,.16),(.146,.071))]))
        stroke(bez((-.137,-.127),[((-.08,-.15),(-.043,-.077),(-.025,-.05))]),.012)
    elif element=='arcane':
        petal=bez((0,-.07),[((-.136,.011),(-.092,.164),(0,.234)),((.092,.164),(.136,.011),(0,-.07))])
        for k in range(3):
            a=k*math.tau/3
            stroke([(x*math.cos(a)-z*math.sin(a),x*math.sin(a)+z*math.cos(a)) for x,z in petal],.016,True)
    elif element=='ice':
        for s in (-1,1):outline([(0,s*.245),(-.039,s*.142),(0,s*.083),(.039,s*.142)])
        stroke([(-.104,.092),(.065,-.088),(0,-.168)],.016)
        stroke([(.104,.092),(-.065,-.088),(0,-.168)],.016)
    elif element=='poison':
        drop=bez((0,.215),[((-.028,.137),(-.12,.036),(-.12,-.045)),((-.12,-.176),(.12,-.176),(.12,-.045)),((.12,.036),(.028,.137),(0,.215))])
        hole=bez((0,.096),[((-.028,.039),(-.063,-.008),(-.063,-.047)),((-.063,-.117),(.063,-.117),(.063,-.047)),((.063,-.008),(.028,.039),(0,.096))])
        outline(drop,[list(reversed(hole))])
        for x,end in [(-.062,-.182),(0,-.22),(.062,-.182)]:stroke([(x,-.117),(x,end)],.022)

for element in ('earth','fire','water','cold','lightning','life','holy','arcane','ice','poison'):
    root=bpy.data.objects[element]
    gem=next(o for o in root.children if o.type=='EMPTY' and o.name.startswith('Gem'))
    body=next(o for o in gem.children if o.type=='MESH')
    mat=bpy.data.materials[element+'_radiance']
    # Remove the old emblem, including the old painted fire cutout, from the joined mesh.
    bm=bmesh.new(); bm.from_mesh(body.data)
    faces=[f for f in bm.faces if body.data.materials[f.material_index] and ('_radiance' in body.data.materials[f.material_index].name or 'Flame_cutout' in body.data.materials[f.material_index].name)]
    bmesh.ops.delete(bm,geom=faces,context='FACES'); bm.to_mesh(body.data); bm.free()
    bpy.ops.object.select_all(action='DESELECT')
    glyph(gem,element,mat)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in gem.children:obj.select_set(True)
    bpy.context.view_layer.objects.active=body; bpy.ops.object.join()
    position=root.location.copy(); root.location=(0,0,0)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in [root]+list(root.children_recursive):obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(element+'.glb')),use_selection=True,export_format='GLB',export_yup=True)
    root.location=position
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'element_crystals.blend'))
print('CLEAN_ICONS: 10 updated; body geometry preserved')
