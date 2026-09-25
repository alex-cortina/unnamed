# blender -b wanderer-mixamo.blend --python sprint.py -- OUT.blend [--export GLB] [--back DEG] [--dry]
# Makes the wanderer's "running" action from Mixamo's "Run Forward" (mixamo/wanderer-sprint.fbx, the same
# Mixamo rig, 30 fps, with root motion). The old "running" is replaced; idle and walking stay.
#  - One cycle (FBX frames 1..28, 27 frames, 0.9 s) is resampled onto 22 frames at 24 fps (0.917 s, the
#    scene rate): keys on frames 1..23, 23 == 1 (the glTF keys start at 1/24 s, where the game's
#    WandererSkinned.Clip starts its cycle). Phase 0 is FBX frame 1: the left foot lands at phase
#    ~0.31, the right at ~0.81.
#  - The hips' forward travel (3.08 m per cycle) is taken out (a linear trend): he runs in place.
#    The stride is printed (STRIDE): the game's RUN stride for this clip.
#  - The neck and head turn and tilt less with the chest (CALM: the share of their yaw and roll swing
#    kept, about its cycle average, as in runfix.py): the hood stays steadier. Spine, hips, arms and
#    legs keep the clip's motion.
#  - The arms' back swing is softly limited near its end (--back: how many degrees the peak loses),
#    measured in the chest's frame about its side axis, so the hand stays inside the cape.
import bpy, sys, math, os
from mathutils import Matrix, Vector, Quaternion, Euler
from bpy_extras import anim_utils

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]
export = args[args.index('--export') + 1] if '--export' in args else None
BACK = float(args[args.index('--back') + 1]) if '--back' in args else 12.0
dry = '--dry' in args
FBX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mixamo", "wanderer-sprint.fbx")
P = 'mixamorig:'
SRC_F0, SRC_N = 1, 27    # the source cycle: FBX frames 1..28 (28 == 1 moved forward)
N = 22                   # frames per cycle at 24 fps
CALM = {'Neck': (0.55, 0.55), 'Head': (0.4, 0.4)}  # bone: (yaw kept, roll kept)
BACK_KNEE = 0.3          # the soft limit starts this far (of the back swing's range) below its peak

sc = bpy.context.scene
arm = bpy.data.objects['wanderer_rig']
bones = [b.name for b in arm.data.bones]  # parents first

# ---- bring in the FBX
before = {k: set(getattr(bpy.data, k)) for k in ('objects', 'meshes', 'armatures', 'actions', 'materials', 'images', 'textures')}
fps_keep = sc.render.fps
bpy.ops.import_scene.fbx(filepath=FBX)
src_fps = sc.render.fps
sc.render.fps = fps_keep
src = [o for o in bpy.data.objects if o.type == 'ARMATURE' and o not in before['objects']][0]
sact = src.animation_data.action
print("SOURCE", src.name, sact.name, sact.frame_range[:], "fps", src_fps)

# ---- the rigs must match: bone-local rest frames (rotation) and bone lengths
worst_r, worst_l = 0.0, 0.0
for n in bones:
    bh, bs = arm.data.bones[n], src.data.bones[n]
    lh = bh.matrix_local if bh.parent is None else bh.parent.matrix_local.inverted() @ bh.matrix_local
    ls = bs.matrix_local if bs.parent is None else bs.parent.matrix_local.inverted() @ bs.matrix_local
    if bh.parent is not None:
        worst_r = max(worst_r, lh.to_quaternion().rotation_difference(ls.to_quaternion()).angle)
        worst_l = max(worst_l, abs(bh.length - bs.length * 0.01))
print("REST MATCH: max local rotation diff %.4f deg, max length diff %.4f m" % (math.degrees(worst_r), worst_l))

# ---- sample the source
def src_frame(u):
    """FBX frame at cycle phase u."""
    return SRC_F0 + SRC_N * (u % 1.0)

def set_frame(f):
    sc.frame_set(int(math.floor(f)), subframe=f - math.floor(f))

