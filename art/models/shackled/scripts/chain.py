# The Shackled's chest chain, rebuilt (the user's ask, 2026-10-03: "the links should be the same all across his body";
# "use the exact surfaces as the old chain"). Used by build.py, on the rest pose, before the walk is written.
# Meshy fused the chain into his body mesh, and guessed its back from a front-only picture: on his back the links are
# jumbled. So:
#  1. The old chain's faces are found: they sit in their own small, dark pieces of the texture (UV islands), all near
#     the chain's loop (LOOP, measured by casting rays at it from the front, back, left and top: it goes over his right
#     shoulder, down his chest and back, and round under his left arm). The skin sits in a few big, light pieces.
#  2. The loop is refitted to the middle of those faces.
#  3. The old chain is pressed flat into the skin: the body's points within IRON_MARGIN of an old chain point are moved
#     to a smooth (harmonic) surface spanning the skin round them, and take the texture of the skin nearest them (the
#     UVs of the nearest skin point outside), so nothing of the old chain shows between the new links. Their skin
#     weights are made the same way, smooth from the skin round them (they were the old chain's: measured 2026-10-06,
#     the flattened strip held most of his body's stretch in the walk and the hit, its dense little faces pulled apart).
#  4. New links are laid along the loop, on that surface: all the same, each turned 90 degrees from the one before (flat
#     on the skin, standing on its edge and pressed SINK into his flesh, flat ...). Their size is the old links'
#     (measured next to the old chain, same view and scale): wire WIRE thick, WIDE wide, LONG long, one every PITCH (an
#     even number of links round the loop).
#  5. Their colour is the old chain's own: each new link takes the colours of the old chain faces right where it lies
#     (baked in Cycles, selected to active, from the old chain alone, so a ray can only find chain). Each link has its
#     own tile of the texture. Only a link's outward half is baked (the old chain's undersides were fused into the
#     skin); its other half reuses it, mirrored.
#  6. Each link moves as one piece with the body under it: its points take the skin weights of the body vertex nearest
#     its middle.
# It prints CHAIN lines: the faces found, the flattening, the links and their pitch, how much of the bake hit chain.
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

BAND = 0.07          # m round LOOP where the old chain is looked for (not the wrist chains, not the belt)
CHAIN_LUM = 0.32     # a UV island darker than this (mean, linear) and ...
CHAIN_INSIDE = 0.85  # ... at least this share inside BAND, and ...
CHAIN_FACES = 300    # ... smaller than this is chain
IRON_MARGIN = 0.025  # m round the old chain that is flattened with it
WIRE = 0.016         # m: the wire's thickness
WIDE = 0.055         # m: a link's outer width
LONG = 0.093         # m: a link's outer length
PITCH = LONG - 2 * WIRE  # m from one link's middle to the next (its inside length)
GAP = 0.001          # m between a flat link and the skin
SINK = 0.010         # m the standing links press into his flesh (so they stand out about as far as the old ones did)
TILES = (4, 8)       # the texture's tiles (columns, rows): one per link
TEX = (2048, 512)
LOOP = [
    (-0.138, -0.091, 0.700), (-0.103, -0.148, 0.645), (-0.068, -0.179, 0.600), (-0.030, -0.217, 0.555),
    (0.010, -0.242, 0.505), (0.048, -0.241, 0.460), (0.088, -0.245, 0.420), (0.125, -0.188, 0.380),
    (0.165, -0.188, 0.340), (0.200, -0.130, 0.310),
    (0.212, -0.071, 0.314), (0.212, 0.014, 0.307), (0.192, 0.100, 0.314), (0.173, 0.171, 0.336),
    (0.138, 0.178, 0.375), (0.100, 0.235, 0.415), (0.060, 0.247, 0.460), (0.025, 0.260, 0.500),
    (-0.005, 0.260, 0.550), (-0.035, 0.247, 0.605), (-0.070, 0.192, 0.660), (-0.112, 0.191, 0.715),
    (-0.150, 0.117, 0.765),
    (-0.165, 0.120, 0.725), (-0.180, 0.060, 0.755), (-0.175, 0.000, 0.758), (-0.155, -0.060, 0.734),
]


def _resample(P, step):
    Q = np.vstack([P, P[:1]])
    s = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))])
    t = np.arange(0.0, s[-1], step)
    return np.stack([np.interp(t, s, Q[:, k]) for k in range(3)], 1)


