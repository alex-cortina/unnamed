# The green cloak around the right shoulder flap (island 72975) gets new weights, solved over every clip and the game's
# own recorded poses at once. Why: the flap is one piece of cloth with the chest strip and the arm mantle (its whole
# outline is welded to them), and its back face (island 69446) follows the arm more than the flap does (RightArm 0.41
# vs 0.31), so the back face came out through the front (game fight: 87 points a frame, up to 502), and neighbours
# riding different bones tore (872 edges a frame over 1.5x; measured 2026-10-02 with regionmeasure.py).
# Round 1 could only change the flap's inner points; here every allowed point (flap2/allowed.npy: the green cloak and
# the back face within 10 cm of the flap) is solved together, local-global (projective) style:
#   - no edge longer than CAP x its rest length (every edge that touches a solved point, weighted 1/rest^2),
#   - surfaces stacked within 6 cm (the measure's rule) keep their order, at least MARGIN apart, weighted RHO,
#   - the back face copies the flap in front of it (TIE: each back point takes the weights of the nearest flap point),
#   - pieces that touch (0.1-6 mm) stay together (SEAM); same-place copies are one unknown (a copy outside the
#     allowed set pins it),
#   - smooth: weights change where the bones move least alike (EPS; PINSM times stronger next to pinned points),
#   - the flap's lower half is pulled toward riding the upper arm: share TARGET of the way from Spine2 to RightArm
#     (ARMW; 0 = off),
#   - start from SM0 smoothing passes of today's weights; at most 4 bones a point, weights >= 0, sum 1.
# Frames: every FSTEP-th clip frame (each clip counts 1, walking and running LOCO), plus the game's recorded poses
# (fight/pose.txt) that the shared measure does NOT use (frames = 4 mod 6), counting GAME clips together.
#   blender -b IN.blend --python flap_solve.py -- OUT.blend [key=value ...]   (keys: the knobs below, lower case)
# Best so far: iters=60, no arm pull (game fight: visible stretch 342.5 -> 274.2, visible pass-through 33.4 -> 17.8,
# seams off 9.8 -> 9.12, arm share 0.337 -> 0.366). An arm pull (target=0.65 / 0.8) raised arm share to 0.404 / 0.463
# but brought visible stretch back up (295.4 / 340.0): 115 of the flap's 226 lower points are outside allowed.npy.
import os, bpy, sys, time, numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
from mathutils.interpolate import poly_3d_calc
T0 = time.time()
args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]; KN = dict(a.split("=", 1) for a in args[1:])
def kn(k, d): return type(d)(KN.get(k, d))
RHO, EPS, CAP, MARGIN = kn("rho", 0.3), kn("eps", 0.1), kn("cap", 1.3), kn("margin", 0.003)
ITERS, LOCO, GAME, FSTEP = kn("iters", 150), kn("loco", 4.0), kn("game", 6.0), kn("fstep", 2)
TIE, SEAM, PINSM, SM0, KAPPA = kn("tie", 1.0), kn("seam", 1.0), kn("pinsm", 3.0), kn("sm0", 5), kn("kappa", 10.0)
TARGET, ARMW, CGIT = kn("target", 0.0), kn("armw", 0.3), kn("cgit", 40)
SC = 0.01   # (1 cm: the length the stacking, seam, tie and arm terms are measured in)
S = os.path.join(os.path.dirname(os.path.abspath(__file__)), "")
isl = np.load(S + "islands.npy"); ALW = np.load(S + "flap2/allowed.npy"); MEAS = np.load(S + "flap2/measure.npy")
FLAP = np.load(S + "flap2/flap.npy"); BACK = np.load(S + "flap2/back.npy")
arm = bpy.data.objects["wanderer_rig"]; mesh = bpy.data.objects["wanderer"]; me = mesh.data; scene = bpy.context.scene
nv = len(me.vertices); polys = [tuple(p.vertices) for p in me.polygons]; E = np.array([e.vertices[:] for e in me.edges])
gn = [g.name for g in mesh.vertex_groups]; NG = len(gn)
W0 = np.zeros((nv, NG))
for v in me.vertices:
    for g in v.groups: W0[v.index, g.group] = g.weight
