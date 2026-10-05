# Builds the rigged Shackled with his clips (Blender 5.2, headless).
# blender -b --python build.py -- OUT.glb
# Reads ../mixamo/shackled-walk.fbx (Mixamo "Mutant Walking", with root motion, rigged by Mixamo from the Meshy remesh
# "Ironbound Colossus", 99k faces) and ../shackled-color.png, ../shackled-normal.png (that remesh's 4K maps: the FBX
# carries no texture).
#  - Meter scale: the FBX rig is turned 90 degrees and scaled 0.01, but unlike the zombie's its units are already
#    metres (the model went to Mixamo as a Blender FBX in metres, read there as centimetres): the 0.01 is dropped. Rig
#    `shackled_rig`, mesh `shackled`. He is built at the model's own height (about 1.9 m); the game scales him
#    (shackled.gd SIZE).
#  - His fingers hold still (their rest pose, the hand as modelled) in every clip. Meshy made his fingers partly joined,
#    and the walk curls each finger joint 40 to 60 degrees: the skin between them stretched and melted, and the wrist
#    chains (weighted partly to the fingers) were pulled into his palms (the user saw it, 2026-10-03). Held still,
#    the hands keep their shape.
#  - `walk` loops. Its forward travel (a linear trend over the loop) is taken out: he walks in place and the game
#    moves him. It prints STRIDE: the metres per loop and the speed the game needs at this build's size (shackled.gd
#    WALK_CLIP_SPEED, times its scale), and, to check it, how fast his planted foot then slides back under him.
#  - `hit` (../mixamo/shackled-hit.fbx, Mixamo "Standing React Small From Left"): only his torso and head (TORSO: the
#    user's call), so the game can lay the flinch over whatever the rest of him is doing (shackled.gd _flinch). The
#    source's slow start is cut: the clip starts HIT_LEAD frames before the snap (the first frame the torso turns
#    faster than HIT_SNAP of its fastest). It prints HIT: the length, and IMPACT, the time of the snap's fastest
#    frame (the "struck" pose the game jumps to: shackled.gd HIT_IMPACT).
import bpy, math, os, sys
from mathutils import Matrix, Quaternion, Vector

OUT = sys.argv[sys.argv.index('--') + 1]
HERE = os.path.dirname(os.path.abspath(__file__))
MIX = os.path.join(HERE, "..", "mixamo")
HIPS = 'mixamorig:Hips'
TORSO = ['mixamorig:' + n for n in ('Spine', 'Spine1', 'Spine2', 'Neck', 'Head')]
HIT_SNAP = 0.25  # of the torso's fastest turn per frame: the snap has started
HIT_LEAD = 2     # frames kept before that


def is_finger(name):
    n = name.replace("mixamorig:", "")
    return "Hand" in n and n not in ("LeftHand", "RightHand")

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def import_fbx(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(MIX, name))
    new = set(bpy.data.objects) - before
    arm = next(o for o in new if o.type == 'ARMATURE')
    return arm, [o for o in new if o is not arm]


# ---- the target rig: at meter scale, no object turn
arm, extra = import_fbx("shackled-walk.fbx")
fps = sc.render.fps
mesh = next(o for o in extra if o.type == 'MESH')
arm.scale = (1.0, 1.0, 1.0)  # (its units are metres already: see above)
bpy.context.view_layer.update()
mw = mesh.matrix_world.copy()
mesh.parent = None
mesh.matrix_world = mw
bpy.ops.object.select_all(action='DESELECT')
for o in (mesh, arm):
    o.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
mesh.parent = arm
mesh.matrix_parent_inverse = Matrix.Identity(4)
for m in mesh.modifiers:
    if m.type == 'ARMATURE':
        m.object = arm
arm.name = arm.data.name = "shackled_rig"
mesh.name = mesh.data.name = "shackled"
arm.animation_data.action = None
bones = [b.name for b in arm.data.bones]
hips_rest = arm.data.bones[HIPS].matrix_local

# the source: a second copy at FBX scale, only sampled
walk_arm, extra = import_fbx("shackled-walk.fbx")
for o in extra:
    bpy.data.objects.remove(o)


def sample(src, f):
    """Per bone (location in metres, rotation) of the source rig at frame f, plus the hips' place in the target's
    armature space."""
    sc.frame_set(f)
    pose = {}
    for n in bones:
        loc, rot, _ = src.pose.bones[n].matrix_basis.decompose()
        pose[n] = (loc, rot)
    hl, hr = pose[HIPS]
    hips = (hips_rest @ Matrix.LocRotScale(hl, hr, None)).translation
    return pose, hips


act = walk_arm.animation_data.action
f0, f1 = (int(f) for f in act.frame_range)
frames = [sample(walk_arm, f) for f in range(f0, f1 + 1)]
travel = frames[-1][1] - frames[0][1]
travel.z = 0.0
n = len(frames) - 1
walk = bpy.data.actions.new("walk")
walk.use_fake_user = True
arm.animation_data_create()
arm.animation_data.action = walk
for pb in arm.pose.bones:
    pb.rotation_mode = 'QUATERNION'
