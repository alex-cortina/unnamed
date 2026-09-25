# blender -b wanderer-mixamo.blend --python slash.py -- OUT.blend [--export GLB] [--dry]
# Makes the sword combo "slash_1", "slash_2", ... from Mixamo's "Sword And Shield Slash"
# (mixamo/wanderer-sword-slash.fbx: the same Mixamo rig, 60 fps, 213 frames, one combo of swings with the
# sword in the right hand; it ends in its first frame, so it loops). Old slash_* actions are replaced
# (safe to run again); the other clips stay.
#  - Root motion: the FBX walks 2.3 m forward over the combo. The hips' horizontal place (x, y) is held at
#    the first frame's; their height and every bone's rotation stay the FBX's. (The game only takes the upper
#    body from these clips: spine, neck, head and the right arm. Its legs stay the locomotion's.)
#  - Swings: the right hand's speed (in place, smoothed over 5 frames). A strike is a peak above PEAK of the
#    fastest one. Each swing ends at the first dip in that speed after its strike (once below HALF of its
#    peak): its short recover. The next swing starts on that same frame, so the clips chain end to start.
#    The first swing starts at the FBX's first frame and the last one runs to its end (Mixamo's ready stance,
#    sword up: the loop point), so the last chains back into the first too.
#  - Keys: one per FBX frame, so the fast strikes keep every frame. The blend runs at 24 fps and glTF keys
#    are whole frames, so each clip is stored KEY_RATE (60 / 24 = 2.5) times slower than it plays: the game
#    plays it at KEY_RATE times its speed factor (wanderer_model_h.gd SLASH_KEY_RATE, SLASH_SPEED).
# It prints SWING lines: FBX frames, natural length, and at the game's speed (--speed, default 1.6) the
# length and the time of the strike's peak.
import bpy, sys, math, os
from mathutils import Vector, Quaternion
from bpy_extras import anim_utils

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]
export = args[args.index('--export') + 1] if '--export' in args else None
dry = '--dry' in args
SPEED = float(args[args.index('--speed') + 1]) if '--speed' in args else 1.6
FBX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mixamo", "wanderer-sword-slash.fbx")
P = 'mixamorig:'
PEAK = 0.6    # a strike: a hand speed peak above this share of the fastest
HALF = 0.5    # a swing's recover ends at the first dip after its speed falls below this share of its peak
SMOOTH = 2    # frames each side

sc = bpy.context.scene
arm = bpy.data.objects['wanderer_rig']
bones = [b.name for b in arm.data.bones]  # parents first
hrest = arm.data.bones[P + 'Hips']

# ---- bring in the FBX
before = {k: set(getattr(bpy.data, k)) for k in ('objects', 'meshes', 'armatures', 'actions', 'materials', 'images', 'textures')}
fps_keep = sc.render.fps
bpy.ops.import_scene.fbx(filepath=FBX)
SRC_FPS = sc.render.fps
sc.render.fps = fps_keep
KEY_RATE = SRC_FPS / fps_keep
src = [o for o in bpy.data.objects if o.type == 'ARMATURE' and o not in before['objects']][0]
sact = src.animation_data.action
F0, F1 = int(sact.frame_range[0]), int(sact.frame_range[1])
print("SOURCE", sact.name, (F0, F1), "fps", SRC_FPS, "-> stored %.2fx slower (KEY_RATE)" % KEY_RATE)
worst = 0.0
for n in bones:
    bh, bs = arm.data.bones[n], src.data.bones[n]
    if bh.parent is not None:
        lh = bh.parent.matrix_local.inverted() @ bh.matrix_local
        ls = bs.parent.matrix_local.inverted() @ bs.matrix_local
        worst = max(worst, lh.to_quaternion().rotation_difference(ls.to_quaternion()).angle)
print("REST MATCH: max local rotation diff %.4f deg" % math.degrees(worst))

# ---- sample every frame: local rotations, the hips' place, the right hand (in place)
frames = list(range(F0, F1 + 1))
rot, hips, hand = {}, {}, {}
for f in frames:
    sc.frame_set(f)
    rot[f] = {n: src.pose.bones[n].matrix_basis.to_quaternion().normalized() for n in bones}
    hips[f] = src.matrix_world @ src.pose.bones[P + 'Hips'].head
    hand[f] = src.matrix_world @ src.pose.bones[P + 'RightHand'].head
