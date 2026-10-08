# Builds the rigged Shackled with his clips (Blender 5.2, headless).
# blender -b --python build.py -- OUT.glb
# Reads ../mixamo/shackled-walk.fbx (Mixamo "Mutant Walking", with root motion, rigged by Mixamo, 2026-10-08, from the
# Meshy model "The Shackled Colossus", 99k faces: its files are in ../colossus-meshy) and ../shackled-color.png,
# ../shackled-normal.png (that model's 4K maps: the FBX carries no texture).
#  - Meter scale: the FBX rig is turned 90 degrees and scaled 0.01, but unlike the zombie's its units are already
#    metres (the model went to Mixamo as a Blender FBX in metres, read there as centimetres): the 0.01 is dropped. Rig
#    `shackled_rig`, mesh `shackled`. He is built at the model's own height (about 1.9 m); the game scales him
#    (shackled.gd SIZE).
#  - His hands are cleaned where Mixamo's finger weights reach too far (hand.py): the left little finger held the chain
#    hanging from his wrist cuff, and the thumbs held points on the cuffs.
#  - His upper body is skinned again by Blender's own auto-rig (upper_body.py): Mixamo had his left shoulder cap follow
#    his neck and his left upper arm follow his forearm, and on both sides a raised arm tore the skin under it.
#  - His fingers hold still (their rest pose, the hand as modelled) in every clip. Meshy made his fingers partly joined,
#    and the walk curls each finger joint 40 to 60 degrees: the skin between them stretched and melted, and the wrist
#    chains (weighted partly to the fingers) were pulled into his palms (the user saw it, 2026-10-03). Held still,
#    the hands keep their shape.
#  - `walk` loops. Its forward travel (a linear trend over the loop) is taken out: he walks in place and the game
#    moves him. It prints STRIDE: the metres per loop and the speed the game needs at this build's size (shackled.gd
#    WALK_CLIP_SPEED, times its scale), and, to check it, how fast his planted foot then slides back under him.
#  - `hit` (../mixamo/shackled-hit.fbx, Mixamo "Standing React Small From Left"): his whole body (the user's call,
#    2026-10-06: a hit interrupts him), the hips held over their first place (no knockback: the user's call). The
#    source's slow start is cut: the clip starts HIT_LEAD frames before the snap (the first frame the torso turns
#    faster than HIT_SNAP of its fastest). It prints HIT: the length, IMPACT (the time of the snap's fastest frame:
#    the "struck" pose the game jumps to, shackled.gd HIT_IMPACT) and END (when the torso is back within HIT_SETTLED
#    of its first pose: the reaction is over by then, the rest is a slow settle; shackled.gd HIT_END).
#  - `punch` (../mixamo/shackled-punch.fbx, Mixamo "Right Hook", the user's pick, 2026-10-06): his whole body, the hips'
#    weight shift kept (it ends where it started; his feet stay planted). His right hand is a fist all through (the
#    user's call, 2026-10-06: "his fist should be clenched"; held open, as in the other clips, the punch read as a
#    slap; then "still all mangled"): his four fingers fold into the palm on bones fitted to his real fingers
#    (fingers.py: Mixamo's pointed 9 to 15 degrees off them and bent them at the wrong places: hooks and a ring), and
#    his thumb lies across the outside of them (fingers.thumb_turns: its tip brought there; on the new model, 2026-10-08,
#    the old fixed angles left it pointing up). His left hand stays as modelled. Three stages (the user's calls: "wind
#    that punch back up and really hold it there"): 1. the wind-up: the clip's own (0.15 s, to the fist furthest back),
#    slowed to PUNCH_WINDUP, blending into the loaded pose; 2. the hold: PUNCH_HOLD in the loaded pose, drawing a little
#    further back and trembling; 3. the swing: the clip's own from there, the loaded pose blending out over its first
#    PUNCH_RELEASE. The loaded pose (Claude's, the user's pick of two previews, 2026-10-06): the fist drawn straight back
#    behind him at head height, his shoulders turned away (the clip's own wind-up kept the fist low by his hip, hidden
#    by his body from the game's camera). The game stretches the hold to fit its timing (shackled.gd PUNCH_HIT), so it
#    prints PUNCH: COCK (the hold's start), SWING (its end), IMPACT (the fist straight ahead of him: the hit), LIVE (the
#    swing's fast part, from the moment the fist is out ahead of him: it hurts only then; drawn back behind him, it had
#    hit a player standing there), the fist's reach and height, at the model's size.
import bpy, math, os, sys
from mathutils import Matrix, Quaternion, Vector

