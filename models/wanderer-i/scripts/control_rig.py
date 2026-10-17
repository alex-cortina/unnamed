# The wanderer with handles to animate by hand (the user's call, 2026-10-15: "vibing the animations is not great").
#   blender -b wanderer-i.blend --python scripts/control_rig.py -- OUT.blend
# Opens the wanderer, adds controls to its skeleton, and saves a separate file to animate in (wanderer-i.blend is not
# changed). Controls (pose mode, only the controls are shown):
#   CTRL_hand_ik.L/R, CTRL_foot_ik.L/R   boxes: move a hand or a foot, the arm or the leg follows (IK)
#   CTRL_elbow.L/R, CTRL_knee.L/R        balls: where the elbow or the knee points
#   circles on the body's own bones      turn them (hips, spine, neck, head, shoulders, arms, fingers, toes)
#   CTRL_settings (the star over the head): arm_ik.L/R and leg_ik.L/R, 0 = turn the limb by its circles (FK),
#                                           1 = drag it by its box (IK). Arms start at 0, legs at 1 (the feet stay put).
# The action "new_move" starts on the idle's first pose. Clips made here go to the game by scripts/bake_clip.py.
import bpy, bmesh, sys
from math import radians
from mathutils import Matrix, Vector

out = sys.argv[sys.argv.index("--") + 1]
rig = bpy.data.objects["wanderer_rig"]
body = bpy.data.objects["wanderer"]
M = "mixamorig:"
SIDES = {"L": "Left", "R": "Right"}

# ---- widget shapes (hidden; the controls draw with them)
wgt_col = bpy.data.collections.new("WGT")
bpy.context.scene.collection.children.link(wgt_col)
wgt_col.hide_viewport = True
wgt_col.hide_render = True


def widget(name, verts, edges):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, edges, [])
    ob = bpy.data.objects.new(name, me)
    wgt_col.objects.link(ob)
    return ob


def ring(n=32, r=1.0, axis="y"):
    import math
    pts = []
    for i in range(n):
        a, b = math.cos(2 * math.pi * i / n) * r, math.sin(2 * math.pi * i / n) * r
        pts.append({"y": (a, 0, b), "z": (a, b, 0), "x": (0, a, b)}[axis])
    return pts, [(i, (i + 1) % n) for i in range(n)]


