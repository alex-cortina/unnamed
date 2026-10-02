# Wanderer I: how the wanderer was first built (the Meshy body on Mixamo's rig, given the earlier body's skin weights
# and clips). That earlier body is gone from the project; the wanderer's own file is now ../wanderer-i.blend (his mesh,
# weights and clips: edit that). This script needs the earlier body's blend to run (git history has it).
#   blender -b --python build_clean.py -- OLD.blend RIG.fbx FULL.glb OUT.blend OUT.glb --mirror-elbow --copy-old
# Two passes (the second turns the skeleton with the first's weights, so no dents get baked in, step 1b):
#   ... PASS1.blend PASS1.glb --mirror-elbow --copy-old --save-weights W1.npz
#   ... OUT.blend OUT.glb --mirror-elbow --copy-old --bake-weights W1.npz
# OLD.blend: model H's blend (its clips, rest pose and skin weights). RIG.fbx: the body as Mixamo rigged it (a lighter
# copy). FULL.glb: the full textured Meshy body (the same shape).
# Steps: 1. the full mesh in place of the light one (Mixamo's weights, copied from the nearest place, until step 3b);
# 2. both on model H's floor; 2b. (--mirror-elbow) the right elbow joint mirrored from the left; 3. each bone pointed as
# model H's bone points at rest (the mesh follows), then its twist matched on the bone alone (the mesh does not move);
# 3b. (--copy-old) model H's skin weights copied onto the body; 4. the clips copied (the hips' movement scaled by the
# legs' length).
import bpy, sys
from bpy_extras import anim_utils
from mathutils import Matrix

old_blend, rig_fbx, full_glb, out_blend, out_glb = sys.argv[sys.argv.index("--") + 1:][:5]
P = "mixamorig:"

bpy.ops.wm.open_mainfile(filepath=old_blend)
scene = bpy.context.scene
old = bpy.data.objects["wanderer_rig"]
old_meshes = [o for o in bpy.data.objects if o.type == 'MESH']
clips = list(bpy.data.actions)
old.animation_data.action = None
for pb in old.pose.bones:
    pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.rotation_euler = (0, 0, 0); pb.scale = (1, 1, 1)

before = set(bpy.data.objects)
fps = (scene.render.fps, scene.render.fps_base)
bpy.ops.import_scene.fbx(filepath=rig_fbx)
scene.render.fps, scene.render.fps_base = fps
imported = [o for o in bpy.data.objects if o not in before]
new = [o for o in imported if o.type == 'ARMATURE'][0]
light = [o for o in imported if o.type == 'MESH'][0]
if new.animation_data:
    new.animation_data.action = None
for pb in new.pose.bones:
    pb.location = (0, 0, 0); pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
for a in list(bpy.data.actions):
    if a not in clips:
        bpy.data.actions.remove(a)
scene.frame_set(1)


def apply_all(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


mw = light.matrix_world.copy(); light.parent = None; light.matrix_world = mw
apply_all([new, light])

# 1. the full mesh, with the rig's weights
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=full_glb)
mesh = [o for o in bpy.data.objects if o not in before and o.type == 'MESH'][0]
for o in [o for o in bpy.data.objects if o not in before and o is not mesh]:
    bpy.data.objects.remove(o, do_unlink=True)
mesh.parent = None
apply_all([mesh])
dt = mesh.modifiers.new("w", 'DATA_TRANSFER')
dt.object = light; dt.use_vert_data = True; dt.data_types_verts = {'VGROUP_WEIGHTS'}
dt.vert_mapping = 'POLYINTERP_NEAREST'; dt.layers_vgroup_select_src = 'ALL'; dt.layers_vgroup_select_dst = 'NAME'
bpy.context.view_layer.objects.active = mesh
bpy.ops.object.datalayout_transfer(modifier=dt.name)
bpy.ops.object.modifier_apply(modifier=dt.name)
bpy.data.objects.remove(light, do_unlink=True)

# 1b. (--bake-weights FILE, pass 2) the weights step 3 moves the mesh with: a first pass's final weights (its
# --save-weights) in place of Mixamo's. Mixamo tied the belt, vest and the skirt by the hands to the forearms, so turning
# the arms to model H's rest dragged that cloth and baked dents into it (measured 2026-10-02: 1,882 points, up to 3.1 cm).
# With model H's weights the cloth follows the hips and back as the bones turn. Same vertex order: same import.
def arg(flag):
    return sys.argv[sys.argv.index(flag) + 1] if flag in sys.argv else None


def seams_together(W):
    """The mesh holds many points twice (split at texture and normal seams: 36,960 pairs). Both copies of a point
    get the same weights (their mean), or they come apart as the bones move: thin light lines and cracks (measured
    2026-10-02: the copied weights differed on 15,804 pairs; the skeleton turn alone opened 515 of them past 2 mm)."""
    import numpy as np
    from mathutils.kdtree import KDTree
    n = len(mesh.data.vertices)
    kd = KDTree(n)
    for v in mesh.data.vertices:
        kd.insert(v.co, v.index)
    kd.balance()
    root = list(range(n))

    def find(x):
        while root[x] != x:
            root[x] = root[root[x]]; x = root[x]
        return x
    for v in mesh.data.vertices:
        for _, j, _ in kd.find_range(v.co, 0.0001):
            a, b = find(v.index), find(j)
            if a != b:
                root[a] = b
    r = np.array([find(i) for i in range(n)])
    S = np.zeros_like(W); np.add.at(S, r, W)
    C = np.bincount(r, minlength=n).astype(W.dtype)
    out = S[r] / C[r][:, None]
    print("SEAMS %d points share weights with a copy of themselves" % int((C[r] > 1).sum()))
    return out


if arg("--bake-weights"):
    import numpy as np
    bw = np.load(arg("--bake-weights"))
    bn, BW = [str(n) for n in bw["names"]], bw["W"]
    assert BW.shape[0] == len(mesh.data.vertices), "the weights file is for another mesh"
    BW = seams_together(BW)
    for g in mesh.vertex_groups:
        g.remove(list(range(len(mesh.data.vertices))))
    for c, n in enumerate(bn):
        g = mesh.vertex_groups.get(n) or mesh.vertex_groups.new(name=n)
        for i in np.nonzero(BW[:, c] > 0.0)[0].tolist():
            g.add([i], float(BW[i, c]), 'REPLACE')
    print("BAKE WEIGHTS from %s: %d groups" % (arg("--bake-weights"), len(bn)))

def is_arm_bone(name):
    """An arm's bone: upper arm, forearm, hand or a finger (either side)."""
    n = name.split(":")[-1].replace("Left", "").replace("Right", "")
    return n in ("Arm", "ForeArm", "Hand") or n.startswith("Hand")


