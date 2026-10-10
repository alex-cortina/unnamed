# blender -b --python wall_module.py -- IN.glb OUT.glb [--scale S] [--tex PX] [--match REF.glb]
#     [--pieces NAME:X0:X1[:m|:d],...] [--above Z] [--dry]
# Makes a game wall module from a Meshy wall section (cell-wall-meshy.glb: a pale stone wall with an arched doorway,
# pillar-like blocks at both ends): its foot at y = 0, centred on its width (x) and thickness, its front (Blender -Y,
# the game's +Z) facing the yard, scaled by --scale (default 3.745: three modules, each overlapping the next by one end
# pillar, span the 20 m north wall; see room.gd). Keeps its triangles; the colour texture at --tex px (default 2048),
# the normal map at half that, the metal/roughness map dropped (the game's shader does not use it).
# It measures the doorway by rays through the wall (along its thickness): prints OPENING (centre x, width, the height
# of its sides, and the arch's top) and PROFILE (the opening's height at each x across it), for the game's bars.
# --match REF.glb: recolours the colour texture so its stone matches REF's (another module made by this script, like
# game/assets/props/prison/cell_wall.glb): the mean and spread of lightness and of each colour axis (CIE Lab), over
# the model's surface (texels sampled across its triangles by area, so unused parts of the texture do not count), are
# moved to REF's. Prints MATCH: the surface's average colour and saturation, REF's, before and after.
# --pieces NAME:X0:X1[:m],...: instead of the whole module, pieces of it, one object each (named NAME) in the one
# file, sharing its texture: each the part from X0 to X1 (metres across its width, after scaling; past its ends: up
# to them), re-centred on its own width, its cut ends closed by a flat cap (coloured from the stone at its rim); with
# :m, mirrored east to west; with :d, doubled: its X0 cut left open and joined to its own mirror image there, so both
# its ends are the module's finished end (an end pillar, doubled, makes a free-standing post). Prints CAP for each cut
# and PIECE: each one's width, where it was on the module, and its height at both ends (after any mirror). The
# module's two end faces, which Meshy textured by guesswork (smeared: the picture shows only the front), are first
# given their end pillar's front texture instead (prints WRAP).
# --above Z: with --pieces, each piece keeps only what is above Z metres, moved down to the ground (its foot, left
# open, goes just under the game's ground): low walls cut from a tall wall's broken top.
import bpy, bmesh, sys, math
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]


def opt(name, default):
    return float(args[args.index(name) + 1]) if name in args else default


SCALE = opt('--scale', 3.745)
TEX = int(opt('--tex', 2048))
MATCH = args[args.index('--match') + 1] if '--match' in args else None
PIECES = [(p.split(':')[0], float(p.split(':')[1]), float(p.split(':')[2]), p.split(':')[3:])
          for p in args[args.index('--pieces') + 1].split(',')] if '--pieces' in args else []
ABOVE = opt('--above', 0.0)

# ----- colour matching (CIE Lab, D65; the texture's values are sRGB)
WHITE = np.array([0.95047, 1.0, 1.08883])
TO_XYZ = np.array([[0.4124564, 0.3575761, 0.1804375],
                   [0.2126729, 0.7151522, 0.0721750],
                   [0.0193339, 0.1191920, 0.9503041]])
E = 6.0 / 29.0


def to_lab(rgb):
    lin = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    t = (lin @ TO_XYZ.T) / WHITE
    f = np.where(t > E ** 3, np.cbrt(t), t / (3 * E * E) + 4.0 / 29.0)
    return np.stack([116 * f[:, 1] - 16, 500 * (f[:, 0] - f[:, 1]), 200 * (f[:, 1] - f[:, 2])], axis=1)


def from_lab(lab):
    fy = (lab[:, 0] + 16) / 116
    f = np.stack([fy + lab[:, 1] / 500, fy, fy - lab[:, 2] / 200], axis=1)
    t = np.where(f > E, f ** 3, 3 * E * E * (f - 4.0 / 29.0)) * WHITE
    lin = np.clip(t @ np.linalg.inv(TO_XYZ).T, 0.0, 1.0)
    return np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)


