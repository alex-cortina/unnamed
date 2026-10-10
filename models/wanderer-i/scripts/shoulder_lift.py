# Lifts the shoulder joints to the real shoulders (Mixamo put them low: the arm joint at 1.425 m, 21 cm above the
# elbow; the armpit is at 1.38 m and the top of the shoulder under the cloak at 1.57 m, measured 2026-10-09).
#   blender -b wanderer-i.blend --python shoulder_lift.py -- OUT.blend [JOINT_Z]
# Each upper arm's top point moves up along the arm's own line to JOINT_Z (default 1.50 m); the elbow stays, so the
# upper arm keeps its direction (its clips and the game's arm aims do not change) and grows to its true length. The
# collarbone's start moves up as far. Mesh and skin weights stay as they are: only the turning points move.
# The collarbone's turn at rest changes, so its clip keys are turned to match: the body moves in each frame as before
# (new key = C^-1 * old key * C, C = old rest^-1 * new rest; a linear map, so it is exact between keys too).
import bpy, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
out = argv[0]
joint_z = float(argv[1]) if len(argv) > 1 else 1.50
P = "mixamorig:"

arm = bpy.data.objects["wanderer_rig"]
A = arm.matrix_world
assert all(abs(A[i][j] - (1.0 if i == j else 0.0)) < 1e-6 for i in range(3) for j in range(3)), "rig is turned or scaled"
z_local = joint_z - A.translation.z

old_rest = {s: arm.data.bones[P + s + "Shoulder"].matrix_local.to_quaternion() for s in ("Left", "Right")}

bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
for s in ("Left", "Right"):
    up = arm.data.edit_bones[P + s + "Arm"]
    sh = arm.data.edit_bones[P + s + "Shoulder"]
    head, elbow = up.head.copy(), up.tail.copy()
    line = (head - elbow).normalized()
    new_head = head + line * ((z_local - head.z) / line.z)
    dz = new_head.z - head.z
    up.head = new_head          # connected: the collarbone's tip follows
    sh.head = sh.head + Vector((0, 0, dz))
    print("SHOULDER_LIFT %s arm joint %s -> %s (up %.1f cm), upper arm %.3f -> %.3f m"
          % (s, tuple(round(c, 3) for c in head), tuple(round(c, 3) for c in new_head), 100 * dz,
             (head - elbow).length, (new_head - elbow).length))
bpy.ops.object.mode_set(mode='OBJECT')

conj = {}
for s in ("Left", "Right"):
    new_rest = arm.data.bones[P + s + "Shoulder"].matrix_local.to_quaternion()
    c = old_rest[s].inverted() @ new_rest
    conj[P + s + "Shoulder"] = c
    print("SHOULDER_LIFT %s collarbone rest turned %.1f degrees" % (s, c.angle * 57.2958))
    assert arm.pose.bones[P + s + "Shoulder"].rotation_mode == 'QUATERNION'


def channelbags(action):
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                yield bag


for action in bpy.data.actions:
    for bag in channelbags(action):
        for bone, c in conj.items():
            path = 'pose.bones["%s"].rotation_quaternion' % bone
            fcs = [bag.fcurves.find(path, index=i) for i in range(4)]
            if not any(fcs):
                continue
            assert all(fcs), "%s: %s has only some quaternion channels" % (action.name, bone)
            f0, f1 = (int(round(f)) for f in action.frame_range)
            from mathutils import Quaternion
            keys = []
            prev = None
            for f in range(f0, f1 + 1):
                q = Quaternion([fc.evaluate(f) for fc in fcs])
                q = c.inverted() @ q @ c
                if prev is not None and q.dot(prev) < 0:
                    q.negate()
                prev = q
                keys.append((f, q))
            for i, fc in enumerate(fcs):
                fc.keyframe_points.clear()
                fc.keyframe_points.add(len(keys))
                for k, (f, q) in enumerate(keys):
                    kp = fc.keyframe_points[k]
                    kp.co = (f, q[i])
                    kp.interpolation = 'LINEAR'
                fc.update()
            print("SHOULDER_LIFT %-16s %-24s %d keys" % (action.name, bone, len(keys)))

bpy.ops.wm.save_as_mainfile(filepath=out)
print("SHOULDER_LIFT saved", out)