v, e = ring()
W_CIRCLE = widget("WGT_circle", v, e)
cube_v = [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
cube_e = [(a, b) for a in range(8) for b in range(a + 1, 8) if sum(cube_v[a][k] != cube_v[b][k] for k in range(3)) == 1]
W_BOX = widget("WGT_box", cube_v, cube_e)
sv, se = [], []
for ax in "xyz":
    v, e = ring(16, 1.0, ax)
    se += [(a + len(sv), b + len(sv)) for a, b in e]
    sv += v
W_BALL = widget("WGT_ball", sv, se)
import math
star = [(math.cos(i * math.pi / 5) * (1 if i % 2 == 0 else 0.45), 0, math.sin(i * math.pi / 5) * (1 if i % 2 == 0 else 0.45)) for i in range(10)]
W_STAR = widget("WGT_star", star, [(i, (i + 1) % 10) for i in range(10)])

# ---- the starting pose: the idle's first frame (read before any control exists)
bpy.context.view_layer.objects.active = rig
if rig.animation_data is None:
    rig.animation_data_create()
idle = bpy.data.actions["idle"]
rig.animation_data.action = idle
bpy.context.scene.frame_set(1)
bpy.context.view_layer.update()
start_basis = {pb.name: pb.matrix_basis.copy() for pb in rig.pose.bones}
start_world = {pb.name: pb.matrix.copy() for pb in rig.pose.bones}  # (armature space; the rig sits at the origin)
rig.animation_data.action = None
for pb in rig.pose.bones:
    pb.matrix_basis = Matrix()
bpy.context.view_layer.update()

body_mod = [m for m in body.modifiers if m.type == 'ARMATURE'][0]
body_mod.show_viewport = False  # (fast while building; on again at the end)

# ---- control bones
bpy.ops.object.mode_set(mode='EDIT')
eb = rig.data.edit_bones


def dup(src, name, length=None):
    s = eb[src]
    b = eb.new(name)
    b.head, b.tail, b.roll = s.head.copy(), s.tail.copy(), s.roll
    if length:
        b.length = length
    b.use_deform = False
    return b


forward = Vector((0, -1, 0))  # (he faces -Y: the toes are at lower y than the heels)
for s, side in SIDES.items():
    dup(M + side + "Hand", "CTRL_hand_ik." + s)
    dup(M + side + "Foot", "CTRL_foot_ik." + s)
    elbow = eb[M + side + "ForeArm"].head
    p = eb.new("CTRL_elbow." + s)
    p.head = elbow - forward * 0.45
    p.tail = p.head + Vector((0, 0, 0.06))
    p.use_deform = False
    knee = eb[M + side + "Leg"].head
    p = eb.new("CTRL_knee." + s)
    p.head = knee + forward * 0.55
    p.tail = p.head + Vector((0, 0, 0.06))
    p.use_deform = False
st = eb.new("CTRL_settings")
st.head = eb[M + "HeadTop_End"].head + Vector((0, 0, 0.35))
st.tail = st.head + Vector((0, 0, 0.1))
st.use_deform = False
bpy.ops.object.mode_set(mode='POSE')

pbs = rig.pose.bones
settings = pbs["CTRL_settings"]
for s in SIDES:
    for limb, default in (("arm", 0.0), ("leg", 1.0)):
        key = "%s_ik.%s" % (limb, s)
        settings[key] = default
        settings.id_properties_ui(key).update(min=0.0, max=1.0, soft_min=0.0, soft_max=1.0,
                                              description="0: turn the %s by its circles. 1: drag it by its box" % limb)


def drive(con, key):
    fc = con.driver_add("influence")
    d = fc.driver
    d.type = 'AVERAGE'
    var = d.variables.new()
    var.name = "v"
    var.type = 'SINGLE_PROP'
    var.targets[0].id = rig
    var.targets[0].data_path = 'pose.bones["CTRL_settings"]["%s"]' % key


def signed_angle(u, v, n):
    a = u.angle(v)
    return -a if u.cross(v).dot(n) < 0 else a


def pole_angle(base, tip, pole_pos):
    # (the standard: the angle between the chain's first bone's X axis and the pole, around the chain)
    b = rig.pose.bones[base]
    t = rig.pose.bones[tip]
    normal = (t.tail - b.head).cross(pole_pos - b.head)
    projected = normal.cross(b.tail - b.head)
    return signed_angle(b.x_axis, projected, b.tail - b.head)


for s, side in SIDES.items():
    for limb, upper, lower, end, ctrl, pole in (
            ("arm", "Arm", "ForeArm", "Hand", "CTRL_hand_ik.", "CTRL_elbow."),
            ("leg", "UpLeg", "Leg", "Foot", "CTRL_foot_ik.", "CTRL_knee.")):
        key = "%s_ik.%s" % (limb, s)
        ik = pbs[M + side + lower].constraints.new('IK')
        ik.target, ik.subtarget = rig, ctrl + s
        ik.pole_target, ik.pole_subtarget = rig, pole + s
        ik.pole_angle = pole_angle(M + side + upper, M + side + lower, rig.data.bones[pole + s].head_local)
        ik.chain_count = 2
        drive(ik, key)
        cr = pbs[M + side + end].constraints.new('COPY_ROTATION')
        cr.target, cr.subtarget = rig, ctrl + s
        cr.target_space = cr.owner_space = 'WORLD'
        drive(cr, key)

# ---- looks: shapes, colours, collections (only the controls show)
col_ctrl = rig.data.collections.new("Controls")
col_def = rig.data.collections.new("Skeleton")
for c in list(rig.data.collections):
    if c not in (col_ctrl, col_def):
        c.is_visible = False
col_def.is_visible = False
FK = ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]
for side in SIDES.values():
    FK += [side + n for n in ("Shoulder", "Arm", "ForeArm", "Hand", "UpLeg", "Leg", "Foot", "ToeBase")]
    FK += [side + "Hand" + f + str(i) for f in ("Thumb", "Index") for i in (1, 2, 3)]
FK = [M + n for n in FK] + ["CapeSwing", "SkirtFlapL", "SkirtFlapR"]
for b in rig.data.bones:
    pb = pbs[b.name]
    (col_ctrl if (b.name in FK or b.name.startswith("CTRL_")) else col_def).assign(b)
    side = "L" if ("Left" in b.name or b.name.endswith(".L") or b.name.endswith("L") and "Flap" in b.name) else \
        "R" if ("Right" in b.name or b.name.endswith(".R") or b.name.endswith("R") and "Flap" in b.name) else "C"
    b.color.palette = {"L": 'THEME04', "R": 'THEME01', "C": 'THEME09'}[side]
    if b.name.startswith("CTRL_hand") or b.name.startswith("CTRL_foot"):
        pb.custom_shape = W_BOX
        pb.custom_shape_scale_xyz = (0.5, 0.5, 0.5)
    elif b.name.startswith("CTRL_elbow") or b.name.startswith("CTRL_knee"):
        pb.custom_shape = W_BALL
        pb.custom_shape_scale_xyz = (0.5, 0.5, 0.5)
    elif b.name == "CTRL_settings":
        pb.custom_shape = W_STAR
        b.color.palette = 'THEME03'
    elif b.name in FK:
        pb.custom_shape = W_CIRCLE
        big = 2.2 if b.name == M + "Hips" else 1.0 if "Hand" in b.name and b.name[-1].isdigit() else 0.45
        pb.custom_shape_scale_xyz = (big, big, big)
        if b.name == M + "Hips":
            pb.custom_shape_scale_xyz = (0.9, 0.9, 0.9)
            pb.use_custom_shape_bone_size = False
            pb.custom_shape_scale_xyz = (0.35, 0.35, 0.35)
