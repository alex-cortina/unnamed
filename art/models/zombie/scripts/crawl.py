# Builds the rigged zombie with its crawl (Blender 5.2, headless).
# blender -b --python crawl.py -- OUT.glb
# Reads ../mixamo/zombie-crawl.fbx (Mixamo "Zombie Crawl", rigged by Mixamo from
# zombie-fixed.glb, 60 fps, with root motion) and ../zombie-fixed.glb (for the
# normal map: the FBX only carries the color texture).
#  - Meter scale: the FBX rig is in centimetres, turned 90 degrees (as convert.py does
#    for the wanderer). Rig `zombie_rig`, mesh `zombie`, action `crawl`.
#  - The hips' forward travel (a linear trend over the whole clip) is taken out: he
#    crawls in place, and the game moves him. It prints STRIDE: the metres per loop,
#    and the speed the game needs (zombie.gd CRAWL_SPEED).
import bpy, os, sys
from mathutils import Matrix, Vector
from bpy_extras import anim_utils

OUT = sys.argv[sys.argv.index('--') + 1]
HERE = os.path.dirname(os.path.abspath(__file__))
FBX = os.path.join(HERE, "..", "mixamo", "zombie-crawl.fbx")
GLB = os.path.join(HERE, "..", "zombie-fixed.glb")
HIPS = 'mixamorig:Hips'

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.fbx(filepath=FBX)
fps = sc.render.fps
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
mesh = next(o for o in bpy.data.objects if o.type == 'MESH')

# ---- meter scale, no object turn (as in the wanderer's convert.py)
mw = mesh.matrix_world.copy()
mesh.parent = None
mesh.matrix_world = mw
bpy.ops.object.select_all(action='DESELECT')
for o in (mesh, arm):
    o.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
act = arm.animation_data.action
act.name = "crawl"
act.use_fake_user = True
for sl in act.slots:
    sl.name_display = "zombie_rig"
cb = anim_utils.action_get_channelbag_for_slot(act, act.slots[0])
for fc in cb.fcurves:
    if fc.data_path.endswith(".location"):
        for k in fc.keyframe_points:
            k.co.y *= 0.01; k.handle_left.y *= 0.01; k.handle_right.y *= 0.01
mesh.parent = arm
mesh.matrix_parent_inverse = Matrix.Identity(4)
for m in mesh.modifiers:
    if m.type == 'ARMATURE':
        m.object = arm
arm.name = arm.data.name = "zombie_rig"
mesh.name = mesh.data.name = "zombie"

# ---- take out the forward travel
f0, f1 = (int(f) for f in act.frame_range)
hb = arm.pose.bones[HIPS]
sc.frame_set(f0); h0 = hb.head.copy()
sc.frame_set(f1); h1 = hb.head.copy()
travel = Vector((h1.x - h0.x, h1.y - h0.y, 0.0))
secs = (f1 - f0) / fps
print("STRIDE %.4f m per loop (%.3f s at %d fps) -> CRAWL_SPEED %.4f m/s; forward is -Y: %.4f, side drift %.4f"
      % (travel.length, secs, fps, travel.length / secs, -travel.y, travel.x))
to_local = arm.data.bones[HIPS].matrix_local.to_3x3().inverted()  # Hips has no parent
loc = {fc.array_index: fc for fc in cb.fcurves if fc.data_path == 'pose.bones["%s"].location' % HIPS}
for k in range(len(loc[0].keyframe_points)):
    f = loc[0].keyframe_points[k].co.x
    d = to_local @ (-travel * ((f - f0) / (f1 - f0)))
    for i in range(3):
        kp = loc[i].keyframe_points[k]
        assert abs(kp.co.x - f) < 1e-4, "hips keys are not on the same frames"
        kp.co.y += d[i]; kp.handle_left.y += d[i]; kp.handle_right.y += d[i]
for fc in loc.values():
    fc.update()
sc.frame_set(f0); a = hb.head.copy()
sc.frame_set(f1); b = hb.head.copy()
print("LOOP hips gap after: %.4f m" % (b - a).length)
sc.frame_start, sc.frame_end = f0, f1

# ---- the normal map from zombie-fixed.glb
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=GLB)
for o in set(bpy.data.objects) - before:
    bpy.data.objects.remove(o)
nrm = bpy.data.images['normal']; nrm.name = "zombie_normal"
nrm.colorspace_settings.name = 'Non-Color'
mat = mesh.active_material
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
tn = nt.nodes.new('ShaderNodeTexImage'); tn.image = nrm
nm = nt.nodes.new('ShaderNodeNormalMap')
nt.links.new(tn.outputs['Color'], nm.inputs['Color'])
nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
bsdf.inputs['Metallic'].default_value = 0.0
bsdf.inputs['Roughness'].default_value = 0.9
for img in bpy.data.images:
    if img.packed_file is None and img.has_data:
        img.pack()

bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=True, export_animation_mode='ACTIONS',
                          export_skins=True, export_image_format='AUTO', export_yup=True, export_apply=False,
                          export_force_sampling=True, export_def_bones=False, export_optimize_animation_size=False)
print("SAVED", OUT)