# --- rest shape as the armature puts it (pose cleared) and its normals; the file's own pose/action restored later
ad = arm.animation_data; keep_act = ad.action if ad else None; keep_slot = ad.action_slot if ad else None
keep_basis = {pb.name: pb.matrix_basis.copy() for pb in arm.pose.bones}; keep_frame = scene.frame_current
if ad: ad.action = None
for pb in arm.pose.bones: pb.matrix_basis = Matrix.Identity(4)
bpy.context.view_layer.update()
def evaluated():
    dg = bpy.context.evaluated_depsgraph_get(); ev = mesh.evaluated_get(dg); m = ev.to_mesh()
    c = np.empty(nv * 3); m.vertices.foreach_get("co", c); n = np.empty(nv * 3); m.vertices.foreach_get("normal", n)
    ev.to_mesh_clear(); return c.reshape(-1, 3), n.reshape(-1, 3)
R, N0 = evaluated()
# --- unknowns: allowed points; same-place copies (< 0.1 mm) share one; a copy outside the allowed set pins the group
inA = np.zeros(nv, bool); inA[ALW] = True
kd = KDTree(nv)
for i, c in enumerate(R): kd.insert(c, i)
kd.balance()
par = {}
def find(a):
    while par.get(a, a) != a: a = par[a]
    return a
for i in ALW.tolist():
    for c, j, d in kd.find_range(R[i], 1e-4):
        if j != i: par[find(j)] = find(i)
members = {}
for i in set(ALW.tolist()) | set(par):
    members.setdefault(find(i), []).append(i)
gid = -np.ones(nv, int); n = 0; groups = []
for r, ms in members.items():
    if all(inA[m] for m in ms):
        for m in ms: gid[m] = n
        groups.append(ms); n += 1
isfree = gid >= 0
pinned_in_allowed = int((inA & ~isfree).sum())
# --- bones: everything with weight in the allowed set
bset = np.nonzero(W0[ALW].max(0) > 1e-4)[0]; B = len(bset); RA = int(np.where(bset == gn.index("mixamorig:RightArm"))[0][0])
S2 = int(np.where(bset == gn.index("mixamorig:Spine2"))[0][0])
# --- frames: clips, then the game's recorded poses not used by the measure
toArm = np.array(mesh.matrix_world.inverted() @ arm.matrix_world); toMesh = np.array(arm.matrix_world.inverted() @ mesh.matrix_world)
inv_rest = {b.name: b.matrix_local.inverted() for b in arm.data.bones}
def bone_mats():
    return np.array([(toArm @ np.array(arm.pose.bones[g].matrix @ inv_rest[g]) @ toMesh)[:3] if g in arm.pose.bones else np.eye(4)[:3] for g in gn])
Af = []; fw = []; check = None
for a in bpy.data.actions:
    ad.action = a; ad.action_slot = a.slots[0]; f0, f1 = int(a.frame_range[0]), int(a.frame_range[1]); fs = list(range(f0, f1 + 1, FSTEP))
    for f in fs:
        scene.frame_set(f); Af.append(bone_mats()); fw.append((LOCO if a.name in ("walking", "running") else 1.0) / len(fs))
        if a.name == "slash_dash" and check is None and f >= 30: check = (len(Af) - 1, evaluated()[0])
ad.action = None
pose_file = KN.get("poses", S + "pose.txt")   # (record it: game/tests/parity_moves.gd -- --out=DIR, then DIR/pose.txt)
gframes = [int(l.split()[0]) for l in open(pose_file) if not l.startswith("REST ")]
gtrain = [f for f in gframes if f % 6 == 4]
_argv = sys.argv; sys.argv = ["blender", "--", pose_file, ",".join(map(str, gtrain))]; ns = {}
exec(open(S + "gamepose.py").read(), ns); sys.argv = _argv
for fr in gtrain:
    ns["apply"](fr); Af.append(bone_mats()); fw.append(GAME / len(gtrain))
