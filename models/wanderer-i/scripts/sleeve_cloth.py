# The cloak round his upper arms as cloth (the user, 2026-10-16: "All the cloth around his arms should just not be
# stretching. It should move around like cloth ... move his arms around in every direction and it should all look
# smooth"). Measured in the arm's own frame: the cloak there is a loose tube round each upper arm; its outer half hugs
# the arm (within 8 cm), its inner half (between the arm and his chest) hangs as two deep flaps, front and back, up to
# 21 cm from the arm. So, each side, a ring of bone chains ("CapeN_K") round the arm from a ring at T_RING along it:
# the outer chains (back, outer, front) are children of the upper arm bone and ride it; the inner ones (the flaps under
# the arm) are children of the chest (Spine2) and hang from his armpit. In the game every chain is one net with the
# back cape (ClothCape): its ties keep every piece of cloth its own length, so a raised arm pulls the cloth round, never
# a stretched sheet; the arm's capsule pushes the net up and over it. The cloth over the shoulder joint (the cap, above
# the ring) goes from the collar (his chest) through the half-turn pad to the arm over the seam band SEAM_IN..SEAM_OUT:
# the one place the cloth stretches, like a shirt's shoulder seam, under the hood's edge.
#   blender -b wanderer-i-cloak-follow.blend --python sleeve_cloth.py -- build PICS_DIR OUT.blend
#   blender -b OUT.blend --python sleeve_cloth.py -- check PICS_DIR
import bpy, numpy as np, sys, math, os, re
from mathutils import Vector, Matrix, Quaternion
args = sys.argv[sys.argv.index("--") + 1:]
MODE, PICS = args[0], args[1]
OUT = args[2] if len(args) > 2 else ""
os.makedirs(PICS, exist_ok=True)
P = "mixamorig:"
T_RING = 0.25                 # along the upper arm (0 the joint, 1 the elbow): the chains' top ring
PHIS = [160, 105, 60, -45, -105, -160]   # round the arm: 0 inward (toward his chest), +front, -back, 180 outer
ON_ARM = {160, 105, -105, -160}          # these ride the arm; the rest hang from his chest (the flaps under the arm)
BONES = 4
WEDGE = 32.0                  # degrees each side of a chain's angle, for its joints ...
WEDGE_IN = 22.0               # ... the inner chains' (under the arm: narrower, and no further than R_IN from the arm,
R_IN = 0.20                   # or they land in the back cape itself)
SEAM_IN, SEAM_OUT = 0.13, 0.20   # m out from his middle: the collar inside, the arm outside; between, the seam
PHI_IN, PHI_OUT = 60.0, 120.0    # |phi| of the cap's cloth: inward of PHI_IN the chest's, outward of PHI_OUT the arm's
CAP_FADE = 0.08               # along the arm, below the ring, over which the cap's weights give way to the chains'
FIRST = 8                     # the new chains' first number (the back cape and its sides are 0-7)
SMOOTH_R, SMOOTH_N = 0.015, 2 # m, passes: the weights blurred over neighbours in space

rig = bpy.data.objects["wanderer_rig"]; cl = bpy.data.objects["cloak"]; body = bpy.data.objects["wanderer"]; me = cl.data
RW = np.array(rig.matrix_world); IW = np.linalg.inv(RW)


def wco(ob):
    n = len(ob.data.vertices); c = np.empty(n * 3); ob.data.vertices.foreach_get("co", c); M = np.array(ob.matrix_world)
    return c.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]


def head(n):
    return RW[:3, :3] @ np.array(rig.data.bones[P + n].head_local) + RW[:3, 3]


def smooth(t):
    t = np.clip(t, 0.0, 1.0); return t * t * (3 - 2 * t)


sp = head("Spine2"); mid_x = sp[0]
co = wco(cl); nv = len(co)
gn = [g.name for g in cl.vertex_groups]
W = np.zeros((nv, len(gn)))
for v in me.vertices:
    for g in v.groups: W[v.index, g.group] = g.weight


