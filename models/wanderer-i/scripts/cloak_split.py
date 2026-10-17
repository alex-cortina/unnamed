# The cloak as its own piece (the user's decision, 2026-10-16: CLAUDE.md, "The cloak is its own piece, made to work with
# any animation"). Meshy made the body and the cloak one mesh, in 2520 loose pieces that mix both, so the cloak is found
# by its paint: each face's colour from the texture (its corners and middle). Green cloth (green over red GREEN_GR or
# more; the rest of him is 0.67 to 0.89, measured) is cloak; then each face takes the vote of its neighbours a few times
# (SMOOTH), so no stray specks stay. The cloak's yellow ragged edges have the skirt's edges' colour (measured: green over
# red 0.86 to 0.92, blue over red 0.61 to 0.69, bright), so they are found by being joined to the cloak's cloth in the
# mesh: the cloak grows through yellow faces that share a corner with it, up to TRIM_REACH.
#   blender -b wanderer-i.blend --python cloak_split.py -- MODE PICS_DIR [OUT.blend]
#   MODE: classify (pictures: the cloak in magenta, from four sides) | split (the cloak cut out as its own object,
#   "cloak", with the same armature, skin weights and material; pictures of each alone; saved to OUT)
import bpy, numpy as np, sys, math, os
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
MODE, SCR = args[0], args[1]
OUT = args[2] if len(args) > 2 else ""
GREEN_GR = 0.92            # green over red: the cloak's cloth
TRIM_GR, TRIM_BR, TRIM_LUM = 0.82, 0.74, 0.33   # the ragged edges: green over red above, blue over red below, brightness above
TRIM_REACH = 0.06          # ... grown through from the cloth this far (m)
SMOOTH = 4                 # neighbour votes
P = "mixamorig:"
PIECE_NEAR, PIECE_MAX = 0.02, 3000   # a loose ragged-edge piece: within this many metres of the cloak, at most this many faces
SPECK_MAX, SPECK_ALONE, SPECK_NEAR = 20, 0.01, 0.02   # see "the last specks"
LOOSE_Z, LOOSE_GAP = 1.1, 0.04   # see "loose cloak pieces low on him"
UNDER_NEAR, UNDER_SHARE, UNDER_Z, UNDER_ARM = 0.025, 0.8, (1.0, 1.58), 0.4   # see "the cloak's underside"
FILL_ONLY, FILL_IN, FILL_AT = 0.2, 0.012, (0.06, -0.31, 1.33)
SKIRT_LOW = 0.48           # the skirt's lowest hem (m): ragged edge below it is the cape's
SKIRT_BOX = (-0.12, 1.05)  # a cloak piece in front of this (y, he faces -y) and below this height is the skirt's
os.makedirs(SCR, exist_ok=True)

