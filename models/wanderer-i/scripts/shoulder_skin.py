# His shoulders, made (the user's pick, 2026-10-16: "B", real shoulder skin; a ball at the joint read as a mannequin's
# knob and showed at rest). Meshy never made his shoulders: the cloak covered them, and the old cloak, welded to the
# body, bridged the gap; cut free (cloak_split.py) and hung from his chest (cloak_rig.py), the arm's open end and the
# gap show when he raises an arm. Each side gets a tube of skin from his chest to his upper arm: it starts inside the
# chest (a ring round the shoulder's socket: TORSO_IN in from the joint toward his middle, facing out) and ends inside
# the arm's own tube (a ring ARM_AT down the arm, ARM_SHARE of the arm's measured radius there), so neither end shows a
# seam; between them it bulges out a little (BULGE), as a shoulder does. Its points follow the collarbone near the chest
# and the upper arm near the arm (smoothly between), so it stretches as the arm moves. Painted the arm wraps' colour
# (one texel of the wrap); it joins the body mesh.
#   blender -b cloak-rigged.blend --python shoulder_skin.py -- PICS_DIR [OUT.blend|-] [pictures]
import bpy, bmesh, numpy as np, sys, math, os
from mathutils import Vector, Quaternion
args = sys.argv[sys.argv.index("--") + 1:]
SCR = args[0]; OUT = args[1] if len(args) > 1 and args[1] != "-" else ""
PICS = "pictures" in args
P = "mixamorig:"
ARM_AT = 0.12        # m down the arm from the joint: the arm's tube is whole there (measured: it starts 0 to 6 cm down)
ARM_SHARE = 0.9      # of the arm's radius there: the skin's end stays inside the arm
TORSO_IN = 0.07      # m from the joint toward his middle: the skin's start, inside his chest (0.045 left its rim
                     # showing: his chest has no skin there either)
TORSO_R = (0.05, 0.055)  # m: that ring's half height, half depth ...
TORSO_DOWN = 0.03        # ... its middle this far below the joint (the joint sits near the top of the shoulder: a ring
                         # round it rose above the shoulder and showed as spikes with the arm out)
CAP_IN = 0.03        # m: the chest end is closed by a rounded cap, its middle this much further in
BULGE = 0.01         # m the skin bulges out midway
RINGS, SEGS = 10, 24
# Along the skin (0 at the chest, 1 at the arm) it goes over from the collarbone to a half-turn bone ("LeftShoulderPad":
# on the arm's joint, turned half as far as the upper arm: the game sets it each frame: WandererRig.pads, PAD_FOLLOW) and on
# to the upper arm: FOLLOW (where each blend runs). Straight from the collarbone to the arm, the skin's top folded into
# a horn with the arms overhead (it took the whole bend at once).
FOLLOW = ((0.0, 0.45), (0.55, 1.0))
WRAP_AT = 0.45
os.makedirs(SCR, exist_ok=True)

rig = bpy.data.objects["wanderer_rig"]; body = bpy.data.objects["wanderer"]; cl = bpy.data.objects["cloak"]
if rig.animation_data: rig.animation_data.action = None
for pb in rig.pose.bones:
    pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0); pb.scale = (1, 1, 1)
rig.data.pose_position = 'REST'; bpy.context.view_layer.update()
RW = np.array(rig.matrix_world); BW = np.array(body.matrix_world); IB = np.linalg.inv(BW)
me = body.data
co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3) @ BW[:3, :3].T + BW[:3, 3]
gidx = {g.name: g.index for g in body.vertex_groups}
def weight_of(name):
    w = np.zeros(len(co)); gi = gidx.get(P + name)
    for v in me.vertices:
        for g in v.groups:
            if g.group == gi: w[v.index] = g.weight
    return w
img = bpy.data.images["texture_0.001"]; W, H = img.size
uvl_all = np.empty(len(me.loops) * 2); me.uv_layers[0].data.foreach_get("uv", uvl_all); uvl_all = uvl_all.reshape(-1, 2)
lv = np.empty(len(me.loops), np.int64); me.loops.foreach_get("vertex_index", lv)
spine_x = RW[:3, :3] @ np.array(rig.data.bones[P + "Spine2"].head_local) + RW[:3, 3]

def ring(center, normal, e1, r1, r2):
    """SEGS points round `center` in the plane of `normal`, starting along e1 (r1 that way, r2 across)."""
    n = normal / np.linalg.norm(normal); a = e1 - n * (e1 @ n); a /= np.linalg.norm(a); b = np.cross(n, a)
    th = np.linspace(0, 2 * math.pi, SEGS, endpoint=False)
    return center + np.outer(np.cos(th), a) * r1 + np.outer(np.sin(th), b) * r2