for i, (pose, _) in enumerate(frames):
    for name in bones:
        loc, rot = pose[name]
        pb = arm.pose.bones[name]
        if is_finger(name):
            loc, rot = Vector((0.0, 0.0, 0.0)), Quaternion()  # (held still: see above)
        if name == HIPS:
            m = hips_rest @ Matrix.LocRotScale(loc, rot, None)
            m.translation -= travel * (i / n)
            loc = (hips_rest.inverted() @ m).translation
        pb.location = loc
        pb.rotation_quaternion = rot
        pb.keyframe_insert("location", frame=i + 1)
        pb.keyframe_insert("rotation_quaternion", frame=i + 1)
for sl in walk.slots:
    sl.name_display = "shackled_rig"
bpy.data.objects.remove(walk_arm)
for a in list(bpy.data.actions):
    if a.name != "walk":
        bpy.data.actions.remove(a)
sc.frame_start, sc.frame_end = 1, n + 1

# ---- the stride: the planted foot's speed back under him (forward is -Y)
feet = ('mixamorig:LeftToeBase', 'mixamorig:RightToeBase')
track = {f: [] for f in feet}
for i in range(n + 1):
    sc.frame_set(i + 1)
    for f in feet:
        track[f].append(arm.pose.bones[f].head.copy())
low = min(p.z for f in feet for p in track[f])
speeds = []
for f in feet:
    for i in range(n):
        a, b = track[f][i], track[f][i + 1]
        if max(a.z, b.z) < low + 0.02:  # on the ground
            speeds.append((b.y - a.y) * fps)  # backward is +Y
speed = sum(speeds) / len(speeds)
top = max(v.co.z for v in mesh.data.vertices)
print("STRIDE walk %.4f m per loop (%.3f s at %d fps) -> speed %.4f m/s; forward is -Y: %.4f, side drift %.4f; "
      "planted foot slides back %.4f m/s (%d samples); height %.3f m"
      % (travel.length, n / fps, fps, travel.length * fps / n, -travel.y, travel.x, speed, len(speeds), top))

# ---- the hit: torso and head only
hit_arm, extra = import_fbx("shackled-hit.fbx")
for o in extra:
    bpy.data.objects.remove(o)
hit_src = hit_arm.animation_data.action
f0, f1 = (int(f) for f in hit_src.frame_range)
hit_frames = [sample(hit_arm, f)[0] for f in range(f0, f1 + 1)]
gaps = [0.0] + [sum(hit_frames[i][b][1].rotation_difference(hit_frames[i - 1][b][1]).angle for b in TORSO)
                for i in range(1, len(hit_frames))]
snap = next(i for i, g in enumerate(gaps) if g > HIT_SNAP * max(gaps))
cut = max(0, snap - HIT_LEAD)
hit_frames = hit_frames[cut:]
impact = max(range(1, len(hit_frames)), key=lambda i: gaps[cut + i])
far = max(sum(p[b][1].rotation_difference(hit_frames[0][b][1]).angle for b in TORSO) for p in hit_frames)
end = sum(hit_frames[-1][b][1].rotation_difference(hit_frames[0][b][1]).angle for b in TORSO)
hit = bpy.data.actions.new("hit")
hit.use_fake_user = True
arm.animation_data.action = hit
for i, pose in enumerate(hit_frames):
    for name in TORSO:
        pb = arm.pose.bones[name]
        pb.rotation_quaternion = pose[name][1]
        pb.keyframe_insert("rotation_quaternion", frame=i + 1)
for sl in hit.slots:
    sl.name_display = "shackled_rig"
bpy.data.objects.remove(hit_arm)
bpy.data.actions.remove(hit_src)
for pb in arm.pose.bones:
    pb.rotation_quaternion = Quaternion()
print("HIT source frames %d..%d: %.3f s (the source's first %.3f s cut); IMPACT at %.3f s; the torso turns up to "
      "%.0f deg from its first pose (summed over %d bones), ends %.0f deg from it"
      % (f0 + cut, f1, (len(hit_frames) - 1) / fps, cut / fps, impact / fps, math.degrees(far), len(TORSO),
         math.degrees(end)))

# ---- his maps
mat = bpy.data.materials.new("shackled")
mat.use_nodes = True
nt = mat.node_tree
bsdf = next(nd for nd in nt.nodes if nd.type == 'BSDF_PRINCIPLED')
col = bpy.data.images.load(os.path.join(HERE, "..", "shackled-color.png")); col.name = "shackled_color"
nrm = bpy.data.images.load(os.path.join(HERE, "..", "shackled-normal.png")); nrm.name = "shackled_normal"
nrm.colorspace_settings.name = 'Non-Color'
tc = nt.nodes.new('ShaderNodeTexImage'); tc.image = col
nt.links.new(tc.outputs['Color'], bsdf.inputs['Base Color'])
tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = nrm
nm = nt.nodes.new('ShaderNodeNormalMap')
nt.links.new(tn.outputs['Color'], nm.inputs['Color'])
nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
bsdf.inputs['Metallic'].default_value = 0.0
bsdf.inputs['Roughness'].default_value = 0.9
mesh.data.materials.clear()
mesh.data.materials.append(mat)
for img in (col, nrm):
    img.pack()

# ---- the chest chain, rebuilt (chain.py)
sys.path.insert(0, HERE)
import chain
chain.rebuild(arm, mesh, col, HERE)

arm.animation_data.action = walk
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                          export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                          export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("SAVED", OUT)
