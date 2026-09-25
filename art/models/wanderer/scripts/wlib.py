import bpy, numpy as np
from mathutils import Vector

def get_weights(mesh):
    names = [vg.name for vg in mesh.vertex_groups]
    V = len(mesh.data.vertices)
    W = np.zeros((V, len(names)), np.float32)
    for v in mesh.data.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    return names, W

def set_weights(mesh, names, W):
    for i, n in enumerate(names):
        vg = mesh.vertex_groups.get(n) or mesh.vertex_groups.new(name=n)
        vg.remove(list(range(len(mesh.data.vertices))))
        idx = np.nonzero(W[:, i] > 0)[0]
        # group by weight value for speed: add one by one
        for j in idx:
            vg.add([int(j)], float(W[j, i]), 'REPLACE')

def positions(mesh):
    co = np.zeros(len(mesh.data.vertices)*3, np.float32)
    mesh.data.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)

def unique_map(P, tol=1e-4):
    key = np.round(P / tol).astype(np.int64)
    u, inv = np.unique(key, axis=0, return_inverse=True)
    return inv.ravel(), len(u)

def unique_edges(mesh, inv):
    e = np.zeros(len(mesh.data.edges)*2, np.int32)
    mesh.data.edges.foreach_get("vertices", e)
    e = inv[e.reshape(-1, 2)]
    e = e[e[:, 0] != e[:, 1]]
    e = np.sort(e, axis=1)
    return np.unique(e, axis=0)

def components(n, E):
    parent = np.arange(n)
    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]; x = parent[x]
        return x
    for a, b in E:
        ra, rb = find(a), find(b)
        if ra != rb: parent[ra] = rb
    return np.array([find(i) for i in range(n)])

def seg_dist(P, a, b):
    a = np.asarray(a); b = np.asarray(b); d = b - a
    t = np.clip(((P - a) @ d) / (d @ d), 0, 1)
    c = a + t[:, None] * d
    return np.linalg.norm(P - c, axis=1), t

def bone_pts(arm):
    return {b.name: (np.array(arm.matrix_world @ b.head_local), np.array(arm.matrix_world @ b.tail_local)) for b in arm.data.bones}

PALETTE = {
 'mixamorig:Hips': (1,1,1), 'mixamorig:Spine': (0.6,0.6,0.6), 'mixamorig:Spine1': (0.3,0.3,0.3), 'mixamorig:Spine2': (0.1,0.1,0.1),
 'mixamorig:Neck': (1,0.5,0), 'mixamorig:Head': (1,1,0), 'mixamorig:HeadTop_End': (0.5,0.5,0), 'headfront': (1,0,1),
 'mixamorig:LeftShoulder': (0,0.6,0.6), 'mixamorig:LeftArm': (0,1,1), 'mixamorig:LeftForeArm': (0,0.4,1),
 'mixamorig:RightShoulder': (0.6,0.3,0.6), 'mixamorig:RightArm': (1,0.6,1), 'mixamorig:RightForeArm': (0.6,0,1),
 'mixamorig:LeftUpLeg': (1,0,0), 'mixamorig:LeftLeg': (0.5,0,0), 'mixamorig:RightUpLeg': (0,1,0), 'mixamorig:RightLeg': (0,0.5,0),
}
def paint_blend(mesh, names, W, name="wviz"):
    cols = np.zeros((W.shape[0], 3), np.float32)
    for i, n in enumerate(names):
        cols += W[:, i:i+1] * np.array(PALETTE.get(n, (0,0,1)), np.float32)
    me = mesh.data
    if name in me.color_attributes: me.color_attributes.remove(me.color_attributes[name])
    at = me.color_attributes.new(name, 'FLOAT_COLOR', 'POINT')
    c4 = np.concatenate([cols, np.ones((len(cols), 1), np.float32)], 1)
    at.data.foreach_set("color", c4.ravel())
    me.color_attributes.active_color = at
    return at
def paint_scalar(mesh, s, name="wviz"):
    s = np.clip(s, 0, 1)
    cols = np.stack([s, 0.15 + 0*s, 1 - s], 1)
    me = mesh.data
    if name in me.color_attributes: me.color_attributes.remove(me.color_attributes[name])
    at = me.color_attributes.new(name, 'FLOAT_COLOR', 'POINT')
    at.data.foreach_set("color", np.concatenate([cols, np.ones((len(cols),1),np.float32)],1).ravel())
    me.color_attributes.active_color = at

def rest_pose(arm):
    if arm.animation_data: arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.location = (0,0,0); pb.rotation_quaternion = (1,0,0,0); pb.rotation_euler = (0,0,0); pb.scale = (1,1,1)

