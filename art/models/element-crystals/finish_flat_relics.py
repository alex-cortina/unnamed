"""Surface-only pass. Preserve the approved floating geometry; no raster textures.
Run Blender --background --python art/models/element-crystals/finish_flat_relics.py.
Reads the original geometry source, exports flat relic GLBs and a new Blender source.
"""
import ast
import bpy
import bmesh
import json
import math
import random
import re
import struct
from pathlib import Path
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = ROOT / 'game/assets/props/element-crystals'
bpy.ops.wm.open_mainfile(filepath=str(HERE / 'floating_relics.blend'))

# Reuse only the approved emblem paths, not the old tube geometry or build side effects.
tree = ast.parse((HERE / 'build_floating_relics.py').read_text())
functions = [n for n in tree.body if isinstance(n, ast.FunctionDef) and n.name in ('bez', 'rune')]
for n in functions:
    if n.name == 'rune':
        n.body = n.body[:next(i for i, s in enumerate(n.body) if isinstance(s, ast.For))]
        n.body.append(ast.Return(value=ast.Name(id='paths', ctx=ast.Load())))
exec(compile(ast.fix_missing_locations(ast.Module(body=functions, type_ignores=[])), '<rune paths>', 'exec'))
catalog = (ROOT / 'game/scripts/element_catalog.gd').read_text()
colors = {k: int(v, 16) for k, v in re.findall(r'&"(\w+)": (0x[0-9a-f]+)', catalog.split('const COLORS:')[1].split('\n')[0])}
colors.update(arcane=0xdf1538, ice=0x80c9ff, poison=0xd8ed08)

def rgb(value):
    return tuple(((value >> shift) & 255) / 255 for shift in (16, 8, 0))

def linear(c):
    return tuple(v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in c)

def material(name, c, emission=0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*linear(c), 1)
    m.use_nodes = True
    p = m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value = (*linear(c), 1)
    p.inputs['Roughness'].default_value = 1
    p.inputs['Specular IOR Level'].default_value = 0
    p.inputs['Emission Color'].default_value = (*linear(c), 1)
    p.inputs['Emission Strength'].default_value = emission
    m.use_backface_culling = False
    return m

def mesh(name, vertices, faces, mat, parent):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.materials.append(mat)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    return obj

def ribbon(paths, width, surface):
    vertices, faces = [], []
    for path in paths:
        pts = [Vector(p) for p in path]
        closed = (pts[0] - pts[-1]).length < .00001
        if closed: pts.pop()
        base = len(vertices)
        for i, p in enumerate(pts):
            a = pts[(i - 1) % len(pts)] if i or closed else p
            b = pts[(i + 1) % len(pts)] if i + 1 < len(pts) or closed else p
            before = (p - a).normalized() if (p - a).length else (b - p).normalized()
            after = (b - p).normalized() if (b - p).length else before
            n1, n2 = Vector((-before.y, before.x)), Vector((-after.y, after.x))
            n = (n1 + n2).normalized()
            offset = n * min(width * 1.1, width * .5 / max(.3, n.dot(n2)))
            vertices.extend([surface(*(p + offset)), surface(*(p - offset))])
        for i in range(len(pts) if closed else len(pts) - 1):
            a, b = base + i * 2, base + ((i + 1) % len(pts)) * 2
            faces.extend([(a, b, b + 1), (a, b + 1, a + 1)])
    return vertices, faces