OUT = sys.argv[sys.argv.index('--') + 1]
HERE = os.path.dirname(os.path.abspath(__file__))
MIX = os.path.join(HERE, "..", "mixamo")
HIPS = 'mixamorig:Hips'
TORSO = ['mixamorig:' + n for n in ('Spine', 'Spine1', 'Spine2', 'Neck', 'Head')]
HIT_SNAP = 0.25  # of the torso's fastest turn per frame: the snap has started
HIT_LEAD = 2     # frames kept before that
HIT_SETTLED = 0.3  # of the torso's furthest turn from its first pose: back within this, the reaction is over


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
sys.path.insert(0, HERE)
import fingers
import hand
import upper_body
hand.remap_right_hand(arm, mesh)
fingers.fit_fingers(arm, mesh)
hand.clean(arm, mesh, "Right")   # (after the fit: before it, the little finger's bones were still off it, and its tip
hand.clean(arm, mesh, "Left")    # was taken for stray and torn off into a spike)
upper_body.rebuild(arm, mesh)
bones = [b.name for b in arm.data.bones]
hips_rest = arm.data.bones[HIPS].matrix_local

# the source: a second copy at FBX scale, only sampled
walk_arm, extra = import_fbx("shackled-walk.fbx")
for o in extra:
    bpy.data.objects.remove(o)


# His right hand's twist, taken out of every clip (measured 2026-10-08; the user: "when he's walking, his arm is twisted
# completely the wrong way"): about its own axis his right hand turned 151 degrees in the walk (141 in the hit, 112 in
# the punch) where his left turned 51 (75, 65) the other way, while at rest the two are mirror images. Mixamo works out a
# hand's frame from where it takes the thumb to be, and on his right it took the chain hanging from his cuff for it
# (hand.py), so every clip turns that hand about 200 degrees too far. Held the other way by this much, it mirrors the
# left. (The pose tool's saved punch pose has the same turn taken out: shackled.gd's punch_pose.cfg.)
RIGHT_HAND_TWIST = -200.0  # degrees about the hand's own axis
TWIST_FIX = Quaternion((0.0, 1.0, 0.0), math.radians(RIGHT_HAND_TWIST))


def sample(src, f):
    """Per bone (location in metres, rotation) of the source rig at frame f (it may fall between frames), plus the
    hips' place in the target's armature space."""
    sc.frame_set(int(math.floor(f)), subframe=f - math.floor(f))
    pose = {}
    for n in bones:
        loc, rot, _ = src.pose.bones[n].matrix_basis.decompose()
        if n == "mixamorig:RightHand":
            rot = rot @ TWIST_FIX
        pose[n] = (loc, rot)
    hl, hr = pose[HIPS]
    hips = (hips_rest @ Matrix.LocRotScale(hl, hr, None)).translation
    return pose, hips


# His right hand in the walk: held relaxed, the user's own pose (2026-10-08, the pose tool's sketch at the walk's 0.96 s:
# "his hand needs to be in a more natural position as he walks"; the clip bent the wrist back about 27 degrees and to
# the side, the fingers splayed): it hangs on in line with his forearm all through the walk. (Its turn from the hand's
# rest, as the sketch saved it, read through the game's rest for that bone.)
WALK_RIGHT_HAND = Quaternion((0.882654, -0.035032, -0.428856, 0.189146))

act = walk_arm.animation_data.action
f0, f1 = (int(f) for f in act.frame_range)
frames = [sample(walk_arm, f) for f in range(f0, f1 + 1)]
for pose, _ in frames:
    pose["mixamorig:RightHand"] = (pose["mixamorig:RightHand"][0], WALK_RIGHT_HAND)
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

# ---- the hit
hit_arm, extra = import_fbx("shackled-hit.fbx")
for o in extra:
    bpy.data.objects.remove(o)
