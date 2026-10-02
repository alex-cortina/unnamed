# Round-2 measure of the right shoulder flap and the cloth around it (vertex sets from region.py; same vertex order in
# every build).   blender -b BUILD.blend --python regionmeasure.py -- POSE_FILE FRAMES OUT.json
# Over the clips (12 samples each) and the game's own recorded fight poses (POSE_FILE, FRAMES):
#  stretch / worst   edges inside the measured region (within 14 cm of the flap) longer than 1.5x rest, per frame; worst
#  through           other surfaces that pass through a surface of the region (at rest within 6 cm along its normal, on
#                    one side; in the pose > 4 mm on the other side), per frame
#  vis_stretch / vis_through   the same, counted only when it can be seen from the game camera (38 deg down, 8 sides)
#  off               seams (points of two pieces within 6 mm at rest) drifting > 1.5 cm apart, per frame
#  arm_share         the flap's lower half: how far it goes with the right upper arm rather than the chest (0 = rides
#                    on the chest bone Spine2, 1 = rides on RightArm), mean over frames where the two differ by > 2 cm
import os
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "gamepose.py")).read())
import json, math
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
out = args[2]
S = os.path.join(os.path.dirname(os.path.abspath(__file__)), "")
isl = np.load(S + "islands.npy"); M = np.load(S + "flap2/measure.npy"); F = np.load(S + "flap2/flap.npy")
nv = len(me.vertices); inM = np.zeros(nv, bool); inM[M] = True
polys = [tuple(p.vertices) for p in me.polygons]; E = np.array([e.vertices[:] for e in me.edges])
for pb in arm.pose.bones: pb.matrix_basis = Matrix.Identity(4)
bpy.context.view_layer.update(); R = pos()
def posed_normals():
    dg = bpy.context.evaluated_depsgraph_get(); ev = mesh.evaluated_get(dg); m = ev.to_mesh()
    nn = np.empty(len(m.vertices) * 3); m.vertices.foreach_get("normal", nn); ev.to_mesh_clear(); return nn.reshape(-1, 3)
N0 = posed_normals()
eM = np.nonzero(inM[E[:, 0]] & inM[E[:, 1]])[0]; L0 = np.linalg.norm(R[E[eM, 0]] - R[E[eM, 1]], axis=1) + 1e-9
bvh0 = BVHTree.FromPolygons([Vector(p) for p in R], polys)
pairs = []
for i in M[::2]:
    for sgn in (-1, 1):
        d = Vector(N0[i] * sgn); h = bvh0.ray_cast(Vector(R[i]) + d * 0.002, d, 0.06)
        if h[0] is None: continue
        q = polys[h[2]]
        if isl[q[0]] == isl[i]: continue
        pairs.append((i, q[0])); break
pairs = np.array(pairs); s0 = np.einsum("ij,ij->i", R[pairs[:, 1]] - R[pairs[:, 0]], N0[pairs[:, 0]])
kd = KDTree(nv)
for i, c in enumerate(R): kd.insert(c, i)
kd.balance(); seams = []
for i in M:
    for c, j, d in kd.find_range(R[i], 0.006):
        if isl[j] != isl[i] and j > i: seams.append((i, j))
seams = np.array(seams)
low = F[R[F, 2] < np.median(R[F, 2])]
Rw = np.array(arm.matrix_world)[:3, :3]; el = math.radians(38); views = []
for k in range(8):
    az = 2 * math.pi * k / 8; dv = np.linalg.solve(Rw, np.array([math.cos(el) * math.sin(az), -math.cos(el) * math.cos(az), math.sin(el)])); views.append(dv / np.linalg.norm(dv))
toArm = np.array((mesh.matrix_world.inverted() @ arm.matrix_world)); toMesh = np.array(arm.matrix_world.inverted() @ mesh.matrix_world)
def bone_mat(n):
    pb = arm.pose.bones["mixamorig:" + n]; return toArm @ np.array(pb.matrix @ arm.data.bones["mixamorig:" + n].matrix_local.inverted()) @ toMesh
def frame_stats():
    P = pos(); Nn = posed_normals()
    s = np.linalg.norm(P[E[eM, 0]] - P[E[eM, 1]], axis=1) / L0
    bad_e = eM[s > 1.5]
    s1 = np.einsum("ij,ij->i", P[pairs[:, 1]] - P[pairs[:, 0]], Nn[pairs[:, 0]])
    thr = pairs[(s0 * s1 < 0) & (np.abs(s1) > 0.004)]
    off = int((np.linalg.norm(P[seams[:, 0]] - P[seams[:, 1]], axis=1) > 0.015).sum())
    bv = BVHTree.FromPolygons([Vector(p) for p in P], polys); vis = {}
    def seen(i):
        if i not in vis: vis[i] = any(bv.ray_cast(Vector(P[i] + d * 0.003), Vector(d), 3.0)[0] is None for d in views)
        return vis[i]
    vs = sum(1 for e in bad_e if seen(E[e, 0]) and seen(E[e, 1])); vt = sum(1 for i, j in thr if seen(j))
    Ms, Ma = bone_mat("Spine2"), bone_mat("RightArm"); X = np.c_[R[low], np.ones(len(low))]
    pc = (X @ Ms.T)[:, :3]; pa = (X @ Ma.T)[:, :3]; dd = pa - pc; n2 = np.einsum("ij,ij->i", dd, dd); ok = n2 > 0.02 ** 2
    sh = float(np.clip(np.einsum("ij,ij->i", P[low] - pc, dd)[ok] / n2[ok], 0, 1).mean()) if ok.any() else float("nan")
    return len(bad_e), float(s.max()), len(thr), vs, vt, off, sh
def summary(st):
    st = np.array(st, dtype=float); sh = st[:, 6][~np.isnan(st[:, 6])]
    return {"stretch": round(st[:, 0].mean(), 1), "worst": round(st[:, 1].max(), 2), "through": round(st[:, 2].mean(), 1), "through_worst": int(st[:, 2].max()),
            "vis_stretch": round(st[:, 3].mean(), 1), "vis_through": round(st[:, 4].mean(), 1), "vis_through_worst": int(st[:, 4].max()), "off": round(st[:, 5].mean(), 2),
            "arm_share": round(float(sh.mean()), 3) if len(sh) else None}
res = {"measured_points": int(len(M)), "pairs": int(len(pairs)), "seams": int(len(seams)), "clips": {}}
for act in ("idle", "walking", "running", "run_stop", "slash_dash", "slash_heavy", "slash_special"):
    a = bpy.data.actions[act]; arm.animation_data.action = a; arm.animation_data.action_slot = a.slots[0]; st = []
    for f in np.linspace(a.frame_range[0], a.frame_range[1], 12):
        bpy.context.scene.frame_set(int(round(f))); st.append(frame_stats())
    arm.animation_data.action = None; res["clips"][act] = summary(st)
if data:
    st = []
    for fr in sorted(data):
        apply(fr); st.append(frame_stats())
    res["game_fight"] = summary(st); res["game_fight"]["frames"] = len(st)
res["clip_totals"] = {k: round(sum(v[k] for v in res["clips"].values()), 1) for k in ("stretch", "through", "vis_stretch", "vis_through", "off")}
json.dump(res, open(out, "w"), indent=1)
print("REGIONMEASURE", json.dumps({"game_fight": res.get("game_fight"), "clip_totals": res["clip_totals"]}))