def base_image(mesh):
    """The image feeding the material's base colour."""
    for link in mesh.materials[0].node_tree.links:
        if link.to_socket.name == 'Base Color' and link.from_node.type == 'TEX_IMAGE':
            return link.from_node.image
    return None


def surface_rgb(mesh, im, n=300000):
    """n texels of `im` (sRGB, rows of RGB) at random points over the mesh's surface, by area."""
    mesh.calc_loop_triangles()
    tris = mesh.loop_triangles
    uv = mesh.uv_layers.active.data
    area = np.array([t.area for t in tris])
    uvs = np.array([[uv[l].uv[:] for l in t.loops] for t in tris])  # (tris, 3, 2)
    rng = np.random.default_rng(1)
    pick = rng.choice(len(tris), n, p=area / area.sum())
    r = rng.random((n, 2))
    s = np.sqrt(r[:, 0])
    bary = np.stack([1 - s, s * (1 - r[:, 1]), s * r[:, 1]], axis=1)
    p = (uvs[pick] * bary[:, :, None]).sum(axis=1)
    w, h = im.size
    px = np.empty(w * h * 4, dtype=np.float32)
    im.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)
    col = (np.floor(p[:, 0] % 1.0 * w)).astype(int).clip(0, w - 1)
    row = (np.floor(p[:, 1] % 1.0 * h)).astype(int).clip(0, h - 1)
    return px[row, col, :3].astype(np.float64)


def recolour(im, fn):
    """Applies fn (rows of Lab to rows of Lab) to every texel of `im`."""
    w, h = im.size
    px = np.empty(w * h * 4, dtype=np.float32)
    im.pixels.foreach_get(px)
    px = px.reshape(-1, 4)
    px[:, :3] = from_lab(fn(to_lab(px[:, :3].astype(np.float64)))).astype(np.float32)
    im.pixels.foreach_set(px.ravel())
    im.update()


def describe(rgb):
    mean = rgb.mean(axis=0) * 255
    sat = (rgb.max(axis=1) - rgb.min(axis=1)).mean() * 255
    return "rgb (%d, %d, %d), saturation %d" % (mean[0], mean[1], mean[2], sat)


ref_lab = None
if MATCH:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=MATCH)
    ref_me = [o for o in bpy.data.objects if o.type == 'MESH'][0].data
    ref_rgb = surface_rgb(ref_me, base_image(ref_me))
    ref_lab = to_lab(ref_rgb)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]
me = ob.data
me.transform(ob.matrix_world)
ob.matrix_world = Matrix.Identity(4)
ws = [v.co.copy() for v in me.vertices]
lo = Vector((min(v.x for v in ws), min(v.y for v in ws), min(v.z for v in ws)))
hi = Vector((max(v.x for v in ws), max(v.y for v in ws), max(v.z for v in ws)))
centre = Vector(((lo.x + hi.x) / 2.0, (lo.y + hi.y) / 2.0, lo.z))
me.transform(Matrix.Diagonal((SCALE, SCALE, SCALE, 1.0)) @ Matrix.Translation(-centre))
me.update()
w = (hi.x - lo.x) * SCALE
h = (hi.z - lo.z) * SCALE
d = (hi.y - lo.y) * SCALE
print("SIZE %.3f m wide, %.3f m tall, %.3f m thick; %d triangles" % (w, h, d, sum(len(p.vertices) - 2 for p in me.polygons)))

# the doorway: for each x, the lowest z where a ray along the thickness hits the wall (from the floor up)
bvh = BVHTree.FromObject(ob, bpy.context.evaluated_depsgraph_get())
step = 0.02
profile = []
x = -w / 2.0
while x <= w / 2.0:
    z = 0.05
    clear_to = 0.0
    while z < h:
        hit = bvh.ray_cast(Vector((x, -d, z)), Vector((0, 1, 0)), 2.0 * d)
        if hit[0] is not None:
            break
        clear_to = z
        z += step
    profile.append((x, clear_to))
    x += step