def chain_no(n):
    m = re.match(re.escape(P) + r"Cape(\d+)_(\d+)$", n); return int(m.group(1)) if m else -1


old_shoulder = [i for i, n in enumerate(gn) if chain_no(n) >= FIRST]
body_co = wco(body); bgn = [g.name for g in body.vertex_groups]


def arm_frame(side):
    """The upper arm's axis, its skin radius, and the frame round it: (joint, axis, length, radius, dn, fw)."""
    j = head(side + "Arm"); e = head(side + "ForeArm"); ax = (e - j) / np.linalg.norm(e - j); L = np.linalg.norm(e - j)
    gi = bgn.index(P + side + "Arm"); w = np.zeros(len(body_co))
    for v in body.data.vertices:
        for g in v.groups:
            if g.group == gi: w[v.index] = g.weight
    pts = body_co[w > 0.5]; t = (pts - j) @ ax; pts = pts[(t > 0.05 * L) & (t < 0.95 * L)]
    r = np.median(np.linalg.norm(pts - (j + np.outer((pts - j) @ ax, ax)), axis=1))
    dn = np.array([0.0, 0.0, -1.0]); dn = dn - ax * (dn @ ax); dn /= np.linalg.norm(dn)   # (inward: straight "down" off the arm)
    fw = np.cross(dn, ax)
    if fw[1] > 0: fw = -fw   # (he faces -y: fw is his front)
    return j, ax, L, r, dn, fw


SIDES = {}
for side, sgn in (("Left", 1), ("Right", -1)):
    j, ax, L, r, dn, fw = arm_frame(side)
    rel = co - j; t = rel @ ax / L; d_dn = rel @ dn; d_fw = rel @ fw
    phi = np.degrees(np.arctan2(d_fw, d_dn)); rr = np.hypot(d_dn, d_fw)
    SIDES[side] = dict(sgn=sgn, j=j, ax=ax, L=L, r=r, t=t, phi=phi, rr=rr)
    print("%s: arm joint %s, length %.3f, skin %.3f" % (side, j.round(3), L, r))


def near(side, phi0):
    s = SIDES[side]
    if phi0 in ON_ARM:
        return np.abs(((s["phi"] - phi0 + 180) % 360) - 180) < WEDGE
    return (np.abs(((s["phi"] - phi0 + 180) % 360) - 180) < WEDGE_IN) & (s["rr"] < R_IN)


