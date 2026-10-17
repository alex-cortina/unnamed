# The cloak's sleeves move with the arms (the user's call, 2026-10-16: keep the sleeve look; the shoulder cape as real
# cloth "is a complete mess"). Seen in cuts across his upper arms, the cloak there is a sleeve: it goes almost all the
# way round each arm, and cloak_arm_follow.py made only the cloth within 2.5-8 cm of the skin follow the arm (80%), so
# the flap hanging under the arm stayed with the chest and the cloth between stretched into a long sheet as the arm
# rose. Shared between the arm and the chest over a band, the cloth there still stretched (the user: "There's still
# too much stretching going on ... just get rid of the stretching"), so the cloak is cut: all of the shoulder cape out
# past his chest's side (SEAM) is the sleeve, cut free of the rest along that line, and wholly follows the arm (the
# half-turn pad, ShoulderPad, nearest the joint). A raised arm opens the cut; at rest it is closed. The back cape and
# the collar keep their own weights.
#   blender -b wanderer-i-cloak-follow.blend --python sleeve_follow.py -- PICS_DIR [OUT.blend]
import bpy, sys, os, math
import numpy as np
from mathutils import Vector, Matrix, Quaternion

args = sys.argv[sys.argv.index("--") + 1:]
PICS = args[0]
OUT = args[1] if len(args) > 1 else ""
os.makedirs(PICS, exist_ok=True)
P = "mixamorig:"
SEAM = 0.165          # m out from his middle: the shoulder cape is cut here, the sleeve outside wholly the arm's
PAD_T = 0.3           # along the upper arm (0 the joint, 1 the elbow): nearer the joint the pad takes it, fading to the arm

rig = bpy.data.objects["wanderer_rig"]
cl = bpy.data.objects["cloak"]
RW = rig.matrix_world
mid_x = (RW @ rig.data.bones[P + "Spine2"].head_local).x

# ---- pictures: the same poses before and after (front, and three-quarter from his left front)
sc = bpy.context.scene
sc.render.engine = 'BLENDER_WORKBENCH'
sh = sc.display.shading; sh.light = 'STUDIO'; sh.color_type = 'TEXTURE'; sc.display.render_aa = '8'
sc.render.resolution_x = 520; sc.render.resolution_y = 600
cam = bpy.data.objects.new("pic", bpy.data.cameras.new("pic"))
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 1.3
sc.collection.objects.link(cam); sc.camera = cam
if rig.animation_data is None:
    rig.animation_data_create()


def clear():
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix()


def arm(side, fwd, out, bend=0.0):
    """One arm swung forward `fwd` degrees and out `out` degrees (the pad half as far, as the game: WandererRig.pads);
    the elbow bent `bend` degrees."""
    sgn = 1 if side == "Left" else -1
    pb = rig.pose.bones[P + side + "Arm"]
    bpy.context.view_layer.update()
    q = Quaternion((1, 0, 0), math.radians(fwd)) @ Quaternion((0, 1, 0), math.radians(-out * sgn))
    m = pb.matrix.copy()
    loc = m.translation.copy()
    pb.matrix = Matrix.Translation(loc) @ q.to_matrix().to_4x4() @ Matrix.Translation(-loc) @ m
    bpy.context.view_layer.update()
    pad = rig.pose.bones.get(P + side + "ShoulderPad")
    if pad is not None:
        pad.rotation_mode = 'QUATERNION'
        pad.rotation_quaternion = Quaternion().slerp(pb.rotation_quaternion, 0.5)
    if bend:
        fo = rig.pose.bones[P + side + "ForeArm"]
        fo.rotation_mode = 'QUATERNION'
        fo.rotation_quaternion = Quaternion((1, 0, 0), math.radians(bend))
    bpy.context.view_layer.update()


def both(fwd, out):
    clear()
    arm("Left", fwd, out)
    arm("Right", -fwd, out)


def raise_left():   # (as the boulder lift: his left arm up and out, the elbow bent)
    clear()
    arm("Left", 30, 110, 60)


POSES = [("rest", clear), ("run_swing", lambda: both(40, 10)), ("arms_out", lambda: both(0, 70)),
         ("arms_up", lambda: both(0, 150)), ("forward_push", lambda: both(-70, 15)), ("raise_left", raise_left)]
