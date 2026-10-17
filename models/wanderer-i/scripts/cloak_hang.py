# NOT USED (tried 2026-10-17, measured on the user's frame: 11278 stretched edges became 10538, the worst 28x became
# 106x, and the sail became thin strings from the wrist to the hip: the stretch only moved to the new boundary. The
# cloth from the shoulder to the hip is one surface; a split in what it follows stretches somewhere, and only cloth
# simulation would fold instead. Kept so it is not tried again.)
# The cloak's side panels hang from his body, not his arms (the user's call, 2026-10-17: in the boulder throw's swipe
# the cloak "stretches out a ton", a web from the arm to the hip; measured in that frame: 11278 cloth edges over 1.6x
# their rest length, their points a third on the arm, the rest on the chest and hips; and under the armpit the cloth
# followed the forearm 10-24%, Meshy's skinning). Each cloak point below the armpit and off the arm's own tube gives
# up its arm bones' share (the collarbone's, upper arm's, forearm's, hand's) to its body bones (chest, spine, hips,
# neck; or the chest if it has none), fully from FULL_BELOW down, fading to nothing by NONE_ABOVE (just at the
# armpit), so the sleeve over the upper arm still follows the arm. Both sides. The one-piece model (wanderer-i.blend).
#   blender -b wanderer-i.blend --python scripts/cloak_hang.py -- [OUT.blend]
import bpy, sys, numpy as np
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[0] if args else ""
P = "mixamorig:"
GREEN_GR = 0.92                                     # the cloak's cloth: green over red (cloak_split.py)
TRIM_GR, TRIM_BR, TRIM_LUM = 0.82, 0.74, 0.33       # its ragged yellow edges
NONE_ABOVE, FULL_BELOW = 1.47, 1.40                 # m: the band under the armpit (the arm joints sit at 1.535)
ARM_CLEAR = 0.035                                   # m past the arm's skin: nearer, the cloth is the sleeve (kept)
BODY = ["Hips", "Spine", "Spine1", "Spine2", "Neck"]

ob = bpy.data.objects["wanderer"]; me = ob.data; mw = ob.matrix_world
rig = bpy.data.objects["wanderer_rig"]; RW = rig.matrix_world
groups = {g.name: g for g in ob.vertex_groups}
gname = {g.index: g.name for g in ob.vertex_groups}

# each point's paint: the texture at its UV (the mean over its loops)
img = None
for m in me.materials:
    for n in m.node_tree.nodes:
        if n.type == 'TEX_IMAGE' and n.image and n.image.colorspace_settings.name != 'Non-Color':
            img = n.image
W, H = img.size
px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)
nl = len(me.loops)
uv = np.empty(nl * 2); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
lv = np.empty(nl, np.int64); me.loops.foreach_get("vertex_index", lv)
col = np.zeros((len(me.vertices), 3)); cnt = np.zeros(len(me.vertices))
ix = (np.mod(uv[:, 0], 1.0) * (W - 1)).astype(int); iy = (np.mod(uv[:, 1], 1.0) * (H - 1)).astype(int)
np.add.at(col, lv, px[iy, ix, :3]); np.add.at(cnt, lv, 1)
col /= np.maximum(cnt, 1)[:, None]
gr = col[:, 1] / np.maximum(col[:, 0], 1e-4); br = col[:, 2] / np.maximum(col[:, 0], 1e-4); lum = col.mean(1)
cloth = gr >= GREEN_GR
trim = (gr > TRIM_GR) & (br < TRIM_BR) & (lum > TRIM_LUM)
co = np.array([mw @ v.co for v in me.vertices])


def arm_tube(side):
    """The upper arm's skin: its middle line (joint to elbow) and radius, from the points mostly on its bone."""
    j = np.array(RW @ rig.data.bones[P + side + "Arm"].head_local)
    e = np.array(RW @ rig.data.bones[P + side + "ForeArm"].head_local)
    gi = groups[P + side + "Arm"].index
    w = np.zeros(len(co))
    for v in me.vertices:
        for g in v.groups:
            if g.group == gi:
                w[v.index] = g.weight
    pts = co[w > 0.5]
    ab = e - j
    t = np.clip(((pts - j) @ ab) / (ab @ ab), 0, 1)
    r = np.median(np.linalg.norm(pts - (j + np.outer(t, ab)), axis=1))
    return j, e, r


changed = 0
for side, sgn in (("Left", 1), ("Right", -1)):
    j, e, r = arm_tube(side)
    ab = e - j
    t = np.clip(((co - j) @ ab) / (ab @ ab), 0, 1)
    d_arm = np.linalg.norm(co - (j + np.outer(t, ab)), axis=1)
    on_side = sgn * co[:, 0] > 0.08
    fade = np.clip((NONE_ABOVE - co[:, 2]) / (NONE_ABOVE - FULL_BELOW), 0, 1)   # 0 at the armpit, 1 below the band
    sel = (cloth | trim) & on_side & (fade > 0) & (d_arm > r + ARM_CLEAR) & (co[:, 2] > 0.6)
    arm_groups = {groups[P + side + n].index for n in ("Shoulder", "Arm", "ForeArm", "Hand") if P + side + n in groups}
    body_groups = {groups[P + n].index for n in BODY if P + n in groups}
    chest = groups[P + "Spine2"]
    moved = 0.0
    n_pts = 0
    for vi in np.nonzero(sel)[0]:
        v = me.vertices[int(vi)]
        arm_w = sum(g.weight for g in v.groups if g.group in arm_groups)
        if arm_w < 1e-4:
            continue
        give = arm_w * float(fade[vi])
        body_w = sum(g.weight for g in v.groups if g.group in body_groups)
        for g in v.groups:
            if g.group in arm_groups:
                g.weight *= (1.0 - float(fade[vi]))
        if body_w > 1e-4:
            for g in v.groups:
                if g.group in body_groups:
                    g.weight += give * g.weight / body_w
        else:
            chest.add([int(vi)], give, 'ADD')
        moved += give
        n_pts += 1
    changed += n_pts
    print("HANG %s: %d cloth points under the armpit gave the arm's share to the body (%.1f weight in all); arm skin radius %.1f cm" % (side, n_pts, moved, r * 100))
print("HANG %d points changed in all" % changed)
if OUT:
    bpy.ops.wm.save_as_mainfile(filepath=OUT, copy=True)
    print("SAVED", OUT)
