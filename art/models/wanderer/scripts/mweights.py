# Weight fixes for the Mixamo-rigged wanderer (same ideas as the Meshy work: weights.py + torso.py).
import numpy as np
from wlib import *
from weights import ss, smooth_field, smooth_weights
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

DEF = dict(
    # cloth (cape + skirt)
    A=0.30, z_top=1.00, z_hem=0.42, spine=0.25, ex0=0.20, ex1=0.40, r0=0.13, r1=0.19,
    belt0=1.03, belt1=1.12, csmooth=10, wsmooth=6,
    # hood
    hood_z0=1.44, hood_z1=1.52, hood_r0=0.13, hood_r1=0.17, hood_zfree0=1.58, hood_zfree1=1.64,
    head_z0=1.44, head_z1=1.52, headb_z0=1.50, headb_z1=1.62, fb0=-0.16, fb1=-0.04, rim_spine=0.6,
    hood_yc=-0.05, hood_ky=1.6, rim_z0=1.46, rim_z1=1.56,
    # mantle
    arm_ex0=0.06, arm_ex1=0.12, mantle_sh=0.25, arm_d0=0.05, arm_d1=0.10, seed_r=0.065,
    # torso
    t_z0=1.02, t_z1=1.065, top0=1.50, top1=1.56, sh_x0=0.07, sh_x1=0.14, sh_z0=1.22, sh_z1=1.34,
    fc_x0=0.10, fc_x1=0.15, fc_y0=-0.13, fc_y1=-0.09, outer=1.0, oz0=1.10, oz1=1.18, tsm=4,
    KZ=[1.03, 1.10, 1.20, 1.30, 1.42, 1.50, 1.58],
    KW=[[0.65, 0.35, 0.00, 0.00, 0.00],
        [0.25, 0.50, 0.25, 0.00, 0.00],
        [0.00, 0.30, 0.50, 0.20, 0.00],
        [0.00, 0.05, 0.35, 0.60, 0.00],
        [0.00, 0.00, 0.10, 0.80, 0.10],
        [0.00, 0.00, 0.00, 0.70, 0.30],
        [0.00, 0.00, 0.00, 0.45, 0.55]],
)


def layer_count(mesh, P):
    """Surfaces crossed by a horizontal ray from the body axis (x=0, y=-0.05) to each vertex."""
    bvh = BVHTree.FromPolygons([tuple(v) for v in P], [tuple(p.vertices) for p in mesh.data.polygons])
    cnt = np.zeros(len(P), np.int32)
    for i in np.nonzero((P[:, 2] > 0.95) & (P[:, 2] < 1.6))[0]:
        c = Vector((0, -0.05, P[i, 2])); v = Vector(P[i]) - c; L = v.length
        if L < 1e-4: continue
        d = v / L; trav = 0.0; o = c.copy()
        while True:
            hit = bvh.ray_cast(o, d, L - 0.006 - trav)
            if hit[0] is None: break
            trav += hit[3] + 1e-4; cnt[i] += 1; o = c + d * trav
            if cnt[i] > 8: break
    return cnt


