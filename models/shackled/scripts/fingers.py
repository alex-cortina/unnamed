# The Shackled's right fingers, fitted to his real fingers for a clean fist (Blender 5.2; used by build.py on the rest
# pose, after hand.py, before the clips are written). The user's ask, 2026-10-06: "a nice, clean fist while keeping the
# model as consistent as possible": the mesh is not changed; only the finger bones' places and the fingers' skin
# weights. His fingers hold still in every clip but the punch, so his open hand looks exactly as before.
# Measured first: Mixamo's finger bones pointed 9 to 15 degrees off his real fingers (so a bending finger swung
# sideways: the ring and the hooks in his fist), and their joints sat in the wrong places along them (the index's last
# joint 1 cm too near its tip, the ring finger's middle joint 1.3 cm too early).
#  1. Each finger (not the thumb: its bones fit, 6 degrees off) gets a straight line fitted through its skin (the
#     vertices following its bones most, past its knuckle). Its knuckle joint stays where Mixamo put it, moved onto
#     that line; its other joints go where a hand's joints are, along its measured length L: PIP at PIP_AT, DIP at
#     DIP_AT of it, the bones ending at its tip.
#  2. The fingers' skin is weighted again: each point to the finger whose line is nearest (half and half where two
#     fingers' lines are about as near: the skin joining them), and along it to the segment it lies on, blended over
#     JOINT_BLEND at each joint; it fades into the hand at the knuckle (KNUCKLE_FROM to KNUCKLE_TO along the finger).
#  3. fist_turns: the four fingers' turns for a fist, each finger bending about its own axis across it (toward the
#     palm): FIST_MCP, FIST_PIP, FIST_DIP degrees.
# It prints FINGERS lines.
import math

import bpy
import numpy as np
from mathutils import Quaternion, Vector

S = "mixamorig:RightHand"
FINGERS = ("Index", "Middle", "Ring", "Pinky")
PIP_AT = 0.50          # of the finger's length from its knuckle
DIP_AT = 0.78
JOINT_BLEND = 0.004    # m each side of a joint
KNUCKLE_FROM = -0.006  # m along the finger from its knuckle: the hand's ...
KNUCKLE_TO = 0.010     # ... to the finger's in full
FIST_MCP = 92.0
FIST_PIP = 108.0
FIST_DIP = 75.0

_lines = {}  # finger -> (knuckle, direction, length): set by fit_fingers, used by fist_turns


def _smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def fit_fingers(arm, mesh):
    me = mesh.data
    groups = {g.index: g.name for g in mesh.vertex_groups}
    by_name = {g.name: g for g in mesh.vertex_groups}
    bones = arm.data.bones
    co = np.array([tuple(v.co) for v in me.vertices])
    nv = len(co)
    dom = [None] * nv
    for v in me.vertices:
        best, bw = None, 0.0
        for g in v.groups:
            if g.weight > bw:
                bw, best = g.weight, groups[g.group]
        dom[v.index] = best
    # 1. a line through each finger's skin, and its joints along it
    report = []
    for f in FINGERS:
        idx = np.array([i for i, d in enumerate(dom) if d and d.startswith(S + f)])
        mcp0 = np.array(tuple(bones[S + f + "1"].head_local))
        old_dir = np.array(tuple((bones[S + f + "4"].tail_local - bones[S + f + "1"].head_local).normalized()))
        past = idx[(co[idx] - mcp0) @ old_dir > 0.005]
        c = co[past].mean(0)
        _, _, vt = np.linalg.svd(co[past] - c)
        d = vt[0] if vt[0] @ old_dir > 0 else -vt[0]
        mcp = c + d * ((mcp0 - c) @ d)              # (Mixamo's knuckle, moved onto the line)
        s = (co[idx] - mcp) @ d
        length = float(np.percentile(s, 99.5))
        _lines[f] = (Vector(mcp), Vector(d), length)
        report.append("%s %.3f m, %.0f deg turned" % (f, length, math.degrees(math.acos(max(-1.0, min(1.0, float(d @ old_dir)))))))
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm.data.edit_bones
    for f in FINGERS:
        mcp, d, length = _lines[f]
        pts = [mcp, mcp + d * (PIP_AT * length), mcp + d * (DIP_AT * length), mcp + d * length, mcp + d * (length + 0.01)]
        for j in (1, 2, 3, 4):
            b = eb[S + f + str(j)]
            b.use_connect = False
        for j in (1, 2, 3, 4):
            b = eb[S + f + str(j)]
            b.head = pts[j - 1]
            b.tail = pts[j]
            b.roll = 0.0
        for j in (2, 3, 4):
            eb[S + f + str(j)].use_connect = True
    bpy.ops.object.mode_set(mode='OBJECT')
    # 2. the fingers' skin, again
    finger_groups = {S + f + str(j) for f in FINGERS for j in (1, 2, 3, 4)}
    lines = [(f,) + _lines[f] for f in FINGERS]
    done = 0
    for v in me.vertices:
        ws = {groups[g.group]: g.weight for g in v.groups}
        old_f = sum(w for n, w in ws.items() if n in finger_groups)
        if old_f <= 0.0:
            continue
        p = Vector(v.co)
        near = []
        for f, mcp, d, length in lines:
            s = (p - mcp).dot(d)
            sc = min(max(s, 0.0), length)
            near.append(((p - (mcp + d * sc)).length, f, s, length))
        near.sort()
        (r1, f1, s1, l1), (r2, f2, s2, l2) = near[0], near[1]
        t = _smooth(0.0, 0.004, r2 - r1)
        member = {f1: 0.5 + 0.5 * t, f2: 0.5 - 0.5 * t}
        share = max(old_f, _smooth(KNUCKLE_FROM, KNUCKLE_TO, s1))
        new = {}
        for f, m in member.items():
            if m <= 0.0:
                continue
            s = s1 if f == f1 else s2
            length = l1 if f == f1 else l2
            pip, dip = PIP_AT * length, DIP_AT * length
            a = 1.0 - _smooth(pip - JOINT_BLEND, pip + JOINT_BLEND, s)
            c = _smooth(dip - JOINT_BLEND, dip + JOINT_BLEND, s)
            b = 1.0 - a - c
            for j, w in ((1, a), (2, b), (3, c)):
                if w > 1e-4:
                    new[S + f + str(j)] = new.get(S + f + str(j), 0.0) + share * m * w
        rest = {n: w for n, w in ws.items() if n not in finger_groups}
        rest_total = sum(rest.values())
        if rest_total <= 0.0 and share < 1.0:
            rest = {S: 1.0}
            rest_total = 1.0
        for n in list(ws):
            by_name[n].remove([v.index])
        for n, w in rest.items():
            if share < 1.0:
                by_name[n].add([v.index], (1.0 - share) * w / rest_total, 'REPLACE')
        for n, w in new.items():
            by_name[n].add([v.index], w, 'ADD')
        done += 1
    print("FINGERS fitted to his fingers (length, turned from Mixamo's): %s; %d points weighted again" % (
        "; ".join(report), done))


