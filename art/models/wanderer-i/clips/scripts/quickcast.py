# blender -b ../../wanderer-i.blend --python quickcast.py -- OUT.blend [--export GLB] [--dry]
# Makes Lightning Bolt's cast "cast_quick" from Mixamo's quick cast (mixamo/wanderer-quickcast.fbx: the same rig,
# 60 fps, 62 frames: from a guard, the left fist jabs out forward, holds, and comes back). The game takes only the
# left arm from it (WandererSkinned.CAST_BONES), so only the left arm is keyed: the collarbone, arm, forearm, hand
# and fingers. Kept: FIRST..LAST (the wind-up, the jab and its hold; the slow return is cut, the game eases the arm back).
#  - Keys: one per FBX frame (stored KEY_RATE = 60 / 24 = 2.5 times slower than it plays, as slash.py does).
# It prints REACH: the first frame (and seconds in, at 1x) where the hand is out to 99% of its furthest, the zap's
# moment (wanderer_model_h.gd CAST_REACH).
import bpy, sys, math, os
from mathutils import Quaternion
from bpy_extras import anim_utils

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]
export = args[args.index('--export') + 1] if '--export' in args else None
dry = '--dry' in args
FBX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mixamo", "wanderer-quickcast.fbx")
P = 'mixamorig:'
FIRST, LAST = 1, 30  # 1: the guard (then the fist draws in, the wind-up, and jabs); 30: a short hold (the user: a long one looked stiff)
NAME = 'cast_quick'

sc = bpy.context.scene
arm = bpy.data.objects['wanderer_rig']
bones = [b.name for b in arm.data.bones if b.name.startswith(P + 'Left') and 'Leg' not in b.name
         and 'Foot' not in b.name and 'Toe' not in b.name and 'UpLeg' not in b.name]
print("BONES", len(bones), bones[:5])

before = {k: set(getattr(bpy.data, k)) for k in ('objects', 'meshes', 'armatures', 'actions', 'materials', 'images', 'textures')}
fps_keep = sc.render.fps
bpy.ops.import_scene.fbx(filepath=FBX)
SRC_FPS = sc.render.fps
sc.render.fps = fps_keep
KEY_RATE = SRC_FPS / fps_keep
src = [o for o in bpy.data.objects if o.type == 'ARMATURE' and o not in before['objects']][0]
sact = src.animation_data.action
print("SOURCE", sact.name, tuple(sact.frame_range), "fps", SRC_FPS, "KEY_RATE %.2f" % KEY_RATE)

frames = list(range(FIRST, LAST + 1))
rot, reach = {}, {}
for f in frames:
    sc.frame_set(f)
    rot[f] = {n: src.pose.bones[n].matrix_basis.to_quaternion().normalized() for n in bones}
    m = src.matrix_world
    hand = m @ src.pose.bones[P + 'LeftHand'].head
    chest = m @ src.pose.bones[P + 'Spine2'].head
    reach[f] = (hand - chest).length
for key, old in before.items():
    coll = getattr(bpy.data, key)
    for d in [d for d in coll if d not in old]:
        coll.remove(d)

for a in [a for a in bpy.data.actions if a.name == NAME]:
    bpy.data.actions.remove(a)
for pb in arm.pose.bones:
    pb.rotation_mode = 'QUATERNION'
act = bpy.data.actions.new(NAME)
act.use_fake_user = True
slot = act.slots.new('OBJECT', "wanderer_rig")
arm.animation_data.action = act
arm.animation_data.action_slot = slot
for f in frames:
    for n in bones:
        arm.pose.bones[n].rotation_quaternion = rot[f][n]
        arm.pose.bones[n].keyframe_insert('rotation_quaternion', frame=1 + f - FIRST, group=n)
cb = anim_utils.action_get_channelbag_for_slot(act, slot)
byb = {}
for fc in cb.fcurves:
    for kp in fc.keyframe_points:
        kp.interpolation = 'LINEAR'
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
act.frame_range = (1, 1 + LAST - FIRST)
act.use_frame_range = True
far = max(reach.values())
top = [f for f in frames if reach[f] >= 0.99 * far][0]
for f in frames:
    print("F%3d reach %.3f m%s" % (f, reach[f], "  <- REACH" if f == top else ""))
print("REACH frame %d: %.3f s in at 1x; clip %.3f s at 1x" % (top, (top - FIRST) / SRC_FPS, (LAST - FIRST) / SRC_FPS))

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
    arm.animation_data.action = None
    bpy.ops.export_scene.gltf(filepath=export, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                              export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                              export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("DONE")