if MODE == "build":
    # ---- the chains
    bpy.context.view_layer.objects.active = rig
    for o in bpy.context.selected_objects: o.select_set(False)
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for eb in [eb for eb in rig.data.edit_bones if chain_no(eb.name) >= FIRST]:
        rig.data.edit_bones.remove(eb)
    chains = {}   # (side, phi) -> dict(names, top z, hem z, joints)
    ci = FIRST
    for side in ("Right", "Left"):
        s = SIDES[side]
        in_sleeve = (s["t"] > T_RING - 0.15) & (s["t"] < 1.4) & (s["rr"] < 0.3) & ((co[:, 0] - mid_x) * s["sgn"] > SEAM_IN - 0.03)
        for phi0 in PHIS:
            wedge = in_sleeve & near(side, phi0)
            ring = wedge & (np.abs(s["t"] - T_RING) < 0.06)
            if ring.sum() < 5:
                ring = wedge & (np.abs(s["t"] - T_RING) < 0.12)
            rq = np.percentile(s["rr"][ring], 70 if phi0 in ON_ARM else 0); pick = ring & (s["rr"] >= rq)
            top = co[pick].mean(0)
            below = wedge & (s["t"] >= T_RING)
            hem_z = float(np.percentile(co[below, 2], 8))
            joints = [top]
            for k in range(1, BONES + 1):
                z = top[2] + (hem_z - top[2]) * k / BONES
                for grow in (1, 2, 3, 5):
                    pk = below & (np.abs(co[:, 2] - z) < 0.025 * grow)
                    if pk.sum() >= 6: break
                if pk.sum() >= 6:
                    rq = np.percentile(s["rr"][pk], 70); pk2 = pk & (s["rr"] >= rq)
                    p = co[pk2].mean(0); p = np.array([p[0], p[1], z])
                else:
                    p = np.array([joints[-1][0], joints[-1][1], z])
                joints.append(p)
            parent_name = P + side + "Arm" if phi0 in ON_ARM else P + "Spine2"
            prev = rig.data.edit_bones[parent_name]; names = []
            for k in range(BONES):
                eb = rig.data.edit_bones.new(P + "Cape%d_%d" % (ci, k))
                eb.head = Vector((IW[:3, :3] @ joints[k] + IW[:3, 3]).tolist())
                eb.tail = Vector((IW[:3, :3] @ joints[k + 1] + IW[:3, 3]).tolist())
                eb.roll = 0.0; eb.parent = prev; eb.use_connect = k > 0; eb.use_deform = True
                prev = eb; names.append(eb.name)
            chains[(side, phi0)] = dict(ci=ci, names=names, top=top, hem=hem_z, joints=joints)
            print("CHAIN %2d %s phi %4d: %d bones, %d wedge points, top %s, hem z %.2f, length %.2f m, parent %s" % (
                ci, side, phi0, BONES, wedge.sum(), top.round(2), hem_z, sum(np.linalg.norm(joints[k + 1] - joints[k]) for k in range(BONES)), parent_name.replace(P, "")))
            ci += 1
    bpy.ops.object.mode_set(mode='OBJECT')
    # ---- the weights
    for key in chains:
        for n in chains[key]["names"]:
            if n not in gn: cl.vertex_groups.new(name=n); gn.append(n)
    Wn = np.zeros((nv, len(gn))); Wn[:, :W.shape[1]] = W
    gi = {n: i for i, n in enumerate(gn)}
    head_w = Wn[:, gi[P + "Head"]] if P + "Head" in gi else np.zeros(nv)
    arm_cols = {side: [gi[P + side + "Arm"], gi[P + side + "ShoulderPad"]] for side in ("Left", "Right")}
    # the chest's own weights (no arms, pads, nor the old shoulder chains): what the cloak keeps inward of the seam
    chest = Wn.copy()
    for side in arm_cols:
        chest[:, arm_cols[side]] = 0.0
    chest[:, old_shoulder] = 0.0
    tot = chest.sum(1, keepdims=True); chest = np.where(tot > 1e-6, chest / np.maximum(tot, 1e-12), 0.0)
    chest[tot[:, 0] <= 1e-6, gi[P + "Spine2"]] = 1.0
    changed = np.zeros(nv, bool)
    for side in ("Left", "Right"):
        s = SIDES[side]
        M = (s["t"] > -0.3) & (s["t"] < 1.4) & (s["rr"] < 0.3) & ((co[:, 0] - mid_x) * s["sgn"] > SEAM_IN - 0.03) & (head_w < 0.3)
        M &= (Wn[:, arm_cols[side]].sum(1) > 1e-4) | (Wn[:, old_shoulder].sum(1) > 1e-4) | (s["t"] >= T_RING - CAP_FADE)
        idx = np.nonzero(M)[0]
        sx = smooth((np.abs(co[idx, 0] - mid_x) - SEAM_IN) / (SEAM_OUT - SEAM_IN))
        outer = smooth((np.abs(s["phi"][idx]) - PHI_IN) / (PHI_OUT - PHI_IN))
        S = sx * outer
        # the cap: the collar -> the pad -> the arm
        w_arm = np.clip(2 * S - 1, 0, 1); w_pad = 1 - np.abs(2 * S - 1); w_col = np.clip(1 - 2 * S, 0, 1)
        cap = chest[idx] * w_col[:, None]
        cap[:, gi[P + side + "ShoulderPad"]] += w_pad
        cap[:, gi[P + side + "Arm"]] += w_arm
        # the sleeve: the two nearest chains round the arm (by phi), their bones by height
        sl = np.zeros((len(idx), len(gn)))
        phis = np.array(PHIS, float); order = np.argsort(phis); ps = phis[order]
        for n_, i in enumerate(idx):
            a = s["phi"][i]
            k = int(np.searchsorted(ps, a, side="right")) - 1
            if k < 0 or k >= len(ps) - 1:
                lo, hi = order[len(ps) - 1], order[0]; span = (ps[0] + 360) - ps[-1]; tt = ((a - ps[-1]) % 360) / span
            else:
                lo, hi = order[k], order[k + 1]; span = ps[k + 1] - ps[k]; tt = (a - ps[k]) / span
            for cj, wa in ((lo, 1 - tt), (hi, tt)):
                if wa <= 0: continue
                ch = chains[(side, PHIS[cj])]
                top_z, hem_z = ch["top"][2], ch["hem"]
                u = min(max((top_z - co[i, 2]) / max(top_z - hem_z, 1e-4) * BONES, 0.0), BONES - 1e-6)
                for b in range(BONES):
                    wk = max(0.0, 1.0 - abs(u - (b + 0.5)))
                    if (b == 0 and u < 0.5) or (b == BONES - 1 and u > BONES - 0.5): wk = 1.0
                    if wk > 0: sl[n_, gi[ch["names"][b]]] += wa * wk
        st = sl.sum(1, keepdims=True); sl = np.where(st > 1e-9, sl / np.maximum(st, 1e-12), 0.0)
        # inward of the seam the sleeve keeps the chest's own cloth (the back cape's sides, the front)
        sl = sl * sx[:, None] + chest[idx] * (1 - sx)[:, None]
        # the cap above the ring, the sleeve below it, fading over CAP_FADE
        f = smooth((s["t"][idx] - (T_RING - CAP_FADE)) / CAP_FADE)[:, None]
        new = cap * (1 - f) + sl * f
        new /= np.maximum(new.sum(1, keepdims=True), 1e-12)
        Wn[idx] = new; changed[idx] = True
        print("WEIGHTS %s: %d points; cap %d, sleeve %d; on the arm fully %d, on the pad over half %d" % (
            side, len(idx), int((f[:, 0] < 0.5).sum()), int((f[:, 0] >= 0.5).sum()), int((new[:, gi[P + side + "Arm"]] > 0.99).sum()), int((new[:, gi[P + side + "ShoulderPad"]] > 0.5).sum())))
    # the weights blurred over the cloth's neighbours in space (SMOOTH_R, SMOOTH_N passes): Meshy's ragged edge is
    # many loose pieces, and two pieces side by side with weights a little apart drew apart and opened a hole at
    # his shoulder blade when the arm rose
    from mathutils import kdtree
    ch_i = np.nonzero(changed)[0]
    kd = kdtree.KDTree(len(ch_i))
    for n_, i in enumerate(ch_i): kd.insert(co[i].tolist(), n_)
    kd.balance()
    for _pass in range(SMOOTH_N):
        src = Wn[ch_i].copy(); acc = np.zeros_like(src)
        for n_, i in enumerate(ch_i):
            near_ = [m for (_, m, _) in kd.find_range(co[i].tolist(), SMOOTH_R)]
            acc[n_] = src[near_].mean(0)
        Wn[ch_i] = acc / np.maximum(acc.sum(1, keepdims=True), 1e-12)
    print("SMOOTHED %d points, %d passes within %.3f m" % (len(ch_i), SMOOTH_N, SMOOTH_R))
    # everywhere else: the old shoulder chains' share goes to the rest of the point's weights
    rest_i = np.nonzero(~changed)[0]
    Wn[np.ix_(rest_i, old_shoulder)] = 0.0
    Wn[rest_i] /= np.maximum(Wn[rest_i].sum(1, keepdims=True), 1e-12)
    for g in cl.vertex_groups: g.remove(list(range(nv)))
    keep = np.argsort(-Wn, axis=1)[:, :4]
    for i in range(nv):
        ks = keep[i]; s4 = Wn[i, ks].sum()
        if s4 <= 1e-9:
            cl.vertex_groups[gi[P + "Spine2"]].add([i], 1.0, 'REPLACE'); continue
        for c in ks:
            if Wn[i, c] > 1e-4: cl.vertex_groups[int(c)].add([i], float(Wn[i, c] / s4), 'REPLACE')
    for n in [gn[i] for i in old_shoulder]:
        cl.vertex_groups.remove(cl.vertex_groups[n])
    if OUT:
        bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
        print("SAVED", OUT)