def compute(arm, mesh, prm=None, debug=None):
    p = dict(DEF); p.update(prm or {})
    names, W = get_weights(mesh)
    bi = {n: i for i, n in enumerate(names)}
    P = positions(mesh).astype(np.float64); BP = bone_pts(arm)
    inv, nu = unique_map(P); PU = unique_positions(P, inv, nu); E = unique_edges(mesh, inv)
    WU = np.zeros((nu, len(names))); WU[inv] = W
    x, y, z = PU[:, 0], PU[:, 1], PU[:, 2]
    B = lambda n: bi['mixamorig:' + n]
    has = lambda n: ('mixamorig:' + n) in bi
    fing = lambda side: [B(side + 'Hand' + f + str(k)) for f in ('Thumb', 'Index') for k in (1, 2, 3, 4) if has(side + 'Hand' + f + str(k))]
    armL = [B('LeftArm'), B('LeftForeArm'), B('LeftHand')] + fing('Left')
    armR = [B('RightArm'), B('RightForeArm'), B('RightHand')] + fing('Right')
    lowarm = [B('LeftForeArm'), B('LeftHand'), B('RightForeArm'), B('RightHand')] + fing('Left') + fing('Right')
    headb = [B('Head')]
    legs = [B(n) for s in ('Left', 'Right') for n in (s + 'UpLeg', s + 'Leg', s + 'Foot', s + 'ToeBase')]
    feet = [B(n) for s in ('Left', 'Right') for n in (s + 'Foot', s + 'ToeBase')]
    chain = [B(n) for n in ('Hips', 'Spine', 'Spine1', 'Spine2', 'Neck')]
    shs = [B(n) for n in ('LeftShoulder', 'RightShoulder', 'LeftArm', 'RightArm')]

    # ---------- geodesic helpers
    rlegs = np.stack([seg_dist(PU, *BP['mixamorig:' + s])[0] for s in ('LeftUpLeg', 'LeftLeg', 'RightUpLeg', 'RightLeg')], 1).min(1)
    seeds = np.nonzero((z < 0.38) & (z > 0.15) & (rlegs < 0.10))[0]
    exL = dijkstra(nu, E, PU, seeds) - np.maximum(z - 0.38, 0)
    fa = WU[:, lowarm].sum(1)
    dLow = np.stack([seg_dist(PU, *BP['mixamorig:' + s_])[0] for s_ in ('LeftForeArm', 'LeftHand', 'RightForeArm', 'RightHand')], 1).min(1)
    aseeds = np.nonzero((fa > 0.8) & (dLow < p['seed_r']))[0]
    kd = KDTree(len(aseeds))
    for i, s_ in enumerate(aseeds): kd.insert(PU[s_], i)
    kd.balance()
    eu = np.array([kd.find(q)[2] for q in PU])
    exA = dijkstra(nu, E, PU, aseeds) - eu

    Wn = WU.copy()
    # ---------- mantle: arm weights off the cloth that lies over the upper arm
    dArm = np.minimum(seg_dist(PU, *BP['mixamorig:LeftArm'])[0], seg_dist(PU, *BP['mixamorig:RightArm'])[0])
    m = ss(p['arm_ex0'], p['arm_ex1'], exA) * ss(0.6, 0.7, z) * ss(p['arm_d0'], p['arm_d1'], dArm)
    m = smooth_field(m, E, nu, 6)
    moveL = Wn[:, armL].sum(1) * m; moveR = Wn[:, armR].sum(1) * m
    Wn[:, armL] *= (1 - m)[:, None]; Wn[:, armR] *= (1 - m)[:, None]
    sh = p['mantle_sh']
    Wn[:, B('Spine2')] += (moveL + moveR) * (1 - sh)
    Wn[:, B('LeftShoulder')] += moveL * sh
    Wn[:, B('RightShoulder')] += moveR * sh

    # ---------- hood: rigid on Head, lowest rim to Neck / Spine2
    rad = np.hypot(x, (y - p['hood_yc']) / p['hood_ky'])
    hood = ss(p['hood_z0'], p['hood_z1'], z) * np.maximum(1 - ss(p['hood_r0'], p['hood_r1'], rad), ss(p['hood_zfree0'], p['hood_zfree1'], z))
    hood = smooth_field(hood, E, nu, 4)
    fb = ss(p['fb0'], p['fb1'], y)
    hz0 = p['head_z0'] * (1 - fb) + p['headb_z0'] * fb
    hz1 = p['head_z1'] * (1 - fb) + p['headb_z1'] * fb
    hs = np.maximum(ss(hz0, hz1, z), np.minimum(WU[:, headb].sum(1), 1))
    q = p['rim_spine'] * fb * (1 - ss(p['rim_z0'], p['rim_z1'], z))
    Wh = np.zeros_like(Wn); Wh[:, B('Head')] = hs; Wh[:, B('Neck')] = (1 - hs) * (1 - q); Wh[:, B('Spine2')] = (1 - hs) * q
    Wn = (1 - hood)[:, None] * Wn + hood[:, None] * Wh
    hw = Wn[:, headb].sum(1) * (1 - hood) * (1 - ss(1.55, 1.62, z))
    Wn[:, headb] *= (1 - (1 - hood) * (1 - ss(1.55, 1.62, z)))[:, None]
    Wn[:, B('Neck')] += hw

    # ---------- lower cloth (cape + skirt): Hips/Spine, fading to ~30% nearest thigh at the hem
    c_ex = ss(p['ex0'], p['ex1'], exL)
    c_r = ss(p['r0'], p['r1'], rlegs)
    foot = smooth_field(ss(0.02, 0.2, WU[:, feet].sum(1)), E, nu, 4)
    c = np.maximum(c_ex, c_r) * (1 - ss(p['belt0'], p['belt1'], z)) * (1 - Wn[:, armL + armR].sum(1)) * (1 - foot) * ss(0.12, 0.20, z)
    c = smooth_field(c, E, nu, p['csmooth'])
    s = p['A'] * ss(p['z_top'], p['z_hem'], z)
    sp = p['spine'] * ss(0.85, 1.12, z)
    fL = ss(-0.07, 0.07, x)
    Wc = np.zeros_like(Wn)
    Wc[:, B('LeftUpLeg')] = s * fL; Wc[:, B('RightUpLeg')] = s * (1 - fL)
    Wc[:, B('Spine')] = sp; Wc[:, B('Hips')] = 1 - s - sp
    Wn = (1 - c)[:, None] * Wn + c[:, None] * Wc
    sm = (c > 0.02) & (z < 1.15)
    Wn = smooth_weights(Wn, E, nu, p['wsmooth'], sm)

    # ---------- torso: chain weights by height along the straight spine
    cnt = layer_count(mesh, P)
    cU = np.zeros(nu); np.maximum.at(cU, inv, np.minimum(cnt, 3).astype(float))
    inner = 1 - ss(1.3, 1.9, cU)
    fc = (1 - ss(p['fc_x0'], p['fc_x1'], np.abs(x))) * (1 - ss(p['fc_y0'], p['fc_y1'], y))
    inner = smooth_field(np.maximum(inner, fc), E, nu, 3)
    armsh = WU[:, armL + armR].sum(1)
    notarm = 1 - ss(0.35, 0.7, armsh)
    top = 1 - ss(p['top0'], p['top1'], z)
    T = np.clip(inner * ss(p['t_z0'], p['t_z1'], z) * (1 - hood) * notarm * top, 0, 1)
    KW = np.array(p['KW'], float)
    G = np.stack([np.interp(z, p['KZ'], KW[:, k]) for k in range(5)], 1)
    G /= G.sum(1, keepdims=True)
    loc = ss(p['sh_x0'], p['sh_x1'], np.abs(x)) * ss(p['sh_z0'], p['sh_z1'], z)
    Wt = Wn.copy()
    Wt[:, shs] = Wn[:, shs] * loc[:, None]
    Wt[:, legs] = 0
    Wt[:, chain] = 0
    Wt[:, chain] = G * np.maximum(1 - Wt.sum(1), 0)[:, None]
    Wm = (1 - T)[:, None] * Wn + T[:, None] * Wt
    # outer layers (mantle, upper back cape): re-spread their chain share along the same heights
    To = np.clip(p['outer'] * (1 - inner) * ss(p['oz0'], p['oz1'], z) * (1 - hood) * notarm * top, 0, 1)
    Wo = Wm.copy(); cs = Wm[:, chain].sum(1); Wo[:, chain] = G * cs[:, None]
    Wm = (1 - To)[:, None] * Wm + To[:, None] * Wo
    TT = np.maximum(T, To)
    Wm = smooth_weights(Wm, E, nu, p['tsm'], TT > 0.02)
    Wn = Wm

    # ---------- normalize, top-4
    Wn = np.maximum(Wn, 0)
    idx = np.argsort(-Wn, axis=1)[:, 4:]
    np.put_along_axis(Wn, idx, 0, axis=1)
    Wn[Wn < 0.005] = 0
    Wn /= Wn.sum(1, keepdims=True)
    if debug is not None:
        debug.update(dict(c=c[inv], hood=hood[inv], m=m[inv], T=TT[inv], exA=exA[inv], dArm=dArm[inv]))
    return names, Wn[inv]