open_xs = [p for p in profile if p[1] > 0.5 and abs(p[0]) < w / 2.0 - 0.15]  # (not the ends: rays graze them)
if open_xs:
    x0, x1 = open_xs[0][0], open_xs[-1][0]
    top = max(p[1] for p in open_xs)
    side = min(p[1] for p in open_xs)
    print("OPENING centre %.3f m, width %.3f m, sides %.3f m high, top %.3f m" % ((x0 + x1) / 2.0, x1 - x0 + step, side, top))
    print("PROFILE " + " ".join("%.2f:%.2f" % p for p in open_xs[::3]))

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
if ref_lab is not None:
    im = base_image(me)
    before = surface_rgb(me, im)
    lab = to_lab(before)
    mu, sd = lab.mean(axis=0), lab.std(axis=0)
    ref_mu, ref_sd = ref_lab.mean(axis=0), ref_lab.std(axis=0)
    gain = np.clip(ref_sd / np.maximum(sd, 1e-3), 0.5, 2.0)
    recolour(im, lambda lab: (lab - mu) * gain + ref_mu)
    print("MATCH ref:    " + describe(from_lab(ref_lab)))
    print("MATCH before: " + describe(before))
    print("MATCH after:  " + describe(surface_rgb(me, im)))
for im in bpy.data.images:
    print("IMG", im.name, tuple(im.size))

# pieces
def cap_cut(bm, rim, uv, outward):
    """Closes a cut through bm: its rim edges (Meshy's triangles share no vertices, so the rim is welded here
    first) filled flat, the new faces facing `outward` along x, their texture taken from the rim. The faces made."""
    def key(co):
        return (round(co.y / 1e-4), round(co.z / 1e-4))

    tmp = bmesh.new()
    verts, uvs = {}, {}
    for e in rim:
        loop = e.link_loops[0]
        for l in (loop, loop.link_loop_next):
            k = key(l.vert.co)
            if k not in verts:
                verts[k] = tmp.verts.new(l.vert.co)
                uvs[k] = l[uv].uv.copy()
        a, b = verts[key(e.verts[0].co)], verts[key(e.verts[1].co)]
        if a is not b and tmp.edges.get((a, b)) is None:
            tmp.edges.new((a, b))
    geom = bmesh.ops.triangle_fill(tmp, use_beauty=True, use_dissolve=False, edges=tmp.edges[:])['geom']
    made = 0
    for f in [g for g in geom if isinstance(g, bmesh.types.BMFace)]:
        f.normal_update()
        cos = [v.co.copy() for v in f.verts]
        if f.normal.x * outward < 0.0:
            cos.reverse()
        new = bm.faces.new([bm.verts.new(c) for c in cos])
        for l, c in zip(new.loops, cos):
            l[uv].uv = uvs[key(c)]
        made += 1
    tmp.free()
    return made


