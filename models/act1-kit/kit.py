# The Act 1 kit's Blender helpers (each piece's script imports this, run headless: blender -b --python PIECE.py --
# OUT.glb). Pieces are built from simple parts with bevelled edges, carry only material names (the game paints each with
# its swatch: Swatches), and stand with their foot at 0, centred, in metres (Blender: z up, the front toward -y).
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix

bpy.ops.wm.read_factory_settings(use_empty=True)
_mats = {}
_parts = []


def args():
    return sys.argv[sys.argv.index("--") + 1:]


def mat(name):
    if name not in _mats:
        _mats[name] = bpy.data.materials.new(name)
    return _mats[name]


def _add(bm, name, bevel):
    me = bpy.data.meshes.new("part")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("part", me)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(mat(name))
    if bevel > 0:
        m = o.modifiers.new("bevel", "BEVEL")
        m.width = bevel
        m.segments = 2
        m.limit_method = "ANGLE"
    _parts.append(o)
    return o


def box(centre, size, name, turn=None, bevel=0.01):
    """A box `size` (x, y, z) at `centre`, turned by `turn` (a 3 x 3 Matrix) about its centre."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if turn is not None:
            v.co = turn @ v.co
        v.co += Vector(centre)
    return _add(bm, name, bevel)


def lathe(profile, name, sides=24, z0=0.0, bevel=0.0):
    """A round solid turned about z from `profile`: [(radius, height), ...] from bottom to top, closed at both ends."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        ring = [bm.verts.new((r * math.cos(2 * math.pi * i / sides), r * math.sin(2 * math.pi * i / sides), z + z0))
                for i in range(sides)]
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(sides):
            bm.faces.new((a[i], a[(i + 1) % sides], b[(i + 1) % sides], b[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _add(bm, name, bevel)


def hoop(radius, z, height, name, sides=24):
    """A band round z (a barrel's hoop): a short solid cylinder `radius` round, `height` tall, centred at z (its inside
    hidden in what it goes round)."""
    return lathe([(radius, z - height / 2), (radius, z + height / 2)], name, sides)


def finish(out, name):
    """Applies the bevels, joins every part into one object, prints its size and triangles, and exports it."""
    for o in _parts:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action='DESELECT')
    for o in _parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = _parts[0]
    bpy.ops.object.join()
    piece = bpy.context.view_layer.objects.active
    piece.name = name
    v = [piece.matrix_world @ p.co for p in piece.data.vertices]
    size = [max(p[i] for p in v) - min(p[i] for p in v) for i in range(3)]
    tris = sum(len(p.vertices) - 2 for p in piece.data.polygons)
    print("KIT %s: %.2f x %.2f x %.2f m (wide, deep, tall), %d triangles, materials: %s" % (name, size[0], size[1],
          size[2], tris, ", ".join(m.name for m in piece.data.materials)))
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_materials='EXPORT')