def fist_turns(arm):
    """The four fingers' local turns (bone name -> Quaternion) for a fist (see 3)."""
    bones = arm.data.bones
    wrist = bones[S].head_local
    knuckles = [_lines[f][0] for f in FINGERS]
    along = (sum(knuckles, Vector()) / 4.0 - wrist).normalized()
    across = _lines["Index"][0] - _lines["Pinky"][0]
    across = (across - across.dot(along) * along).normalized()
    palm = -along.cross(across).normalized()   # (the right hand: along x across points out of its back)
    turns = {}
    for f in FINGERS:
        d = _lines[f][1]
        axis = d.cross(palm).normalized()      # (a turn about it moves the fingertip toward the palm)
        for j, deg in ((1, FIST_MCP), (2, FIST_PIP), (3, FIST_DIP)):
            name = S + f + str(j)
            local = bones[name].matrix_local.to_3x3().inverted() @ axis
            turns[name] = Quaternion(local.normalized(), math.radians(deg))
        turns[S + f + "4"] = Quaternion()
    return turns


THUMB_OVER = 0.02   # m out from the curled index and middle fingers' middle segments: where the thumb's tip lies
THUMB_STEPS = 60


def thumb_turns(arm):
    """The thumb's local turns (bone name -> Quaternion) for a fist (2026-10-08: the fixed angles picked on the old model
    left this one's thumb pointing up): with the four fingers in fist_turns, the thumb's three bones are turned, from
    its tip back and over again (CCD: each turned half of the way that brings the tip toward the target), until its tip
    lies across the outside of the curled index and middle fingers' middle segments, THUMB_OVER out from them."""
    import bpy
    S = "mixamorig:RightHand"
    act = arm.animation_data.action if arm.animation_data else None
    if arm.animation_data:
        arm.animation_data.action = None
    pbs = arm.pose.bones
    saved = {pb.name: (pb.rotation_mode, pb.rotation_quaternion.copy(), pb.location.copy()) for pb in pbs}
    for pb in pbs:
        pb.rotation_mode = 'QUATERNION'
        pb.rotation_quaternion = Quaternion()
        pb.location = (0.0, 0.0, 0.0)
    for n, q in fist_turns(arm).items():
        pbs[n].rotation_quaternion = q
    bpy.context.view_layer.update()
    mids = [(pbs[S + f + "2"].head + pbs[S + f + "2"].tail) / 2 for f in ("Index", "Middle")]
    mid = mids[0] * 0.6 + mids[1] * 0.4
    bones = arm.data.bones
    knuckles = sum((bones[S + f + "1"].head_local for f in FINGERS), Vector()) / 4.0
    palm_c = (bones[S].head_local + knuckles) / 2.0
    target = mid + (mid - palm_c).normalized() * THUMB_OVER
    chain = [S + "Thumb1", S + "Thumb2", S + "Thumb3"]
    for _ in range(THUMB_STEPS):
        for n in reversed(chain):
            pb = pbs[n]
            bpy.context.view_layer.update()
            a = pbs[S + "Thumb3"].tail - pb.head
            b = target - pb.head
            if a.length < 1e-6 or b.length < 1e-6:
                continue
            rot = a.rotation_difference(b)
            if rot.angle < 1e-4:
                continue
            rot = Quaternion(rot.axis, rot.angle * 0.5)
            m = pb.matrix.to_quaternion()
            pb.rotation_quaternion = pb.rotation_quaternion @ (m.inverted() @ rot @ m)
    bpy.context.view_layer.update()
    miss = (pbs[S + "Thumb3"].tail - target).length
    turns = {n: pbs[n].rotation_quaternion.copy() for n in chain}
    for pb in pbs:
        mode, q, loc = saved[pb.name]
        pb.rotation_quaternion = q
        pb.location = loc
        pb.rotation_mode = mode
    if arm.animation_data:
        arm.animation_data.action = act
    print("FINGERS thumb for the fist: its tip %.3f m from the target; turns %s deg" % (
        miss, "/".join("%.0f" % math.degrees(turns[n].angle) for n in chain)))
    return turns
