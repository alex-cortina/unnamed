# The Shackled's hands, cleaned where Mixamo's skin weights reach too far (Blender 5.2; used by build.py on the rest
# pose, before fingers.py and the clips). Measured on the new model (2026-10-08, "The Shackled Colossus"), each finger
# bone's points by their distance from that finger: most sat about 2 cm from it, as they should, but his left little
# finger's first bone held 877 points 6.5 cm away on average (the chain hanging from his wrist cuff, and the cuff), and
# his thumbs and right index finger held points on the cuff and deep in the palm. A finger bending would drag those
# along. And on his right hand Mixamo put every finger's bones one digit over (remap_right_hand, below). So, for each
# hand, after that:
#  1. A point's weight on one of the four fingers' bones, further than STRAY from that finger (its bones end to end),
#     goes to the hand.
#  2. His palm and the back of his hand follow the hand (measured on the old model, 2026-10-06: in a fist, finger and
#     thumb bones turning 75 to 90 degrees dragged palm points 3 cm and more off the hand, as spikes): a finger's bones
#     keep their weight only from PALM_BEHIND behind its knuckle on (fading in to PALM_BLEND behind it); the thumb's
#     only within THUMB_REACH of its own bones (fading out by THUMB_FADE). What they lose goes to the hand.
# It prints HAND lines.
import numpy as np
from mathutils import Vector

FINGERS = ("Index", "Middle", "Ring", "Pinky")
STRAY = 0.04         # m from a finger: further, its weight goes to the hand
PALM_BEHIND = 0.02   # m behind a knuckle: no finger weight ...
PALM_BLEND = 0.006   # ... to the full weight from here
THUMB_REACH = 0.03   # m from the thumb's bones: its full weight ...
THUMB_FADE = 0.05    # ... to none here


REMAP = {"Pinky": "Thumb", "Ring": "Index", "Middle": "Middle"}   # Mixamo's right finger bones -> the digit they sit on


def remap_right_hand(arm, mesh):
    """His right hand's bones put on the digits they belong to. Measured 2026-10-08 (his punching fist showed one finger
    sticking up), plotting his right hand's points flat by the bone each follows most: Mixamo read the chain hanging
    from his wrist cuff as his thumb, and so every finger one over. Its thumb bones held that chain; its little-finger
    bones his thumb; its ring bones his index finger; its middle bones his middle finger (right); and its index bones
    both his ring finger and his little finger. So:
     a. the chain's weights (on the thumb bones) go to the hand;
     b. the index bones' points beyond the knuckles are split in two at the widest gap across the hand: the side next
        to the middle finger is his ring finger, the other his little finger;
     c. each digit's weights and bones go to the bones named for it (REMAP; the index bones' to the ring, and the little
        finger's to the little-finger bones, placed on it the way the ring bones lie, moved across to it).
    fingers.fit_fingers then fits the four fingers' bones to their skin, as before."""
    S = "mixamorig:RightHand"
    me = mesh.data
    groups = {g.index: g.name for g in mesh.vertex_groups}
    by_name = {g.name: g for g in mesh.vertex_groups}
    bones = arm.data.bones
    co = np.array([tuple(v.co) for v in me.vertices])
    wrist = bones[S].head_local
    near = np.linalg.norm(co - np.array(tuple(wrist)), axis=1) < 0.35
    dom = [None] * len(co)
    for v in me.vertices:
        if not near[v.index]:
            continue
        best, bw = None, 0.0
        for g in v.groups:
            if g.weight > bw:
                bw, best = g.weight, groups[g.group]
        dom[v.index] = best
    # a. the chain: to the hand
    chain_w = 0.0
    for v in me.vertices:
        for g in list(v.groups):
            n = groups[g.group]
            if n.startswith(S + "Thumb"):
                chain_w += g.weight
                by_name[S].add([v.index], g.weight, 'ADD')
                by_name[n].remove([v.index])
    # b. the index bones' points: ring finger and little finger
    k_idx = bones[S + "Index1"].head_local
    k_mid = bones[S + "Middle1"].head_local
    along = ((k_idx + k_mid) / 2.0 - wrist).normalized()
    across = k_idx - k_mid
    across = (across - across.dot(along) * along).normalized()   # (from the middle finger toward the little finger)
    rel = co - np.array(tuple(wrist))
    a = rel @ np.array(tuple(along))
    x = rel @ np.array(tuple(across))
    k_line = float((k_idx - wrist).dot(along))
    yellow = np.array([i for i, d in enumerate(dom) if d and d.startswith(S + "Index")])
    beyond = yellow[a[yellow] > k_line + 0.02]
    xs = np.sort(x[beyond])
    gaps = np.diff(xs)
    lo, hi = np.percentile(xs, 15), np.percentile(xs, 85)
    inner = np.where((xs[:-1] > lo) & (xs[1:] < hi))[0]
    cut_at = inner[np.argmax(gaps[inner])]
    cut = float((xs[cut_at] + xs[cut_at + 1]) / 2.0)
    little = set(int(i) for i in yellow[x[yellow] > cut])
    # c. weights: renamed through temporary groups (the names swap round)
    tmp = {}
    for v in me.vertices:
        for g in list(v.groups):
            n = groups[g.group]
            if not n.startswith(S) or n == S:
                continue
            f = n[len(S):].rstrip("1234")
            j = n[-1]
            if f == "Index":
                to = ("Pinky" if v.index in little else "Ring") + j
            elif f in REMAP:
                to = REMAP[f] + j
            else:
                continue
            tmp.setdefault(to, []).append((v.index, g.weight))
            by_name[n].remove([v.index])
    for to, items in tmp.items():
        vg = by_name[S + to]
        for i, w in items:
            vg.add([i], w, 'ADD')
    # c. bones
    import bpy
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm.data.edit_bones
    old = {f: [(eb[S + f + "%d" % j].head.copy(), eb[S + f + "%d" % j].tail.copy(), eb[S + f + "%d" % j].roll)
               for j in (1, 2, 3, 4)] for f in ("Index", "Middle", "Ring", "Pinky")}
    shift = Vector(co[sorted(little)].mean(0)) - Vector(co[[i for i in beyond if int(i) not in little]].mean(0))
    shift -= shift.dot(along) * along
    new = {"Thumb": old["Pinky"], "Index": old["Ring"], "Ring": old["Index"],
           "Pinky": [(h + shift, t + shift, r) for h, t, r in old["Index"]]}
    for f in new:
        for j in (1, 2, 3, 4):
            eb[S + f + "%d" % j].use_connect = False
    for f, geo in new.items():
        for j, (h, t, r) in zip((1, 2, 3, 4), geo):
            b = eb[S + f + "%d" % j]
            b.head, b.tail, b.roll = h, t, r
    for f in new:
        for j in (2, 3, 4):
            eb[S + f + "%d" % j].use_connect = True
    bpy.ops.object.mode_set(mode='OBJECT')
    print("HAND Right remapped: the chain's %.0f of thumb weight to the hand; the index bones' points split %.3f m "
          "across (gap %.4f m): %d little finger, %d ring finger; little-finger bones moved %.3f m across" % (
              chain_w, cut, float(gaps[cut_at]), len(little), len(yellow) - len(little), shift.length))


