# blender -b --python pillar.py -- IN.glb OUT.glb [--height H] [--tex PX] [--dry]
# Makes the game's pillar pieces from a Meshy pillar (pillar-meshy.glb: a square base, six stacked round drums, a
# square block on top), all in one file, sharing its texture:
#   pillar       the whole pillar, --height m tall (default 3.7: the walls' height), its foot's middle at 0;
#   stump_1..5   the base and the lowest 1 to 5 drums: cut at the joint above them, the cut closed flat;
#   drum         one drum (the third), both ends closed, centred on its own middle (to lie on its side).
# The joints are found by rays toward the shaft's axis: where its radius dips (the drums' rounded edges meet). Each
# cut is closed by a fan of triangles from the axis, textured with the pillar's own top (the block's upper face,
# straight above it, painted into a square added to the texture: prints TOP), so a stump's top reads as stone from
# above, not as a smear of its rim. The colour texture at --tex px (default 2048), the normal map at half that, the
# metal/roughness map dropped (the game's shader does not use it).
# Prints SIZE, JOINTS (m up from the foot) and PIECE: each one's height.
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]


def opt(name, default):
    return float(args[args.index(name) + 1]) if name in args else default


HEIGHT = opt('--height', 3.7)
TEX = int(opt('--tex', 2048))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]
me = ob.data
me.transform(ob.matrix_world)
ob.matrix_world = Matrix.Identity(4)
ws = [v.co.copy() for v in me.vertices]
lo = Vector((min(v.x for v in ws), min(v.y for v in ws), min(v.z for v in ws)))
hi = Vector((max(v.x for v in ws), max(v.y for v in ws), max(v.z for v in ws)))
scale = HEIGHT / (hi.z - lo.z)
me.transform(Matrix.Diagonal((scale, scale, scale, 1.0)) @ Matrix.Translation(-Vector(((lo.x + hi.x) / 2.0, (lo.y + hi.y) / 2.0, lo.z))))
me.update()
width = (hi.x - lo.x) * scale
print("SIZE %.3f m tall, %.3f m wide; %d triangles" % (HEIGHT, width, sum(len(p.vertices) - 2 for p in me.polygons)))

# the joints: the shaft's radius, every 5 mm up
bvh = BVHTree.FromObject(ob, bpy.context.evaluated_depsgraph_get())


def radius(z):
    rs = []
    for k in range(16):
        a = k * math.tau / 16.0
        d = Vector((math.cos(a), math.sin(a), 0.0))
        hit = bvh.ray_cast(Vector((0.0, 0.0, z)) + d * width, -d, width)
        if hit[0] is not None:
            rs.append(Vector((hit[0].x, hit[0].y)).length)
    return sum(rs) / len(rs) if rs else 0.0