# the half-turn bones: a copy of each upper arm, parented to its collarbone, not deforming the arm's own skin
bpy.context.view_layer.objects.active = rig
for o in bpy.context.selected_objects: o.select_set(False)
rig.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
for side in ("Left", "Right"):
    src = rig.data.edit_bones[P + side + "Arm"]
    old = rig.data.edit_bones.get(P + side + "ShoulderPad")
    if old: rig.data.edit_bones.remove(old)
    hb = rig.data.edit_bones.new(P + side + "ShoulderPad")
    hb.head, hb.tail, hb.roll = src.head.copy(), src.tail.copy(), src.roll
    hb.parent = rig.data.edit_bones[P + side + "Shoulder"]; hb.use_connect = False; hb.use_deform = True
bpy.ops.object.mode_set(mode='OBJECT')
for side in ("Left", "Right"):
    if P + side + "ShoulderPad" not in gidx:
        body.vertex_groups.new(name=P + side + "ShoulderPad")
gidx = {g.name: g.index for g in body.vertex_groups}

# the arm's open end: Meshy cut the arm's tube on a slant and its rim flares out (hidden under the cloak at rest; with the
# arm raised it stood up as spikes). Its points within RIM_T of the joint (along the arm) that stand further out than
# RIM_MAX of the arm's radius are pulled in to that, toward the arm's line.
RIM_T, RIM_MAX = 0.10, 1.15
pulled = 0
for side in ("Left", "Right"):
    b = rig.data.bones[P + side + "Arm"]
    head = RW[:3, :3] @ np.array(b.head_local) + RW[:3, 3]; tail = RW[:3, :3] @ np.array(b.tail_local) + RW[:3, 3]
    axis = (tail - head) / np.linalg.norm(tail - head)
    w_arm = weight_of(side + "Arm")
    t = (co - head) @ axis; foot = head + np.outer(t, axis); off = co - foot; radial = np.linalg.norm(off, axis=1)
    sel = (w_arm > 0.3) & (np.abs(t - ARM_AT) < 0.02) & (radial < 0.15)
    r_arm = float(np.median(radial[sel]))
    rim = (w_arm > 0.3) & (t < RIM_T) & (radial > r_arm * RIM_MAX) & (radial < 0.2)
    for i in np.nonzero(rim)[0]:
        newp = foot[i] + off[i] / radial[i] * r_arm * RIM_MAX
        me.vertices[i].co = Vector((IB[:3, :3] @ newp + IB[:3, 3]).tolist())
    pulled += int(rim.sum())
    print("%s arm rim: %d points pulled in (arm radius %.3f m)" % (side, rim.sum(), r_arm))
me.update()
co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3) @ BW[:3, :3].T + BW[:3, 3]

