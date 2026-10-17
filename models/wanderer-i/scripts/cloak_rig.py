# The cloak (cloak_split.py's own object, "cloak") hung from his chest, not his arms (the user's decision, 2026-10-16:
# CLAUDE.md, "The cloak is its own piece, made to work with any animation"): bone chains ("CapeN_K": chain N, bone K
# from the top, as wanderer_cape.gd looks for them) hang from the chest bone (Spine2) all round him, and every point of
# the cloak below its collar follows the two nearest chains (by its angle round him) and their bones (by its height);
# the collar stays on the chest. In the game the chains swing and his body pushes them aside (wanderer_cape.gd).
#   blender -b wanderer-i-cloak.blend --python cloak_rig.py -- MODE PICS_DIR [OUT.blend]
#   (2026-10-16, the shoulder cape made real cloth: built again on wanderer-i-cloak-follow.blend, which takes
#   cloak_arm_follow.py's weights off the cloak again; the arms push the cloth in the game instead)
#   MODE: survey (where the cloak hangs: by angle round him, its heights) | build (the chains and the weights; saved to
#   OUT) | check (on a built file: the rest pose unchanged, and pictures with his arms raised)
import bpy, numpy as np, sys, math, os
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
MODE, SCR = args[0], args[1]
OUT = args[2] if len(args) > 2 else ""
P = "mixamorig:"
os.makedirs(SCR, exist_ok=True)

rig = bpy.data.objects["wanderer_rig"]
cl = bpy.data.objects.get("cloak") or bpy.data.objects["wanderer"]; me = cl.data   # (the original, one-piece model: the body)
MW = np.array(cl.matrix_world)
nv = len(me.vertices); co = np.empty(nv * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3) @ MW[:3, :3].T + MW[:3, 3]
RW = np.array(rig.matrix_world)
sp = RW[:3, :3] @ np.array(rig.data.bones[P + "Spine2"].head_local) + RW[:3, 3]
neck = RW[:3, :3] @ np.array(rig.data.bones[P + "Neck"].head_local) + RW[:3, 3]
sh_l = RW[:3, :3] @ np.array(rig.data.bones[P + "LeftArm"].head_local) + RW[:3, 3]
# angle round him, from straight behind (0; he faces -y, so behind is +y), + toward his left (+x)
ang = np.degrees(np.arctan2(co[:, 0] - sp[0], co[:, 1] - sp[1]))
print("SPINE2 %s  NECK %s  LEFT SHOULDER JOINT %s" % (np.round(sp, 3), np.round(neck, 3), np.round(sh_l, 3)))

if MODE == "survey":
    for a0 in range(-180, 180, 15):
        s = (ang >= a0) & (ang < a0 + 15)
        if not s.any():
            print("ANG %4d..%4d: none" % (a0, a0 + 15)); continue
        z = co[s, 2]; r = np.hypot(co[s, 0] - sp[0], co[s, 1] - sp[1])
        print("ANG %4d..%4d: %6d points, height %.2f to %.2f (10%%-90%%: %.2f %.2f), out from his middle %.2f to %.2f m" % (
            a0, a0 + 15, s.sum(), z.min(), z.max(), np.percentile(z, 10), np.percentile(z, 90), r.min(), r.max()))
    gw = {g.index: g.name for g in cl.vertex_groups}
    cnt = {}
    for v in me.vertices:
        for g in v.groups:
            if g.weight > 0.3: cnt[gw[g.group]] = cnt.get(gw[g.group], 0) + 1
    print("WEIGHTS now (points over 0.3):", sorted(cnt.items(), key=lambda x: -x[1])[:16])

# ---- the chains: (angle round him, top height, bones); each runs from its top down to the cloak's hem at its angle
# (the lowest tenth of the cloak there), its joints in the middle of the cloak at their angle and height
CHAINS = [(-50, 1.50, 5), (-30, 1.50, 5), (-10, 1.50, 5), (10, 1.50, 5), (30, 1.50, 5), (50, 1.50, 5),   # the back cape
          (-68, 1.50, 3), (68, 1.50, 3),                                                                # its sides
          (-85, 1.55, 4), (-100, 1.55, 4), (-115, 1.55, 4), (-128, 1.50, 4),                            # the shoulder cape,
          (85, 1.55, 4), (100, 1.55, 4), (115, 1.55, 4), (128, 1.50, 4)]                                # each side