def _smooth_loop(P, n):
    for _ in range(n):
        P = 0.25 * np.roll(P, 1, 0) + 0.5 * P + 0.25 * np.roll(P, -1, 0)
    return P


def _kd(points):
    kd = KDTree(len(points))
    for i, p in enumerate(points):
        kd.insert(Vector(p), i)
    kd.balance()
    return kd


def _old_chain(mesh, color):
    """The old chain's faces (see 1), as a boolean per face."""
    me = mesh.data
    W, H = color.size
    px = np.empty(W * H * 4, np.float32)
    color.pixels.foreach_get(px)
    px = px.reshape(H, W, 4)[:, :, :3]
    loop = _resample(_smooth_loop(_resample(np.array(LOOP), 0.005), 40), 0.005)
    kd = _kd(loop)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    uvl = bm.loops.layers.uv.active
    n = len(bm.faces)
    island = -np.ones(n, int)
    k = 0
    for f in bm.faces:
        if island[f.index] >= 0:
            continue
        island[f.index] = k
        stack = [f]
        while stack:
            g = stack.pop()
            for l in g.loops:
                a1, a2 = l[uvl].uv, l.link_loop_next[uvl].uv
                for l2 in l.edge.link_loops:
                    h = l2.face
                    if h is g or island[h.index] >= 0:
                        continue
                    b1, b2 = l2[uvl].uv, l2.link_loop_next[uvl].uv
                    if ((a1 - b2).length < 1e-5 and (a2 - b1).length < 1e-5) or \
                            ((a1 - b1).length < 1e-5 and (a2 - b2).length < 1e-5):
                        island[h.index] = k
                        stack.append(h)
        k += 1
    lum = np.zeros(n)
    inside = np.zeros(n, bool)
    for f in bm.faces:
        c = np.mean([px[min(H - 1, int(l[uvl].uv.y * H)), min(W - 1, int(l[uvl].uv.x * W))] for l in f.loops], 0)
        lum[f.index] = c @ np.array([0.3, 0.59, 0.11])
        inside[f.index] = all(kd.find(v.co)[2] < BAND for v in f.verts)
    bm.free()
    chain = np.zeros(n, bool)
    for i in np.unique(island[inside]):
        fs = np.where(island == i)[0]
        if inside[fs].mean() >= CHAIN_INSIDE and lum[fs].mean() < CHAIN_LUM and len(fs) < CHAIN_FACES:
            chain[fs] = True
    print("CHAIN old chain: %d faces in %d texture pieces" % (chain.sum(), len(np.unique(island[chain]))))
    return chain


def _positions(me):
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


def _refit_loop(co, chain_verts):
    """The loop through the middle of the old chain (see 2), at 5 mm steps."""
    P = _resample(_smooth_loop(_resample(np.array(LOOP), 0.005), 40), 0.005)
    pts = co[chain_verts]
    for _ in range(3):
        kd = _kd(P)
        near = np.array([kd.find(Vector(p))[1] for p in pts])
        Q = P.copy()
        for i in range(len(P)):
            sel = pts[near == i]
            if len(sel):
                Q[i] = sel.mean(0)
        P = _resample(_smooth_loop(Q, 30), 0.005)
    return P


