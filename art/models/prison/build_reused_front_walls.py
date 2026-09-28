"""Assemble two courtyard walls from the approved textured masonry; never modify the source.

Run with Blender --background --python this_file. All dimensions below are world metres.
The game export is divided by Stage.WORLD_SCALE (1.5). Existing UVs and maps are retained.
"""
import bpy
import bmesh
import json
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(r'C:\dev\unnamed')
OUT = Path(r'C:\Users\User1\.codex\visualizations\2026\09\28\01a0e6eb-5c17-7343-ae36-a76c6d97691b')
SOURCE = ROOT / 'art/models/prison/cell-wall-v2-meshy-4k.glb'
GAME = ROOT / 'game/assets/props/prison'
ART = ROOT / 'art/models/prison'

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(SOURCE))
source = next(o for o in bpy.context.scene.objects if o.type == 'MESH')
bpy.context.view_layer.objects.active = source
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
pts = [v.co.copy() for v in source.data.vertices]
lo = Vector(tuple(min(p[i] for p in pts) for i in range(3)))
hi = Vector(tuple(max(p[i] for p in pts) for i in range(3)))
factor = 5.5 / (hi.z-lo.z)
for v in source.data.vertices:
    p = v.co.copy()
    v.co = Vector(((p.x-(lo.x+hi.x)/2)*factor, (p.y-(lo.y+hi.y)/2)*factor, (p.z-lo.z)*factor))
source.data.update()
XMIN = min(v.co.x for v in source.data.vertices)
XMAX = max(v.co.x for v in source.data.vertices)
Y_SCALE = 1.1 / ((hi.y-lo.y)*factor)

def clip(bm, axis, value, keep_above, cap=False):
    co = Vector((0,0,0)); co[axis] = value
    normal = Vector((0,0,0)); normal[axis] = 1
    bmesh.ops.bisect_plane(bm, geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
                          dist=1e-7, plane_co=co, plane_no=normal,
                          clear_inner=keep_above, clear_outer=not keep_above)
    if cap:
        close_hidden_cuts(bm)

def close_hidden_cuts(bm):
    # New cap faces are at the buried base, corner join, or internal horizontal join.
    # The visible open-end and upper stone surfaces are inherited from the source.
    boundary = [e for e in bm.edges if e.is_boundary]
    if not boundary:
        return
    uv = bm.loops.layers.uv.active
    faces = bmesh.ops.holes_fill(bm, edges=boundary, sides=0).get('faces', [])
    for face in faces:
        face.material_index = 0
        face.smooth = False
        for loop in face.loops:
            candidates = [other[uv].uv.copy() for other in loop.vert.link_loops if other.face != face and other.face not in faces]
            if uv and candidates:
                loop[uv].uv = candidates[0]
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))

def band(name, length, upper, reverse, south):
    bm = bmesh.new(); bm.from_mesh(source.data)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-6)
    # Take opposite native end posts for the two walls and their foundation strips.
    # Reversal changes the ordering of the lower stones; it does not resample the texture.
    a, b = (XMIN, XMIN+length) if reverse else (XMAX-length, XMAX)
    # Cap each planar cut immediately. Capping several perpendicular cuts together
    # would produce a single nonplanar polygon and a visible triangular wedge.
    clip(bm, 0, a, True, True); clip(bm, 0, b, False, True)
    if upper:
        clip(bm, 2, 3.61, True, True)  # slightly overlaps the joint at 3.63 m
    else:
        clip(bm, 2, 3.45, True, True)
        clip(bm, 2, 4.40, False, True)  # slightly overlaps the joint at 4.38 m
    for v in bm.verts:
        p = v.co.copy()
        x = (a+b)/2-p.x if reverse else p.x-(a+b)/2
        y = p.y*Y_SCALE
        if upper:
            z = p.z-2.7 if p.z <= 4.9 else 2.2+(p.z-4.9)*(0.55/0.6)
        else:
            z = p.z-3.45
        # A small courtyardward return at the south-west join meets the existing gate.
        if south:
            influence = max(0.0, min(1.0, (0.95-(x+length/2))/0.45))
            if y > 0:
                y += 0.30*influence*min(1.0, y/0.3)
        v.co = (x,y,z)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.update()
    for mat in source.data.materials: me.materials.append(mat)
    obj = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(obj)
    return obj

def select_only(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]

def align_mortar_join(crown, foot, length):
    """Fit the foot's last few centimetres to the crown's existing mortar profile.

    Original UV coordinates are untouched. The correction fades smoothly within
    the upper foot course; it removes a ledge caused by the two donor depths.
    """
    def tree(obj):
        return BVHTree.FromPolygons([v.co for v in obj.data.vertices], [p.vertices for p in obj.data.polygons])
    upper=tree(crown);lower=tree(foot)
    samples=[];n=round(length/.015)
    for i in range(n+1):
        x=-length/2+length*i/n
        values=[]
        for surface,z in [(upper,.967),(lower,.89)]:
            for sign in [-1,1]:
                hit=surface.ray_cast(Vector((x,sign*2,z)),Vector((0,-sign,0)),4)[0]
                values.append(hit.y if hit else None)
        samples.append(values)
    max_shift=0
    for v in foot.data.vertices:
        if v.co.z<.60:continue
        idx=max(0,min(n,round((v.co.x+length/2)/length*n)))
        uf,ub,lf,lb=samples[idx]
        if None in (uf,ub,lf,lb) or lb-lf<.1:continue
        t=max(0,min(1,(v.co.y-lf)/(lb-lf)))
        target=uf+(ub-uf)*t
        w=max(0,min(1,(v.co.z-.60)/.29));w=w*w*(3-2*w)
        shift=(target-v.co.y)*w;max_shift=max(max_shift,abs(shift));v.co.y+=shift
    foot.data.update()
    print('MORTAR_JOIN_MAX_ADJUSTMENT',crown.name,round(max_shift,4))