# (the shoulder cape: 4 bones a chain, 2 before: it is real cloth in the game now (ClothCape), draped over his arms, and
# 2 rows could not drape over a raised arm; the user, 2026-10-16, of the cloak on a raised arm: "Can you see how the
# cloak here stretches ... make this look better and more natural")
OUTER_FROM = 8     # chains from this one on (the shoulder cape) take their joints on the cloak's outer layer (the
                   # outermost 30% round him at the joint's angle and height): the middle of its two layers, its
                   # outside and its lining by his chest, lay inside his upper arm, and a raised arm came up through
                   # the cloth (the user, 2026-10-16: "did you not do what I said to do?")
WIN = 8.0          # degrees each side of a chain's angle, for finding its joints
GAP = 40.0         # two chains share the cloth between them only when no more than this many degrees apart
ATTACH = 0.08      # m below a chain's top over which the cloth goes from the chest (its collar) to the chains
ARMS = ("LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand",
        "LeftShoulderPad", "RightShoulderPad")   # (the pads: cloak_arm_follow.py's, taken off again on a rebuild)

if MODE == "build":
    bpy.context.view_layer.objects.active = rig
    for o in bpy.context.selected_objects: o.select_set(False)
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for eb in [eb for eb in rig.data.edit_bones if "Cape" in eb.name and eb.name.startswith(P)]:
        rig.data.edit_bones.remove(eb)
    IW = np.linalg.inv(RW)
    chain_names, chain_spans = [], []
    for ci, (a0, top, nb) in enumerate(CHAINS):
        near = np.abs(((ang - a0 + 180) % 360) - 180) < WIN
        bottom = float(np.percentile(co[near, 2], 10)) if near.sum() > 20 else top - 0.3
        joints = []
        for k in range(nb + 1):
            z = top + (bottom - top) * k / nb
            pick = np.zeros(nv, bool)
            for grow in (1, 2, 3, 5):   # (wider and taller till it finds cloth)
                pick = (np.abs(((ang - a0 + 180) % 360) - 180) < WIN * grow) & (np.abs(co[:, 2] - z) < 0.03 * grow)
                if pick.sum() >= 5: break
            if ci >= OUTER_FROM and pick.sum() >= 5:   # (the shoulder cape: on its outer layer, over the arm)
                rr = np.hypot(co[pick, 0] - sp[0], co[pick, 1] - sp[1])
                pick = pick & (np.hypot(co[:, 0] - sp[0], co[:, 1] - sp[1]) >= np.percentile(rr, 70))
            p = co[pick].mean(0) if pick.sum() >= 5 else np.array([joints[-1][0], joints[-1][1], z])
            joints.append(np.array([p[0], p[1], z]))
        prev = rig.data.edit_bones[P + "Spine2"]
        names = []
        for k in range(nb):
            eb = rig.data.edit_bones.new(P + "Cape%d_%d" % (ci, k))
            eb.head = Vector((IW[:3, :3] @ joints[k] + IW[:3, 3]).tolist())
            eb.tail = Vector((IW[:3, :3] @ joints[k + 1] + IW[:3, 3]).tolist())
            eb.roll = 0.0; eb.parent = prev; eb.use_connect = k > 0; eb.use_deform = True
            prev = eb; names.append(eb.name)
        chain_names.append(names); chain_spans.append((top, bottom))
        print("CHAIN %2d at %4d deg: %d bones, %.2f m down to %.2f m" % (ci, a0, nb, top, bottom))
    bpy.ops.object.mode_set(mode='OBJECT')
    # ---- weights: the collar as it was (less the arms), below it the chains
    gn = [g.name for g in cl.vertex_groups]
    for names in chain_names:
        for n in names:
            if n not in gn: cl.vertex_groups.new(name=n); gn.append(n)
    W = np.zeros((nv, len(gn)))
    for v in me.vertices:
        for g in v.groups: W[v.index, g.group] = g.weight
    for a in ARMS:
        if P + a in gn: W[:, gn.index(P + a)] = 0.0
    for ci_ in range(len(gn)):   # (built before: its chains' old weights go, the new chains take them below)
        if "Cape" in gn[ci_] and gn[ci_].startswith(P): W[:, ci_] = 0.0
    if "CapeSwing" in gn: W[:, gn.index("CapeSwing")] = 0.0   # (the old back-cape rule: the chains do it now)
    tot = W.sum(1, keepdims=True)
    W = np.where(tot > 1e-6, W / np.maximum(tot, 1e-12), 0.0)
    W[tot[:, 0] <= 1e-6, gn.index(P + "Spine2")] = 1.0   # (points that only had the arms: the chest)
    angs = np.array([c[0] for c in CHAINS], float); order = np.argsort(angs); sa = angs[order]
    WC = np.zeros_like(W); ZT = np.zeros(nv)
    for i in range(nv):
        a = ang[i]
        j = int(np.searchsorted(sa, a, side="right")) - 1
        if 0 <= j < len(sa) - 1 and sa[j + 1] - sa[j] <= GAP:
            t = (a - sa[j]) / (sa[j + 1] - sa[j]); pairs = ((order[j], 1 - t), (order[j + 1], t))
        else:
            d = np.abs(((angs - a + 180) % 360) - 180); pairs = ((int(np.argmin(d)), 1.0),)
        for ci, wa in pairs:
            top, bottom = chain_spans[ci]; nb = CHAINS[ci][2]
            ZT[i] += wa * top
            s = min(max((top - co[i, 2]) / (top - bottom) * nb, 0.0), nb - 1e-6)
            for k in range(nb):
                wk = max(0.0, 1.0 - abs(s - (k + 0.5)))
                if (k == 0 and s < 0.5) or (k == nb - 1 and s > nb - 0.5): wk = 1.0
                if wk > 0: WC[i, gn.index(chain_names[ci][k])] += wa * wk
    tc = WC.sum(1, keepdims=True); WC = np.where(tc > 1e-9, WC / np.maximum(tc, 1e-12), 0.0)
    t = np.clip((ZT - co[:, 2]) / ATTACH, 0, 1); k_ = t * t * (3 - 2 * t)
    Wn = (1 - k_)[:, None] * W + k_[:, None] * WC
    Wn /= np.maximum(Wn.sum(1, keepdims=True), 1e-12)
    for g in cl.vertex_groups: g.remove(list(range(nv)))
    keep = np.argsort(-Wn, axis=1)[:, :4]
    for i in range(nv):
        ks = keep[i]; s4 = Wn[i, ks].sum()
        for c in ks:
            if Wn[i, c] > 1e-4: cl.vertex_groups[int(c)].add([i], float(Wn[i, c] / s4), 'REPLACE')
    print("WEIGHTS: %d points on the chains (fully %d), %d on the collar" % ((k_ > 0).sum(), (k_ > 0.999).sum(), (k_ == 0).sum()))
    arm_left = sum(1 for v in me.vertices for g in v.groups if gn[g.group] in [P + a for a in ARMS] and g.weight > 1e-4)
    print("ARM WEIGHTS left on the cloak: %d" % arm_left)
    if OUT:
        bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True, compress=True)
        print("SAVED", OUT)