Af = np.array(Af); fw = np.array(fw); fw /= fw.sum(); F = len(Af)
for pb in arm.pose.bones: pb.matrix_basis = Matrix.Identity(4)
Ab = Af[:, bset]                                                     # (F, B, 3, 4)
Aflat = Ab.transpose(0, 2, 1, 3).reshape(F * 3, B * 4)               # rows (frame, xyz), cols (bone, xyzw)
Afull = Af.transpose(0, 2, 1, 3).reshape(F * 3, NG * 4)
Xh = np.c_[R, np.ones(nv)]
def fixed_pos(vs):   # (F, len(vs), 3) posed positions with today's weights, all bones
    C = (W0[vs][:, :, None] * Xh[vs][:, None, :]).reshape(len(vs), NG * 4)
    return (Afull @ C.T).reshape(F, 3, len(vs)).transpose(0, 2, 1)
ci, Pc = check; cv = np.r_[ALW[:50], MEAS[::200]]
lbs_err = float(np.abs(fixed_pos(cv)[ci] - Pc[cv]).max())
H = np.einsum("f,fbki,fckj->bcij", fw, Ab, Ab)                       # bone motion moments
def Gm(xu, xv): return np.einsum("i,bcij,j->bc", np.append(xu, 1.0), H, np.append(xv, 1.0))
Pcen = np.eye(B) - 1.0 / B
def Gat(x): return Pcen @ Gm(x, x) @ Pcen + 1e-4 * np.eye(B)
# --- the pieces of the problem
adj = [[] for _ in range(nv)]
for a_, b_ in E.tolist(): adj[a_].append(b_); adj[b_].append(a_)
eL = np.linalg.norm(R[E[:, 0]] - R[E[:, 1]], axis=1)
EE = E[(isfree[E[:, 0]] | isfree[E[:, 1]]) & (eL > 1e-5)]; L0 = np.linalg.norm(R[EE[:, 0]] - R[EE[:, 1]], axis=1)
# stacked surfaces (the measure's rule: along -normal, else +normal, within 6 cm, another piece); kept if anything is free
bvh = BVHTree.FromPolygons([Vector(p) for p in R], polys)
pairs = []
for i in MEAS.tolist():
    for sgn in (-1, 1):
        d = Vector(N0[i] * sgn); h = bvh.ray_cast(Vector(R[i]) + d * 0.002, d, 0.06)
        if h[0] is None: continue
        q = polys[h[2]]
        if isl[q[0]] == isl[i]: continue
        if isfree[i] or isfree[list(q)].any():
            bw = poly_3d_calc([Vector(R[j]) for j in q], h[0]); pairs.append(([i] + list(q), [-1.0] + list(bw)))
        break
# touching pieces (0.1 - 6 mm, another island)
touch = []
for i in np.nonzero(isfree)[0].tolist():
    for c, j, d in kd.find_range(R[i], 0.006):
        if d >= 1e-4 and isl[j] != isl[i] and (not isfree[j] or j > i): touch.append((i, j))
# back face -> nearest point of the flap
fl_polys = [p for p in polys if isl[p[0]] == 72975]
bvhF = BVHTree.FromPolygons([Vector(p) for p in R], fl_polys)
ties = []
for i in BACK.tolist():
    if not isfree[i]: continue
    loc, nrm, k, dist = bvhF.find_nearest(Vector(R[i]), 0.05)
    if loc is None: continue
    q = fl_polys[k]; bw = poly_3d_calc([Vector(R[j]) for j in q], loc); ties.append(([i] + list(q), [1.0] + [-w for w in bw]))