def wrap_ends(mesh, w, pillar=0.36):
    """Repaints the module's two end faces (facing along x, at its ends; Meshy guessed their texture, smeared, as its
    picture shows only the front) with their end pillar's front (`pillar` m wide): a point at height z takes the
    front's colour at the same height, and its depth (front to back) runs across the pillar from the corner inwards,
    so the stone rows carry on round the corner. The paint goes in a strip added to the top of the colour texture
    (and a flat strip to the normal map's), texel by texel, at the pillar front's texel density."""
    col = base_image(mesh)
    nrm = [n.image for n in mesh.materials[0].node_tree.nodes
           if n.type == 'TEX_IMAGE' and n.image is not None and n.image is not col][0]
    W, H = col.size
    verts = [v.co.copy() for v in mesh.vertices]
    bvh = BVHTree.FromPolygons(verts, [p.vertices[:] for p in mesh.polygons])
    uv = mesh.uv_layers.active.data
    old_uv = [l.uv.copy() for l in uv]
    ymin = min(v.y for v in verts)
    ymax = max(v.y for v in verts)
    zmax = max(v.z for v in verts)
    depth = ymax - ymin
    # the pillar fronts' texel density (px per metre)
    fronts = [p for p in mesh.polygons if p.normal.y < -0.6 and abs(p.center.x) > w / 2.0 - pillar]
    area_uv = 0.0
    for p in fronts:
        a, b, c = (old_uv[i] for i in p.loop_indices[:3])
        area_uv += abs((b - a).cross(c - a)) / 2.0 * W * H
    k = math.sqrt(area_uv / sum(p.area for p in fronts))
    iw, ih = int(math.ceil(zmax * k)) + 4, int(math.ceil(depth * k)) + 4
    h2 = H + ih + 4
    h2 += h2 % 2  # (the normal map is half as big)
    old = np.empty(W * H * 4, dtype=np.float32)
    col.pixels.foreach_get(old)
    old = old.reshape(H, W, 4)
    px = np.zeros((h2, W, 4), dtype=np.float32)
    px[:H] = old
    px[H:, :, 3] = 1.0
    made = 0
    for n, sign in enumerate((1.0, -1.0)):
        u0, v0 = 2 + n * (iw + 4), H + 2
        for i in range(iw):
            z = min(max((i - 2 + 0.5) / k, 0.03), zmax - 0.08)
            for j in range(ih):
                d = min(max((j - 2 + 0.5) / k, 0.0), depth)
                x = sign * (w / 2.0 - 0.02 - d / depth * (pillar - 0.04))
                hit = bvh.ray_cast(Vector((x, ymin - 1.0, z)), Vector((0.0, 1.0, 0.0)), depth + 2.0)
                if hit[0] is None:
                    continue
                q = mesh.polygons[hit[2]]
                a, b, c = (verts[mesh.loops[li].vertex_index] for li in q.loop_indices[:3])
                ua, ub, uc = (old_uv[li].to_3d() for li in q.loop_indices[:3])
                t = barycentric_transform(hit[0], a, b, c, ua, ub, uc)
                px[v0 + j, u0 + i] = old[min(max(int(t.y * H), 0), H - 1), min(max(int(t.x * W), 0), W - 1)]
        for p in mesh.polygons:
            if p.normal.x * sign > 0.6 and p.center.x * sign > w / 2.0 - 0.12:
                made += 1
                for li in p.loop_indices:
                    co = verts[mesh.loops[li].vertex_index]
                    uv[li].uv = ((u0 + 2 + co.z * k) / W, (v0 + 2 + (co.y - ymin) * k) / h2)
    for li, l in enumerate(uv):  # (the rest keep their place, the texture now taller)
        if l.uv == old_uv[li]:
            l.uv = (old_uv[li].x, old_uv[li].y * H / h2)
    for im, pixels in ((col, px), (nrm, None)):
        name, w_, h_ = im.name, im.size[0], im.size[1]
        tall = h2 * h_ // H
        if pixels is None:  # (the normal map: its strip flat)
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
        for node in mesh.materials[0].node_tree.nodes:
            if node.type == 'TEX_IMAGE' and node.image is im:
                node.image = new
        bpy.data.images.remove(im)
    print("WRAP %d end faces, painted into a strip %d px high (%.0f px per m)" % (made, h2 - H, k))


def mirror_mesh(mesh):
    """Mirrors mesh east to west (x), its faces rewound so they still face out, its corner normals mirrored with it
    (so its shading and normal map stay right; a mirror by negative scale in the game lights a two-sided material from
    the wrong side)."""
    before = [{mesh.loops[i].vertex_index: mesh.corner_normals[i].vector.copy()
               for i in range(p.loop_start, p.loop_start + p.loop_total)} for p in mesh.polygons]
    mesh.transform(Matrix.Diagonal((-1.0, 1.0, 1.0, 1.0)))
    mesh.flip_normals()
    normals = []
    for p, old in zip(mesh.polygons, before):
        for i in range(p.loop_start, p.loop_start + p.loop_total):
            n = old[mesh.loops[i].vertex_index]
            normals.append((-n.x, n.y, n.z))
    mesh.normals_split_custom_set(normals)
    mesh.update()