def assemble(name, length, reverse, south):
    parts = [band(name+'_crown',length,True,reverse,south),
             band(name+'_foot',length,False,not reverse,south)]
    align_mortar_join(parts[0],parts[1],length)
    select_only(parts);bpy.ops.object.join();wall=bpy.context.object;wall.name=name
    if name == 'front_wall_east_reused':
        import importlib.util
        spec = importlib.util.spec_from_file_location('east_touchup', ART/'touch_up_east_wall.py')
        touchup = importlib.util.module_from_spec(spec);spec.loader.exec_module(touchup)
        touchup.touch_up_material(wall)
        spec = importlib.util.spec_from_file_location('east_smoothing', ART/'smooth_east_wall.py')
        smoothing = importlib.util.module_from_spec(spec);spec.loader.exec_module(smoothing)
        smoothing.smooth_join(wall)
        spec = importlib.util.spec_from_file_location('east_post_sanding', ART/'sand_east_wall_post.py')
        sanding = importlib.util.module_from_spec(spec);spec.loader.exec_module(sanding)
        sanding.sand_post_foot(wall)
    # No decimation: preserve the approved stone relief. Export the modelling master first.
    bpy.ops.export_scene.gltf(filepath=str(ART/(name+'-master.glb')), export_format='GLB', use_selection=True)
    size=[max(v.co[i] for v in wall.data.vertices)-min(v.co[i] for v in wall.data.vertices) for i in range(3)]
    wall.data.calc_loop_triangles()
    info={'name':name,'world_size_blender_xyz':size,'triangles':len(wall.data.loop_triangles),'sections':[]}
    # Split along hidden planes only for the existing player-occlusion fading system.
    # Neighbouring pieces keep their exact coordinates and UVs; no visible separator is added.
    sections=[];count=8
    for i in range(count):
        bm=bmesh.new();bm.from_mesh(wall.data)
        a=-length/2+length*i/count;b=-length/2+length*(i+1)/count
        if i:clip(bm,0,a,True)
        if i<count-1:clip(bm,0,b,False)
        for v in bm.verts:v.co/=1.5
        me=bpy.data.meshes.new(name+f'_seg_{i:02d}');bm.to_mesh(me);bm.free();me.update()
        for mat in wall.data.materials:me.materials.append(mat)
        obj=bpy.data.objects.new(me.name,me);bpy.context.scene.collection.objects.link(obj);sections.append(obj)
        me.calc_loop_triangles();info['sections'].append({'name':obj.name,'triangles':len(me.loop_triangles)})
    select_only(sections)
    bpy.ops.export_scene.gltf(filepath=str(GAME/(name+'.glb')),export_format='GLB',use_selection=True)
    for obj in sections:bpy.data.objects.remove(obj,do_unlink=True)
    return wall,info

walls=[];report=[]
for spec in [('front_wall_south_reused',12.2575,False,True),('front_wall_east_reused',12.505,True,False)]:
    wall,info=assemble(*spec);walls.append(wall);report.append(info)
source.hide_render=True;source.hide_viewport=True
with open(OUT/'reused-front-walls-build.json','w') as f:json.dump(report,f,indent=2)
print('REUSED_WALLS '+json.dumps(report))

# Save an editable Blender master with both candidate walls, original material maps embedded.
walls[0].location.y=-2;walls[1].location.y=2
bpy.ops.wm.save_as_mainfile(filepath=str(ART/'reused-front-walls.blend'))
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=True
scene.view_settings.view_transform='Standard'
scene.world=bpy.data.worlds.new('Review');scene.world.use_nodes=True
bg=scene.world.node_tree.nodes['Background'];bg.inputs['Color'].default_value=(.3,.3,.3,1);bg.inputs['Strength'].default_value=.8
bpy.ops.object.light_add(type='AREA',location=(-5,-10,12));light=bpy.context.object;light.data.energy=2200;light.data.size=12
bpy.ops.object.camera_add();cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=15;scene.camera=cam
scene.render.resolution_x=1774;scene.render.resolution_y=887;scene.render.resolution_percentage=100
for wall in walls:
    wall.location.y=0
    for other in walls:other.hide_render=other!=wall
    for side,pos in [('front',(3,-25,10)),('back',(-3,25,10))]:
        target=Vector((0,0,1.35));cam.location=pos;cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
        light.location=(-5,10 if side=='back' else -10,12);light.rotation_euler=(target-light.location).to_track_quat('-Z','Y').to_euler()
        scene.render.filepath=str(OUT/(wall.name+'-'+side+'.png'));bpy.ops.render.render(write_still=True)
