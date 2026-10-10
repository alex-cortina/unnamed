# The Shackled's upper body, skinned again by Blender's own auto-rig (bone heat) instead of Mixamo's (Blender 5.2; used
# by build.py on the rest pose, after hand.py, before the clips are written). The user's call, 2026-10-06 ("it needs a
# rebuild"), after measuring: Mixamo had his left shoulder cap follow his neck and his left upper arm follow his
# forearm, and on both sides an arm raised and swung back tore the skin under it into a ridge (the side of his back
# followed his spine while the arm left it: faces stretched 2.5 to 3 times). Mirroring the good side and softening the
# weights did not change how it looked.
#  1. His arms swing out from his body (ARMS_OUT, with the old weights), so his hands no longer touch his hips; a
#     watertight copy of him in that pose (voxel remesh, VOXEL; only its outer shell). (Made in his rest pose, the copy
#     glued his hands to his waist, and his lower back followed his forearms in the walk; and Meshy's mesh has holes and
#     loose parts the auto-rig fails on.)
#  2. Blender's bone heat on that copy, with a copy of his skeleton whose rest pose is that pose; worked out SCALE times
#     bigger (a fixed tolerance inside it fails on his size: "failed to find solution").
#  3. Each vertex of his upper body takes the weights of the copy's nearest point to it in that pose: his whole upper
#     body at once, one solution with no seams (taken only round his shoulders, the new weights met Mixamo's old ones in
#     steps, and the skin there stretched 3 to 4 times in the walk). Not his hands (hand.py's, and Mixamo's left); not
#     below his lower back (it fades in from FADE_FROM to FADE_TO high); no leg bones above it.
#  4. At most 4 bones a vertex, normalized (what the game takes: glTF's 4 joints).
# It prints UPPER lines.
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

ARMS_OUT = 35.0    # degrees each arm swings out from his side
VOXEL = 0.015      # m
SCALE = 10.0
FADE_FROM = 0.20   # m up (the armature's own height; the belt is about here) ...
FADE_TO = 0.30     # ... to here: the new weights in full
LEGS = ("UpLeg", "Leg", "Foot", "Toe")


def _outer_shell(mesh_obj):
    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    bm.verts.ensure_lookup_table()
    seen = set()
    parts = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        seen.add(v.index)
        part = []
        while stack:
            x = stack.pop()
            part.append(x)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in seen:
                    seen.add(y.index)
                    stack.append(y)
        parts.append(part)
    parts.sort(key=len, reverse=True)
    keep = set(v.index for v in parts[0])
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in keep], context='VERTS')
    bm.to_mesh(mesh_obj.data)
    bm.free()
    return len(parts), len(mesh_obj.data.vertices)


def _swing_arms_out(rig):
    """Poses `rig`: each upper arm swung ARMS_OUT out from his side, about the axis along which he faces."""
    for pb in rig.pose.bones:
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = Quaternion()
        pb.location = Vector()
    bpy.context.view_layer.update()
    for side, sign in (("Left", 1.0), ("Right", -1.0)):   # (he faces -Y: his left is +X)
        pb = rig.pose.bones["mixamorig:%sArm" % side]
        turn = Quaternion(Vector((0.0, 1.0, 0.0)), -sign * math.radians(ARMS_OUT))   # (raises the arm out to his side)
        m = pb.matrix.copy()
        at = m.translation.copy()
        m = turn.to_matrix().to_4x4() @ m
        m.translation = at
        pb.matrix = m
        bpy.context.view_layer.update()