if PIECES:
    wrap_ends(me, w)
    for name, x0, x1, flags in PIECES:
        mirror, double = 'm' in flags, 'd' in flags
        piece = ob.copy()
        piece.data = me.copy()
        piece.name = piece.data.name = name
        bpy.context.collection.objects.link(piece)
        bm = bmesh.new()
        bm.from_mesh(piece.data)
        uv = bm.loops.layers.uv.active
        for x, keep_above in ((x0, True), (x1, False)):
            if abs(x) >= w / 2.0 - 1e-3:
                continue  # (the module's own end: nothing to cut)
            geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
            bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-5, plane_co=(x, 0.0, 0.0), plane_no=(1.0, 0.0, 0.0),
                                   clear_inner=keep_above, clear_outer=not keep_above)
            if double and keep_above:
                continue  # (left open: its mirror image closes it)
            rim = [e for e in bm.edges if e.is_boundary and all(abs(v.co.x - x) < 1e-4 for v in e.verts)]
            made = cap_cut(bm, rim, uv, -1.0 if keep_above else 1.0)
            print("CAP %s at x %.2f: %d rim edges, %d faces" % (name, x, len(rim), made))
        if ABOVE > 0.0:
            geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
            bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-5, plane_co=(0.0, 0.0, ABOVE), plane_no=(0.0, 0.0, 1.0),
                                   clear_inner=True)
            bmesh.ops.translate(bm, verts=bm.verts[:], vec=(0.0, 0.0, -ABOVE))
        xs = [v.co.x for v in bm.verts]
        ys = [v.co.y for v in bm.verts]
        mid = (min(xs) + max(xs)) / 2.0
        bmesh.ops.translate(bm, verts=bm.verts[:], vec=(-mid, 0.0, 0.0))
        bm.to_mesh(piece.data)
        bm.free()
        half = (max(xs) - min(xs)) / 2.0
        if mirror:
            mirror_mesh(piece.data)
        if double:  # (its open X0 cut is at -half: its mirror image goes west of it, and the two are re-centred)
            twin = piece.data.copy()
            mirror_mesh(twin)
            twin.transform(Matrix.Translation((-2.0 * half, 0.0, 0.0)))
            tw = bpy.data.objects.new(name + '_twin', twin)
            bpy.context.collection.objects.link(tw)
            with bpy.context.temp_override(active_object=piece, object=piece, selected_objects=[piece, tw],
                                           selected_editable_objects=[piece, tw]):
                bpy.ops.object.join()
            piece.data.transform(Matrix.Translation((half, 0.0, 0.0)))
            half *= 2.0
        tree = BVHTree.FromObject(piece, bpy.context.evaluated_depsgraph_get())

        def top(px):
            hit = tree.ray_cast(Vector((px, 0.0, 10.0)), Vector((0.0, 0.0, -1.0)), 20.0)
            return hit[0].z if hit[0] is not None else 0.0

        print("PIECE %s: %.3f m wide (from %.3f to %.3f on the module%s), %.2f m high at its west end, %.2f at its east end; "
              "%.2f to %.2f m high; thickness from %.3f to %.3f" % (name, 2 * half, min(xs), max(xs), ", mirrored" if mirror else "",
              top(-half + 0.05), top(half - 0.05), min(top(-half + 0.05 + i * 0.05) for i in range(int(2 * half / 0.05) - 1)),
              max(top(-half + 0.05 + i * 0.05) for i in range(int(2 * half / 0.05) - 1)), min(ys), max(ys)))
    bpy.data.objects.remove(ob)

if '--dry' in args:
    sys.exit(0)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_image_format='AUTO', export_apply=True)
print("DONE", out)
