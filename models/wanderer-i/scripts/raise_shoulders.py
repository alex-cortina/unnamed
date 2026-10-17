# Raises the wanderer's shoulder joints (the user's call, 2026-10-16: "the shoulders are still too low"; measured: the
# upper arm 21 cm from joint to elbow, about 30 cm on a body this tall, and the joint about 12 cm under the shoulder's
# top, about 5 cm normally). The collarbones (Left/RightShoulder) and the arm joints (Left/RightArm's heads, which are
# the collarbones' tails) go up RAISE; the elbows stay. The skin keeps its weights (same bone names); at rest nothing
# moves. Renders the same poses before and after, from the front, close up.
#   blender -b wanderer-i.blend --python scripts/raise_shoulders.py -- OUT.blend PICS_DIR
# Done once, at 0.11: wanderer-i.blend has the raised joints since 2026-10-16 (the user: "this looks so much better").
# Run on it again, it raises them again.
import bpy, sys, os, math
from mathutils import Vector, Matrix, Quaternion

out_blend, pics = sys.argv[sys.argv.index("--") + 1:][:2]
RAISE = 0.11  # (0.12 pulled the cloak's shoulder strips up beside his head with both arms raised: the user's pick, 11)
# (first 0.06: the cloak still dipped between his neck and a raised arm, the user saw, and the joint was
              # still 10.5 cm under the shoulder's top; 0.09 put it 7.5 cm under, the upper arm 30 cm, a real body's;
              # then the user: "a little bit higher": 0.12, 4.5 cm under, a style choice)
M = "mixamorig:"
os.makedirs(pics, exist_ok=True)
rig = bpy.data.objects["wanderer_rig"]
sc = bpy.context.scene

# ---- the view: from the front (he faces -Y), close on his chest and shoulders; a sun; small pictures
cam_data = bpy.data.cameras.new("front")
cam_data.type = 'ORTHO'
cam_data.ortho_scale = 1.15
cam = bpy.data.objects.new("front", cam_data)
sc.collection.objects.link(cam)
cam.location = (0.0, -3.0, 1.33)
cam.rotation_euler = (math.radians(90), 0, 0)
sc.camera = cam
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN'))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(-20), math.radians(-25))
sc.collection.objects.link(sun)
sc.render.resolution_x, sc.render.resolution_y = 520, 520
sc.render.film_transparent = False
sc.render.image_settings.file_format = 'PNG'
for o in bpy.data.objects:  # (only him)
    if o.type == 'CAMERA' and o is not cam:
        o.hide_render = True

if rig.animation_data is None:
    rig.animation_data_create()


def clear():
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix()


def raise_arms(deg):
    """Both arms swung out and up `deg` from hanging, in the body's side plane."""
    clear()
    for side, sgn in (("Left", 1), ("Right", -1)):
        pb = rig.pose.bones[M + side + "Arm"]
        bpy.context.view_layer.update()
        q = Quaternion((0, 1, 0), math.radians(-deg * sgn))  # (about the forward axis)
        m = pb.matrix.copy()
        loc = m.translation.copy()
        pb.matrix = Matrix.Translation(loc) @ q.to_matrix().to_4x4() @ Matrix.Translation(-loc) @ m
        bpy.context.view_layer.update()


def clip(name, frame):
    clear()
    rig.animation_data.action = bpy.data.actions[name]
    sc.frame_set(frame)


POSES = [
    ("rest", lambda: clear()),
    ("idle", lambda: clip("idle", 1)),
    ("arms_out_60", lambda: raise_arms(60)),
    ("arms_up_150", lambda: raise_arms(150)),
    ("cast", lambda: clip("cast_quick", 14)),
    ("slash", lambda: clip("slash_1", 22)),
]


def render_all(tag):
    for name, setup in POSES:
        setup()
        bpy.context.view_layer.update()
        sc.render.filepath = os.path.join(pics, "%s_%s.png" % (name, tag))
        bpy.ops.render.render(write_still=True)


render_all("before")

# ---- the raise
bpy.context.view_layer.objects.active = rig
clear()
bpy.ops.object.mode_set(mode='EDIT')
eb = rig.data.edit_bones
for side in ("Left", "Right"):
    sh = eb[M + side + "Shoulder"]
    arm = eb[M + side + "Arm"]
    sh.head.z += RAISE
    sh.tail.z += RAISE  # (= the arm's head: connected)
    print("RAISED %s: arm joint z %.3f, upper arm %.1f cm" % (side, arm.head.z, (arm.tail - arm.head).length * 100))
bpy.ops.object.mode_set(mode='OBJECT')

render_all("after")
for o in (cam, sun):
    bpy.data.objects.remove(o)
bpy.ops.wm.save_as_mainfile(filepath=out_blend, copy=True)
print("SAVED", out_blend)