m = bpy.data.objects["wanderer"]; me = m.data
rig = bpy.data.objects["wanderer_rig"]
rig.data.pose_position = 'REST'   # (the pictures in the rest pose)
MW = np.array(m.matrix_world)
nv = len(me.vertices); co = np.empty(nv * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3) @ MW[:3, :3].T + MW[:3, 3]
nf = len(me.polygons)
img = bpy.data.images["texture_0.001"]; W, H = img.size
px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)
nl = len(me.loops)
uv = np.empty(nl * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
lv = np.empty(nl, np.int64); me.loops.foreach_get("vertex_index", lv)
ls = np.empty(nf, np.int64); me.polygons.foreach_get("loop_start", ls)
lt = np.empty(nf, np.int64); me.polygons.foreach_get("loop_total", lt)
fc = np.empty(nf * 3); me.polygons.foreach_get("center", fc); fc = fc.reshape(-1, 3) @ MW[:3, :3].T + MW[:3, 3]

# ---- each face's colour: its corners' texels and its middle's
lf = np.repeat(np.arange(nf), lt)
def texel(q):
    return px[np.clip((q[:, 1] * H).astype(int), 0, H - 1), np.clip((q[:, 0] * W).astype(int), 0, W - 1), :3]
col = np.zeros((nf, 3)); np.add.at(col, lf, texel(uv));
mid = np.zeros((nf, 2)); np.add.at(mid, lf, uv); mid /= lt[:, None]
col = (col + texel(mid) * lt[:, None]) / (2 * lt[:, None])
r, g, b = col.T
lum = col @ np.array([0.2126, 0.7152, 0.0722])
gr = g / np.maximum(r, 1e-3); br = b / np.maximum(r, 1e-3)
green = gr >= GREEN_GR
cloak = green.copy()
print("FACES %d: green %d" % (nf, green.sum()))
if MODE == "probe":
    def show(name, sel):
        print("PROBE %-28s n=%6d g/r %s b/r %s lum %s" % (name, sel.sum(), np.round(np.percentile(gr[sel], [10, 50, 90]), 2),
            np.round(np.percentile(br[sel], [10, 50, 90]), 2), np.round(np.percentile(lum[sel], [10, 50, 90]), 2)))
    edge = (fc[:, 1] > 0.08) & (fc[:, 2] > 0.15) & (fc[:, 2] < 0.45) & ~cloak
    show("cape bottom, not cloak", edge)
    show("cape bottom, cloak", (fc[:, 1] > 0.08) & (fc[:, 2] > 0.15) & (fc[:, 2] < 0.45) & cloak)
    show("skirt back (y>0, under cape)", (fc[:, 1] > -0.05) & (fc[:, 1] < 0.08) & (fc[:, 2] > 0.5) & (fc[:, 2] < 0.9) & ~cloak)
    show("skirt front", (fc[:, 1] < -0.2) & (fc[:, 2] > 0.6) & (fc[:, 2] < 0.95) & ~cloak)
    show("shoulder cape edge, not cloak", (np.abs(fc[:, 0]) > 0.3) & (fc[:, 2] > 0.95) & (fc[:, 2] < 1.15) & ~cloak)
    sys.exit(0)

# ---- neighbour votes (faces sharing a vertex)
fv = lv  # loop -> vertex
for it in range(SMOOTH):
    vote_v = np.zeros(nv); cnt_v = np.zeros(nv)
    np.add.at(vote_v, fv, cloak[lf].astype(float)); np.add.at(cnt_v, fv, 1)
    share_v = vote_v / np.maximum(cnt_v, 1)
    share_f = np.zeros(nf); np.add.at(share_f, lf, share_v[fv]); share_f /= lt
    new = share_f > 0.5
    print("SMOOTH %d: %d faces changed" % (it + 1, int((new != cloak).sum())))
    cloak = new
# the ragged edges: grown from the cloth through yellow faces sharing a corner, while within TRIM_REACH of it
yellow = (gr > TRIM_GR) & (gr < GREEN_GR) & (br < TRIM_BR) & (lum > TRIM_LUM)
from mathutils.kdtree import KDTree
ci = np.nonzero(cloak)[0]; kt = KDTree(len(ci))
for k, i in enumerate(ci): kt.insert(Vector(fc[i]), k)
kt.balance()
grown = 0
for it in range(40):
    touch_v = np.zeros(nv, bool); touch_v[fv[cloak[lf]]] = True
    touch_f = np.zeros(nf, bool); np.logical_or.at(touch_f, lf, touch_v[fv])
    new = touch_f & yellow & ~cloak
    if new.any():
        new_i = np.nonzero(new)[0]
        near = np.array([kt.find(Vector(fc[i]))[2] < TRIM_REACH for i in new_i])
        new[new_i[~near]] = False
    if not new.any():
        break
    cloak |= new; grown += int(new.sum())
print("TRIM %d faces grown in %d steps" % (grown, it))
# whole loose pieces (the mesh is 2520 of them): a body piece that is ragged edge (mostly yellow) lying along the
# cloak (most of it within PIECE_NEAR) is the cloak's edge; a cloak piece low in front of him (SKIRT_BOX: the green
# side panels under the skirt) is the body's
ne = len(me.edges); ev = np.empty(ne * 2, np.int64); me.edges.foreach_get("vertices", ev); ev = ev.reshape(-1, 2)
par = np.arange(nv)
def find(a):
    r_ = a
    while par[r_] != r_: r_ = par[r_]
    while par[a] != r_: par[a], a = r_, par[a]
    return r_
for a_, b_ in ev:
    ra, rb = find(a_), find(b_)
    if ra != rb: par[rb] = ra
vpart = np.array([find(i) for i in range(nv)])
fpart = vpart[fv[ls]]
ci = np.nonzero(cloak)[0]; kt = KDTree(len(ci))
for k, i in enumerate(ci): kt.insert(Vector(fc[i]), k)
kt.balance()
moved_in = moved_out = 0
for pid in np.unique(fpart):
    fs = np.nonzero(fpart == pid)[0]
    share = cloak[fs].mean()
    c = fc[fs].mean(0)
    if share > 0.5 and c[1] < SKIRT_BOX[0] and c[2] < SKIRT_BOX[1]:
        cloak[fs] = False; moved_out += len(fs); continue
    if share < 0.5 and len(fs) <= PIECE_MAX and (yellow[fs] | green[fs]).mean() > 0.5:
        near = np.mean([kt.find(Vector(fc[i]))[2] < PIECE_NEAR for i in fs])
        if near > 0.6:
            cloak[fs] = True; moved_in += len(fs)
# cloak pieces that are mostly not green (ragged edge only): the cape's own edges lie along its green cloth, the
# skirt's edges along the skirt, so each goes to whichever is nearer (the median of its faces)
gc = np.nonzero(cloak & green)[0]; gt = KDTree(len(gc))
for k, i in enumerate(gc): gt.insert(Vector(fc[i]), k)
gt.balance()
sus = np.zeros(nf, bool)
for pid in np.unique(fpart):
    fs = np.nonzero(fpart == pid)[0]
    if cloak[fs].mean() > 0.5 and green[fs].mean() < 0.35:
        sus[fs] = True
bc = np.nonzero(~cloak & ~sus)[0]; btr = KDTree(len(bc))
for k, i in enumerate(bc): btr.insert(Vector(fc[i]), k)
btr.balance()
to_body = 0
for pid in np.unique(fpart[sus]):
    fs = np.nonzero(fpart == pid)[0]
    d_c = np.median([gt.find(Vector(fc[i]))[2] for i in fs]); d_b = np.median([btr.find(Vector(fc[i]))[2] for i in fs])
    if d_b < d_c and fc[fs, 2].mean() > SKIRT_LOW:   # (below the skirt's hem only the cape hangs: its edge, behind his calves)
        cloak[fs] = False; to_body += len(fs)
print("EDGE PIECES: %d faces nearer the body than the cape's cloth, given to the body" % to_body)
# the last specks: tiny body pieces (at most SPECK_MAX faces) that touch no other body piece (over SPECK_ALONE from
# it) and lie by the cloak (within SPECK_NEAR): slivers of the cloak's ragged edge (Meshy made it of many tiny pieces;
# measured, 116 of them, about 7 mm from the cloak)
from mathutils.bvhtree import BVHTree
# (pieces of the body as it is after the cut: its faces joined through shared corners; a mixed piece's leftovers count)
par2 = np.arange(nv)
def find2(a):
    r_ = a
    while par2[r_] != r_: r_ = par2[r_]
    while par2[a] != r_: par2[a], a = r_, par2[a]
    return r_
for i in np.nonzero(~cloak)[0]:
    vs = fv[ls[i]:ls[i] + lt[i]]
    r0 = find2(vs[0])
    for v in vs[1:]:
        rv = find2(v)
        if rv != r0: par2[rv] = r0
fpart2 = np.array([find2(fv[ls[i]]) for i in range(nf)])
pid_n = {}
for i in np.nonzero(~cloak)[0]: pid_n[fpart2[i]] = pid_n.get(fpart2[i], 0) + 1
tiny = np.array([(not cloak[i]) and pid_n[fpart2[i]] <= SPECK_MAX for i in range(nf)])
def tris_of(faces):
    return [tuple(fv[ls[i]:ls[i] + 3]) for i in faces]
verts_v = [Vector(v) for v in co]
bb = BVHTree.FromPolygons(verts_v, tris_of(np.nonzero(~cloak & ~tiny)[0]))
cb_ = BVHTree.FromPolygons(verts_v, tris_of(np.nonzero(cloak)[0]))
specks = 0
for pid in np.unique(fpart2[tiny]):
    fs = np.nonzero((fpart2 == pid) & ~cloak)[0]
    c = Vector(fc[fs].mean(0))
    if bb.find_nearest(c)[3] > SPECK_ALONE and cb_.find_nearest(c)[3] < SPECK_NEAR:
        cloak[fs] = True; specks += len(fs)
print("SPECKS: %d faces of the cloak's edge moved from the body" % specks)
# loose cloak pieces low on him (middle below LOOSE_Z) and LOOSE_GAP or more from the cape's two big layers (its
# outside and its inside): green patches in front of and beside his thighs, mostly behind the skirt; not the cape (the
# user, 2026-10-16: "Everything you marked red there is not a part of the cape"), so the body's, and they stay put
par3 = np.arange(nv)
def find3(a):
    r_ = a
    while par3[r_] != r_: r_ = par3[r_]
    while par3[a] != r_: par3[a], a = r_, par3[a]
    return r_
for i in np.nonzero(cloak)[0]:
    vs = fv[ls[i]:ls[i] + lt[i]]; r0 = find3(vs[0])
    for v in vs[1:]:
        rv = find3(v)
        if rv != r0: par3[rv] = r0
cpart = np.array([find3(fv[ls[i]]) for i in range(nf)])
cu, ccnt = np.unique(cpart[cloak], return_counts=True)
big2 = cu[np.argsort(-ccnt)[:2]]
mb = BVHTree.FromPolygons(verts_v, tris_of(np.nonzero(cloak & np.isin(cpart, big2))[0]))
loose = 0
for pid in cu:
    if pid in big2: continue
    fs = np.nonzero(cloak & (cpart == pid))[0]
    if fc[fs, 2].mean() >= LOOSE_Z: continue
    vs = np.unique(np.concatenate([fv[ls[i]:ls[i] + lt[i]] for i in fs]))
    if min(mb.find_nearest(Vector(co[v]))[3] for v in vs[:: max(1, len(vs) // 200)]) >= LOOSE_GAP:
        cloak[fs] = False; loose += len(fs)
print("LOOSE: %d faces of green patches by his thighs given to the body" % loose)

# the cloak's underside: body pieces lying against the cloak (UNDER_SHARE of their faces within UNDER_NEAR of it), between
# UNDER_Z heights, not tied to the arms (under UNDER_ARM of their weight): the V under the shoulder cape's back flap and
# the strips on his shoulders, painted grey, not green (the user, 2026-10-16: the V "is a part of the cloak"; measured:
# no body under them). Each such piece with nothing under it (FILL_ONLY or less of its points) leaves a hole in him, so
# a copy of it goes FILL_IN deeper into him as his back, in the vest's colour (FILL_AT: a point on the vest's front).
cb2 = BVHTree.FromPolygons(verts_v, tris_of(np.nonzero(cloak)[0]))
gnb = {g.index: g.name for g in m.vertex_groups}
armw = np.zeros(nv)
for v in me.vertices:
    for g in v.groups:
        if any(gnb[g.group].endswith(a) for a in ("LeftArm", "RightArm", "LeftShoulder", "RightShoulder", "ForeArm")):
            armw[v.index] += g.weight
par4 = np.arange(nv)
def find4(a):
    r_ = a
    while par4[r_] != r_: r_ = par4[r_]
    while par4[a] != r_: par4[a], a = r_, par4[a]
    return r_
for i in np.nonzero(~cloak)[0]:
    vs = fv[ls[i]:ls[i] + lt[i]]; r0 = find4(vs[0])
    for v in vs[1:]:
        rv = find4(v)
        if rv != r0: par4[rv] = r0
bpart = np.array([find4(fv[ls[i]]) for i in range(nf)])
under_moved = 0; fill_faces = np.zeros(nf, bool)
others_bvh = None
for pid in np.unique(bpart[~cloak]):
    fs = np.nonzero(~cloak & (bpart == pid))[0]
    if len(fs) < 15: continue
    zc = fc[fs, 2].mean()
    if not (UNDER_Z[0] < zc < UNDER_Z[1]): continue
    if np.mean([cb2.find_nearest(Vector(fc[i]))[3] < UNDER_NEAR for i in fs]) < UNDER_SHARE: continue
    vs = np.unique(np.concatenate([fv[ls[i]:ls[i] + lt[i]] for i in fs]))
    if armw[vs].mean() >= UNDER_ARM: continue
    cloak[fs] = True; under_moved += len(fs)
    fill_faces[fs] = True
print("UNDERSIDE: %d faces of the cloak's underside moved from the body" % under_moved)
# (only those with nothing under them need a back: test toward his middle line, hips to neck)
hips_c = np.array(rig.matrix_world)[:3, :3] @ np.array(rig.data.bones[P + "Hips"].head_local) + np.array(rig.matrix_world)[:3, 3]
neck_c = np.array(rig.matrix_world)[:3, :3] @ np.array(rig.data.bones[P + "Neck"].head_local) + np.array(rig.matrix_world)[:3, 3]
ob = BVHTree.FromPolygons(verts_v, tris_of(np.nonzero(~cloak)[0]))
for pid in np.unique(bpart[fill_faces]):
    fs = np.nonzero(fill_faces & (bpart == pid))[0]
    smp = fs[:: max(1, len(fs) // 80)]; hit = 0
    for i in smp:
        ab = neck_c - hips_c; t_ = np.clip((fc[i] - hips_c) @ ab / (ab @ ab), 0, 1); q = hips_c + t_ * ab
        d = q - fc[i]; d /= max(np.linalg.norm(d), 1e-9)
        if ob.ray_cast(Vector(fc[i] + d * 0.002), Vector(d), 0.06)[0] is not None: hit += 1
    if hit / len(smp) > FILL_ONLY: fill_faces[fs] = False
print("FILL: %d faces will get a back under them" % fill_faces.sum())
if MODE == "suspects":
    # cloak pieces that are mostly not green, in red; the rest of the cloak magenta; the body as painted
    sus = np.zeros(nf, bool)
    for pid in np.unique(fpart):
        fs = np.nonzero(fpart == pid)[0]
        if cloak[fs].mean() > 0.5 and green[fs].mean() < 0.35:
            sus[fs] = True
    attr = me.color_attributes.new("cloak_suspects", 'BYTE_COLOR', 'CORNER')
    tex_c = np.c_[texel(uv), np.ones(nl)]
    shown = np.where(sus[lf][:, None], [1.0, 0.1, 0.05, 1.0], np.where(cloak[lf][:, None], 0.35 * tex_c + 0.65 * np.array([1.0, 0.1, 0.9, 1.0]), tex_c))
    attr.data.foreach_set("color", shown.ravel().astype(np.float32))
    me.color_attributes.active_color = attr
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sc.display.render_aa = '8'; sh.light = 'STUDIO'; sh.color_type = 'VERTEX'
    sc.render.resolution_x = 900; sc.render.resolution_y = 1400
    sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.8, 0.8, 0.8)
    cam = bpy.data.objects.new("split_cam", bpy.data.cameras.new("split_cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.1
    center = Vector((0, -0.12, 0.95))
    for name, yaw in (("front", 0), ("back", 180), ("left", 90), ("right", 270), ("front_left", 45), ("front_right", 315)):
        y = math.radians(yaw); p_ = math.radians(10)
        d = Vector((math.sin(y) * math.cos(p_), -math.cos(y) * math.cos(p_), math.sin(p_)))
        cam.location = center + d * 5
        cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = "%s/suspects_%s.png" % (SCR, name); bpy.ops.render.render(write_still=True)
    sys.exit(0)
if MODE == "pieces":
    for pid in np.unique(fpart):
        fs = np.nonzero(fpart == pid)[0]
        if cloak[fs].mean() > 0.5 and len(fs) >= 20:
            lo_, hi_ = fc[fs].min(0), fc[fs].max(0)
            if fc[fs, 2].mean() < 1.1:
                print("PIECE %6d faces  centre %s  bbox %s %s  green %.2f" % (len(fs), np.round(fc[fs].mean(0), 2), np.round(lo_, 2), np.round(hi_, 2), green[fs].mean()))
    sys.exit(0)
print("PIECES: %d faces of ragged edge moved to the cloak, %d faces of skirt panel moved to the body" % (moved_in, moved_out))
print("CLOAK %d faces of %d (%.0f%%)" % (cloak.sum(), nf, 100 * cloak.mean()))
np.save(os.path.join(SCR, "cloak_faces.npy"), cloak)

if MODE == "classify":
    # the cloak tinted magenta in a colour attribute, shown over the texture
    attr = me.color_attributes.new("cloak_split", 'BYTE_COLOR', 'CORNER')
    c = np.where(cloak[lf][:, None], [1.0, 0.1, 0.9, 1.0], [0.0, 0.0, 0.0, 0.0])
    tex_c = texel(uv)
    shown = np.where(cloak[lf][:, None], 0.35 * np.c_[tex_c, np.ones(nl)] + 0.65 * c, np.c_[tex_c, np.ones(nl)])
    attr.data.foreach_set("color", shown.ravel().astype(np.float32))
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sc.display.render_aa = '8'; sh.light = 'STUDIO'; sh.color_type = 'VERTEX'
    me.color_attributes.active_color = attr
    sc.render.resolution_x = 900; sc.render.resolution_y = 1400
    sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.8, 0.8, 0.8)
    cam = bpy.data.objects.new("split_cam", bpy.data.cameras.new("split_cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.1
    center = Vector((0, -0.12, 0.95))
    for name, yaw in (("front", 0), ("back", 180), ("left", 90), ("right", 270)):
        y = math.radians(yaw); p = math.radians(10)
        d = Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p)))
        cam.location = center + d * 5
        cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = "%s/classify_%s.png" % (SCR, name); bpy.ops.render.render(write_still=True)

if MODE == "split":
    import bmesh
    bpy.ops.object.mode_set(mode='OBJECT') if bpy.context.object and bpy.context.object.mode != 'OBJECT' else None
    for o in bpy.context.selected_objects: o.select_set(False)
    m.select_set(True); bpy.context.view_layer.objects.active = m
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
    # his back under the cloak's underside (FILL): a copy of those faces, FILL_IN deeper (toward his middle line), all
    # its corners on one texel of the vest (FILL_AT), its points keeping the body's weights; the copy stays the body's
    vest_f = int(np.argmin(np.linalg.norm(fc - np.array(FILL_AT), axis=1)))
    vest_uv = uv[ls[vest_f]:ls[vest_f] + lt[vest_f]].mean(0)
    src = [bm.faces[i] for i in np.nonzero(fill_faces)[0]]
    nfill = 0
    if src:
        dup = bmesh.ops.duplicate(bm, geom=src)
        new_f = [g for g in dup["geom"] if isinstance(g, bmesh.types.BMFace)]
        new_v = [g for g in dup["geom"] if isinstance(g, bmesh.types.BMVert)]
        IWm = np.linalg.inv(MW)
        for v in new_v:
            w = MW[:3, :3] @ np.array(v.co) + MW[:3, 3]
            ab = neck_c - hips_c; t_ = np.clip((w - hips_c) @ ab / (ab @ ab), 0, 1); q = hips_c + t_ * ab
            d = q - w; d /= max(np.linalg.norm(d), 1e-9)
            v.co = Vector((IWm[:3, :3] @ (w + d * FILL_IN) + IWm[:3, 3]).tolist())
        uvl = bm.loops.layers.uv[0]
        for f in new_f:
            for lp in f.loops: lp[uvl].uv = (float(vest_uv[0]), float(vest_uv[1]))
        nfill = len(new_f)
    bm.faces.ensure_lookup_table()
    print("FILL: %d faces of back added under the cloak (vest colour from %s)" % (nfill, np.round(fc[vest_f], 2)))
    for f in bm.faces: f.select_set(bool(cloak[f.index]) if f.index < nf else False)
    bm.to_mesh(me); bm.free()
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.separate(type='SELECTED'); bpy.ops.object.mode_set(mode='OBJECT')
    cl = [o for o in bpy.context.selected_objects if o is not m][0]
    cl.name = "cloak"; cl.data.name = "cloak"
    for o in (m, cl):   # (drop the unused points each keeps)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='DESELECT'); bpy.ops.mesh.select_loose()
        bpy.ops.mesh.delete(type='VERT'); bpy.ops.object.mode_set(mode='OBJECT')
    print("SPLIT body %d verts %d faces; cloak %d verts %d faces" % (len(m.data.vertices), len(m.data.polygons),
        len(cl.data.vertices), len(cl.data.polygons)))
    if OUT:
        rig.data.pose_position = 'POSE'
        bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
        print("SAVED", OUT)
        rig.data.pose_position = 'REST'
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sc.display.render_aa = '8'; sh.light = 'STUDIO'; sh.color_type = 'TEXTURE'
    sh.show_backface_culling = False
    sc.render.resolution_x = 900; sc.render.resolution_y = 1400
    sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.8, 0.8, 0.8)
    cam = bpy.data.objects.new("split_cam", bpy.data.cameras.new("split_cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.1
    center = Vector((0, -0.12, 0.95))
    for who, hide in (("body", cl), ("cloak", m)):
        hide.hide_render = True
        for name, yaw in (("front", 0), ("back", 180), ("left", 90), ("right", 270)):
            y = math.radians(yaw); p = math.radians(10)
            d = Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p)))
            cam.location = center + d * 5
            cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
            sc.render.filepath = "%s/split_%s_%s.png" % (SCR, who, name); bpy.ops.render.render(write_still=True)
        hide.hide_render = False
