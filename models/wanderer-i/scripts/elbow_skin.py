# The elbows bend round (the user, 2026-10-16, the boulder lift's raised arm: "Do you see the arm shape here at the
# elbow? ... Can you please help me fix that?"). Measured: Meshy's skin shared the upper arm and forearm half and half
# 7 cm above the elbow joint, and the joint itself 95% the forearm, so a bent elbow folded to a sharp corner, the end of
# the upper arm dragged along with the forearm and thinned. Now the arm's skin within REACH of each elbow (points
# whose weight is at least 90% the two arm bones) shares them by its place along the arm, the blend centred on the
# joint: smoothstep over +-W along the arm's middle direction. Other bones' weights are left as they are.
#   blender -b wanderer-i-cloak-follow.blend --python elbow_skin.py -- OUT.blend OUT.glb
import bpy, sys

args = sys.argv[sys.argv.index("--") + 1:]
OUT_BLEND, OUT_GLB = args[0], args[1]
P = "mixamorig:"
W = 0.05       # m: the blend reaches this far each side of the joint
REACH = 0.14   # m from the joint

rig = bpy.data.objects["wanderer_rig"]
body = bpy.data.objects["wanderer"]
RW = rig.matrix_world
M = body.matrix_world
changed = 0
for side in ("Left", "Right"):
    up = rig.data.bones[P + side + "Arm"]
    fo = rig.data.bones[P + side + "ForeArm"]
    sh = RW @ up.head_local
    el = RW @ fo.head_local
    wr = RW @ fo.tail_local
    gu = body.vertex_groups[P + side + "Arm"]
    gf = body.vertex_groups[P + side + "ForeArm"]
    n = ((el - sh).normalized() + (wr - el).normalized()).normalized()
    for v in body.data.vertices:
        p = M @ v.co
        if (p - el).length > REACH:
            continue
        wu = wf = tot = 0.0
        for g in v.groups:
            tot += g.weight
            if g.group == gu.index:
                wu = g.weight
            elif g.group == gf.index:
                wf = g.weight
        arm = wu + wf
        if tot <= 0.0 or arm / tot < 0.9:
            continue
        x = min(max(((p - el).dot(n) + W) / (2.0 * W), 0.0), 1.0)
        share = x * x * (3.0 - 2.0 * x)
        gu.add([v.index], arm * (1.0 - share), 'REPLACE')
        gf.add([v.index], arm * share, 'REPLACE')
        changed += 1
print("ELBOW points reweighted", changed)
bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
# the game's glb, as export.py
if rig.animation_data is None:
    rig.animation_data_create()
rig.animation_data.action = None
for pb in rig.pose.bones:
    pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                          export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                          export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("EXPORTED", OUT_GLB, len(bpy.data.actions), "clips")