hit_src = hit_arm.animation_data.action
f0, f1 = (int(f) for f in hit_src.frame_range)
hit_frames = [sample(hit_arm, f) for f in range(f0, f1 + 1)]
hit_hips = [h for _, h in hit_frames]
hit_frames = [p for p, _ in hit_frames]
gaps = [0.0] + [sum(hit_frames[i][b][1].rotation_difference(hit_frames[i - 1][b][1]).angle for b in TORSO)
                for i in range(1, len(hit_frames))]
snap = next(i for i, g in enumerate(gaps) if g > HIT_SNAP * max(gaps))
cut = max(0, snap - HIT_LEAD)
hit_frames = hit_frames[cut:]
hit_hips = hit_hips[cut:]
impact = max(range(1, len(hit_frames)), key=lambda i: gaps[cut + i])
away = [sum(p[b][1].rotation_difference(hit_frames[0][b][1]).angle for b in TORSO) for p in hit_frames]
far = max(away)
peak = away.index(far)
settled = next(i for i in range(peak, len(away)) if away[i] <= HIT_SETTLED * far)
end = away[-1]
hit = bpy.data.actions.new("hit")
hit.use_fake_user = True
arm.animation_data.action = hit
for i, pose in enumerate(hit_frames):
    for name in bones:
        loc, rot = pose[name]
        pb = arm.pose.bones[name]
        if is_finger(name):
            loc, rot = Vector((0.0, 0.0, 0.0)), Quaternion()
        if name == HIPS:  # held over their first place (x, y: the ground); their height is the clip's own
            m = hips_rest @ Matrix.LocRotScale(loc, rot, None)
            m.translation.x = hit_hips[0].x
            m.translation.y = hit_hips[0].y
            loc = (hips_rest.inverted() @ m).translation
        pb.location = loc
        pb.rotation_quaternion = rot
        pb.keyframe_insert("location", frame=i + 1)
        pb.keyframe_insert("rotation_quaternion", frame=i + 1)
for sl in hit.slots:
    sl.name_display = "shackled_rig"
bpy.data.objects.remove(hit_arm)
bpy.data.actions.remove(hit_src)
for pb in arm.pose.bones:
    pb.rotation_quaternion = Quaternion()
travel = hit_hips[-1] - hit_hips[0]
print("HIT source frames %d..%d: %.3f s (the source's first %.3f s cut); IMPACT at %.3f s; END at %.3f s (the torso "
      "turns up to %.0f deg from its first pose, summed over %d bones, peak at %.3f s; ends %.0f deg from it); the "
      "hips' drift x %.3f y %.3f m taken out"
      % (f0 + cut, f1, (len(hit_frames) - 1) / fps, cut / fps, impact / fps, settled / fps, math.degrees(far),
         len(TORSO), peak / fps, math.degrees(end), travel.x, travel.y))

# ---- the punch
PUNCH_WINDUP = 0.3     # s: the wind-up, into the loaded pose
PUNCH_HOLD = 0.433     # s: the hold (the game's default: its hit at 0.9 s, shackled.gd PUNCH_HIT)
PUNCH_RELEASE = 0.1    # s: the loaded pose blends back into the clip's swing over this
LOAD_TWIST = 60.0      # degrees his shoulders turn away from the player, loaded ...
DEEP_TWIST = 68.0      # ... and by the hold's end
LOAD_LEAN = 12.0       # degrees his torso leans back
LOAD_UPPER = Vector((0.45, 0.2, -0.9))    # the upper arm, loaded (his frame: x his right, y up, z ahead) ...
DEEP_UPPER = Vector((0.4, 0.25, -0.95))   # ... and by the hold's end
LOAD_FORE = Vector((0.35, 0.35, -0.85))   # the forearm
TREMBLE = 2.5          # degrees the loaded arm trembles, in the hold
TREMBLE_HZ = (11.0, 17.0)
LOADED = ["mixamorig:Spine", "mixamorig:Spine1", "mixamorig:Spine2", "mixamorig:RightArm", "mixamorig:RightForeArm"]
R_, U_, F_ = Vector((-1.0, 0.0, 0.0)), Vector((0.0, 0.0, 1.0)), Vector((0.0, -1.0, 0.0))  # his right, up, ahead


def own(v):
    return (R_ * v.x + U_ * v.y + F_ * v.z).normalized()


def smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3.0 - 2.0 * x)


def set_pose(pose):
    for name in bones:
        pb = arm.pose.bones[name]
        pb.location, pb.rotation_quaternion = pose[name]
    bpy.context.view_layer.update()