def iron(mesh, chain_faces):
    """Flattens the old chain into the skin, and gives it the skin's texture (see 3)."""
    me = mesh.data
    co = _positions(me)
    ed = np.empty(len(me.edges) * 2, np.int64)
    me.edges.foreach_get("vertices", ed)
    ed = ed.reshape(-1, 2)
    cv = sorted({v for p in me.polygons if chain_faces[p.index] for v in p.vertices})
    kd = _kd(co[cv])
    parent = np.arange(len(co))

    def root(a):
        r = a
        while parent[r] != r:
            r = parent[r]
        while parent[a] != r:
            parent[a], a = r, parent[a]
        return r
    for a, b in ed:
        ra, rb = root(a), root(b)
        if ra != rb:
            parent[ra] = rb
    roots = np.array([root(i) for i in range(len(co))])
    body = roots == np.bincount(roots).argmax()
    near = np.array([kd.find(Vector(c))[2] for c in co])
    region = (near < IRON_MARGIN) & body
    idx = np.where(region)[0]
    deg = np.maximum(np.bincount(ed.ravel(), minlength=len(co)), 1).astype(float)
    x = co.copy()
    local = ed[region[ed[:, 0]] | region[ed[:, 1]]]   # (only these edges reach the moving points: the same result, faster)
    for it in range(8000):
        acc = np.zeros_like(x)
        np.add.at(acc, local[:, 0], x[local[:, 1]])
        np.add.at(acc, local[:, 1], x[local[:, 0]])
        new = acc[idx] / deg[idx, None]
        moved = np.abs(new - x[idx]).max()
        x[idx] = new
        if moved < 1e-6:
            break
    me.vertices.foreach_set("co", x.ravel())
    me.update()
    # the flattened part's texture: the nearest skin's
    outside = np.where(~region & body)[0]
    kd2 = _kd(co[outside])
    uv = me.uv_layers.active.data
    vert_uv = {}
    for poly in me.polygons:
        for li in poly.loop_indices:
            vert_uv.setdefault(me.loops[li].vertex_index, uv[li].uv.copy())
    mapped = {int(i): vert_uv[int(outside[kd2.find(Vector(co[i]))[1]])] for i in idx}
    flat = 0
    for poly in me.polygons:
        lis = list(poly.loop_indices)
        vs = [me.loops[li].vertex_index for li in lis]
        if not any(v in mapped for v in vs):
            continue
        new = [mapped.get(v, uv[li].uv) for v, li in zip(vs, lis)]
        if max((a - b).length for a in new for b in new) > 0.02:  # (nearest skin across a UV seam: one colour)
            new = [new[0]] * len(new)
            flat += 1
        for li, u in zip(lis, new):
            uv[li].uv = u
    # their skin weights: smooth (harmonic) from the skin round them, at most 4 bones, normalized
    gnames = [g.name for g in mesh.vertex_groups]
    wts = np.zeros((len(co), len(gnames)), np.float32)
    for v in me.vertices:
        for g in v.groups:
            wts[v.index, g.group] = g.weight
    wstep = 0
    ring = np.unique(local.ravel())
    used = np.where(wts[ring].any(0))[0]          # (only the bones that weigh on the region or round it)
    sub = wts[:, used]
    for wstep in range(8000 if len(used) else 0):   # (no skin weights yet: nothing to smooth)
        acc = np.zeros_like(sub)
        np.add.at(acc, local[:, 0], sub[local[:, 1]])
        np.add.at(acc, local[:, 1], sub[local[:, 0]])
        new_w = acc[idx] / deg[idx, None]
        moved_w = float(np.abs(new_w - sub[idx]).max())
        sub[idx] = new_w
        if moved_w < 1e-5:
            break
    wts[:, used] = sub
    for i in idx:
        row = wts[i]
        top = np.argsort(row)[::-1][:4]
        total = float(row[top].sum())
        if total <= 0.0:
            continue
        v = me.vertices[int(i)]
        for g in list(v.groups):
            mesh.vertex_groups[g.group].remove([int(i)])
        for k in top:
            if row[k] / total > 1e-4:
                mesh.vertex_groups[int(k)].add([int(i)], float(row[k] / total), 'REPLACE')
    print("CHAIN the flattened vertices' skin weights smoothed in from the skin round them (%d steps)" % wstep)
    print("CHAIN flattened %d vertices (%d steps, deepest move %.3f m); their texture from the nearest skin "
          "(%d faces one colour, across a UV seam)" % (len(idx), it, np.linalg.norm(x - co, axis=1).max(), flat))


def _frames(mesh, P):
    """The loop laid on the skin: per sample its point on the skin and the skin's normal there."""
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    tree = BVHTree.FromBMesh(bm)
    S = np.zeros_like(P)
    Nn = np.zeros_like(P)
    for i, p in enumerate(P):
        loc, nor, fi, _ = tree.find_nearest(Vector(p))
        S[i] = loc
        nv = Vector(bm.faces[fi].normal if fi is not None else nor)
        # (outward: away from his middle)
        ref = Vector((p[0], p[1], 0.0)).normalized() + Vector((0, 0, max(0.0, (p[2] - 0.65) * 10)))
        Nn[i] = nv if nv.dot(ref) >= 0 else -nv
    bm.free()
    S = _smooth_loop(S, 20)
    Nn = _smooth_loop(Nn, 30)
    Nn /= np.linalg.norm(Nn, axis=1)[:, None]
    return S, Nn