low = FLAP[R[FLAP, 2] < np.median(R[FLAP, 2])]; armpts = low[isfree[low]]
# --- positions: every point that any term touches
VI = np.unique(np.concatenate([EE.ravel(), [v for vs, _ in pairs for v in vs], [j for _, j in touch]]).astype(int))
li = -np.ones(nv, int); li[VI] = np.arange(len(VI)); fx = VI[~isfree[VI]]; fr_ = VI[isfree[VI]]
P = np.zeros((len(VI), F, 3)); P[li[fx]] = fixed_pos(fx).transpose(1, 0, 2)   # point-major: (point, frame, xyz)
zfix = W0[:, bset] / np.maximum(W0[:, bset].sum(1, keepdims=True), 1e-9)
def update_pos(z):
    C = (z[gid[fr_]][:, :, None] * Xh[fr_][:, None, :]).reshape(len(fr_), B * 4)
    P[li[fr_]] = (Aflat @ C.T).reshape(F, 3, len(fr_)).transpose(2, 0, 1)
# --- the fixed matrix (block sparse: B x B blocks between unknowns)
rows, cols, blks = [], [], []
b_const = np.zeros((n, B))
def wterm(vs, cs, G, s):
    # s * (sum c_v z_v)^T G (sum c_v z_v), pinned z_v from today's weights
    fr = [(gid[v], c) for v, c in zip(vs, cs) if isfree[v]]; k = sum(c * zfix[v] for v, c in zip(vs, cs) if not isfree[v])
    for g1, c1 in fr:
        for g2, c2 in fr: rows.append(g1); cols.append(g2); blks.append(s * c1 * c2 * G)
        if not np.isscalar(k): b_const[g1] -= s * c1 * (G @ k)
for (u, v), l0 in zip(EE.tolist(), L0):   # edge length rows (local-global: the matrix is fixed, the targets move)
    s = 1.0 / l0 ** 2
    if isfree[u]: rows.append(gid[u]); cols.append(gid[u]); blks.append(s * Gm(R[u], R[u]))
    if isfree[v]: rows.append(gid[v]); cols.append(gid[v]); blks.append(s * Gm(R[v], R[v]))
    if isfree[u] and isfree[v]:
        X = s * Gm(R[u], R[v]); rows += [gid[u], gid[v]]; cols += [gid[v], gid[u]]; blks += [-X, -X.T]
    pin = (not isfree[u]) or (not isfree[v])
    wterm([u, v], [1.0, -1.0], Gat((R[u] + R[v]) / 2), EPS / l0 ** 2 * (PINSM if pin else 1.0))   # smoothness
for i, j in touch: wterm([i, j], [1.0, -1.0], Gat(R[i]), SEAM / SC ** 2)
for vs, cs in ties: wterm(vs, cs, Gat(R[vs[0]]), TIE / SC ** 2)
zT = np.zeros(B); zT[S2] = 1 - TARGET; zT[RA] = TARGET
if ARMW > 0 and TARGET > 0:
    for v in armpts.tolist():
        G = Gm(R[v], R[v]); rows.append(gid[v]); cols.append(gid[v]); blks.append(ARMW / SC ** 2 * G); b_const[gid[v]] += ARMW / SC ** 2 * G @ zT
# stacked surfaces: offset along the posed normal of the first point; scalar rows, frame by frame (padded to 5 points)
NP_ = len(pairs); PV = np.zeros((NP_, 5), int); PC = np.zeros((NP_, 5))
for k, (vs, cs) in enumerate(pairs): PV[k, :len(vs)] = vs; PV[k, len(vs):] = vs[0]; PC[k, :len(cs)] = cs
PF = isfree[PV] & (PC != 0)
s0 = np.einsum("pvk,pv,pk->p", R[PV], PC, N0[PV[:, 0]]); SG = np.where(s0 >= 0, 1.0, -1.0)
A3 = Af[:, :, :, :3].transpose(1, 0, 2, 3).reshape(NG, F * 9)
def pair_normals(z):
    w = W0[PV[:, 0]].copy(); fi_ = isfree[PV[:, 0]]; w[fi_] = 0; w[np.ix_(fi_, bset)] = z[gid[PV[fi_, 0]]]
    out_ = np.zeros((NP_, F, 3))
    for c0 in range(0, NP_, 1000):
        Mb = (w[c0:c0 + 1000] @ A3).reshape(-1, F, 3, 3); nf = np.einsum("pfij,pj->pfi", Mb, N0[PV[c0:c0 + 1000, 0]])
        out_[c0:c0 + 1000] = nf / np.linalg.norm(nf, axis=2, keepdims=True)
    return out_