bm = bmesh.new(); bm.from_mesh(me)
uvlay = bm.loops.layers.uv[0]; dl = bm.verts.layers.deform.verify()
made = []
for side, sgn in (("Left", 1), ("Right", -1)):
    b = rig.data.bones[P + side + "Arm"]
    head = RW[:3, :3] @ np.array(b.head_local) + RW[:3, 3]; tail = RW[:3, :3] @ np.array(b.tail_local) + RW[:3, 3]
    axis = (tail - head) / np.linalg.norm(tail - head)
    w_arm = weight_of(side + "Arm")
    t = (co - head) @ axis; radial = np.linalg.norm((co - head) - np.outer(t, axis), axis=1)
    sel = (w_arm > 0.3) & (np.abs(t - ARM_AT) < 0.02) & (radial < 0.15)
    # (the ring's middle: the arm's own middle there, not the bone's line: raise_shoulders.py lifted the joint 11 cm,
    # and near the shoulder the bone runs above the arm; aimed at the bone, the skin's end missed the arm and stood out)
    arm_mid = co[sel].mean(0); arm_mid = arm_mid - axis * ((arm_mid - head) @ axis - ARM_AT)
    r_arm = float(np.median(np.linalg.norm((co[sel] - arm_mid) - np.outer((co[sel] - arm_mid) @ axis, axis), axis=1)))
    inward = np.array([spine_x[0] - head[0], 0.0, 0.0]); inward /= np.linalg.norm(inward)
    up = np.array([0.0, 0.0, 1.0])
    # (both rings start on the same side: "up" laid into each plane, so the tube does not twist)
    r0 = ring(head + inward * TORSO_IN - up * TORSO_DOWN, -inward, up, TORSO_R[0], TORSO_R[1])
    r1 = ring(arm_mid, axis, up, r_arm * ARM_SHARE, r_arm * ARM_SHARE)
    c0 = r0.mean(0); c1 = r1.mean(0)
    # the arm end's ties: each of its points takes the weights of the arm's surface nearest it (near the shoulder that
    # surface is not wholly on the upper arm; on the upper arm alone, the skin's end drifted out of the arm as it rose)
    from mathutils.kdtree import KDTree
    armpts = np.nonzero(w_arm > 0.05)[0]
    kt = KDTree(len(armpts))
    for k_, i_ in enumerate(armpts): kt.insert(Vector(co[i_]), k_)
    kt.balance()
    end_w = []
    for p in r1:
        near = kt.find_n(Vector(p), 6); wsum = {}
        for (_, k_, d_) in near:
            for g in me.vertices[int(armpts[k_])].groups:
                wsum[g.group] = wsum.get(g.group, 0.0) + g.weight / (d_ + 1e-4)
        tot_ = sum(wsum.values()); end_w.append({g: w / tot_ for g, w in wsum.items() if w / tot_ > 1e-3})
    verts = []
    for k in range(RINGS + 1):
        s = k / RINGS
        pts = r0 * (1 - s) + r1 * s
        c = c0 * (1 - s) + c1 * s
        out = pts - c; out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)
        pts = pts + out * BULGE * math.sin(math.pi * s)
        row = []
        def ss(a_, b_, x):
            t_ = float(np.clip((x - a_) / (b_ - a_), 0, 1)); return t_ * t_ * (3 - 2 * t_)
        w_half = ss(*FOLLOW[0], s) * (1 - ss(*FOLLOW[1], s)); w_end = ss(*FOLLOW[1], s); w_col = 1 - w_half - w_end
        for j, p in enumerate(pts):
            v = bm.verts.new(Vector((IB[:3, :3] @ p + IB[:3, 3]).tolist()))
            ws = {gidx[P + side + "Shoulder"]: w_col, gidx[P + side + "ShoulderPad"]: w_half}
            for g, w in end_w[j].items(): ws[g] = ws.get(g, 0.0) + w * w_end
            for g, w in ws.items():
                if w > 1e-4: v[dl][g] = w
            row.append(v)
        verts.append(row)
    # the chest end closed: a cap (a ring of points halfway in, then its middle), all on the collarbone
    def on_collar(p_):
        v = bm.verts.new(Vector((IB[:3, :3] @ p_ + IB[:3, 3]).tolist())); v[dl][gidx[P + side + "Shoulder"]] = 1.0; return v
    mid_ring = [on_collar(c0 + (np.array(r0[j]) - c0) * 0.7 + inward * CAP_IN * 0.6) for j in range(SEGS)]
    tip = on_collar(c0 + inward * CAP_IN)
    cap_faces = []
    for j in range(SEGS):
        cap_faces.append(bm.faces.new((verts[0][j], verts[0][(j + 1) % SEGS], mid_ring[(j + 1) % SEGS], mid_ring[j])))
        cap_faces.append(bm.faces.new((mid_ring[j], mid_ring[(j + 1) % SEGS], tip)))
    verts.insert(0, mid_ring + [tip])
    # the wrap's colour
    at = head + axis * (np.linalg.norm(tail - head) * WRAP_AT) + np.array([sgn * r_arm, 0.0, 0.0])
    vi = int(np.argmin(np.linalg.norm(co - at, axis=1))); wrap_uv = uvl_all[int(np.nonzero(lv == vi)[0][0])]
    for f in cap_faces:
        for lp in f.loops: lp[uvlay].uv = (float(wrap_uv[0]), float(wrap_uv[1]))
    nf = 0
    for k in range(1, RINGS + 1):
        for j in range(SEGS):
            a_, b_ = verts[k][j], verts[k][(j + 1) % SEGS]; c_, d_ = verts[k + 1][(j + 1) % SEGS], verts[k + 1][j]
            f = bm.faces.new((a_, d_, c_, b_))
            for lp in f.loops: lp[uvlay].uv = (float(wrap_uv[0]), float(wrap_uv[1]))
            nf += 1
    made.append((side, verts))
    print("%s shoulder: chest ring at %s, arm ring at %s (arm radius %.3f m; %.3f m off the bone's line), %d faces" % (
        side, np.round(c0, 3), np.round(c1, 3), r_arm, np.linalg.norm(arm_mid - (head + axis * ARM_AT)), nf))