rig.data.display_type = 'WIRE'
rig.show_in_front = True

# ---- the starting action: the idle's first pose, keyed on frame 1
act = bpy.data.actions.new("new_move")
act.use_fake_user = True
rig.animation_data.action = act
for name, basis in start_basis.items():
    pbs[name].matrix_basis = basis
bpy.context.view_layer.update()
for s, side in SIDES.items():
    for ctrl, src in (("CTRL_hand_ik.", "Hand"), ("CTRL_foot_ik.", "Foot")):
        pbs[ctrl + s].matrix = start_world[M + side + src]
        bpy.context.view_layer.update()
for pb in pbs:
    if pb.name == "CTRL_settings":
        continue
    pb.keyframe_insert("location", frame=1, group=pb.name)
    pb.keyframe_insert("rotation_quaternion", frame=1, group=pb.name)
bpy.context.scene.frame_start, bpy.context.scene.frame_end = 1, 48
bpy.context.scene.frame_set(1)
bpy.context.view_layer.update()

# ---- the pole angles, measured: each IK chain turned until its middle joint sits where the idle put it (the formula
# above is only a start: on the straight rest legs it can come out half a turn wrong)
for s in SIDES:
    for limb in ("arm", "leg"):
        settings["%s_ik.%s" % (limb, s)] = 1.0
bpy.context.view_layer.update()


def joint_error(ik, mid):
    bpy.context.view_layer.update()
    return (pbs[mid].matrix.translation - start_world[mid].translation).length +         pbs[mid].matrix.to_quaternion().rotation_difference(start_world[mid].to_quaternion()).angle * 0.1


for s, side in SIDES.items():
    for lower in ("ForeArm", "Leg"):
        ik = [c for c in pbs[M + side + lower].constraints if c.type == 'IK'][0]
        best = min((joint_error(ik, M + side + lower) if setattr(ik, "pole_angle", radians(d)) is None else 0, d)
                   for d in range(-180, 180, 2))
        lo = best[1]
        best = min((joint_error(ik, M + side + lower) if setattr(ik, "pole_angle", radians(lo + d * 0.05)) is None else 0,
                    lo + d * 0.05) for d in range(-40, 41))
        ik.pole_angle = radians(best[1])
        print("POLE %s %s %.2f deg" % (lower, s, best[1]))
for s in SIDES:
    settings["arm_ik." + s] = 0.0
bpy.context.view_layer.update()

# ---- check: with the legs on IK, the feet sit where the idle put them, and the knees too (the pole angle is right)
worst = 0.0
for s, side in SIDES.items():
    for bone in ("Foot", "Leg", "Hand", "ForeArm"):
        d = (pbs[M + side + bone].matrix.translation - start_world[M + side + bone].translation).length
        worst = max(worst, d)
        print("CHECK %-6s %s moved %.4f m" % (bone, s, d))
for s in SIDES:
    for limb in ("arm", "leg"):
        settings["%s_ik.%s" % (limb, s)] = 1.0
bpy.context.view_layer.update()
for s, side in SIDES.items():
    for bone in ("Leg", "ForeArm", "Hand"):
        d = (pbs[M + side + bone].matrix.translation - start_world[M + side + bone].translation).length
        a = pbs[M + side + bone].matrix.to_quaternion().rotation_difference(start_world[M + side + bone].to_quaternion()).angle
        print("CHECK_IK %-7s %s moved %.4f m, turned %.1f deg" % (bone, s, d, math.degrees(a)))
for s in SIDES:
    settings["arm_ik." + s] = 0.0
bpy.context.view_layer.update()

body_mod.show_viewport = True
bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.object.select_all(action='DESELECT')
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='POSE')
bpy.ops.wm.save_as_mainfile(filepath=out)
print("SAVED", out)