CST = [None]
def pair_const(NF):
    hf = np.zeros((NP_, F, 3))
    for x in range(5):
        m = ~PF[:, x] & (PC[:, x] != 0); hf[m] += P[li[PV[m, x]]] * PC[m, x, None, None]
    CST[0] = np.einsum("pfk,pfk->pf", hf, NF)
def pair_blocks(NF):
    r_, c_, b_ = [], [], []; sq = np.sqrt(fw)
    for c0 in range(0, NP_, 400):
        sl = slice(c0, c0 + 400); Tn = np.einsum("pfk,fbkj->pfbj", NF[sl], Ab)
        a = np.einsum("pfbj,pvj->pvbf", Tn, Xh[PV[sl]]) * (PC[sl] * PF[sl])[:, :, None, None] * sq   # (p, 5, B, F)
        a = a.reshape(a.shape[0], 5 * B, F); M = (a @ a.transpose(0, 2, 1)).reshape(-1, 5, B, 5, B).transpose(0, 1, 3, 2, 4) * RHO / SC ** 2
        g = np.where(PF[sl], gid[PV[sl]], -1)
        for x in range(5):
            for y in range(5):
                m = (g[:, x] >= 0) & (g[:, y] >= 0)
                r_ += g[m, x].tolist(); c_ += g[m, y].tolist(); b_ += list(M[m, x, y])
    return r_, c_, b_
def assemble(extra):
    r = np.array(rows + extra[0]); c = np.array(cols + extra[1]); bl = np.array(blks + extra[2])
    key = r * n + c; uk, inv_ = np.unique(key, return_inverse=True); Bk = np.zeros((len(uk), B, B)); np.add.at(Bk, inv_.ravel(), bl)
    rr, cc = uk // n, uk % n; dmask = rr == cc
    D = np.zeros((n, B, B)); D[rr[dmask]] = Bk[dmask]; D += KAPPA * np.eye(B)
    I, J, O = rr[~dmask], cc[~dmask], Bk[~dmask]; o = np.argsort(I, kind="stable"); I, J, O = I[o], J[o], O[o]
    cnt = np.bincount(I, minlength=n); mx = max(int(cnt.max()), 1); slot = np.arange(len(I)) - np.repeat(np.cumsum(cnt) - cnt, cnt)
    Jp = np.zeros((n, mx), int); Op = np.zeros((n, mx, B, B)); Jp[I, slot] = J; Op[I, slot] = O   # padded neighbour table
    return D, Jp, Op
def matvec(K, x):
    D, Jp, Op = K
    return np.einsum("nbc,nc->nb", D, x) + np.einsum("nkbc,nkc->nb", Op, x[Jp])
def precond(D, sup):
    Kk = np.zeros((n, B + 1, B + 1)); Kk[:, :B, :B] = D * (sup[:, :, None] & sup[:, None, :]) + np.eye(B) * (~sup)[:, :, None]
    Kk[:, :B, B] = sup; Kk[:, B, :B] = sup; Mi = np.linalg.inv(Kk)[:, :B, :B]; return Mi * (sup[:, :, None] & sup[:, None, :])
def pcg(K, Mi, x, b, its):
    r = b - matvec(K, x); zz = np.einsum("nbc,nc->nb", Mi, r); p = zz.copy(); rz = (r * zz).sum(); r0 = rz
    for _ in range(its):
        if rz <= 1e-14 * r0: break
        Kp = matvec(K, p); al = rz / (p * Kp).sum(); x = x + al * p; r = r - al * Kp
        zz = np.einsum("nbc,nc->nb", Mi, r); rzn = (r * zz).sum(); p = zz + (rzn / rz) * p; rz = rzn
    return x