set_frame(SRC_F0)
h0 = src.matrix_world @ src.pose.bones[P + 'Hips'].head
set_frame(SRC_F0 + SRC_N)
h1 = src.matrix_world @ src.pose.bones[P + 'Hips'].head
travel = h1 - h0
print("STRIDE %.4f m per cycle (%.3f s at %d fps) -> natural speed %.3f m/s; drift x %.4f z %.4f" % (
    -travel.y, SRC_N / src_fps, src_fps, -travel.y / (SRC_N / src_fps), travel.x, travel.z))
# loop check: the local pose at the cycle's end matches its start
set_frame(SRC_F0)
qa = {n: src.pose.bones[n].matrix_basis.to_quaternion() for n in bones}
set_frame(SRC_F0 + SRC_N)
qb = {n: src.pose.bones[n].matrix_basis.to_quaternion() for n in bones}
print("LOOP max rot diff %.3f deg" % max(math.degrees(qa[n].rotation_difference(qb[n]).angle) for n in bones))

hrest = arm.data.bones[P + 'Hips']
frames = list(range(1, N + 2))  # 1..23
pose = {}
for k in frames:
    u = (k - 1) / N
    f = src_frame(u)
    set_frame(f)
    q = {n: src.pose.bones[n].matrix_basis.to_quaternion().normalized() for n in bones}
    head = src.matrix_world @ src.pose.bones[P + 'Hips'].head
    head = head - travel * ((f - SRC_F0) / SRC_N)  # in place
    pose[k] = (q, head)

# ---- remove the FBX's data
for key, old in before.items():
    coll = getattr(bpy.data, key)
    for d in [d for d in coll if d not in old]:
        coll.remove(d)

# ---- write "running"
if 'running' in bpy.data.actions:
    bpy.data.actions.remove(bpy.data.actions['running'])
act = bpy.data.actions.new('running')
act.use_fake_user = True
slot = act.slots.new('OBJECT', "wanderer_rig")
arm.animation_data.action = act
arm.animation_data.action_slot = slot
for pb in arm.pose.bones:
    pb.rotation_mode = 'QUATERNION'
r3 = hrest.matrix_local.to_3x3()
for k in frames:
    q, head = pose[k]
    for n in bones:
        arm.pose.bones[n].rotation_quaternion = q[n]
    arm.pose.bones[P + 'Hips'].location = r3.inverted() @ (head - hrest.head_local)
    for n in bones:
        arm.pose.bones[n].keyframe_insert('rotation_quaternion', frame=k, group=n)
    arm.pose.bones[P + 'Hips'].keyframe_insert('location', frame=k, group=P + 'Hips')
bpy.context.view_layer.update()

# ---- steadier neck and head
rest = {b.name: b.matrix_local.to_3x3() for b in arm.data.bones}

def ypr(m3, name):
    d = m3.normalized() @ rest[name].inverted()
    e = d.to_euler('YXZ')  # R = Rz(yaw) Rx(pitch) Ry(roll)
    return e.z, e.x, e.y

M = {}
for k in frames:
    sc.frame_set(k)
    M[k] = {n: arm.pose.bones[n].matrix.copy() for n in bones}
cyc = frames[:-1]
for short, (ky, kr) in CALM.items():
    n = P + short
    v = [ypr(M[k][n].to_3x3(), n) for k in cyc]
    my, mr = sum(a[0] for a in v) / len(v), sum(a[2] for a in v) / len(v)
    print("CALM %-5s yaw %.1f..%.1f roll %.1f..%.1f (deg) -> kept %.2f / %.2f" % (
        short, math.degrees(min(a[0] for a in v)), math.degrees(max(a[0] for a in v)),
        math.degrees(min(a[2] for a in v)), math.degrees(max(a[2] for a in v)), ky, kr))
    for k in frames:
        y, p, r = ypr(M[k][n].to_3x3(), n)
        M[k][n] = (Euler((p, (r - mr) * kr, (y - my) * ky), 'YXZ').to_matrix() @ rest[n]).to_4x4()
