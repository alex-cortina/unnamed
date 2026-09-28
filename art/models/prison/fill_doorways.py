# blender -b --python fill_doorways.py -- IN.glb PLAN.json OUT.glb
# Fills doorways in a Meshy wall the way a mason would: course by course, each gap (cut along the joints between
# stones) filled with whole stones of the same course taken from elsewhere in the wall, from joint to joint (PLAN: see
# the scratchpad's plan_fill.py; each gap lists its pieces: "turn" = stones from the wall's other face, turned round to
# face this way; "mirror" = stones from this face, mirrored end to end; both stretched along the course by the gap's
# "stretch", at most a few per cent). The doorway's reveals and floor go (its ring, jambs and the stones cut to its
# curve are in the gaps). Every cut is an exact plane (bmesh bisect), so each piece's edges lie on its gap's edges;
# where two meet, their depths are evened out, so no step and no crack shows along a seam. The model's own custom
# normals are cleared (the moved pieces' would be wrong): it is shaded smooth from its faces, as Meshy's are.
# Prints CUT, GAP (each gap: faces removed, pieces placed), SEAM (vertices evened out) and DONE.
import bpy, bmesh, sys, json
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree

a = sys.argv[sys.argv.index("--") + 1:]
src, plan_path, out = a[0], a[1], a[2]
PLAN = json.load(open(plan_path))
SIDE_Y = 0.03            # a face nearer the front than -SIDE_Y is on the front; beyond +SIDE_Y, on the back
REVEAL_Y = 0.038         # inside the wall's depth: a doorway's reveals and floor
DOOR_OPENINGS = {0: (-0.6332, -0.4268), 2: (0.5039, 0.6932)}   # (measured: the reveals and floor lie within these)
RING_TOP = 0.105

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obj = [o for o in bpy.data.objects if o.type == 'MESH'][0]
bpy.context.view_layer.objects.active = obj
bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me = obj.data
bm = bmesh.new(); bm.from_mesh(me)
uv = bm.loops.layers.uv.active


def centre(f):
    return f.calc_center_median()[:]


bm.faces.ensure_lookup_table()
F = list(bm.faces)                       # every face, and ...
C = np.array([centre(f) for f in F])     # ... its centre (kept up to date through the cuts)


def side_of(y):
    return np.where(y < -SIDE_Y, -1, np.where(y > SIDE_Y, 1, 0))


def cut(mask, co, no):
    """bisects the faces picked by mask on the plane (co, no); keeps F and C up to date"""
    global C
    ids = np.where(mask)[0]
    if len(ids) == 0:
        return 0
    faces = [F[i] for i in ids]
    n0 = len(bm.faces)
    geom = list(set(v for f in faces for v in f.verts)) + list(set(e for f in faces for e in f.edges)) + faces
    bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-7, plane_co=co, plane_no=no)
    bm.faces.ensure_lookup_table()
    new = [bm.faces[i] for i in range(n0, len(bm.faces))]
    for i in ids:
        C[i] = centre(F[i])
    if new:
        F.extend(new)
        C = np.vstack([C, np.array([centre(f) for f in new])])
    return 1


# ----- every cut: the gaps' and the pieces' rectangles, per side and course
rects = []   # (side sign, x0, x1, z_bot, z_top)
for g in PLAN:
    s = -1 if g["side"] == "front" else 1
    rects.append((s, g["gap"][0], g["gap"][1], g["bot"], g["top"]))
    for p in g["pieces"]:
        ps = s if p["how"] == "mirror" else -s
        rects.append((ps, p["from"][0], p["from"][1], g["bot"], g["top"]))
n_cut = 0
for (s, x0, x1, zb, zt) in rects:   # upright cuts (x = const), within each rectangle's course (a little over)
    for x in (x0, x1):
        m = (side_of(C[:, 1]) == s) & (C[:, 2] > zb - 0.012) & (C[:, 2] < zt + 0.012) & (np.abs(C[:, 0] - x) < 0.03)
        n_cut += cut(m, (x, 0, 0), (1, 0, 0))
for (s, x0, x1, zb, zt) in rects:   # level cuts (z = const), along each rectangle's width (a little over)
    for z in (zb, zt):
        m = (side_of(C[:, 1]) == s) & (C[:, 0] > x0 - 0.012) & (C[:, 0] < x1 + 0.012) & (np.abs(C[:, 2] - z) < 0.03)
        n_cut += cut(m, (0, 0, z), (0, 0, 1))
print("CUT", n_cut, "planes;", len(bm.faces), "faces")
assert len(F) == len(bm.faces)

# ----- the pieces, gathered before anything is removed (they lie in plain wall, never in a gap)
c = C
sd = side_of(c[:, 1])
EPS = 1e-6
gathered = []   # per gap: list of (piece, faces)
for g in PLAN:
    s = -1 if g["side"] == "front" else 1
    lst = []
    for p in g["pieces"]:
        ps = s if p["how"] == "mirror" else -s
        x0, x1 = p["from"]
        sel = (sd == ps) & (c[:, 0] > x0 + EPS) & (c[:, 0] < x1 - EPS) & (c[:, 2] > g["bot"] + EPS) & (c[:, 2] < g["top"] - EPS)
        lst.append((p, [F[i] for i in np.where(sel)[0]]))
    gathered.append(lst)

# ----- the gaps emptied, the doorways' reveals and floors removed
kill = np.zeros(len(c), bool)
for g in PLAN:
    s = -1 if g["side"] == "front" else 1
    x0, x1 = g["gap"]
    kill |= (sd == s) & (c[:, 0] > x0 + EPS) & (c[:, 0] < x1 - EPS) & (c[:, 2] > g["bot"] + EPS) & (c[:, 2] < g["top"] - EPS)