step = 0.005
prof = [(i * step, radius(i * step)) for i in range(1, int(HEIGHT / step))]
shaft_r = sorted(r for _, r in prof)[len(prof) // 2]
shaft = [(z, r) for z, r in prof if r < shaft_r * 1.1]
z_lo, z_hi = shaft[0][0], shaft[-1][0]  # (the base's top, the block's underside)
joints = []
for i in range(1, len(prof) - 1):
    z, r = prof[i]
    if z_lo + 0.1 < z < z_hi - 0.1 and r < shaft_r * 0.985 and r <= prof[i - 1][1] and r <= prof[i + 1][1]:
        if not joints or z - joints[-1] > 0.1:
            joints.append(z)
print("JOINTS", " ".join("%.3f" % z for z in joints), "(the shaft from %.3f to %.3f, radius %.3f)" % (z_lo, z_hi, shaft_r))
assert len(joints) == 5, "expected 5 joints between 6 drums"

# textures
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

# the cut faces' texture: the pillar's own top (the block's upper face, straight above them), painted texel by texel
# into a square added to the top of the colour texture (and a flat one to the normal map's), at the top's own texel
# density; the rest of the texture keeps its place
import numpy as np

col = [n.image for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image is not None and 'normal' not in n.image.name.lower()][0]
nrm = [n.image for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image is not None and 'normal' in n.image.name.lower()][0]
W, H = col.size
uvl = me.uv_layers.active.data
old_uv = [l.uv.copy() for l in uvl]
tops = [p for p in me.polygons if p.normal.z > 0.9 and p.center.z > HEIGHT - 0.05]
area_uv = sum(abs((old_uv[p.loop_indices[1]] - old_uv[p.loop_indices[0]]).cross(old_uv[p.loop_indices[2]] - old_uv[p.loop_indices[0]])) / 2.0 * W * H for p in tops)
k = math.sqrt(area_uv / sum(p.area for p in tops))
R = shaft_r * 1.08
N = int(math.ceil(2.0 * R * k)) + 4
h2 = H + N + 4
h2 += h2 % 2
old = np.empty(W * H * 4, dtype=np.float32)
col.pixels.foreach_get(old)
old = old.reshape(H, W, 4)
px = np.zeros((h2, W, 4), dtype=np.float32)
px[:H] = old
px[H:, :, 3] = 1.0
u0, v0 = 2, H + 2
for i in range(N):
    x = -R + (i + 0.5) / N * 2.0 * R
    for j in range(N):
        y = -R + (j + 0.5) / N * 2.0 * R
        hit = bvh.ray_cast(Vector((x, y, HEIGHT + 1.0)), Vector((0.0, 0.0, -1.0)), 2.0)
        if hit[0] is None:
            continue
        q = me.polygons[hit[2]]
        a, b, c = (me.vertices[me.loops[li].vertex_index].co for li in q.loop_indices[:3])
        ua, ub, uc = (old_uv[li].to_3d() for li in q.loop_indices[:3])
        t = barycentric_transform(hit[0], a, b, c, ua, ub, uc)
        px[v0 + j, u0 + i] = old[min(max(int(t.y * H), 0), H - 1), min(max(int(t.x * W), 0), W - 1)]
for li, l in enumerate(uvl):
    l.uv = (old_uv[li].x, old_uv[li].y * H / h2)
for im, pixels in ((col, px), (nrm, None)):
    name, w_, h_ = im.name, im.size[0], im.size[1]
    tall = h2 * h_ // H
    if pixels is None:
        o = np.empty(w_ * h_ * 4, dtype=np.float32)
        im.pixels.foreach_get(o)
        pixels = np.zeros((tall, w_, 4), dtype=np.float32)
        pixels[:h_] = o.reshape(h_, w_, 4)
        pixels[h_:] = (0.5, 0.5, 1.0, 1.0)
    im.name = name + '_old'
    new = bpy.data.images.new(name, w_, tall, alpha=True)
    if im is nrm:
        new.colorspace_settings.name = 'Non-Color'
    new.pixels.foreach_set(pixels.ravel())
    new.update()
    new.pack()
    for node in mat.node_tree.nodes:
        if node.type == 'TEX_IMAGE' and node.image is im:
            node.image = new
    bpy.data.images.remove(im)
print("TOP painted into a %d px square (%.0f px per m)" % (N, k))


def top_uv(x, y):
    return Vector(((u0 + (x + R) / (2.0 * R) * N) / W, (v0 + (y + R) / (2.0 * R) * N) / h2))


def cut(bm, uv, z, keep_above):
    """Cuts bm at height z, keeping what is above it (or below), and closes the cut: a fan of triangles from the
    axis to each rim edge (the shaft is round, so the fan covers it with no gaps)."""
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-5, plane_co=(0.0, 0.0, z), plane_no=(0.0, 0.0, 1.0),
                           clear_inner=keep_above, clear_outer=not keep_above)
    rim = [e for e in bm.edges if e.is_boundary and all(abs(v.co.z - z) < 1e-4 for v in e.verts)]
    centre = Vector((0.0, 0.0, z))
    made = 0
    for e in rim:
        a, b = e.verts[0].co.copy(), e.verts[1].co.copy()
        cos = [centre, a, b]
        n = (a - centre).cross(b - centre)
        if n.length < 1e-9:
            continue
        if (n.z > 0.0) == keep_above:  # (faces out of the piece: down if kept above, up if below)
            cos = [centre, b, a]
        new = bm.faces.new([bm.verts.new(c) for c in cos])
        for l, c in zip(new.loops, cos):
            l[uv].uv = top_uv(c.x, c.y)
        made += 1
    return len(rim), made


def piece(name, z0, z1, centre=False):
    """The part between heights z0 and z1 (None: the pillar's own end), as its own object."""
    p = ob.copy()
    p.data = me.copy()
    p.name = p.data.name = name
    bpy.context.collection.objects.link(p)
    bm = bmesh.new()
    bm.from_mesh(p.data)
    uv = bm.loops.layers.uv.active
    for z, keep_above in ((z0, True), (z1, False)):
        if z is not None:
            n_rim, n_cap = cut(bm, uv, z, keep_above)
            print("CAP %s at %.3f m: %d rim edges, %d faces" % (name, z, n_rim, n_cap))
    zs = [v.co.z for v in bm.verts]
    if centre:
        bmesh.ops.translate(bm, verts=bm.verts[:], vec=(0.0, 0.0, -(min(zs) + max(zs)) / 2.0))
    bm.to_mesh(p.data)
    bm.free()
    print("PIECE %s: %.3f m tall%s" % (name, max(zs) - min(zs), " (centred on its middle)" if centre else ""))


for k in range(1, 6):
    piece("stump_%d" % k, None, joints[k - 1])
piece("drum", joints[1], joints[2], centre=True)
ob.name = me.name = "pillar"
print("PIECE pillar: %.3f m tall" % HEIGHT)

if '--dry' in args:
    sys.exit(0)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_image_format='AUTO', export_apply=True)
print("DONE", out)