def arm_surface(reach=0.15):
    """The points of the arms' own surface (rest pose): the first surface met going out from an arm bone (upper arm,
    forearm, hand; either side), within `reach` m. Cloth over the arm, and the chest beside it, lie further out."""
    import numpy as np
    from mathutils.bvhtree import BVHTree
    co = [v.co.copy() for v in mesh.data.vertices]
    bvh = BVHTree.FromPolygons(co, [tuple(p.vertices) for p in mesh.data.polygons])
    # (the upper arm counts from SHOULDER_CUT of its length on: round the shoulder joint itself, the first surface met
    # can be the back or the armpit, and the cape there kept the forearm's weights; measured 2026-10-02)
    SHOULDER_CUT = 0.15
    segs = [(new.data.bones[P + s + b].head_local.copy(), new.data.bones[P + s + b].tail_local.copy(), b == "Arm")
            for s in ("Left", "Right") for b in ("Arm", "ForeArm", "Hand")]
    out = np.zeros(len(co), bool)
    for i, p in enumerate(co):
        best, L = None, reach
        for h, t, upper in segs:
            d = t - h
            k = (p - h).dot(d) / d.dot(d)
            if upper and k < SHOULDER_CUT:
                continue
            c = h + d * max(0.0, min(1.0, k))
            if (p - c).length < L:
                best, L = c, (p - c).length
        if best is not None and L > 1e-4 and bvh.ray_cast(best, (p - best) / L, L - 0.002)[0] is None:
            out[i] = True
    return out


def limb_surface(parts, reach=0.15, cut=None):
    """The points of the limbs' own surface (rest pose): the first surface met going out from one of the bones `parts`
    (short names like "UpLeg", either side), within `reach` m. `cut`: {part: share} skips the first share of that
    bone's length (round the joint the first surface met can be the body's)."""
    import numpy as np
    from mathutils.bvhtree import BVHTree
    co = [v.co.copy() for v in mesh.data.vertices]
    bvh = BVHTree.FromPolygons(co, [tuple(p.vertices) for p in mesh.data.polygons])
    segs = [(new.data.bones[P + s + b].head_local.copy(), new.data.bones[P + s + b].tail_local.copy(), (cut or {}).get(b, 0.0))
            for s in ("Left", "Right") for b in parts]
    out = np.zeros(len(co), bool)
    for i, p in enumerate(co):
        best, L = None, reach
        for h, t, c0 in segs:
            d = t - h
            k = (p - h).dot(d) / d.dot(d)
            if k < c0:
                continue
            c = h + d * max(0.0, min(1.0, k))
            if (p - c).length < L:
                best, L = c, (p - c).length
        if best is not None and L > 1e-4 and bvh.ray_cast(best, (p - best) / L, L - 0.002)[0] is None:
            out[i] = True
    return out


def limb_pieces(co):
    """The limbs' own pieces (arms, hands, legs, feet with their wraps), whole: see --smooth-cloth."""
    import numpy as np
    nv = len(co)
    first = arm_surface() | limb_surface(("UpLeg", "Leg", "Foot", "ToeBase"), 0.15, {"UpLeg": 0.15})
    # whole pieces: a piece is the limb's when half of it is the limb's first surface, or most of it lies round a limb
    # bone (the wraps on the arms and shins are layered bands: the outer ones are not the first surface, and smoothed
    # with the cloth they came off the limbs, stretching; measured 2026-10-02)
    LIMB_R = {"Arm": 0.085, "ForeArm": 0.08, "Hand": 0.11, "UpLeg": 0.10, "Leg": 0.085, "Foot": 0.09, "ToeBase": 0.08}
    dl = np.full(nv, 9.0)
    for side in ("Left", "Right"):
        for part, rr in LIMB_R.items():
            bb = new.data.bones[P + side + part]
            h, t = np.array(bb.head_local), np.array(bb.tail_local)
            d = t - h
            k = np.clip(((co - h) @ d) / (d @ d), 0, 1)
            if part == "UpLeg":
                k = np.maximum(k, 0.15)   # (not round the hip joint: the skirt's top lies there)
            dl = np.minimum(dl, np.linalg.norm(co - (h + k[:, None] * d), axis=1) / rr)
    root = list(range(nv))

    def find(x):
        while root[x] != x:
            root[x] = root[root[x]]; x = root[x]
        return x
    for e in mesh.data.edges:
        a, b = find(e.vertices[0]), find(e.vertices[1])
        if a != b:
            root[a] = b
    piece = np.unique(np.array([find(i) for i in range(nv)]), return_inverse=True)[1].ravel()
    size = np.bincount(piece)
    first_share = np.bincount(piece, weights=first.astype(float)) / size
    near_share = np.bincount(piece, weights=(dl <= 1.0).astype(float)) / size
    limbs = (first_share[piece] >= 0.5) | (near_share[piece] >= 0.6)
    return limbs


def lowest(objs):
    return min((o.matrix_world @ v.co).z for o in objs for v in o.data.vertices)


# 2. on model H's floor (mesh and skeleton together)
dz = lowest(old_meshes) - lowest([mesh])
for o in (mesh, new):
    o.location.z += dz
apply_all([new, mesh])
mesh.parent = new
mesh.matrix_parent_inverse = Matrix.Identity(4)
arm_mod = mesh.modifiers.new("Armature", 'ARMATURE'); arm_mod.object = new
names = [b.name for b in new.data.bones]
# the finger and thumb bones are left as Mixamo made them (the hands keep Meshy's relaxed sculpt; model H's are a fist,
# and turning these to its rest bent the thumb out), and their clip tracks are dropped (they were model H's fist's)
FINGER = ("HandThumb", "HandIndex", "HandMiddle", "HandRing", "HandPinky")
is_finger = lambda n: any(f in n for f in FINGER)
print("CLEAN bones %d, groups %d, not in model H: %s" % (len(names), len(mesh.vertex_groups),
      [n for n in names if n not in old.data.bones]))

# 2b. (--mirror-elbow) the right elbow joint at the left one's place, mirrored: Mixamo put the right one about 9 cm off
# the arm, the left 4 (the user's call: copy the good side). Moved at rest, so the mesh does not move.
if "--mirror-elbow" in sys.argv:
    bpy.context.view_layer.objects.active = new
    bpy.ops.object.mode_set(mode='EDIT')
    lf, rf = new.data.edit_bones[P + "LeftForeArm"], new.data.edit_bones[P + "RightForeArm"]
    ru = new.data.edit_bones[P + "RightArm"]
    want = lf.head.copy(); want.x = -want.x
    print("MIRROR right elbow moved %.1f cm (from %s to %s)" % ((want - rf.head).length * 100,
          tuple(round(x, 3) for x in rf.head), tuple(round(x, 3) for x in want)))
    rf.head = want
    ru.tail = want
    bpy.ops.object.mode_set(mode='OBJECT')

