# blender -b --python tree.py -- IN.glb OUT.glb [--height H] [--tex PX] [--dry]
# Makes a game tree from a Meshy tree (oak-meshy.glb: a broad oak with a leafy crown): --height m tall (default 8, a
# little over twice the walls), standing on its trunk: the trunk's middle (where it is 12 to 20% up, below the crown)
# at x = z = 0, its roots' lowest point at y = 0. Keeps its triangles; the colour texture at --tex px (default 2048),
# the normal map at half that, the metal/roughness map dropped (the game's shader does not use it).
# Prints SIZE and CROWN: how far the crown reaches from the trunk (its radius, and where its middle is off the trunk,
# in the game's x and z), for placing trees so they do not hide the yard.
# It splits the tree in two objects, sharing its texture: "crown" (its leaves: triangles painted green, above
# CROWN_LOW of its height, so the moss on its roots stays bark) and "trunk" (the rest: trunk, roots, branches). The
# game covers the crown with leaf cards and darkens it into their shadowy core. Prints SPLIT: each one's triangles,
# and the crown's surface area.
import bpy, bmesh, sys, math
import numpy as np
from mathutils import Vector, Matrix

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]


def opt(name, default):
    return float(args[args.index(name) + 1]) if name in args else default


HEIGHT = opt('--height', 8.0)
TEX = int(opt('--tex', 2048))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]
me = ob.data
me.transform(ob.matrix_world)
ob.matrix_world = Matrix.Identity(4)
zs = [v.co.z for v in me.vertices]
z0, z1 = min(zs), max(zs)
band = [v.co for v in me.vertices if z0 + 0.12 * (z1 - z0) <= v.co.z <= z0 + 0.2 * (z1 - z0)]
axis = sum((Vector((c.x, c.y, 0.0)) for c in band), Vector()) / len(band)
scale = HEIGHT / (z1 - z0)
me.transform(Matrix.Diagonal((scale, scale, scale, 1.0)) @ Matrix.Translation(-Vector((axis.x, axis.y, z0))))
me.update()
crown = [v.co for v in me.vertices if v.co.z > 0.35 * HEIGHT]
mid = sum((Vector((c.x, c.y, 0.0)) for c in crown), Vector()) / len(crown)
reach = max(Vector((c.x, c.y)).length for c in crown)
print("SIZE %.2f m tall, %.2f x %.2f m across; %d triangles" % (
    HEIGHT, (max(v.co.x for v in me.vertices) - min(v.co.x for v in me.vertices)),
    (max(v.co.y for v in me.vertices) - min(v.co.y for v in me.vertices)), sum(len(p.vertices) - 2 for p in me.polygons)))
# (Blender's -y is the game's +z)
print("CROWN reaches %.2f m from the trunk; its middle %.2f m off it (game x %.2f, z %.2f); lowest %.2f m up" % (
    reach, mid.length, mid.x, -mid.y, min(c.z for c in crown)))

mat = me.materials[0]
for node in list(mat.node_tree.nodes):
    if node.type == 'TEX_IMAGE' and node.image is not None:
        name = node.image.name.lower()
        if 'metal' in name or 'rough' in name:
            mat.node_tree.nodes.remove(node)
            continue
        size = TEX if 'normal' not in name else TEX // 2
        if node.image.size[0] > size:
            node.image.scale(size, size)
for im in list(bpy.data.images):
    if im.users == 0 or 'metal' in im.name.lower() or 'rough' in im.name.lower():
        bpy.data.images.remove(im)

# the split: each triangle's colour, from the colour texture at its middle and corners
CROWN_LOW = 0.3
col = [n.image for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image is not None and 'normal' not in n.image.name.lower()][0]
W, H = col.size
px = np.empty(W * H * 4, dtype=np.float32)
col.pixels.foreach_get(px)
px = px.reshape(H, W, 4)
uvl = me.uv_layers.active.data


def texel(u):
    return px[min(max(int((u.y % 1.0) * H), 0), H - 1), min(max(int((u.x % 1.0) * W), 0), W - 1), :3]


leafy = set()
for poly in me.polygons:
    uvs = [uvl[i].uv for i in poly.loop_indices]
    mid = sum((u for u in uvs), Vector((0.0, 0.0))) / len(uvs)
    rgb = sum((texel(u) for u in uvs + [mid]), np.zeros(3)) / (len(uvs) + 1)
    green = rgb[1] > rgb[0] * 1.02 and rgb[1] > rgb[2] * 1.25
    if green and poly.center.z > CROWN_LOW * HEIGHT:
        leafy.add(poly.index)
crown_ob = ob.copy()
crown_ob.data = me.copy()
bpy.context.collection.objects.link(crown_ob)
for target, keep_leafy in ((ob, False), (crown_ob, True)):
    bm = bmesh.new()
    bm.from_mesh(target.data)
    bm.faces.ensure_lookup_table()
    gone = [f for f in bm.faces if (f.index in leafy) != keep_leafy]
    bmesh.ops.delete(bm, geom=gone, context='FACES')
    bm.to_mesh(target.data)
    bm.free()
ob.name = ob.data.name = "trunk"
crown_ob.name = crown_ob.data.name = "crown"
area = sum(p.area for p in crown_ob.data.polygons)
print("SPLIT crown %d triangles (%.0f m2), trunk %d triangles" % (
    sum(len(p.vertices) - 2 for p in crown_ob.data.polygons), area, sum(len(p.vertices) - 2 for p in ob.data.polygons)))

if '--dry' in args:
    sys.exit(0)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_image_format='AUTO', export_apply=True)
print("DONE", out)