# --- per-frame right-hand side (the moving targets)
eu, ev_ = li[EE[:, 0]], li[EE[:, 1]]; wgt_e = 1.0 / L0 ** 2
def rhs(z, NF):
    b = b_const.copy()
    D_ = P[eu] - P[ev_]; ln = np.sqrt(np.einsum("efk,efk->ef", D_, D_))
    t = D_ * (np.minimum(1.0, CAP * L0[:, None] / np.maximum(ln, 1e-12)) * fw[None])[:, :, None]   # (e, F, 3), frame-weighted
    # target for the free part: t minus the pinned end (u: c=+1 -> t + P_v; v: c=-1 folded -> -(t - P_u))
    for ends, sg, oth in ((EE[:, 0], 1.0, ev_), (EE[:, 1], -1.0, eu)):
        m = isfree[ends]
        if not m.any(): continue
        tt = sg * t[m]; po = ~isfree[VI[oth[m]]]
        tt[po] += P[oth[m][po]] * fw[None, :, None]
        Mr = (tt.reshape(m.sum(), F * 3) @ Aflat).reshape(-1, B, 4)
        np.add.at(b, gid[ends[m]], wgt_e[m][:, None] * np.einsum("ebj,ej->eb", Mr, Xh[ends[m]]))
    # stacked surfaces
    hp = np.zeros((NP_, F, 3))
    for x in range(5):
        m = PF[:, x]; hp[m] += P[li[PV[m, x]]] * PC[m, x, None, None]
    off = np.einsum("pfk,pfk->pf", hp, NF) + CST[0]; cst = CST[0]
    tg = SG[:, None] * np.maximum(SG[:, None] * off, np.minimum(MARGIN, np.abs(s0))[:, None])
    r = ((tg - cst) * fw[None]).reshape(NP_, F, 1) * NF                     # (p, F, 3)
    Mr = (r.reshape(NP_, F * 3) @ Aflat).reshape(NP_, B, 4)
    for x in range(5):
        m = PF[:, x]
        np.add.at(b, gid[PV[m, x]], RHO / SC ** 2 * PC[m, x, None] * np.einsum("pbj,pj->pb", Mr[m], Xh[PV[m, x]]))
    return b
# --- quick training-frame check (edges over 1.5x, stacked surfaces crossed > 4 mm, arm share of the flap's lower half)
lowl = li[low] if (li[low] >= 0).all() else None
def stats(z, NF):
    D_ = P[eu] - P[ev_]; st = (np.linalg.norm(D_, axis=2) > 1.5 * L0[:, None]).sum(0).mean()
    hp = np.zeros((NP_, F, 3))
    for x in range(5): hp += P[li[PV[:, x]]] * PC[:, x, None, None]
    off = np.einsum("pfk,pfk->pf", hp, NF); thr = ((off * s0[:, None] < 0) & (np.abs(off) > 0.004)).sum()
    return st, thr / F
# --- start: today's weights, smoothed SM0 times (pinned points fixed)
z = np.zeros((n, B))
for g, ms in enumerate(groups): z[g] = zfix[ms[0]]
gnb = [sorted(set(w for m in ms for w in adj[m] if w not in ms)) for ms in groups]
for _ in range(SM0):
    zn = z.copy()
    for g, nb in enumerate(gnb):
        if nb: zn[g] = 0.5 * z[g] + 0.5 * np.mean([z[gid[w]] if isfree[w] else zfix[w] for w in nb], 0)
    z = zn
z0 = z.copy()
NF = pair_normals(z); update_pos(z); pair_const(NF)
z_today = np.zeros((n, B))
for g, ms in enumerate(groups): z_today[g] = zfix[ms[0]]
update_pos(z_today); st0 = stats(z_today, NF); update_pos(z)
print("FLAPSOLVE setup %.0fs: %d unknown points (%d allowed points, %d pinned by a copy outside), bones %s, %d frames "
      "(%d game), %d edges, %d stacked pairs, %d touches, %d back ties, %d arm points; LBS check %.2e m"
      % (time.time() - T0, n, len(ALW), pinned_in_allowed, [gn[k].replace("mixamorig:", "") for k in bset], F, len(gtrain), len(EE),
         NP_, len(touch), len(ties), len(armpts), lbs_err))