if MODE == "check":
    # the rest pose: every cloak point where it was (the chains at rest move nothing)
    for pb in rig.pose.bones:
        pb.rotation_mode = 'QUATERNION'; pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
    if rig.animation_data: rig.animation_data.action = None
    rig.data.pose_position = 'POSE'
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    ev = cl.evaluated_get(dg).to_mesh()
    eco = np.array([(cl.matrix_world @ v.co)[:] for v in ev.vertices]); cl.evaluated_get(dg).to_mesh_clear()
    print("REST: the cloak's points moved at most %.6f m from where they were" % np.abs(eco - co).max())
    # pictures: arms out to the sides, arms forward (the push), arms overhead; front and back
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading; sc.display.render_aa = '8'; sh.light = 'STUDIO'; sh.color_type = 'TEXTURE'
    sc.render.resolution_x = 700; sc.render.resolution_y = 1000
    sc.world = bpy.data.worlds.new("w"); sc.world.color = (0.8, 0.8, 0.8)
    cam = bpy.data.objects.new("rig_cam", bpy.data.cameras.new("rig_cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 1.6
    center = Vector((0, -0.12, 1.15))
    def arms(deg_side, deg_fwd):
        for side, sgn in (("Left", 1), ("Right", -1)):
            pb = rig.pose.bones[P + side + "Arm"]
            # (about the world's forward axis: out to the side and up; about the world's left axis: forward)
            m = rig.matrix_world.to_3x3() @ pb.bone.matrix_local.to_3x3()
            from mathutils import Quaternion
            q = Quaternion(Vector((0, 1, 0)), math.radians(-sgn * deg_side)) @ Quaternion(Vector((1, 0, 0)), math.radians(-deg_fwd))
            pb.rotation_quaternion = (m.inverted() @ q.to_matrix() @ m).to_quaternion()
    for pose, (side, fwd) in {"rest": (0, 0), "out": (60, 0), "forward": (0, 70), "overhead": (110, 0)}.items():
        arms(side, fwd); bpy.context.view_layer.update()
        for name, yaw in (("front", 0), ("back", 180)):
            y = math.radians(yaw); p_ = math.radians(10)
            d = Vector((math.sin(y) * math.cos(p_), -math.cos(y) * math.cos(p_), math.sin(p_)))
            cam.location = center + d * 5
            cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
            sc.render.filepath = "%s/check_%s_%s.png" % (SCR, pose, name); bpy.ops.render.render(write_still=True)
