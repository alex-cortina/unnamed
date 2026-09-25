# blender -b --python retarget.py -- IN.blend OUT.blend [--export GLB]
# Copies model G's (Meshy rig) walking + running onto the Mixamo rig by bone name: each bone keeps
# G's posed direction in armature space (twist from G's rest->pose rotation); hips move scaled by hip height.
# Also retimes the idle to 24 fps (whole frames) so all clips share the scene rate.
import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, os
from mathutils import Matrix, Vector, Quaternion
from bpy_extras import anim_utils
args = sys.argv[sys.argv.index("--")+1:]
src, out = args[0], args[1]
export = args[args.index('--export')+1] if '--export' in args else None
G_BLEND = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "wanderer-rigged.blend")

bpy.ops.wm.open_mainfile(filepath=src)
sc = bpy.context.scene
arm = bpy.data.objects['wanderer_rig']
idle = bpy.data.actions['idle']

# ---- idle: 30 fps -> 24 fps, stretched a hair so the loop ends on a whole frame
if sc.render.fps != 24:
    f0, f1 = idle.frame_range
    n24 = round((f1 - f0) * 24 / 30)
    k = n24 / (f1 - f0)
    cb = anim_utils.action_get_channelbag_for_slot(idle, idle.slots[0])
    for fc in cb.fcurves:
        for kp in fc.keyframe_points:
            for attr in ('co', 'handle_left', 'handle_right'):
                v = getattr(kp, attr); v.x = f0 + (v.x - f0) * k
    idle.frame_range = (f0, f0 + n24)
    idle.use_frame_range = True
    sc.render.fps = 24
    print("IDLE retimed", f0, f0 + n24, "k", k)

# ---- bring in G's rig and clips
with bpy.data.libraries.load(G_BLEND, link=False) as (src_data, dst):
    dst.objects = ['wanderer_rig']
    dst.actions = ['walking', 'running']
g = [o for o in bpy.data.objects if o.type == 'ARMATURE' and o is not arm][0]
g.name = "g_rig"
sc.collection.objects.link(g)
g.animation_data_create()
gw, gr = [a for a in bpy.data.actions if a.name.startswith('walking')][0], [a for a in bpy.data.actions if a.name.startswith('running')][0]
gw.name = 'g_walking'; gr.name = 'g_running'

hb = arm.data.bones
names = [b.name for b in hb if b.name in g.data.bones]
order = [b.name for b in hb if b.name in names]  # parents first (bones list is hierarchical)
restH = {n: hb[n].matrix_local.to_3x3() for n in names}
restG = {n: g.data.bones[n].matrix_local.to_3x3() for n in names}
hip = 'mixamorig:Hips'
NOSWING = {hip, 'mixamorig:Neck', 'mixamorig:Head', 'mixamorig:HeadTop_End'}
kh = hb[hip].head_local.z / g.data.bones[hip].head_local.z
print("hip ratio", kh)


def swing(a, b):
    a = a.normalized(); b = b.normalized()
    return a.rotation_difference(b).to_matrix()


for ga, name in ((gw, 'walking'), (gr, 'running')):
    g.animation_data.action = ga
    g.animation_data.action_slot = ga.slots[0]
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    slot = act.slots.new('OBJECT', "wanderer_rig")
    arm.animation_data.action = act
    arm.animation_data.action_slot = slot
    f0, f1 = int(ga.frame_range[0]), int(ga.frame_range[1])
    for f in range(f0, f1 + 1):
        sc.frame_set(f)
        R = {}
        for n in order:
            pg = g.pose.bones[n]
            Rg = pg.matrix.to_3x3().normalized()
            D = Rg @ restG[n].inverted()
            Rh = D @ restH[n]
            if n not in NOSWING:
                Rh = swing(Rh.col[1], Rg.col[1]) @ Rh
            R[n] = Rh
        for n in order:
            pb = arm.pose.bones[n]
            par = hb[n].parent
            if par is None or par.name not in R:
                basis = restH[n].inverted() @ R[n]
            else:
                p = par.name
                basis = (restH[p].inverted() @ restH[n]).inverted() @ R[p].inverted() @ R[n]
            pb.rotation_mode = 'QUATERNION'
            pb.rotation_quaternion = basis.to_quaternion().normalized()
            pb.keyframe_insert('rotation_quaternion', frame=f, group=n)
            if n == hip:
                d = (g.pose.bones[n].head - g.data.bones[n].head_local) * kh
                pb.location = restH[n].inverted() @ d
                pb.keyframe_insert('location', frame=f, group=n)
    # quaternion sign continuity + linear keys
    cb = anim_utils.action_get_channelbag_for_slot(act, slot)
    for fc in cb.fcurves:
        for kp in fc.keyframe_points: kp.interpolation = 'LINEAR'
    print("ACTION", name, act.frame_range[:], len(cb.fcurves))
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0)

# quaternion continuity (avoid flips between keys)
for a in (bpy.data.actions['walking'], bpy.data.actions['running']):
    cb = anim_utils.action_get_channelbag_for_slot(a, a.slots[0])
    byb = {}
    for fc in cb.fcurves:
        if fc.data_path.endswith('rotation_quaternion'): byb.setdefault(fc.data_path, [None] * 4)[fc.array_index] = fc
    for path, fcs in byb.items():
        prev = None
        for i in range(len(fcs[0].keyframe_points)):
            q = Quaternion([fcs[c].keyframe_points[i].co.y for c in range(4)])
            if prev is not None and q.dot(prev) < 0:
                q = -q
                for c in range(4): fcs[c].keyframe_points[i].co.y = q[c]
            prev = q
        for fc in fcs: fc.update()

g_arm_data = g.data
bpy.data.objects.remove(g)
bpy.data.armatures.remove(g_arm_data)
for a in (gw, gr): bpy.data.actions.remove(a)
arm.animation_data.action = idle
arm.animation_data.action_slot = idle.slots[0]
sc.frame_start = 1; sc.frame_end = int(idle.frame_range[1])
for img in bpy.data.images:
    if img.packed_file is None and img.source == 'FILE':
        img.pack()
print("ACTIONS", [(a.name, a.frame_range[:]) for a in bpy.data.actions])
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
if export:
    bpy.ops.export_scene.gltf(filepath=export, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                              export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                              export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("DONE")