report = {}
for index, (element, code) in enumerate(colors.items()):
    rng = random.Random(8031 + index)
    root = bpy.data.objects[element]
    gem = next(o for o in root.children if o.name.startswith('Gem'))
    body = next(o for o in gem.children if o.type == 'MESH' and not o.name.startswith('Satellite'))
    shards = sorted([o for o in gem.children if o.name.startswith('Satellite')], key=lambda o: o.name)
    # Remove only old surface decorations from the joined source. Mineral vertices stay put.
    bm = bmesh.new(); bm.from_mesh(body.data)
    remove = [f for f in bm.faces if any(s in body.data.materials[f.material_index].name for s in ('rune_light', 'rune_recess', 'Moss_'))]
    bmesh.ops.delete(bm, geom=remove, context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.to_mesh(body.data); bm.free()
    original_vertices = [tuple(v.co) for v in body.data.vertices]
    color = rgb(code)
    # Earth is a brown-grey mineral, with the catalog ochre reserved for its magic.
    base = (.32, .285, .235) if element == 'earth' else tuple(v * .76 for v in color)
    palette = [material(element + '_facet_' + str(i), tuple(min(1, v * shade) for v in base))
               for i, shade in enumerate((.72, .86, 1.0, 1.12, 1.23))]
    for obj in [body] + shards:
        obj.data.materials.clear()
        for m in palette: obj.data.materials.append(m)
        for face in obj.data.polygons:
            face.use_smooth = False
            face.material_index = rng.choices(range(5), weights=(1, 2, 5, 3, 1))[0]
        for layer in list(obj.data.uv_layers): obj.data.uv_layers.remove(layer)
    assert original_vertices == [tuple(v.co) for v in body.data.vertices]
    body.name = element + '_Mineral'
    bright = tuple(v * .88 + .12 for v in color)
    if element == 'earth': bright = rgb(0xffb84e)
    emblem_mat = material(element + '_emblem', bright, .65)
    paths = rune(element, None, None, None, None)
    if element == 'lightning': paths = [[(x, z * .64) for x, z in p] for p in paths]
    # A single flat, slightly tilted plane clears the existing front facets.
    slope = .11
    plane_y = min(v.co.y - v.co.z * slope for v in body.data.vertices) - .008
    emblem = mesh(element + '_Emblem', *ribbon(paths, .015 if element != 'lightning' else .025,
                     lambda x, z: (x, plane_y + z * slope, z)), emblem_mat, gem)
    if element == 'earth':
        crack_paths = [
            [(-.16,.40),(-.10,.31),(.015,.27),(.075,.15)],
            [(-.10,.31),(-.20,.23),(-.235,.12)],
            [(.24,.045),(.18,-.04),(.195,-.16),(.105,-.27),(.10,-.40),(.025,-.51)],
            [(.105,-.27),(-.035,-.23),(-.16,-.31)],
            [(-.27,-.075),(-.18,-.16),(-.17,-.25)],
        ]
        dense = []
        for path in crack_paths:
            pts = []
            for a, b in zip(path, path[1:]):
                steps = max(1, math.ceil((Vector(b)-Vector(a)).length/.005))
                pts.extend([tuple(Vector(a).lerp(Vector(b), i/steps)) for i in range(steps)])
            pts.append(path[-1]); dense.append(pts)
        def on_rock(x, z, offset):
            hit, point, normal, face = body.ray_cast(Vector((x,-2,z)), Vector((0,1,0)))
            return (x, point.y-offset if hit else plane_y, z)
        mesh('earth_Crack_recess', *ribbon(dense,.017,lambda x,z:on_rock(x,z,.002)), material('earth_crack_dark',(.10,.073,.045)),gem)
        mesh('earth_Cracks', *ribbon(dense,.005,lambda x,z:on_rock(x,z,.0035)),material('earth_ochre_cracks',rgb(0xe6a139),.7),gem)
    # Exact public names in every GLB; Blender requires unique names across the whole sheet.
    export_names = [(gem, 'Gem'), (body, 'Mineral'), (emblem, 'Emblem')]
    export_names += [(o, 'Shard_' + str(i)) for i,o in enumerate(shards)]
    saved = [(o, o.name) for o,_ in export_names]
    saved_meshes = [(o.data, o.data.name) for o,_ in export_names if o.type == 'MESH']
    for o, name in export_names:
        o.name = name
        if o.type == 'MESH': o.data.name = name
    position = root.location.copy(); root.location = (0,0,0)
    bpy.ops.object.select_all(action='DESELECT')
    for o in [root]+list(root.children_recursive): o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(element+'.glb')),use_selection=True,export_format='GLB',export_yup=True)
    raw = (OUT/(element+'.glb')).read_bytes()
    length = struct.unpack_from('<I',raw,12)[0]
    gltf = json.loads(raw[20:20+length])
    assert not gltf.get('images') and not gltf.get('textures'), element + ': image texture survived'
    for name in ['Emblem'] + ['Shard_'+str(i) for i in range(len(shards))]:
        assert any(n.get('name')==name for n in gltf['nodes']), (element, name, 'node')
        assert any(n.get('name')==name for n in gltf['meshes']), (element, name, 'mesh')
    report[element] = {'shards':len(shards),'vertices':len(body.data.vertices),'emblem_vertices':len(emblem.data.vertices)}
    root.location = position
    for o, name in saved: o.name = element + '_' + ('Gem' if o == gem else name.removeprefix(element+'_'))
    for data, name in saved_meshes: data.name = element + '_' + name.removeprefix(element+'_')

# Strip unused projected images/materials from the saved deliverable.
for img in list(bpy.data.images):
    if img.name not in ('Render Result','Viewer Node'): bpy.data.images.remove(img)
bpy.ops.outliner.orphans_purge(do_recursive=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'floating_relics_flat.blend'))
(HERE/'flat-model-audit.json').write_text(json.dumps(report,indent=2))
print('FLAT_RELICS: PASS — ten texture-free models exported')