for k, (o0, o1) in DOOR_OPENINGS.items():
    kill |= (np.abs(c[:, 1]) < REVEAL_Y) & (c[:, 0] > o0 - 0.012) & (c[:, 0] < o1 + 0.012) & (c[:, 2] < RING_TOP)
# (the pieces' faces are never among them)
pieces_faces = set(f for lst in gathered for _, fs in lst for f in fs)
dead = [F[i] for i in np.where(kill)[0]]
clash = set(dead) & pieces_faces
if clash:
    print("CLASH", len(clash), "faces, e.g. at", [tuple(round(x, 4) for x in f.calc_center_median()) for f in list(clash)[:5]])
assert not clash, "a piece lies in a gap"
print("REMOVE", len(dead), "faces")
bmesh.ops.delete(bm, geom=dead, context='FACES')

# ----- the pieces placed
piece_id = bm.verts.layers.int.new("piece")
for v in bm.verts:
    v[piece_id] = 0
bm.verts.ensure_lookup_table()


VX = np.array([v.co[:] for v in bm.verts])   # the wall's own vertices (before any piece is placed)


def wall_depth(s, x0, x1, zb, zt):
    m = (VX[:, 0] > x0) & (VX[:, 0] < x1) & (VX[:, 2] > zb) & (VX[:, 2] < zt) & ((VX[:, 1] < -SIDE_Y) if s < 0 else (VX[:, 1] > SIDE_Y))
    return float(np.median(VX[m, 1])) if m.any() else None


pid = 0
for g, lst in zip(PLAN, gathered):
    s = -1 if g["side"] == "front" else 1
    a0, b0 = g["gap"]
    k = g["stretch"]
    zb, zt = g["bot"], g["top"]
    # the wall's own depth beside the gap, left and right (its stones' faces, not its joints: the upper quartile of
    # nearness to the viewer)
    dl = wall_depth(s, a0 - 0.03, a0 - 0.002, zb, zt)
    dr = wall_depth(s, b0 + 0.002, b0 + 0.03, zb, zt)
    if dl is None: dl = dr
    if dr is None: dr = dl
    off = 0.0
    placed = 0
    for p, faces in lst:
        pid += 1
        x0, x1 = p["from"]
        ret = bmesh.ops.duplicate(bm, geom=faces)
        nf = [e for e in ret["geom"] if isinstance(e, bmesh.types.BMFace)]
        nv = [e for e in ret["geom"] if isinstance(e, bmesh.types.BMVert)]
        turn = p["how"] == "turn"
        for v in nv:
            x, y, z = v.co
            v.co.x = a0 + (off + (x1 - x)) * k
            v.co.y = -y if turn else y
            v[piece_id] = pid
        if not turn:
            bmesh.ops.reverse_faces(bm, faces=nf, flip_multires=False)
        # its depth evened with the wall's at its place along the gap (a straight ramp from left to right)
        ys = np.array([v.co.y for v in nv])
        mid = a0 + (off + (x1 - x0) / 2) * k
        target = dl + (dr - dl) * (mid - a0) / (b0 - a0)
        own = float(np.median(ys))
        for v in nv:
            v.co.y += target - own
        off += (x1 - x0)
        placed += len(nf)
    print("GAP %s door %d course %2d: %d pieces, %d faces placed; wall depth %.4f / %.4f" % (
        g["side"], g["door"], g["course"], len(lst), placed, dl, dr))

# ----- the seams: every loose edge in and about the gaps, its depth evened with whatever meets it
bm.verts.ensure_lookup_table()
boxes = [((-1 if g["side"] == "front" else 1), g["gap"][0] - 0.004, g["gap"][1] + 0.004, g["bot"] - 0.004, g["top"] + 0.004)
         for g in PLAN]
cand = []
for v in bm.verts:
    if not v.is_boundary or abs(v.co.y) <= SIDE_Y:
        continue
    s = 1 if v.co.y > 0 else -1
    if any(bs == s and x0 <= v.co.x <= x1 and zb <= v.co.z <= zt for bs, x0, x1, zb, zt in boxes):
        cand.append(v)
kd = KDTree(len(cand))
for i, v in enumerate(cand):
    kd.insert(Vector((v.co.x, v.co.z, 10.0 * (1 if v.co.y > 0 else -1))), i)
kd.balance()
new_y = {}
for i, v in enumerate(cand):
    near = [cand[j] for (_, j, _) in kd.find_range(Vector((v.co.x, v.co.z, 10.0 * (1 if v.co.y > 0 else -1))), 0.0035)
            if cand[j][piece_id] != v[piece_id]]
    if near:
        new_y[v] = (v.co.y + float(np.mean([u.co.y for u in near]))) / 2
for v, y in new_y.items():
    v.co.y = y
print("SEAM", len(cand), "loose vertices about the gaps,", len(new_y), "evened")
bmesh.ops.remove_doubles(bm, verts=cand, dist=0.0003)
bm.verts.layers.int.remove(piece_id)
bm.to_mesh(me); bm.free()
if me.has_custom_normals:
    bpy.ops.object.mode_set(mode='OBJECT')
    with bpy.context.temp_override(object=obj, active_object=obj, selected_objects=[obj]):
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
for poly in me.polygons:
    poly.use_smooth = True
me.update()
print("DONE", len(me.polygons), "faces")
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB')