# 3. model H's rest directions (the mesh follows), then its twists (bones only)
bpy.context.view_layer.objects.active = new
bpy.ops.object.mode_set(mode='POSE')
for n in names:
    if n not in old.data.bones or is_finger(n):
        continue
    pb = new.pose.bones[n]
    cur = pb.matrix.to_3x3().normalized()
    want_y = old.data.bones[n].matrix_local.to_3x3().normalized().col[1]
    swing = cur.col[1].rotation_difference(want_y).to_matrix()
    pb.matrix = Matrix.Translation(pb.matrix.translation.copy()) @ (swing @ cur).to_4x4()
    bpy.context.view_layer.update()
bpy.ops.object.mode_set(mode='OBJECT')
bpy.context.view_layer.objects.active = mesh
bpy.ops.object.modifier_apply(modifier=arm_mod.name)
arm_mod = mesh.modifiers.new("Armature", 'ARMATURE'); arm_mod.object = new
bpy.context.view_layer.objects.active = new
bpy.ops.object.mode_set(mode='POSE')
bpy.ops.pose.armature_apply(selected=False)
bpy.ops.object.mode_set(mode='EDIT')
for n in names:
    if n in old.data.bones and not is_finger(n):
        eb = new.data.edit_bones[n]
        head, length = eb.head.copy(), eb.length
        eb.matrix = Matrix.Translation(head) @ old.data.bones[n].matrix_local.to_3x3().normalized().to_4x4()
        eb.length = length
bpy.ops.object.mode_set(mode='OBJECT')