sup = np.ones((n, B), bool); K = assemble(pair_blocks(NF)); Mi = precond(K[0], sup)
print("FLAPSOLVE assembled %.0fs" % (time.time() - T0))
TM = np.zeros(3)
for it in range(ITERS):
    if it == ITERS * 2 // 3:   # last third: the 4 biggest positive bones only; normals from the current weights
        zc = np.maximum(z, 0); sup = np.zeros((n, B), bool); sup[np.arange(n)[:, None], np.argsort(-zc, 1)[:, :4]] = True
        sup &= zc > 1e-6; sup[np.arange(n), np.argmax(zc, 1)] = True
        z = zc * sup; z /= z.sum(1, keepdims=True); NF = pair_normals(z); update_pos(z); pair_const(NF)
        K = assemble(pair_blocks(NF)); Mi = precond(K[0], sup)
    t1 = time.time(); b = rhs(z, NF) + KAPPA * np.maximum(z, 0) * sup; t2 = time.time()
    z = pcg(K, Mi, z, b, CGIT); t3 = time.time(); update_pos(z); TM += np.array([t2 - t1, t3 - t2, time.time() - t3])
    if it % 25 == 0 or it == ITERS - 1:
        st = stats(z, NF); print("FLAPSOLVE it %d (%.0fs; rhs/cg/pos %s): train edges>1.5x %.1f, crossed %.1f; min weight %.3f"
                                 % (it, time.time() - T0, np.round(TM, 1), st[0], st[1], z.min()))
z = np.maximum(z, 0) * sup; z /= z.sum(1, keepdims=True)
# --- write: each unknown's points get its weights (top 4, sum 1); everything else untouched
Wn = W0.copy()
for g, ms in enumerate(groups):
    row = np.zeros(NG); row[bset] = z[g]; k4 = np.argsort(-row)[:4]; r4 = np.zeros(NG); r4[k4] = row[k4]; r4 /= r4.sum()
    for m in ms: Wn[m] = r4
chg = np.nonzero(np.abs(Wn - W0).max(1) > 1e-6)[0]
for c in range(NG): mesh.vertex_groups[c].remove(chg.tolist())
for i in chg.tolist():
    for c in np.nonzero(Wn[i] > 0)[0]: mesh.vertex_groups[int(c)].add([i], float(Wn[i, c]), 'REPLACE')
update_pos(z); st1 = stats(z, NF)
fa = np.nonzero(np.isin(np.arange(nv), FLAP) & isfree)[0]
print("FLAPSOLVE done %.0fs: changed %d points (all allowed: %s); train edges>1.5x %.1f -> %.1f, crossed %.1f -> %.1f; "
      "flap mean RightArm %.3f -> %.3f, Spine2 %.3f -> %.3f; back RightArm %.3f -> %.3f"
      % (time.time() - T0, len(chg), bool(inA[chg].all()), st0[0], st1[0], st0[1], st1[1], W0[FLAP, bset[RA]].mean(), Wn[FLAP, bset[RA]].mean(),
         W0[FLAP, bset[S2]].mean(), Wn[FLAP, bset[S2]].mean(), W0[BACK, bset[RA]].mean(), Wn[BACK, bset[RA]].mean()))
print("FLAPSOLVE knobs " + " ".join("%s=%s" % kv for kv in sorted(KN.items())))
np.savez(OUT.replace(".blend", "_w.npz"), chg=chg, W=Wn[chg])
# restore the file's own pose and action, then save
ad.action = keep_act
if keep_act is not None and keep_slot is not None: ad.action_slot = keep_slot
for pb in arm.pose.bones: pb.matrix_basis = keep_basis[pb.name]
scene.frame_set(keep_frame)
bpy.ops.wm.save_as_mainfile(filepath=OUT)
