# blender -b --python crate.py -- OUT.glb [SIZE]
# The Act 1 kit's crate (concepts/forest-prison/act1-kit-sheet_v1.jpg), built in code: no textures, only material
# names (the game paints each with its swatch: Swatches). A cube SIZE metres (default 1.0), its foot at 0, centred:
# four planks across each side and the top, a frame board along every edge, and one diagonal brace across each side
# (bottom left to top right, as on the sheet). Every board's edges bevelled, so the painted light catches them.
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
out = a[0]
S = float(a[1]) if len(a) > 1 else 1.0

PLANK = "worn_wood#dcb48c"   # the panels, a little darker than the frame
FRAME = "worn_wood"
INSIDE = "worn_wood#5a3a22"  # (the core, seen only through the gaps)
FRAME_W = 0.10 * S           # the frame boards' width and thickness
PLANK_T = 0.03 * S
GAP = 0.018 * S
BEVEL = 0.012 * S
PROUD = 0.02 * S             # how far the frame and the braces stand out of the planks

bpy.ops.wm.read_factory_settings(use_empty=True)
mats = {}


def mat(name):
    if name not in mats:
        mats[name] = bpy.data.materials.new(name)
    return mats[name]


parts = []


def board(centre, size, name, turn=None):
    """One board: a box `size` (x, y, z) at `centre`, turned by `turn` (a Matrix) about its centre."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if turn is not None:
            v.co = turn @ v.co
        v.co += Vector(centre)
    me = bpy.data.meshes.new("board")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("board", me)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(mat(name))
    m = o.modifiers.new("bevel", "BEVEL")
    m.width = BEVEL
    m.segments = 2
    m.limit_method = "ANGLE"
    parts.append(o)


h = S / 2  # half the crate
# the core (inside the planks)
board((0, 0, h), (S - 2 * PLANK_T, S - 2 * PLANK_T, S - 2 * PLANK_T), INSIDE)
# four planks across each side and the top, between the frame boards
inner = S - 2 * FRAME_W
plank_h = (inner - 3 * GAP) / 4
for k in range(4):
    off = -inner / 2 + plank_h / 2 + k * (plank_h + GAP)
    z = h + off
    for sx in (-1, 1):  # the sides facing x (planks along y)
        board((sx * (h - PLANK_T / 2), 0, z), (PLANK_T, inner + 2 * GAP, plank_h), PLANK)
    for sy in (-1, 1):  # the sides facing y (planks along x)
        board((0, sy * (h - PLANK_T / 2), z), (inner + 2 * GAP, PLANK_T, plank_h), PLANK)
    board((0, off, S - PLANK_T / 2), (inner + 2 * GAP, plank_h, PLANK_T), PLANK)  # the top (planks along x)
# the frame: a board along every edge, standing a little proud of the planks
f = FRAME_W
for sx in (-1, 1):
    for sy in (-1, 1):
        board((sx * (h - f / 2 + PROUD), sy * (h - f / 2 + PROUD), h), (f, f, S), FRAME)  # the four uprights
for sz in (0, 1):
    z = f / 2 if sz == 0 else S - f / 2 + PROUD
    for s in (-1, 1):
        board((0, s * (h - f / 2 + PROUD), z), (S - 2 * f + 2 * PROUD, f, f), FRAME)  # along x
        board((s * (h - f / 2 + PROUD), 0, z), (f, S - 2 * f + 2 * PROUD, f), FRAME)  # along y
# a diagonal brace across each side, inside the frame, on the planks
diag = math.hypot(inner, inner)
for sx in (-1, 1):  # (lying on the planks' face, as thick as the frame stands proud)
    board((sx * (h + PROUD / 2), 0, h), (PROUD, diag - f * 0.4, f * 0.9), FRAME,
          Matrix.Rotation(math.radians(45 * sx), 3, 'X'))
for sy in (-1, 1):
    board((0, sy * (h + PROUD / 2), h), (diag - f * 0.4, PROUD, f * 0.9), FRAME,
          Matrix.Rotation(math.radians(-45 * sy), 3, 'Y'))

# one object, modifiers applied
bpy.ops.object.select_all(action='DESELECT')
for o in parts:
    o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
for o in parts:
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier="bevel")
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
crate = bpy.context.view_layer.objects.active
crate.name = "Crate"
tris = sum(len(p.vertices) - 2 for p in crate.data.polygons)
print("CRATE %.2f m, %d triangles, materials: %s" % (S, tris, ", ".join(m.name for m in crate.data.materials)))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_materials='EXPORT')