def _seg_dist(p, pts):
    best = 1e9
    for q0, q1 in zip(pts[:-1], pts[1:]):
        d = q1 - q0
        t = max(0.0, min(1.0, (p - q0).dot(d) / max(d.dot(d), 1e-12)))
        best = min(best, (p - (q0 + d * t)).length)
    return best


def _chain(bones, S, f):
    return [bones[S + f + "%d" % j].head_local for j in (1, 2, 3, 4)] + [bones[S + f + "4"].tail_local]


def clean(arm, mesh, side):
    """side: 'Right' or 'Left'."""
    S = "mixamorig:%sHand" % side
    me = mesh.data
    groups = {g.index: g.name for g in mesh.vertex_groups}
    by_name = {g.name: g for g in mesh.vertex_groups}
    bones = arm.data.bones
    hand_group = by_name[S]
    chains = {f: _chain(bones, S, f) for f in FINGERS + ("Thumb",)}
    # 1. stray finger weights
    stray_pts, stray_w = 0, 0.0
    for v in me.vertices:
        give = 0.0
        for g in list(v.groups):
            n = groups[g.group]
            if not n.startswith(S) or n == S:
                continue
            f = n[len(S):].rstrip("1234")
            if f == "Thumb" or _seg_dist(v.co, chains[f]) <= STRAY:
                continue
            give += g.weight
            by_name[n].remove([v.index])
        if give > 1e-6:
            hand_group.add([v.index], give, 'ADD')
            stray_pts += 1
            stray_w += give
    # 2. the palm and the back of the hand
    co = np.array([tuple(v.co) for v in me.vertices])
    wrist = bones[S].head_local
    along = (sum((bones[S + f + "1"].head_local for f in ("Middle", "Ring", "Pinky")), Vector()) / 3.0 - wrist).normalized()
    a = (co - np.array(tuple(wrist))) @ np.array(tuple(along))
    knuckle = {f: (bones[S + f + "1"].head_local - wrist).dot(along) for f in FINGERS}
    palm_pts, palm_w = 0, 0.0
    for v in me.vertices:
        if not any(groups[g.group].startswith(S) for g in v.groups):
            continue
        give = 0.0
        for g in list(v.groups):
            n = groups[g.group]
            if not n.startswith(S) or n == S:
                continue
            f = n[len(S):].rstrip("1234")
            if f == "Thumb":
                d = _seg_dist(v.co, chains["Thumb"])
                keep = min(1.0, max(0.0, (THUMB_FADE - d) / (THUMB_FADE - THUMB_REACH)))
            else:
                behind = knuckle[f] - a[v.index]
                keep = min(1.0, max(0.0, (PALM_BEHIND - behind) / (PALM_BEHIND - PALM_BLEND)))
            if keep < 1.0:
                give += g.weight * (1.0 - keep)
                if keep <= 0.0:
                    by_name[n].remove([v.index])
                else:
                    by_name[n].add([v.index], g.weight * keep, 'REPLACE')
        if give > 1e-4:
            hand_group.add([v.index], give, 'ADD')
            palm_pts += 1
            palm_w += give
    print("HAND %s: %d points gave %.0f of stray finger weight (over %.2f m from the finger) to the hand; palm: %d "
          "points gave %.0f" % (side, stray_pts, stray_w, STRAY, palm_pts, palm_w))