h0 = hips[F0].copy()
travel = hips[F1] - h0
print("TRAVEL removed: %.3f m forward, %.3f m sideways (over the combo)" % (-travel.y, travel.x))

for key, old in before.items():
    coll = getattr(bpy.data, key)
    for d in [d for d in coll if d not in old]:
        coll.remove(d)

# ---- find the swings
local = {f: hand[f] - Vector((hips[f].x, hips[f].y, 0.0)) for f in frames}
raw = {f: 0.0 if f == F0 else (local[f] - local[f - 1]).length * SRC_FPS for f in frames}
raw[F0] = raw[F0 + 1]
speed = {}
for f in frames:
    w = [raw[g] for g in range(max(F0, f - SMOOTH), min(F1, f + SMOOTH) + 1)]
    speed[f] = sum(w) / len(w)
top = max(speed.values())
peaks = [f for f in frames[1:-1] if speed[f] >= PEAK * top and speed[f] >= speed[f - 1] and speed[f] > speed[f + 1]]
bounds = [F0]
for p in peaks[:-1]:
    f = p
    while speed[f] > HALF * speed[p]:
        f += 1
    while speed[f + 1] < speed[f]:
        f += 1
    bounds.append(f)
bounds.append(F1)
swings = list(zip(bounds[:-1], bounds[1:]))

# ---- the hips, in place
r3i = hrest.matrix_local.to_3x3().inverted()


def hips_loc(f):
    h = hips[f]
    return r3i @ (Vector((h0.x, h0.y, h.z)) - hrest.head_local)


# ---- write slash_1 .. slash_N
for a in [a for a in bpy.data.actions if a.name.startswith('slash_')]:
    bpy.data.actions.remove(a)
for pb in arm.pose.bones:
    pb.rotation_mode = 'QUATERNION'
for i, (a, b) in enumerate(swings):
    name = 'slash_%d' % (i + 1)
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    slot = act.slots.new('OBJECT', "wanderer_rig")
    arm.animation_data.action = act
    arm.animation_data.action_slot = slot
    for f in range(a, b + 1):
        k = 1 + f - a
        for n in bones:
            arm.pose.bones[n].rotation_quaternion = rot[f][n]
            arm.pose.bones[n].keyframe_insert('rotation_quaternion', frame=k, group=n)
        arm.pose.bones[P + 'Hips'].location = hips_loc(f)
        arm.pose.bones[P + 'Hips'].keyframe_insert('location', frame=k, group=P + 'Hips')
    cb = anim_utils.action_get_channelbag_for_slot(act, slot)
    byb = {}
    for fc in cb.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = 'LINEAR'
        if fc.data_path.endswith('rotation_quaternion'):
            byb.setdefault(fc.data_path, [None] * 4)[fc.array_index] = fc
    for fcs in byb.values():
        prev = None
        for j in range(len(fcs[0].keyframe_points)):
            q = Quaternion([fcs[c].keyframe_points[j].co.y for c in range(4)])
            if prev is not None and q.dot(prev) < 0:
                q = -q
                for c in range(4):
                    fcs[c].keyframe_points[j].co.y = q[c]
            prev = q
        for fc in fcs:
            fc.update()
    act.frame_range = (1, 1 + b - a)
    act.use_frame_range = True
    natural = (b - a) / SRC_FPS
    peak = [p for p in peaks if a <= p <= b][0]
    print("SWING %s: FBX frames %d..%d, %.3f s natural; at %.1fx: %.3f s, strike peak at %.3f s (hand %.1f m/s)" % (
        name, a, b, natural, SPEED, natural / SPEED, (peak - a) / SRC_FPS / SPEED, speed[peak]))

# the chain: each clip's last frame is the next one's first (and the last one's end is the first one's start)
qa = rot[F0]
qb = rot[F1]
print("LOOP (last frame vs first) max rot diff %.3f deg" % max(math.degrees(qa[n].rotation_difference(qb[n]).angle) for n in bones))

arm.location = (0, 0, 0)
for pb in arm.pose.bones:
    pb.location = (0, 0, 0)
    pb.rotation_quaternion = (1, 0, 0, 0)
idle = bpy.data.actions['idle']
arm.animation_data.action = idle
arm.animation_data.action_slot = idle.slots[0]
sc.frame_set(1)
if dry:
    sys.exit(0)
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
if export:
    bpy.ops.export_scene.gltf(filepath=export, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                              export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                              export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("DONE")