bm.normal_update()
# outward normals: each new face's normal should point away from its tube's middle line
bm.faces.ensure_lookup_table()
for side, verts in made:
    allv = {v for row in verts for v in row}
    c0 = np.array(verts[0][-1].co) - (np.mean([np.array(v.co) for v in verts[-1]], 0) - np.array(verts[0][-1].co)) * 0.3
    c1 = np.mean([np.array(v.co) for v in verts[-1]], 0)
    for f in {f for v in allv for f in v.link_faces}:
        fc_ = np.array(f.calc_center_median()); ax = c1 - c0; t_ = np.clip((fc_ - c0) @ ax / (ax @ ax), 0, 1)
        if np.array(f.normal) @ (fc_ - (c0 + t_ * ax)) < 0: f.normal_flip()
bm.to_mesh(me); bm.free(); me.update()
print("BODY now %d points, %d faces" % (len(me.vertices), len(me.polygons)))
nnew = 2 * ((RINGS + 2) * SEGS + 1)

# ---- at rest: does any of it show from outside?
from mathutils.bvhtree import BVHTree
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
def world_tris(o):
    e = o.evaluated_get(dg); m_ = e.to_mesh(); M = np.array(o.matrix_world)
    vv = np.array([v.co[:] for v in m_.vertices]) @ M[:3, :3].T + M[:3, 3]
    m_.calc_loop_triangles(); tt = [tuple(lt.vertices) for lt in m_.loop_triangles]
    e.to_mesh_clear(); return vv, tt
bv, bt = world_tris(body); cv, ct = world_tris(cl)
bvh = BVHTree.FromPolygons([Vector(v) for v in np.vstack([bv, cv])], bt + [tuple(i + len(bv) for i in t_) for t_ in ct])
dirs = [Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p))) for p in (math.radians(-30), math.radians(10), math.radians(38), math.radians(70)) for y in [k * math.pi / 8 for k in range(16)]]
above = below = 0
for p in bv[-nnew:]:
    if any(bvh.ray_cast(Vector(p) + d * 0.003, d)[0] is None for d in dirs if d.z >= 0): above += 1
    elif any(bvh.ray_cast(Vector(p) + d * 0.003, d)[0] is None for d in dirs if d.z < 0): below += 1
print("REST: of the new skin's %d points, %d show from the side or above, %d only from below" % (nnew, above, below))
if OUT:
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True); print("SAVED", OUT)

if PICS:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sc.display.render_aa = '8'; sh.light = 'STUDIO'; sh.color_type = 'TEXTURE'
    sc.render.resolution_x = 700; sc.render.resolution_y = 700
    sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.8, 0.8, 0.8)
    cam = bpy.data.objects.new("s_cam", bpy.data.cameras.new("s_cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 1.1
    rig.data.pose_position = 'POSE'
    def arms(side_deg, fwd_deg):
        for side, sgn in (("Left", 1), ("Right", -1)):
            pb = rig.pose.bones[P + side + "Arm"]
            m = rig.matrix_world.to_3x3() @ pb.bone.matrix_local.to_3x3()
            q = Quaternion(Vector((0, 1, 0)), math.radians(-sgn * side_deg)) @ Quaternion(Vector((1, 0, 0)), math.radians(-fwd_deg))
            pb.rotation_quaternion = (m.inverted() @ q.to_matrix() @ m).to_quaternion()
            hp = rig.pose.bones[P + side + "ShoulderPad"]; hp.rotation_mode = 'QUATERNION'   # (as the game does: half the turn)
            hp.rotation_quaternion = Quaternion().slerp(pb.rotation_quaternion, 0.5)
    center = Vector((0, -0.15, 1.4))
    for pose, (sd, fd) in (("rest", (0, 0)), ("out", (60, 0)), ("forward", (0, 70)), ("overhead", (110, 0))).__iter__():
        arms(sd, fd); bpy.context.view_layer.update()
        for name, yaw, pitch in (("front", 0, 10), ("side", 90, 10), ("game", 225, 38)):
            y = math.radians(yaw); p_ = math.radians(pitch)
            d = Vector((math.sin(y) * math.cos(p_), -math.cos(y) * math.cos(p_), math.sin(p_)))
            cam.location = center + d * 4; cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
            sc.render.filepath = "%s/skin_%s_%s.png" % (SCR, pose, name); bpy.ops.render.render(write_still=True)