# ---- pictures (build and check): the chains that ride the arms posed to hang as at rest (as the game's cloth will
# drape them from their tops, before the arm's capsule pushes them), the rest as the pose puts them
sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'TEXTURE'; sc.display.render_aa = '8'
sc.render.resolution_x = 520; sc.render.resolution_y = 600
cam = bpy.data.objects.new("pic", bpy.data.cameras.new("pic")); cam.data.type = 'ORTHO'; cam.data.ortho_scale = 1.3
sc.collection.objects.link(cam); sc.camera = cam
if rig.animation_data is None: rig.animation_data_create()


def clear():
    rig.animation_data.action = None
    for pb in rig.pose.bones: pb.matrix_basis = Matrix()


def arm(side, fwd, out, bend=0.0):
    sgn = 1 if side == "Left" else -1
    pb = rig.pose.bones[P + side + "Arm"]; bpy.context.view_layer.update()
    q = Quaternion((1, 0, 0), math.radians(fwd)) @ Quaternion((0, 1, 0), math.radians(-out * sgn))
    m = pb.matrix.copy(); loc = m.translation.copy()
    pb.matrix = Matrix.Translation(loc) @ q.to_matrix().to_4x4() @ Matrix.Translation(-loc) @ m
    bpy.context.view_layer.update()
    pad = rig.pose.bones.get(P + side + "ShoulderPad")
    if pad is not None:
        pad.rotation_mode = 'QUATERNION'; pad.rotation_quaternion = Quaternion().slerp(pb.rotation_quaternion, 0.5)
    if bend:
        fo = rig.pose.bones[P + side + "ForeArm"]; fo.rotation_mode = 'QUATERNION'; fo.rotation_quaternion = Quaternion((1, 0, 0), math.radians(bend))
    bpy.context.view_layer.update()
    # the arm's chains hang: each top bone turned back by the arm's own turn (in the arm bone's own space)
    for pbn in rig.pose.bones:
        if chain_no(pbn.name) >= FIRST and pbn.name.endswith("_0") and pbn.parent is not None and pbn.parent.name == P + side + "Arm":
            pbn.rotation_mode = 'QUATERNION'
            arm_rest = pb.bone.matrix_local.to_3x3()
            top_rest = pbn.bone.matrix_local.to_3x3()
            # the arm turned by R (world); the top bone must turn by R^-1 (world) to hang as before: in its own space
            Rw = arm_rest @ pb.rotation_quaternion.to_matrix() @ arm_rest.inverted()
            pbn.rotation_quaternion = (top_rest.inverted() @ Rw.inverted() @ top_rest).to_quaternion()
    bpy.context.view_layer.update()


def both(fwd, out):
    clear(); arm("Left", fwd, out); arm("Right", -fwd, out)


def raise_left():
    clear(); arm("Left", 30, 110, 60)


POSES = [("rest", clear), ("run_swing", lambda: both(40, 10)), ("arms_out", lambda: both(0, 70)), ("arms_up", lambda: both(0, 150)),
         ("forward_push", lambda: both(-70, 15)), ("raise_left", raise_left)]
VIEWS = [("front", Vector((0, -1, 0.1))), ("three_quarter", Vector((0.7, -0.7, 0.15)))]
center = Vector((0, -0.12, 1.3))
for name, setup in POSES:
    setup(); bpy.context.view_layer.update()
    for vname, d in VIEWS:
        d = d.normalized(); cam.location = center + d * 4
        cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PICS, "%s_%s.png" % (name, vname)); bpy.ops.render.render(write_still=True)
clear()