# 3b. (--copy-old) the skin weights copied from model H, whose body moves clean: this body now stands in model H's rest
# pose on the same skeleton. Each point is placed in model H's body (heights mapped through the shared joints, width by
# the shoulders), and takes the weights of the nearest place on model H's surface that faces the same way (within
# COPY_D m). Points with no such place (cloth model H does not have) are filled in smoothly from their neighbours.
if "--copy-old" in sys.argv:
    import numpy as np
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    from mathutils.interpolate import poly_3d_calc
    COPY_D, COPY_FACE = 0.05, 0.3
    hm = [o for o in old_meshes if any(m.type == 'ARMATURE' for m in o.modifiers)][0]
    hn = [g.name for g in hm.vertex_groups]
    HW = np.zeros((len(hm.data.vertices), len(hn)))
    for v in hm.data.vertices:
        for g in v.groups:
            HW[v.index, g.group] = g.weight
    hco = [hm.matrix_world @ v.co for v in hm.data.vertices]
    bvh = BVHTree.FromPolygons(hco, [tuple(p.vertices) for p in hm.data.polygons])
    MARKS = ["LeftFoot", "LeftLeg", "Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]
    zn = [0.0] + [new.data.bones[P + n].head_local.z for n in MARKS] + [max(v.co.z for v in mesh.data.vertices)]
    zo = [0.0] + [old.data.bones[P + n].head_local.z for n in MARKS] + [max(p.z for p in hco)]
    xk = old.data.bones[P + "LeftArm"].head_local.x / new.data.bones[P + "LeftArm"].head_local.x
    gn = [g.name for g in mesh.vertex_groups]
    for n in hn:
        if n not in gn:
            mesh.vertex_groups.new(name=n); gn.append(n)
    col = [gn.index(n) for n in hn]
    nv = len(mesh.data.vertices)
    W = np.zeros((nv, len(gn)))
    got = np.zeros(nv, bool)
    for v in mesh.data.vertices:
        q = Vector((v.co.x * xk, v.co.y, float(np.interp(v.co.z, zn, zo))))
        loc, nrm, fi, d = bvh.find_nearest(q, COPY_D)
        if loc is None or nrm.dot(v.normal) < COPY_FACE:
            continue
        poly = hm.data.polygons[fi]
        bw = poly_3d_calc([hco[i] for i in poly.vertices], loc)
        row = np.zeros(len(hn))
        for i, b in zip(poly.vertices, bw):
            row += b * HW[i]
        W[v.index, col] = row
        got[v.index] = True
    # only the arm's own surface takes arm weights: model H's forearm hung right beside the cape, so the copy handed its
    # forearm weights to the cape behind and under the shoulders, and the arms dragged that cape into sheets (measured
    # 2026-10-02: a third of its weight on the arm bones). Cloth that is not the arm keeps the rest of its weights.
    # (--arms-only: off reproduces the build the user approved on 2026-10-02, "the last good version")
    on_arm = arm_surface() if "--arms-only" in sys.argv else np.ones(nv, bool)
    armc = [c for c, n in enumerate(gn) if is_arm_bone(n)]
    cloth_pts = ~on_arm
    had = W[cloth_pts][:, armc].sum(1) > 0.01
    W[np.ix_(cloth_pts, armc)] = 0.0
    emptied = cloth_pts & got & (W.sum(1) < 1e-6)
    got &= ~emptied
    print("ARMS ONLY arm surface %d points; cloth freed from the arm bones %d (%d had nothing else, filled in)" % (
        on_arm.sum(), had.sum(), emptied.sum()))
    # the rest: filled in from the copied points, over the mesh's edges and the places where pieces touch
    from mathutils.kdtree import KDTree
    E = [tuple(e.vertices) for e in mesh.data.edges]
    kd = KDTree(nv)
    for v in mesh.data.vertices:
        kd.insert(v.co, v.index)
    kd.balance()
    for v in mesh.data.vertices:
        for c_, j, d_ in kd.find_range(v.co, 0.006):
            if j > v.index:
                E.append((v.index, j))
    E = np.array(E, np.int64)
    deg = np.bincount(E[:, 0], minlength=nv) + np.bincount(E[:, 1], minlength=nv)
    fill = np.nonzero(~got & (deg > 0))[0]
    for _ in range(400):
        acc = np.zeros_like(W)
        np.add.at(acc, E[:, 0], W[E[:, 1]])
        np.add.at(acc, E[:, 1], W[E[:, 0]])
        W[fill] = acc[fill] / deg[fill, None]
        W[np.ix_(cloth_pts, armc)] = 0.0
    print("ARMS ONLY cloth left with no weights: %d" % int((cloth_pts & (W.sum(1) < 1e-6)).sum()))
    tot = W.sum(1, keepdims=True)
    W = seams_together(np.where(tot > 1e-9, W / np.maximum(tot, 1e-12), W))
    for v in mesh.data.vertices:
        row = W[v.index]
        if row.sum() < 1e-6:
            continue   # (nothing to copy or fill from: keeps Mixamo's)
        keep = np.argsort(-row)[:4]
        s4 = row[keep].sum()
        for c in range(len(gn)):
            mesh.vertex_groups[c].remove([v.index])
        for c in keep:
            if row[c] > 1e-4:
                mesh.vertex_groups[int(c)].add([v.index], float(row[c] / s4), 'REPLACE')
    print("COPY %d points copied from model H, %d filled in, %d kept" % (got.sum(), len(fill), nv - got.sum() - len(fill)))

# 3b7. (--layer-match) the cloth's hidden layers move with the outer layer over them: round the body (cells of
# ANG_BIN degrees by Z_BIN m), the outermost cloth keeps its weights; cloth under it (within DEPTH m inward) takes the
# outer layer's weights there (blurred over the neighbouring cells). Stacked layers then cannot slide across each other,
# and the visible cloth moves as approved. (Averaging all the layers instead, --smooth-cloth, stopped the sliding but
# gave the outer cape more of the thighs: it stretched 30% more running; measured 2026-10-02.)
if "--layer-match" in sys.argv:
    import numpy as np
    ANG_BIN, Z_BIN, OUTER, DEPTH = 4.0, 0.02, 0.01, float(arg("--layer-depth") or "0.06")
    nv = len(mesh.data.vertices)
    co = np.array([v.co[:] for v in mesh.data.vertices])
    limbs = limb_pieces(co)
    cloth = ~limbs
    gn = [g.name for g in mesh.vertex_groups]
    W = np.zeros((nv, len(gn)))
    for v in mesh.data.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    sp = new.data.bones[P + "Spine2"].head_local
    ang = np.degrees(np.arctan2(co[:, 0] - sp.x, co[:, 1] - sp.y)) + 180.0
    rad = np.hypot(co[:, 0] - sp.x, co[:, 1] - sp.y)
    na = int(round(360.0 / ANG_BIN)); nz = int(np.ceil((co[:, 2].max() + 0.1) / Z_BIN))
    ai = np.minimum((ang / ANG_BIN).astype(int), na - 1); zi = np.clip((co[:, 2] / Z_BIN).astype(int), 0, nz - 1)
    cell = ai * nz + zi
    rmax = np.full(na * nz, -1.0)
    np.maximum.at(rmax, cell[cloth], rad[cloth])
    outer = cloth & (rad >= rmax[cell] - OUTER)
    G = np.zeros((na * nz, len(gn))); C = np.zeros(na * nz)
    np.add.at(G, cell[outer], W[outer]); np.add.at(C, cell[outer], 1.0)
    G = G.reshape(na, nz, -1); C = C.reshape(na, nz)
    Gb = np.zeros_like(G); Cb = np.zeros_like(C)
    for da in (-1, 0, 1):
        for dz in (-1, 0, 1):
            Gb += np.roll(np.roll(G, da, 0), dz, 1); Cb += np.roll(np.roll(C, da, 0), dz, 1)
    Gb = Gb.reshape(na * nz, -1); Cb = Cb.reshape(-1)
    inner = cloth & ~outer & (rad >= rmax[cell] - DEPTH) & (Cb[cell] > 0)
    Wn = W.copy()
    Wn[inner] = Gb[cell[inner]] / Cb[cell[inner], None]
    Wn = seams_together(Wn / np.maximum(Wn.sum(1, keepdims=True), 1e-12))
    changed = 0
    for i in np.nonzero(np.abs(Wn - W).max(1) > 1e-5)[0].tolist():
        row = Wn[i]; keep = np.argsort(-row)[:4]; s4 = row[keep].sum()
        for c in range(len(gn)):
            mesh.vertex_groups[c].remove([i])
        for c in keep:
            if row[c] > 1e-4:
                mesh.vertex_groups[int(c)].add([i], float(row[c] / s4), 'REPLACE')
        changed += 1
    print("LAYERS outer cloth %d points kept; hidden layers under it %d take its weights; changed %d" % (outer.sum(), inner.sum(), changed))

# 3b6. (--rule-cloth) the cloth's weights by model H's own rules (../../wanderer/scripts/mweights.py: the cape and skirt
# hang from the hips and spine, fading to about 30% thighs at the hem; the torso by height along the spine; the hood on
# the head), in place of the point-by-point copy, which came out patchy on this body's longer, more folded cloak (the
# layers slid across each other running: 35 pairs in 1,000 against model H's 21; measured 2026-10-02). Places are
# mapped onto model H's body first (heights through the shared joints, widths by the shoulders). The limbs' own pieces
# keep the copied weights (the rules' arm steps sheared the elbow wraps on this body).
if "--rule-cloth" in sys.argv:
    import os, numpy as np
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "wanderer", "scripts"))
    import wlib, mweights
    MARKS = ["LeftFoot", "LeftLeg", "Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]
    zn = [0.0] + [new.data.bones[P + n].head_local.z for n in MARKS] + [max(v.co.z for v in mesh.data.vertices)]
    zo = [0.0] + [old.data.bones[P + n].head_local.z for n in MARKS] + [max((o.matrix_world @ v.co).z for o in old_meshes for v in o.data.vertices)]
    xk = old.data.bones[P + "LeftArm"].head_local.x / new.data.bones[P + "LeftArm"].head_local.x

    def to_old(p):
        p = np.array(p, np.float64)
        p[..., 0] *= xk
        p[..., 2] = np.interp(p[..., 2], zn, zo) + np.maximum(p[..., 2] - zn[-1], 0)
        return p
    mweights.positions = lambda m: to_old(wlib.positions(m)).astype(np.float32)
    mweights.bone_pts = lambda a: {k: (to_old(h), to_old(t)) for k, (h, t) in wlib.bone_pts(a).items()}
    rn, RW = mweights.compute(new, mesh)
    nv = len(mesh.data.vertices)
    co = np.array([v.co[:] for v in mesh.data.vertices])
    limbs = limb_pieces(co)
    gn = [g.name for g in mesh.vertex_groups]
    W = np.zeros((nv, len(gn)))
    for v in mesh.data.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    Wr = np.zeros_like(W)
    for c, n in enumerate(rn):
        Wr[:, gn.index(n)] = RW[:, c]
    Wn = np.where(limbs[:, None], W, Wr)
    Wn = seams_together(Wn / np.maximum(Wn.sum(1, keepdims=True), 1e-12))
    changed = 0
    for i in np.nonzero(np.abs(Wn - W).max(1) > 1e-5)[0].tolist():
        row = Wn[i]; keep = np.argsort(-row)[:4]; s4 = row[keep].sum()
        for c in range(len(gn)):
            mesh.vertex_groups[c].remove([i])
        for c in keep:
            if row[c] > 1e-4:
                mesh.vertex_groups[int(c)].add([i], float(row[c] / s4), 'REPLACE')
        changed += 1
    print("RULES cloth %d points by model H's rules (limb pieces kept: %d); changed %d" % ((~limbs).sum(), limbs.sum(), changed))

# 3b5. (--smooth-cloth) cloth lying at the same place follows the bones the same way: each point's weights become the
# mean of the cloth's weights round it (a grid of VOX m cells, blurred twice over its neighbours, about +-6 cm), so the
# stacked layers and neighbouring flaps (the cloth is about 2,500 separate pieces) move as one and cannot slide across
# each other. Measured 2026-10-02 on the approved build: standing still the layers hardly moved, but running 35 of every
# 1,000 neighbouring layer pairs slid over 2 cm apart (the heavy swing 116): the twisted, crossing cloth the user saw.
# Not the limbs' own surface (arms, hands, legs, feet keep their weights).
if "--smooth-cloth" in sys.argv:
    import numpy as np
    VOX = float(arg("--smooth-vox") or "0.02")
    nv = len(mesh.data.vertices)
    co = np.array([v.co[:] for v in mesh.data.vertices])
    limbs = limb_pieces(co)
    cloth = ~limbs
    gn = [g.name for g in mesh.vertex_groups]
    W = np.zeros((nv, len(gn)))
    for v in mesh.data.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    lo = co.min(0) - 3 * VOX
    cell = np.floor((co - lo) / VOX).astype(int)
    dims = cell.max(0) + 4
    flat = (cell[:, 0] * dims[1] + cell[:, 1]) * dims[2] + cell[:, 2]
    G = np.zeros((dims[0] * dims[1] * dims[2], len(gn)))
    C = np.zeros(dims[0] * dims[1] * dims[2])
    np.add.at(G, flat[cloth], W[cloth]); np.add.at(C, flat[cloth], 1.0)
    G = G.reshape(dims[0], dims[1], dims[2], -1); C = C.reshape(dims[0], dims[1], dims[2])

    def blur(a):
        for ax in range(3):
            a = np.roll(a, 1, ax) + a + np.roll(a, -1, ax)
        return a
    for _ in range(2):
        G = blur(G); C = blur(C)
    G = G.reshape(-1, len(gn)); C = C.reshape(-1)
    Ws = W.copy()
    ok = cloth & (C[flat] > 0)
    Ws[ok] = G[flat[ok]] / C[flat[ok], None]
    Ws = seams_together(Ws / np.maximum(Ws.sum(1, keepdims=True), 1e-12))
    changed = 0
    for i in np.nonzero(np.abs(Ws - W).max(1) > 1e-5)[0].tolist():
        row = Ws[i]; keep = np.argsort(-row)[:4]; s4 = row[keep].sum()
        for c in range(len(gn)):
            mesh.vertex_groups[c].remove([i])
        for c in keep:
            if row[c] > 1e-4:
                mesh.vertex_groups[int(c)].add([i], float(row[c] / s4), 'REPLACE')
        changed += 1
    print("SMOOTH cloth %d points (limb surface kept: %d); changed %d" % (cloth.sum(), limbs.sum(), changed))

# 3b2. (--cloth-follows-arms) cloth lying over an arm moves with it, as a sleeve does: it takes the weights of the arm
# surface straight under it (fully within GAP0 m of it, fading out by GAP1 m). Measured 2026-10-02: running, the arms
# went through the mantle; 98% of that mantle lay 2.5-4 cm over the arm but followed it only about a third (upper arm
# 0.36, the rest on the spine). The arm's surface is the first surface met going out from its bones (within ARM_R m).
# Only cloth on the arm's outer side counts (not the chest and vest beside the arm: no closer to the body's middle than
# the arm's bone, less INSIDE m). The mantle is several layers of cloth: the result is averaged over everything within
# LAYERS m in space (not along the mesh), so stacked layers get the same weights and move together instead of crossing
# (the first try, averaged along the mesh, left blotchy patches where the layers crossed).
if "--cloth-follows-arms" in sys.argv:
    import numpy as np
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    from mathutils.kdtree import KDTree
    from mathutils.interpolate import poly_3d_calc
    GAP0, GAP1, ARM_R, ZONE_R, INSIDE, LAYERS, PASSES = 0.08, 0.12, 0.15, 0.22, 0.03, 0.03, 3
    nv = len(mesh.data.vertices)
    co = [v.co.copy() for v in mesh.data.vertices]
    polys = [tuple(p.vertices) for p in mesh.data.polygons]
    gn = [g.name for g in mesh.vertex_groups]
    W = np.zeros((nv, len(gn)))
    for v in mesh.data.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    segs = [(new.data.bones[P + s + b].head_local.copy(), new.data.bones[P + s + b].tail_local.copy())
            for s in ("Left", "Right") for b in ("Arm", "ForeArm")]
    mid = new.data.bones[P + "Spine2"].head_local

    def flat(p):
        """How far p is from the body's middle, seen from above."""
        return ((p.x - mid.x) ** 2 + (p.y - mid.y) ** 2) ** 0.5

    def to_axis(p):
        """The nearest point on either arm's bones (upper arm, forearm), and how far."""
        best = (None, 9.0)
        for h, t in segs:
            d = t - h
            c = h + d * max(0.0, min(1.0, (p - h).dot(d) / d.dot(d)))
            if (p - c).length < best[1]:
                best = (c, (p - c).length)
        return best
    on_arm = arm_surface(ARM_R)
    zone = np.zeros(nv, bool)
    isarm = np.zeros(nv, bool)
    axis_pt = [None] * nv
    for i, p in enumerate(co):
        c, L = to_axis(p)
        if L > ZONE_R or L < 1e-4:
            continue
        axis_pt[i] = c
        if on_arm[i]:
            isarm[i] = True
        elif flat(p) >= flat(c) - INSIDE:
            zone[i] = True
    arm_polys = [k for k, p in enumerate(polys) if isarm[list(p)].all()]
    bvh_arm = BVHTree.FromPolygons(co, [polys[k] for k in arm_polys])
    K = np.zeros(nv); WB = W.copy()
    for i in np.nonzero(zone)[0]:
        p = co[i]; c = axis_pt[i]; v = c - p; L = v.length
        hit = bvh_arm.ray_cast(p, v / L, L)
        if hit[0] is None:
            continue
        t = min(1.0, max(0.0, (hit[3] - GAP0) / (GAP1 - GAP0)))
        K[i] = 1.0 - t * t * (3 - 2 * t)
        poly = polys[arm_polys[hit[2]]]
        bw = poly_3d_calc([co[j] for j in poly], hit[0])
        WB[i] = sum(b * W[j] for j, b in zip(poly, bw))
    Wn = (1 - K)[:, None] * W + K[:, None] * WB
    # (--shoulder-pads) the mantle over each upper arm rides on a shoulder-pad bone instead of the arm bone: a bone at
    # the shoulder joint, lying on the upper arm at rest, that the game turns only part of the way the arm turns
    # (WandererRig.PAD_FOLLOW). Following the arm fully, the mantle stretched into sheets where it met the cloth that
    # follows the back (2026-10-02, the second sleeve try); the pad spreads that bend over the whole mantle.
    if "--shoulder-pads" in sys.argv:
        bpy.context.view_layer.objects.active = new
        bpy.ops.object.mode_set(mode='EDIT')
        for side in ("Left", "Right"):
            a = new.data.edit_bones[P + side + "Arm"]
            pad = new.data.edit_bones.new(P + side + "ShoulderPad")
            pad.head, pad.tail, pad.roll = a.head.copy(), a.tail.copy(), a.roll
            pad.parent = a.parent
            pad.use_deform = True
        bpy.ops.object.mode_set(mode='OBJECT')
        for side in ("Left", "Right"):
            name = P + side + "ShoulderPad"
            if name not in mesh.vertex_groups:
                mesh.vertex_groups.new(name=name)
        gn = [g.name for g in mesh.vertex_groups]
        if Wn.shape[1] < len(gn):
            Wn = np.concatenate([Wn, np.zeros((nv, len(gn) - Wn.shape[1]))], 1)
            W = np.concatenate([W, np.zeros((nv, len(gn) - W.shape[1]))], 1)
        for side in ("Left", "Right"):
            ac, pc = gn.index(P + side + "Arm"), gn.index(P + side + "ShoulderPad")
            Wn[zone, pc] += Wn[zone, ac]
            Wn[zone, ac] = 0.0
        print("PADS shoulder-pad bones added; the mantle over the arms rides on them")
    zi = np.nonzero(zone)[0]
    kd = KDTree(len(zi))
    for n_, i in enumerate(zi):
        kd.insert(co[i], n_)
    kd.balance()
    nbr = [np.array([zi[j] for _, j, _ in kd.find_range(co[i], LAYERS)]) for i in zi]
    for _ in range(PASSES):
        Wn[zi] = np.array([Wn[js].mean(0) for js in nbr])
    Wn = seams_together(Wn / np.maximum(Wn.sum(1, keepdims=True), 1e-12))
    changed = 0
    for i in np.nonzero(np.abs(Wn - W).max(1) > 1e-5)[0].tolist():
        row = Wn[i]; keep = np.argsort(-row)[:4]; s4 = row[keep].sum()
        for c in range(len(gn)):
            mesh.vertex_groups[c].remove([i])
        for c in keep:
            if row[c] > 1e-4:
                mesh.vertex_groups[int(c)].add([i], float(row[c] / s4), 'REPLACE')
        changed += 1
    print("SLEEVES arm surface %d points; cloth on the arms' outer side %d; over an arm %d (fully %d); changed %d" % (
        isarm.sum(), zone.sum(), (K > 0).sum(), (K > 0.99).sum(), changed))

# 3b3. (--cape-chains) bone chains in the cape, for cloth physics in the game (Godot's SpringBoneSimulator3D: the
# chains swing and the arms, legs and body push them aside; wanderer_cape.gd). Skin weights alone could not keep the
# arms out of the mantle without stretching it (2026-10-02, three tries). The cape is the olive cloth (texture hue
# HUE_LO..95 degrees), taken in whole texture pieces (at least PIECE of a piece olive), less the arms' own surface and
# anything above the neck. Chains hang at angles round the back (0 = straight back, + = his left): CHAINS, each
# (angle, top height, bottom height, bones, parent). Each joint sits in the middle of the cape at its angle and height.
# The cape's top ATTACH m stays on the body; below, its weights go over to the two nearest chains (by angle) and their
# bones (by height). The front strips (beyond FRONT degrees) stay on the body.
if "--cape-chains" in sys.argv:
    import numpy as np, colorsys
    from mathutils import Vector
    HUE_LO, PIECE, ATTACH, FRONT = 48.0, 0.3, 0.12, 115.0
    # Chain sets (--cape-set NAME): "full", the whole cape on chains; "shoulders", only the mantle over each arm (where
    # the arms went through it), the rest of the cape on the body. A set: its CHAINS; GAP: two chains share the cloth
    # between them only when no more than this many degrees apart; REACH: a point follows its nearest chain fully within
    # the first angle, not at all beyond the second; BOTTOM: below a chain's end the cloth goes back to the body over
    # this many m (None: it hangs from the last bone); WIN: degrees each side of a chain for finding its joints.
    SETS = {
        "full": dict(chains=[(-105, 1.38, 0.62, 3, "Spine2"), (-75, 1.40, 1.02, 2, "RightShoulder"),
                             (-40, 1.34, 0.30, 4, "Spine2"), (-13, 1.34, 0.26, 4, "Spine2"), (13, 1.34, 0.26, 4, "Spine2"),
                             (40, 1.34, 0.30, 4, "Spine2"), (75, 1.40, 1.02, 2, "LeftShoulder"), (105, 1.38, 0.62, 3, "Spine2")],
                     gap=999.0, reach=(999.0, 1000.0), bottom=None, win=12.0),
        "shoulders": dict(chains=[(-75, 1.40, 1.02, 3, "RightShoulder"), (75, 1.40, 1.02, 3, "LeftShoulder")],
                          gap=60.0, reach=(20.0, 35.0), bottom=0.12, win=12.0),
        # (the same, hung from the chest: hung from the collarbones, the idle's shrug swung the mantle's tip about 10 cm
        # against the cloth beside it, which follows the chest; measured in the game 2026-10-02)
        "shoulders_chest": dict(chains=[(-75, 1.40, 1.02, 3, "Spine2"), (75, 1.40, 1.02, 3, "Spine2")],
                                gap=60.0, reach=(20.0, 35.0), bottom=0.12, win=12.0),
    }
    SET = SETS[arg("--cape-set") or "full"]
    CHAINS, GAP, REACH, BOTTOM, WIN = SET["chains"], SET["gap"], SET["reach"], SET["bottom"], SET["win"]
    me = mesh.data
    nv = len(me.vertices)
    co = np.array([v.co[:] for v in me.vertices])
    # olive by texture
    img = None
    for nd in me.materials[0].node_tree.nodes:
        if nd.type == 'TEX_IMAGE' and nd.image and 'normal' not in nd.image.name.lower() and 'metal' not in nd.image.name.lower():
            img = nd.image
    tw, th = img.size
    px = np.array(img.pixels[:], np.float32).reshape(th, tw, 4)[:, :, :3]
    uv = np.zeros(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    lv = np.zeros(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", lv)
    col = np.zeros((nv, 3)); cnt = np.zeros(nv)
    for du in (-0.002, 0, 0.002):
        for dv in (-0.002, 0, 0.002):
            x = np.clip(((uv[:, 0] + du) % 1) * tw, 0, tw - 1).astype(int); y = np.clip(((uv[:, 1] + dv) % 1) * th, 0, th - 1).astype(int)
            np.add.at(col, lv, px[y, x]); np.add.at(cnt, lv, 1)
    col /= np.maximum(cnt, 1)[:, None]
    hsv = np.array([colorsys.rgb_to_hsv(*c) for c in col])
    olive = (hsv[:, 0] * 360 >= HUE_LO) & (hsv[:, 0] * 360 < 95) & (hsv[:, 1] > 0.08)
    # whole texture pieces
    root = list(range(nv))

    def find(x):
        while root[x] != x:
            root[x] = root[root[x]]; x = root[x]
        return x
    for e in me.edges:
        a, b = find(e.vertices[0]), find(e.vertices[1])
        if a != b:
            root[a] = b
    piece = np.unique(np.array([find(i) for i in range(nv)]), return_inverse=True)[1].ravel()
    share = np.bincount(piece, weights=olive.astype(float)) / np.bincount(piece)
    neck = new.data.bones[P + "Neck"].head_local.z
    cape = (share[piece] >= PIECE) & ~arm_surface() & (co[:, 2] < neck + 0.08)
    sp = new.data.bones[P + "Spine2"].head_local
    ang = np.degrees(np.arctan2(co[:, 0] - sp.x, co[:, 1] - sp.y))
    # the chains: joints in the middle of the cape
    bpy.context.view_layer.objects.active = new
    bpy.ops.object.mode_set(mode='EDIT')
    chain_names = []
    for ci, (a0, z0, z1, nb, parent) in enumerate(CHAINS):
        joints = []
        for k in range(nb + 1):
            z = z0 + (z1 - z0) * k / nb
            m = np.zeros(nv, bool)
            for grow in (1, 2, 3, 5):   # (wider and taller till it finds cape cloth)
                m = cape & (np.abs(ang - a0) < WIN * grow) & (np.abs(co[:, 2] - z) < 0.04 * grow)
                if m.sum() >= 5:
                    break
            if m.sum() >= 5:
                p = co[m].mean(0)
                joints.append(Vector((p[0], p[1], z)))
            else:   # (none at all: straight down from the joint above)
                joints.append(Vector((joints[-1].x, joints[-1].y, z)))
            print("CAPE chain %d joint %d at %s from %d points" % (ci, k, tuple(round(x, 3) for x in joints[-1]), m.sum()))
        cnames = []
        prev = new.data.edit_bones[P + parent]
        for k in range(nb):
            eb = new.data.edit_bones.new(P + "Cape%d_%d" % (ci, k))
            eb.head, eb.tail = joints[k], joints[k + 1]
            eb.roll = 0.0
            eb.parent = prev
            eb.use_connect = k > 0
            eb.use_deform = True
            prev = eb
            cnames.append(eb.name)
        chain_names.append(cnames)
    bpy.ops.object.mode_set(mode='OBJECT')
    # weights
    gn = [g.name for g in mesh.vertex_groups]
    for cn in chain_names:
        for nme in cn:
            if nme not in gn:
                mesh.vertex_groups.new(name=nme); gn.append(nme)
    W = np.zeros((nv, len(gn)))
    for v in me.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    WC = np.zeros_like(W)
    ZT = np.zeros(nv)   # each point's top: its chains' tops, mixed as its weights are (the mantle's chains start higher)
    KA = np.zeros(nv)   # how much it follows the chains at all: by angle (REACH) and below a short chain's end (BOTTOM)
    order = np.argsort([c[0] for c in CHAINS])
    angs = np.array([CHAINS[i][0] for i in order], float)
    use = cape & (np.abs(ang) <= FRONT)

    def ss(e0, e1, x):
        t_ = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
        return t_ * t_ * (3 - 2 * t_)
    for i in np.nonzero(use)[0]:
        d = np.abs(angs - ang[i])
        j = int(np.searchsorted(angs, ang[i], side="right")) - 1
        if 0 <= j < len(angs) - 1 and angs[j + 1] - angs[j] <= GAP:
            t = (ang[i] - angs[j]) / (angs[j + 1] - angs[j])
            pairs = ((order[j], 1 - t), (order[j + 1], t))
        else:
            pairs = ((order[int(np.argmin(d))], 1.0),)
        ka = 1.0 - ss(REACH[0], REACH[1], float(d.min()))
        kb = 0.0
        for ci, wa in pairs:
            a0, z0, z1, nb, _ = CHAINS[ci]
            ZT[i] += wa * z0
            kb += wa * (1.0 if BOTTOM is None else 1.0 - ss(0.0, BOTTOM, z1 - co[i, 2]))
            s = (z0 - co[i, 2]) / (z0 - z1) * nb          # 0 at the chain's top, nb at its bottom
            s = min(max(s, 0.0), nb - 1e-6)
            for k in range(nb):
                wk = max(0.0, 1.0 - abs(s - (k + 0.5)))
                if (k == 0 and s < 0.5) or (k == nb - 1 and s > nb - 0.5):
                    wk = 1.0   # (above the first bone's middle, below the last one's: that bone alone)
                if wk > 0:
                    WC[i, gn.index(chain_names[ci][k])] += wa * wk
        KA[i] = ka * kb
    tot = WC.sum(1, keepdims=True)
    WC = np.where(tot > 1e-9, WC / np.maximum(tot, 1e-12), 0)
    t = np.clip((ZT - co[:, 2]) / ATTACH, 0, 1)
    k_ = (t * t * (3 - 2 * t)) * use * KA
    Wn = (1 - k_)[:, None] * W + k_[:, None] * WC
    Wn = seams_together(Wn / np.maximum(Wn.sum(1, keepdims=True), 1e-12))
    changed = 0
    for i in np.nonzero(np.abs(Wn - W).max(1) > 1e-5)[0].tolist():
        row = Wn[i]; keep = np.argsort(-row)[:4]; s4 = row[keep].sum()
        for c in range(len(gn)):
            mesh.vertex_groups[c].remove([i])
        for c in keep:
            if row[c] > 1e-4:
                mesh.vertex_groups[int(c)].add([i], float(row[c] / s4), 'REPLACE')
        changed += 1
    print("CAPE cloth %d points (olive %d); on the chains %d; chains %s; changed %d" % (
        cape.sum(), olive.sum(), (k_ > 0).sum(), [len(n) for n in chain_names], changed))

# 3b4. (--arm-flaps) the mantle's flaps over each arm move with that arm, so the arm cannot swing out through them while
# he runs (measured 2026-10-02 on the approved build: at the ends of the swing, 400-460 points of an upper arm went
# through the cloth, up to 19 cm deep). Over the arms the mantle is many separate flaps (5-24 cm wide), so following the
# arm stretches nothing. How much a point follows its arm depends only on where it is round the body and how high (not
# on its distance to the arm), so flaps lying on top of each other move together and cannot cross: fully within FLAP_A
# degrees of the arm's angle, not at all beyond; fully between the elbow less Z_BELOW and the shoulder joint, fading out
# above the shoulder (by Z_ABOVE) and lower down (by Z_FADE). Big pieces (the back cape, over BIG points) follow at most
# BIG_CAP of that. Only the olive cloak cloth, never the arm's own surface.
if "--arm-flaps" in sys.argv:
    import numpy as np, colorsys
    FLAP_A = tuple(float(x) for x in (arg("--flap-a") or "20,50").split(","))
    BIG, BIG_CAP = 2000, float(arg("--big-cap") or "0.3")
    Z_BELOW, Z_FADE, Z_ABOVE = 0.15, 0.25, 0.12
    me = mesh.data
    nv = len(me.vertices)
    co = np.array([v.co[:] for v in me.vertices])
    img = None
    for nd in me.materials[0].node_tree.nodes:
        if nd.type == 'TEX_IMAGE' and nd.image and 'normal' not in nd.image.name.lower() and 'metal' not in nd.image.name.lower():
            img = nd.image
    tw, th = img.size
    px = np.array(img.pixels[:], np.float32).reshape(th, tw, 4)[:, :, :3]
    uv = np.zeros(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    lv = np.zeros(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", lv)
    col = np.zeros((nv, 3)); cnt = np.zeros(nv)
    for du in (-0.002, 0, 0.002):
        for dv in (-0.002, 0, 0.002):
            x = np.clip(((uv[:, 0] + du) % 1) * tw, 0, tw - 1).astype(int); y = np.clip(((uv[:, 1] + dv) % 1) * th, 0, th - 1).astype(int)
            np.add.at(col, lv, px[y, x]); np.add.at(cnt, lv, 1)
    col /= np.maximum(cnt, 1)[:, None]
    hsv = np.array([colorsys.rgb_to_hsv(*c) for c in col])
    olive = (hsv[:, 0] * 360 >= 48) & (hsv[:, 0] * 360 < 95) & (hsv[:, 1] > 0.08)
    root = list(range(nv))

    def find(x):
        while root[x] != x:
            root[x] = root[root[x]]; x = root[x]
        return x
    for e in me.edges:
        a, b = find(e.vertices[0]), find(e.vertices[1])
        if a != b:
            root[a] = b
    piece = np.unique(np.array([find(i) for i in range(nv)]), return_inverse=True)[1].ravel()
    size = np.bincount(piece)
    share = np.bincount(piece, weights=olive.astype(float)) / size
    cloak = (share[piece] >= 0.3) & ~arm_surface() & (co[:, 2] < new.data.bones[P + "Neck"].head_local.z + 0.08)
    sp = new.data.bones[P + "Spine2"].head_local
    ang = np.degrees(np.arctan2(co[:, 0] - sp.x, co[:, 1] - sp.y))

    def ss(e0, e1, x):
        t = np.clip((x - e0) / (e1 - e0), 0, 1)
        return t * t * (3 - 2 * t)
    gn = [g.name for g in mesh.vertex_groups]
    W = np.zeros((nv, len(gn)))
    for v in me.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    Wn = W.copy()
    total = 0
    for side in ("Left", "Right"):
        ab = new.data.bones[P + side + "Arm"]
        sh, el = ab.head_local, ab.tail_local
        a_arm = np.degrees(np.arctan2(sh.x - sp.x, sh.y - sp.y))
        d = np.abs((ang - a_arm + 180) % 360 - 180)
        fa = 1 - ss(FLAP_A[0], FLAP_A[1], d)
        fz = (1 - ss(sh.z, sh.z + Z_ABOVE, co[:, 2])) * ss(el.z - Z_BELOW - Z_FADE, el.z - Z_BELOW, co[:, 2])
        f = fa * fz * cloak
        f = np.where(size[piece] > BIG, np.minimum(f, BIG_CAP), f)
        c = gn.index(P + side + "Arm")
        Wn = (1 - f)[:, None] * Wn
        Wn[:, c] += f
        total += int((f > 0.05).sum())
        print("FLAPS %s arm at %.0f deg: points following it (>5%%) %d, fully (>95%%) %d" % (side, a_arm, (f > 0.05).sum(), (f > 0.95).sum()))
    Wn = seams_together(Wn / np.maximum(Wn.sum(1, keepdims=True), 1e-12))
    changed = 0
    for i in np.nonzero(np.abs(Wn - W).max(1) > 1e-5)[0].tolist():
        row = Wn[i]; keep = np.argsort(-row)[:4]; s4 = row[keep].sum()
        for c in range(len(gn)):
            mesh.vertex_groups[c].remove([i])
        for c in keep:
            if row[c] > 1e-4:
                mesh.vertex_groups[int(c)].add([i], float(row[c] / s4), 'REPLACE')
        changed += 1
    print("FLAPS changed %d points (A %s, big cap %.2f)" % (changed, FLAP_A, BIG_CAP))

# 3c. (--save-weights FILE, pass 1) the final weights, for pass 2's --bake-weights
if arg("--save-weights"):
    import numpy as np
    sn = [g.name for g in mesh.vertex_groups]
    SW = np.zeros((len(mesh.data.vertices), len(sn)), np.float32)
    for v in mesh.data.vertices:
        for g in v.groups:
            SW[v.index, g.group] = g.weight
    np.savez(arg("--save-weights"), names=np.array(sn), W=SW)
    print("SAVED WEIGHTS to %s" % arg("--save-weights"))

# 4. the clips
hips = P + "Hips"
ratio = (new.data.bones[hips].matrix_local.translation.z - lowest([mesh])) / \
        (old.data.bones[hips].matrix_local.translation.z - lowest(old_meshes))
keep = set(names)
for src in clips:
    act = src.copy(); act.name = "new_" + src.name; act.use_fake_user = True
    for sl in act.slots:
        cb = anim_utils.action_get_channelbag_for_slot(act, sl)
        if cb is None:
            continue
        for fc in list(cb.fcurves):
            if fc.data_path.startswith('pose.bones["'):
                b = fc.data_path.split('"')[1]
                if b not in keep or is_finger(b):
                    cb.fcurves.remove(fc); continue
                if b == hips and fc.data_path.endswith(".location"):
                    for k in fc.keyframe_points:
                        k.co.y *= ratio; k.handle_left.y *= ratio; k.handle_right.y *= ratio
for o in [old] + old_meshes:
    bpy.data.objects.remove(o, do_unlink=True)
for a in list(bpy.data.actions):
    if not a.name.startswith("new_"):
        bpy.data.actions.remove(a)
for a in list(bpy.data.actions):
    a.name = a.name[4:]
new.name = new.data.name = "wanderer_rig"
mesh.name = mesh.data.name = "wanderer"
new.animation_data_create(); new.animation_data.action = None
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=out_blend)
bpy.ops.export_scene.gltf(filepath=out_glb, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                          export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                          export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("CLEAN DONE hips ratio %.3f, %d clips" % (ratio, len(bpy.data.actions)))