for k in frames:
    sc.frame_set(k)
    for short in CALM:  # parents first
        n = P + short
        pb = arm.pose.bones[n]
        m = M[k][n].copy()
        m.translation = pb.matrix.translation
        pb.matrix = m
        bpy.context.view_layer.update()
        pb.keyframe_insert('rotation_quaternion', frame=k, group=n)

# ---- soften the end of the arms' back swing
def arm_pitch(side, f):
    """The upper arm's angle behind straight down, in the chest's frame about its side axis (deg);
    and that axis in armature space."""
    sc.frame_set(f)
    ch = arm.pose.bones[P + 'Spine2'].matrix.to_3x3().normalized() @ arm.data.bones[P + 'Spine2'].matrix_local.to_3x3().inverted()
    a = arm.pose.bones[P + side + 'Arm']
    d = ch.inverted() @ (a.tail - a.head).normalized()   # rest-chest frame: -z down, +y back
    return math.degrees(math.atan2(d.y, -d.z)), ch @ Vector((1, 0, 0))

if BACK > 0.0:
    for side in ('Left', 'Right'):
        ang = {f: arm_pitch(side, f)[0] for f in frames}
        top, low = max(ang.values()), min(ang.values())
        knee = top - (top - low) * BACK_KNEE
        span = top - knee
        print("ARM %s swing %.1f .. %.1f deg (back +), limit from %.1f" % (side, low, top, knee))
        for f in frames:
            a0 = ang[f]
            if a0 <= knee:
                continue
            x = (a0 - knee) / span        # 0..1 up to the peak
            cut = BACK * x * x * (3 - 2 * x) * x  # eases in, reaches BACK at the peak
            sc.frame_set(f)
            _a, axis = arm_pitch(side, f)
            pb = arm.pose.bones[P + side + 'Arm']
            m = pb.matrix.copy()
            r = (Quaternion(axis, math.radians(-cut)).to_matrix() @ m.to_3x3()).to_4x4()
            r.translation = m.translation
            pb.matrix = r
            bpy.context.view_layer.update()
            pb.keyframe_insert('rotation_quaternion', frame=f, group=pb.name)
        print("ARM %s after: peak %.1f" % (side, max(arm_pitch(side, f)[0] for f in frames)))

# ---- linear keys, quaternion continuity
cb = anim_utils.action_get_channelbag_for_slot(act, slot)
byb = {}
for fc in cb.fcurves:
    for kp in fc.keyframe_points:
        kp.interpolation = 'LINEAR'
    if fc.data_path.endswith('rotation_quaternion'):
        byb.setdefault(fc.data_path, [None] * 4)[fc.array_index] = fc
for fcs in byb.values():
    prev = None
    for i in range(len(fcs[0].keyframe_points)):
        q = Quaternion([fcs[c].keyframe_points[i].co.y for c in range(4)])
        if prev is not None and q.dot(prev) < 0:
            q = -q
            for c in range(4):
                fcs[c].keyframe_points[i].co.y = q[c]
        prev = q
    for fc in fcs:
        fc.update()
act.frame_range = (1, N + 1)
act.use_frame_range = True

# ---- report: feet (for the game's ground drop and phase), and the loop
for k in frames:
    sc.frame_set(k)
    pb = arm.pose.bones
    print("RUN F%2d ph%.3f H z%.3f  L(%.3f %.3f %.3f) toe z%.3f  R(%.3f %.3f %.3f) toe z%.3f" % (
        k, (k - 1) / N, pb[P + 'Hips'].head.z, *pb[P + 'LeftFoot'].head, pb[P + 'LeftToeBase'].head.z,
        *pb[P + 'RightFoot'].head, pb[P + 'RightToeBase'].head.z))

idle = bpy.data.actions['idle']
arm.animation_data.action = idle
arm.animation_data.action_slot = idle.slots[0]
if dry:
    sys.exit(0)
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
if export:
    bpy.ops.export_scene.gltf(filepath=export, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                              export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                              export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("DONE")