def turn_bone(name, q):
    """Turns a bone by q (a turn in the rig's space) about its head."""
    pb = arm.pose.bones[name]
    m = pb.matrix.copy()
    at = m.translation.copy()
    m = q.to_matrix().to_4x4() @ m
    m.translation = at
    pb.matrix = m
    bpy.context.view_layer.update()


def aim(name, child, d):
    pb = arm.pose.bones[name]
    turn_bone(name, (arm.pose.bones[child].head - pb.head).normalized().rotation_difference(d))


def loaded(pose, twist, upper):
    """The loaded pose's turns of LOADED (their local rotations), from `pose`."""
    set_pose(pose)
    for n in LOADED[:3]:
        turn_bone(n, Quaternion(U_, math.radians(-twist / 3.0)))
        turn_bone(n, Quaternion(R_, math.radians(-LOAD_LEAN / 3.0)))
    aim("mixamorig:RightArm", "mixamorig:RightForeArm", own(upper))
    aim("mixamorig:RightForeArm", "mixamorig:RightHand", own(LOAD_FORE))
    return {n: arm.pose.bones[n].rotation_quaternion.copy() for n in LOADED}


punch_arm, extra = import_fbx("shackled-punch.fbx")
for o in extra:
    bpy.data.objects.remove(o)
punch_src = punch_arm.animation_data.action
f0, f1 = (int(f) for f in punch_src.frame_range)
src_frames = [sample(punch_arm, f)[0] for f in range(f0, f1 + 1)]
for pb in arm.pose.bones:
    pb.rotation_mode = 'QUATERNION'


def fist_of(pose):
    set_pose(pose)
    return arm.pose.bones["mixamorig:RightHandMiddle1"].head.copy()


# the clip's own cock: the fist furthest back before its fast part
src_fist = [fist_of(p) for p in src_frames]
src_speed = [0.0] + [(src_fist[i] - src_fist[i - 1]).length * fps for i in range(1, len(src_fist))]
src_fast = next(i for i, v in enumerate(src_speed) if v > 5.0)
cock = min(range(0, src_fast + 1), key=lambda i: -src_fist[i].y)
q_load = loaded(src_frames[cock], LOAD_TWIST, LOAD_UPPER)
q_deep = loaded(src_frames[cock], DEEP_TWIST, DEEP_UPPER)
n_wind = round(PUNCH_WINDUP * fps)
n_hold = round(PUNCH_HOLD * fps)
out = []   # the new clip's poses
for i in range(n_wind + 1):   # 1. the wind-up: the clip's own, slowed, blending into the loaded pose
    pose = dict(sample(punch_arm, f0 + cock * i / n_wind)[0])
    w = smooth(i / n_wind)
    for n in LOADED:
        pose[n] = (pose[n][0], pose[n][1].slerp(q_load[n], w))
    out.append(pose)
for j in range(1, n_hold + 1):   # 2. the hold: drawing further back, trembling
    pose = dict(src_frames[cock])
    k = j / n_hold
    t = j / fps
    shake = TREMBLE * smooth(t / 0.1) * (1.0 - smooth((k - 0.85) / 0.15))
    for n in LOADED:
        pose[n] = (pose[n][0], q_load[n].slerp(q_deep[n], smooth(k)))
    for n, hz, axis in (("mixamorig:RightArm", TREMBLE_HZ[0], Vector((1.0, 0.0, 0.0))),
                        ("mixamorig:RightForeArm", TREMBLE_HZ[1], Vector((0.0, 0.0, 1.0)))):
        q = Quaternion(axis, math.radians(shake * math.sin(math.tau * hz * t)))
        pose[n] = (pose[n][0], pose[n][1] @ q)
    out.append(pose)
for i in range(cock + 1, len(src_frames)):   # 3. the swing: the clip's own, the loaded pose blending out
    pose = dict(src_frames[i])
    w = 1.0 - smooth((i - cock) / fps / PUNCH_RELEASE)
    for n in LOADED:
        pose[n] = (pose[n][0], pose[n][1].slerp(q_deep[n], w))
    out.append(pose)