def paint_bands(mesh, s, lo, hi, step, name="wviz"):
    import colorsys
    u = np.clip((s - lo) / (hi - lo), 0, 1)
    band = np.floor((s - lo) / step).astype(int)
    cols = np.array([colorsys.hsv_to_rgb(0.75 * (1 - x), 0.9, 1.0) for x in u], np.float32)
    cols *= np.where(band % 2 == 0, 1.0, 0.6)[:, None]
    me = mesh.data
    if name in me.color_attributes: me.color_attributes.remove(me.color_attributes[name])
    at = me.color_attributes.new(name, 'FLOAT_COLOR', 'POINT')
    at.data.foreach_set("color", np.concatenate([cols, np.ones((len(cols),1),np.float32)],1).ravel())
    me.color_attributes.active_color = at

def dijkstra(n, E, PU, seeds):
    import heapq
    L = np.linalg.norm(PU[E[:,0]] - PU[E[:,1]], axis=1)
    adj = [[] for _ in range(n)]
    for (a, b), l in zip(E.tolist(), L.tolist()):
        adj[a].append((b, l)); adj[b].append((a, l))
    d = np.full(n, np.inf)
    h = []
    for s in seeds:
        d[s] = 0.0; h.append((0.0, int(s)))
    heapq.heapify(h)
    while h:
        dd, u = heapq.heappop(h)
        if dd > d[u]: continue
        for v, l in adj[u]:
            nd = dd + l
            if nd < d[v]:
                d[v] = nd; heapq.heappush(h, (nd, v))
    return d

def unique_positions(P, inv, nu):
    PU = np.zeros((nu, 3)); PU[inv] = P
    return PU

def vertex_tex_colors(mesh, blur_uv=0.004):
    me = mesh.data
    img = None
    for n in me.materials[0].node_tree.nodes:
        if n.type == 'TEX_IMAGE' and n.image and 'metallic' not in n.image.name and 'normal' not in n.image.name:
            img = n.image
    w, h = img.size
    px = np.array(img.pixels[:], np.float32).reshape(h, w, 4)[:, :, :3]
    uv = np.zeros(len(me.loops)*2, np.float32); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    lv = np.zeros(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", lv)
    acc = np.zeros((len(me.vertices), 3)); cnt = np.zeros(len(me.vertices))
    for du in (-blur_uv, 0, blur_uv):
        for dv in (-blur_uv, 0, blur_uv):
            x = np.clip(((uv[:, 0] + du) % 1.0) * w, 0, w-1).astype(int)
            y = np.clip(((uv[:, 1] + dv) % 1.0) * h, 0, h-1).astype(int)
            np.add.at(acc, lv, px[y, x]); np.add.at(cnt, lv, 1)
    return acc / np.maximum(cnt, 1)[:, None]

def paint_rgb(mesh, cols, name="wviz"):
    me = mesh.data
    if name in me.color_attributes: me.color_attributes.remove(me.color_attributes[name])
    at = me.color_attributes.new(name, 'FLOAT_COLOR', 'POINT')
    at.data.foreach_set("color", np.concatenate([cols.astype(np.float32), np.ones((len(cols),1),np.float32)],1).ravel())
    me.color_attributes.active_color = at

def layer_count(mesh, P, segs, BP, maxd=0.2, skip=0.006):
    """For each vertex: number of surface hits between its closest point on the nearest bone segment and itself."""
    from mathutils.bvhtree import BVHTree
    bvh = BVHTree.FromPolygons([tuple(v) for v in P], [tuple(p.vertices) for p in mesh.data.polygons])
    res = [seg_dist(P, *BP[s]) for s in segs]
    D = np.stack([r[0] for r in res], 1); T = np.stack([r[1] for r in res], 1)
    k = D.argmin(1); d = D.min(1)
    cnt = np.zeros(len(P), np.int32); gap = np.full(len(P), -1.0)
    for i in np.nonzero(d < maxd)[0]:
        a, b = BP[segs[k[i]]]; t = T[i, k[i]]
        c = a + t * (b - a); v = P[i] - c; L = np.linalg.norm(v)
        if L < 1e-4: continue
        dirv = Vector(v / L); o = Vector(c); travelled = 0.0
        while True:
            hit = bvh.ray_cast(o, dirv, L - skip - travelled)
            if hit[0] is None: break
            travelled += hit[3] + 1e-4
            cnt[i] += 1
            gap[i] = L - travelled
            o = Vector(c) + dirv * travelled
            if cnt[i] > 8: break
    return cnt, gap, d