def _link_mesh(name, tile, top_only=False):
    """One link, its middle at the origin: long along X, wide along Y, flat in XY (Z: the side away from the skin, for a
    flat one). UV, in its tile: u round the link, v round the wire from the outer rim (0) over the top (0.5) to the
    inner rim (1); the bottom (Z < 0) mirrors the top."""
    r = WIRE / 2
    a = (WIDE - WIRE) / 2           # the ends' radius (to the wire's middle)
    s = (LONG - WIRE) - 2 * a       # the straight sides' length
    per = 2 * math.pi * a + 2 * s
    M, K = 64, 16
    cols, rows = TILES
    tu, tv = tile
    verts, uvs = [], []
    for i in range(M + 1):
        d = per * i / M             # along the centre line, from the middle of the +Y side, toward +X
        if d < s / 2:
            c, nu = Vector((d, a, 0)), Vector((0, 1, 0))
        elif d < s / 2 + math.pi * a:
            t = (d - s / 2) / a
            c = Vector((s / 2 + a * math.sin(t), a * math.cos(t), 0))
            nu = Vector((math.sin(t), math.cos(t), 0))
        elif d < 1.5 * s + math.pi * a:
            c, nu = Vector((s / 2 - (d - s / 2 - math.pi * a), -a, 0)), Vector((0, -1, 0))
        elif d < 1.5 * s + 2 * math.pi * a:
            t = (d - 1.5 * s - math.pi * a) / a
            c = Vector((-s / 2 - a * math.sin(t), -a * math.cos(t), 0))
            nu = Vector((-math.sin(t), -math.cos(t), 0))
        else:
            c, nu = Vector((-(per - d), a, 0)), Vector((0, 1, 0))
        for j in range(K + 1):
            f = -math.pi + 2 * math.pi * j / K
            verts.append(c + r * (math.cos(f) * nu + math.sin(f) * Vector((0, 0, 1))))
            uvs.append(((tu + 0.02 + 0.96 * i / M) / cols, (tv + 0.04 + 0.92 * abs(f) / math.pi) / rows))
    faces = []
    for i in range(M):
        for j in range(K):
            if top_only and -math.pi + 2 * math.pi * (j + 0.5) / K < 0:
                continue
            k = i * (K + 1) + j
            faces.append((k, k + K + 1, k + K + 2, k + 1))
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    uv = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            uv.data[li].uv = uvs[me.loops[li].vertex_index]
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bm.to_mesh(me)
    bm.free()
    for poly in me.polygons:
        poly.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def _join(obs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = ob.data.name = name
    return ob


def _bake(source, places, here):
    """Each link's tile: the colours of the old chain where it lies (see 5). Returns the image."""
    targets = []
    for k, (M, tile) in enumerate(places):
        ob = _link_mesh("bake_%02d" % k, tile, top_only=True)
        ob.matrix_world = M
        targets.append(ob)
    target = _join(targets, "bake_links")
    img = bpy.data.images.new("shackled_chain", TEX[0], TEX[1])
    mat = bpy.data.materials.new("bake_target")
    mat.use_nodes = True
    node = mat.node_tree.nodes.new('ShaderNodeTexImage')
    node.image = img
    mat.node_tree.nodes.active = node
    target.data.materials.clear()
    target.data.materials.append(mat)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 4
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = 0.015
    sc.render.bake.max_ray_distance = 0.04
    sc.render.bake.margin = 4
    sc.render.bake.use_pass_direct = False
    sc.render.bake.use_pass_indirect = False
    sc.render.bake.use_pass_color = True
    bpy.ops.object.select_all(action='DESELECT')
    source.select_set(True)
    target.select_set(True)
    bpy.context.view_layer.objects.active = target
    bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'})
    # rays that found no chain are left black: fill them from the nearest found colour
    W, H = TEX
    px = np.empty(W * H * 4, np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(H, W, 4)
    ok = px[:, :, :3].sum(2) > 0.003
    hit = ok.mean()
    for _ in range(64):
        if ok.all():
            break
        acc = np.zeros((H, W, 3), np.float32)
        cnt = np.zeros((H, W), np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sh = np.roll(np.roll(px[:, :, :3] * ok[:, :, None], dy, 0), dx, 1)
            so = np.roll(np.roll(ok, dy, 0), dx, 1)
            acc += sh
            cnt += so
        fill = (~ok) & (cnt > 0)
        px[fill, :3] = acc[fill] / cnt[fill, None]
        ok = ok | fill
    px[:, :, 3] = 1.0
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = os.path.join(here, "..", "shackled-chain-baked.png")
    img.file_format = 'PNG'
    img.save()
    img.pack()
    bpy.data.objects.remove(target)
    print("CHAIN bake: %.0f%% of the texture found old chain (the rest filled from it)" % (hit * 100))
    return img


def rebuild(arm, mesh, color, here):
    chain_faces = _old_chain(mesh, color)
    me = mesh.data
    co = _positions(me)
    cv = sorted({v for p in me.polygons if chain_faces[p.index] for v in p.vertices})
    P = _refit_loop(co, cv)
    # the bake's source: the old chain alone, as it is now
    source = mesh.copy()
    source.data = me.copy()
    source.modifiers.clear()
    source.parent = None
    bpy.context.scene.collection.objects.link(source)
    bm = bmesh.new()
    bm.from_mesh(source.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not chain_faces[f.index]], context='FACES')
    bm.to_mesh(source.data)
    bm.free()
    iron(mesh, chain_faces)
    S, Nn = _frames(mesh, P)
    seg = np.linalg.norm(np.diff(np.vstack([S, S[:1]]), axis=0), axis=1)
    s = np.concatenate([[0.0], np.cumsum(seg)])
    total = s[-1]
    n = 2 * round(total / PITCH / 2)
    pitch = total / n
    Sc = np.vstack([S, S[:1]])
    Nc = np.vstack([Nn, Nn[:1]])

    def point(d):
        d %= total
        return Vector([np.interp(d, s, Sc[:, j]) for j in range(3)])
    places = []
    for k in range(n):
        at = k * pitch
        p = point(at)
        nrm = Vector([np.interp(at, s, Nc[:, j]) for j in range(3)]).normalized()
        tan = point(at + pitch / 2) - point(at - pitch / 2)
        tan = (tan - tan.dot(nrm) * nrm).normalized()
        side = nrm.cross(tan)
        if k % 2 == 0:   # flat on the skin
            R = Matrix(((tan.x, side.x, nrm.x), (tan.y, side.y, nrm.y), (tan.z, side.z, nrm.z)))
            c = p + nrm * (WIRE / 2 + GAP)
        else:            # standing on its edge
            R = Matrix(((tan.x, nrm.x, -side.x), (tan.y, nrm.y, -side.y), (tan.z, nrm.z, -side.z)))
            c = p + nrm * (WIDE / 2 - SINK)
        places.append((Matrix.Translation(c) @ R.to_4x4(), (k % TILES[0], k // TILES[0]), p))
    img = _bake(source, [(M, tile) for M, tile, _ in places], here)
    bpy.data.objects.remove(source)
    kd = KDTree(len(me.vertices))
    for v in me.vertices:
        kd.insert(v.co, v.index)
    kd.balance()
    groups = {g.index: g.name for g in mesh.vertex_groups}
    links = []
    for k, (M, tile, p) in enumerate(places):
        ob = _link_mesh("link_%02d" % k, tile)
        ob.matrix_world = M
        # rigid: every point takes the weights of the body vertex nearest the link's middle
        _, vi, _ = kd.find(p)
        for g in me.vertices[vi].groups:
            if g.weight > 0.0:
                vg = ob.vertex_groups.get(groups[g.group]) or ob.vertex_groups.new(name=groups[g.group])
                vg.add(list(range(len(ob.data.vertices))), g.weight, 'REPLACE')
        links.append(ob)
    mat = bpy.data.materials.new("shackled_chain")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(nd for nd in nt.nodes if nd.type == 'BSDF_PRINCIPLED')
    tex = nt.nodes.new('ShaderNodeTexImage')
    tex.image = img
    nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Metallic'].default_value = 0.0
    bsdf.inputs['Roughness'].default_value = 0.9
    for ob in links:
        ob.data.materials.append(mat)
    chain = _join(links, "shackled_chain")
    chain.parent = arm
    chain.matrix_parent_inverse = Matrix.Identity(4)
    mod = chain.modifiers.new("Armature", 'ARMATURE')
    mod.object = arm
    print("CHAIN %d links round a %.3f m loop, pitch %.4f m (measured %.4f)" % (n, total, pitch, PITCH))
    return chain