# the punching fist: clenched all through; the four fingers bent as fingers.py's fist_turns says (on its bones, fitted
# to his fingers), the thumb across them (fingers.thumb_turns)
right_fingers = [n for n in bones if is_finger(n) and n.startswith("mixamorig:RightHand")]
tight = max(range(len(src_frames)), key=lambda i: sum(src_frames[i][n][1].angle for n in right_fingers))
fist_pose = {n: src_frames[tight][n] for n in right_fingers}
for n, q in fingers.fist_turns(arm).items():
    fist_pose[n] = (Vector((0.0, 0.0, 0.0)), q)
for n, q in fingers.thumb_turns(arm).items():
    fist_pose[n] = (Vector((0.0, 0.0, 0.0)), q)
for pose in out:
    for n in right_fingers:
        pose[n] = fist_pose[n]
print("FIST clenched all through: the fingers %s/%s/%s deg (knuckle, middle, tip joints), the thumb across them "
      "(fingers.thumb_turns)" % (fingers.FIST_MCP, fingers.FIST_PIP, fingers.FIST_DIP))
punch = bpy.data.actions.new("punch")
punch.use_fake_user = True
arm.animation_data.action = punch
for i, pose in enumerate(out):
    for name in bones:
        loc, rot = pose[name]
        pb = arm.pose.bones[name]
        if is_finger(name) and not name.startswith("mixamorig:RightHand"):  # (the punching fist curls; see above)
            loc, rot = Vector((0.0, 0.0, 0.0)), Quaternion()
        pb.location = loc
        pb.rotation_quaternion = rot
        pb.keyframe_insert("location", frame=i + 1)
        pb.keyframe_insert("rotation_quaternion", frame=i + 1)
for sl in punch.slots:
    sl.name_display = "shackled_rig"
bpy.data.objects.remove(punch_arm)
bpy.data.actions.remove(punch_src)
# where the fist (the knuckles) goes in the new clip: forward is -Y, his right is -X
fist = []
for i in range(len(out)):
    sc.frame_set(i + 1)
    fist.append(arm.pose.bones["mixamorig:RightHandMiddle1"].head.copy())
speed = [0.0] + [(fist[i] - fist[i - 1]).length * fps for i in range(1, len(fist))]
swing = n_wind + n_hold
run_end = next(i for i in range(swing + 1, len(speed)) if speed[i] <= 5.0 and i > swing + 3) - 1
impact = min((i for i in range(swing, run_end + 1) if -fist[i].y > 0.0), key=lambda i: abs(fist[i].x))
live_from = next(i for i in range(swing, run_end + 1) if -fist[i].y > 0.0 and speed[i] > 5.0)
hold_speed = max(speed[n_wind + 1:swing + 1])
for pb in arm.pose.bones:
    pb.location = Vector((0.0, 0.0, 0.0))
    pb.rotation_quaternion = Quaternion()
print("PUNCH %.3f s long; COCK at %.3f s (loaded: the fist %.2f m behind him, %.2f m up, %.2f m to his right; the "
      "clip's own was %.2f m behind, %.2f m up); SWING at %.3f s (the hold's fist moves at most %.2f m/s); LIVE "
      "%.3f..%.3f s (out ahead of him and faster than 5 m/s, up to %.1f); IMPACT at %.3f s (straight ahead, %.2f m "
      "out, %.2f m up); the fist reaches %.2f m ahead at most (model size)"
      % ((len(out) - 1) / fps, n_wind / fps, fist[n_wind].y, fist[n_wind].z, -fist[n_wind].x, src_fist[cock].y,
         src_fist[cock].z, swing / fps, hold_speed, live_from / fps, run_end / fps, max(speed[swing:]), impact / fps,
         -fist[impact].y, fist[impact].z, max(-p.y for p in fist)))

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

# ---- his chains, rebuilt (chains.py: the old model's links, on every chain)
import chains
old_links = bpy.data.images.load(os.path.join(HERE, "..", "shackled-chain-baked.png")); old_links.name = "shackled_chain"
old_links.pack()
chains.build(mesh, col, old_links, arm, normal=nrm)

# ---- his textures painted in the wanderer's style (paint_style.py; the user, 2026-10-08: "make the Shackled look like
# he belongs with the wanderer")
import paint_style
paint_style.paint_images(col, bpy.data.images["shackled_patch"], old_links, nrm, bpy.data.images["shackled_patch_normal"])

arm.animation_data.action = walk
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                          export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                          export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("SAVED", OUT)