def rebuild(arm, mesh):
    scene = bpy.context.scene
    me = mesh.data
    # 1. his arms swung out (the real rig, posed), his body in that pose, and the watertight copy of it
    arm.data.pose_position = 'POSE'
    _swing_arms_out(arm)
    dg = bpy.context.evaluated_depsgraph_get()
    ev = mesh.evaluated_get(dg)
    em = ev.to_mesh()
    posed_co = [v.co.copy() for v in em.vertices]
    proxy_me = bpy.data.meshes.new("heat_proxy")
    proxy_me.from_pydata(posed_co, [], [tuple(p.vertices) for p in em.polygons])
    ev.to_mesh_clear()
    proxy = bpy.data.objects.new("heat_proxy", proxy_me)
    scene.collection.objects.link(proxy)
    rm = proxy.modifiers.new("remesh", 'REMESH')
    rm.mode = 'VOXEL'
    rm.voxel_size = VOXEL
    bpy.ops.object.select_all(action='DESELECT')
    proxy.select_set(True)
    bpy.context.view_layer.objects.active = proxy
    bpy.ops.object.modifier_apply(modifier="remesh")
    pieces, kept = _outer_shell(proxy)
    # 2. a copy of his skeleton whose rest pose is that pose, and bone heat on the copy
    rig = arm.copy()
    rig.data = arm.data.copy()
    rig.animation_data_clear()
    scene.collection.objects.link(rig)
    _swing_arms_out(rig)
    bpy.ops.object.select_all(action='DESELECT')
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='POSE')
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    for o in (proxy, rig):
        o.matrix_world = Matrix.Scale(SCALE, 4) @ o.matrix_world
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action='DESELECT')
    proxy.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    proxy.parent = None
    for m in list(proxy.modifiers):
        proxy.modifiers.remove(m)
    proxy.matrix_world = Matrix.Identity(4)
    bpy.context.view_layer.update()
    # the real rig back in its rest pose
    for pb in arm.pose.bones:
        pb.rotation_quaternion = Quaternion()
        pb.location = Vector()
    bpy.context.view_layer.update()
    names = [g.name for g in mesh.vertex_groups]
    col = {n: k for k, n in enumerate(names)}
    pw = np.zeros((len(proxy.data.vertices), len(names)))
    for g in proxy.vertex_groups:
        if g.name not in col or any(leg in g.name for leg in LEGS):
            continue
        for v in proxy.data.vertices:
            for x in v.groups:
                if x.group == g.index:
                    pw[v.index, col[g.name]] = x.weight
    empty = [n.replace("mixamorig:", "") for k, n in enumerate(names) if n.startswith("mixamorig:")
             and pw[:, k].max() < 0.05 and not any(leg in n for leg in LEGS)]
    # 3. each upper-body vertex: the copy's weights at its nearest point, in the swung-out pose
    bm = bmesh.new()
    bm.from_mesh(proxy.data)
    bm.faces.ensure_lookup_table()
    bm.verts.ensure_lookup_table()
    tree = BVHTree.FromBMesh(bm)
    taken = 0
    for v in me.vertices:
        old = np.zeros(len(names))
        for g in v.groups:
            old[g.group] = g.weight
        if old.max() > 0.0 and "Hand" in names[int(np.argmax(old))]:
            continue
        f = min(1.0, max(0.0, (v.co.z - FADE_FROM) / (FADE_TO - FADE_FROM)))
        f = f * f * (3.0 - 2.0 * f)
        if f <= 0.0:
            continue
        loc, _, fi, _ = tree.find_nearest(posed_co[v.index])
        if fi is None:
            continue
        corners = [c.index for c in bm.faces[fi].verts]
        d = np.array([(bm.verts[c].co - loc).length for c in corners])
        k = 1.0 / np.maximum(d, 1e-5)
        new = (pw[corners] * k[:, None]).sum(0) / k.sum()
        if new.sum() <= 0.0:
            continue
        new /= new.sum()
        w = (1.0 - f) * old + f * new
        top = np.argsort(w)[::-1][:4]          # 4. at most 4 bones a vertex, normalized
        keep = np.zeros_like(w)
        keep[top] = w[top]
        keep /= keep.sum()
        for g in list(v.groups):
            mesh.vertex_groups[g.group].remove([v.index])
        for k2 in top:
            if keep[k2] > 1e-4:
                mesh.vertex_groups[int(k2)].add([v.index], float(keep[k2]), 'REPLACE')
        taken += 1
    bm.free()
    bpy.data.objects.remove(proxy)
    rig_data = rig.data
    bpy.data.objects.remove(rig)
    bpy.data.armatures.remove(rig_data)
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    arm_groups = sum(1 for v in me.vertices for g in v.groups
                     if mesh.vertex_groups[g.group].name.endswith(("LeftArm", "RightArm")) and g.weight > 0.5)
    print("UPPER the watertight copy (arms %.0f deg out): voxel %.3f m, %d pieces, the outer shell %d vertices; bones "
          "with no skin: %s" % (ARMS_OUT, VOXEL, pieces, kept, empty))
    print("UPPER %d body vertices took its weights (from %.2f to %.2f m up, fading in; hands kept); %d follow an upper "
          "arm most (over 0.5)" % (taken, FADE_FROM, FADE_TO, arm_groups))