VIEWS = [("front", Vector((0, -1, 0.1))), ("three_quarter", Vector((0.7, -0.7, 0.15)))]


def render_all(tag):
    center = Vector((0, -0.12, 1.3))
    for name, setup in POSES:
        setup()
        bpy.context.view_layer.update()
        for vname, d in VIEWS:
            d = d.normalized()
            cam.location = center + d * 4
            cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
            sc.render.filepath = os.path.join(PICS, "%s_%s_%s.png" % (name, vname, tag))
            bpy.ops.render.render(write_still=True)


render_all("before")

# ---- the cut and the weights
import bmesh, re
clear()
bpy.context.view_layer.update()
gn = [g.name for g in cl.vertex_groups]
gi = {n: i for i, n in enumerate(gn)}
for side in ("Left", "Right"):
    for n in (P + side + "Arm", P + side + "ShoulderPad"):
        if n not in gi:
            cl.vertex_groups.new(name=n); gn.append(n); gi[n] = len(gn) - 1


def chain(n):
    m = re.search(r"Cape(\d+)_", n)
    return int(m.group(1)) if m else -1


arm_cols = [gi[P + s + n] for s in ("Left", "Right") for n in ("Arm", "ShoulderPad")]
back_cols = [i for i, n in enumerate(gn) if 0 <= chain(n) < 8]
shoulder_cols = [i for i, n in enumerate(gn) if chain(n) >= 8]
M = np.array(cl.matrix_world)


def weights_of(me):
    W = np.zeros((len(me.vertices), len(gn)))
    for v in me.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    return W


def coords_of(me):
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co)
    return co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]


# which points are the sleeve: the shoulder cape (or what followed an arm before), out past SEAM
me = cl.data
W = weights_of(me); co = coords_of(me)
rest = W.copy(); rest[:, arm_cols] = 0.0
tot = np.maximum(rest.sum(1), 1e-9)
in_cape = ((rest[:, shoulder_cols].sum(1) / tot > 0.5) | (W[:, arm_cols].sum(1) > 0.05)) & (rest[:, back_cols].sum(1) / tot < 0.5)
sleeve_v = in_cape & (np.abs(co[:, 0] - mid_x) > SEAM)
# each face goes to the side most of its corners are on; the edges between the two sides are cut
bm = bmesh.new(); bm.from_mesh(me)
bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table()
face_sleeve = {f.index: sum(sleeve_v[v.index] for v in f.verts) * 2 > len(f.verts) for f in bm.faces}
cut = [e for e in bm.edges if len(e.link_faces) == 2 and face_sleeve[e.link_faces[0].index] != face_sleeve[e.link_faces[1].index]]
bmesh.ops.split_edges(bm, edges=cut)
dl = bm.verts.layers.deform.verify()
nsl = 0
for v in bm.verts:
    if not v.link_faces:
        continue
    on = sum(face_sleeve.get(f.index, False) for f in v.link_faces) * 2 > len(v.link_faces)
    d = v[dl]
    for c in arm_cols:   # (cloak_arm_follow.py's share of the arms goes, on every point)
        if c in d:
            del d[c]
    if not on:
        if sum(d.values()) < 1e-6:
            d[gi[P + "Spine2"]] = 1.0
        continue
    nsl += 1
    p = np.array(M[:3, :3] @ np.array(v.co) + M[:3, 3])
    side = "Left" if p[0] > mid_x else "Right"
    j = np.array(RW @ rig.data.bones[P + side + "Arm"].head_local)
    e = np.array(RW @ rig.data.bones[P + side + "ForeArm"].head_local)
    t = float(np.clip((p - j) @ (e - j) / np.dot(e - j, e - j), 0, 1))
    pad = 1.0 - t / PAD_T if t < PAD_T else 0.0
    for k in list(d.keys()):
        del d[k]
    if pad > 0:
        d[gi[P + side + "ShoulderPad"]] = pad
    if pad < 1:
        d[gi[P + side + "Arm"]] = 1.0 - pad
bm.to_mesh(me); bm.free(); me.update()
print("CUT: %d edges cut; %d points on the sleeves (now wholly the arms'), %d cloak points in all" % (len(cut), nsl, len(me.vertices)))

render_all("after")
bpy.data.objects.remove(cam)
clear()
if OUT:
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)