def _ss_arr(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def apply(mesh, names, W):
    for vg in list(mesh.vertex_groups):
        mesh.vertex_groups.remove(vg)
    groups = [mesh.vertex_groups.new(name=n) for n in names]
    for j, g in enumerate(groups):
        nz = np.nonzero(W[:, j])[0]
        vals = W[nz, j]
        # batch identical weights is not possible in general; add per vertex
        for i, w in zip(nz.tolist(), vals.tolist()):
            g.add([i], w, 'REPLACE')


def stats(mesh, names, W, P):
    def rep(tag, msk):
        s_ = W[msk].sum(0); o = np.argsort(-s_)[:5]
        print(tag, int(msk.sum()), [(names[i].split(':')[-1], round(float(s_[i] / max(msk.sum(), 1)), 2)) for i in o])
    x, y, z = P.T
    for z0 in (0.3, 0.5, 0.7, 0.9):
        rep(f"BACK z{z0}", (y > 0.08) & (z > z0) & (z < z0 + 0.2) & (np.abs(x) < 0.2))
        rep(f"FRONT z{z0}", (y < -0.12) & (z > z0) & (z < z0 + 0.2) & (np.abs(x) < 0.12))
    for z0 in np.arange(1.0, 1.8, 0.1):
        rep(f"CENTER z{z0:.1f}", (np.abs(x) < 0.1) & (z > z0) & (z < z0 + 0.1))
