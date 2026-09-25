import numpy as np
from wlib import *

def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)

def smooth_field(f, E, n, iters, mask=None):
    f = f.copy()
    deg = np.bincount(E.ravel(), minlength=n).astype(np.float64)
    for _ in range(iters):
        acc = np.bincount(E[:, 0], weights=f[E[:, 1]], minlength=n) + np.bincount(E[:, 1], weights=f[E[:, 0]], minlength=n)
        avg = np.where(deg > 0, acc / np.maximum(deg, 1), f)
        g = 0.5 * f + 0.5 * avg
        f = g if mask is None else np.where(mask, g, f)
    return f

def smooth_weights(W, E, n, iters, mask):
    deg = np.bincount(E.ravel(), minlength=n).astype(np.float64)
    W = W.copy()
    for _ in range(iters):
        acc = np.zeros_like(W)
        np.add.at(acc, E[:, 0], W[E[:, 1]]); np.add.at(acc, E[:, 1], W[E[:, 0]])
        avg = acc / np.maximum(deg, 1)[:, None]
        g = 0.5 * W + 0.5 * avg
        W = np.where(mask[:, None], g, W)
    return W

DEF = dict(A=0.30, A_front=0.30, z_top=1.00, z_hem=0.42, spine=0.25,
           ex0=0.20, ex1=0.40, r0=0.13, r1=0.19, belt0=1.03, belt1=1.12,
           csmooth=10, wsmooth=6,
           hood_z0=1.44, hood_z1=1.52, hood_r0=0.13, hood_r1=0.17, hood_zfree0=1.58, hood_zfree1=1.64,
           head_z0=1.44, head_z1=1.52, headb_z0=1.50, headb_z1=1.62, fb0=-0.16, fb1=-0.04, rim_spine=0.6, hood_yc=-0.05, hood_ky=1.6, rim_z0=1.46, rim_z1=1.56,
           arm_ex0=0.06, arm_ex1=0.12, mantle_sh=0.25, arm_d0=0.05, arm_d1=0.10)

def compute(arm, mesh, prm=None, debug=None):
    p = dict(DEF); p.update(prm or {})
    names, W = get_weights(mesh)
    bi = {n: i for i, n in enumerate(names)}
    P = positions(mesh); BP = bone_pts(arm)
    inv, nu = unique_map(P); PU = unique_positions(P, inv, nu); E = unique_edges(mesh, inv)
    WU = np.zeros((nu, len(names))); WU[inv] = W
    x, y, z = PU[:, 0], PU[:, 1], PU[:, 2]
    B = lambda n: bi['mixamorig:' + n] if 'mixamorig:' + n in bi else bi[n]
    armL = [B(n) for n in ('LeftArm', 'LeftForeArm', 'LeftHand', 'LeftHandMiddle4')]
    armR = [B(n) for n in ('RightArm', 'RightForeArm', 'RightHand', 'RightHandMiddle4')]
    lowarm = [B(n) for n in ('LeftForeArm', 'LeftHand', 'LeftHandMiddle4', 'RightForeArm', 'RightHand', 'RightHandMiddle4')]
    headb = [B('Head'), B('HeadTop_End'), B('headfront')]
    legb = [B(n) for n in ('LeftUpLeg','LeftLeg','LeftFoot','LeftToeBase','LeftToe_End','RightUpLeg','RightLeg','RightFoot','RightToeBase','RightToe_End')]

    # ---------- geodesic helpers
    rlegs = np.stack([seg_dist(PU, *BP['mixamorig:' + s])[0] for s in ('LeftUpLeg','LeftLeg','RightUpLeg','RightLeg')], 1).min(1)
    seeds = np.nonzero((z < 0.38) & (z > 0.15) & (rlegs < 0.10))[0]
    exL = dijkstra(nu, E, PU, seeds) - np.maximum(z - 0.38, 0)
    fa = WU[:, lowarm].sum(1)
    aseeds = np.nonzero(fa > 0.8)[0]
    from mathutils.kdtree import KDTree
    kd = KDTree(len(aseeds))
    for i, s in enumerate(aseeds): kd.insert(PU[s], i)
    kd.balance()
    eu = np.array([kd.find(q)[2] for q in PU])
    exA = dijkstra(nu, E, PU, aseeds) - eu

    Wn = WU.copy()
    # ---------- mantle / upper cloth: remove arm weights from non-arm geometry
    armshare_all = WU[:, armL + armR].sum(1)
    dArm = np.minimum(seg_dist(PU, *BP['mixamorig:LeftArm'])[0], seg_dist(PU, *BP['mixamorig:RightArm'])[0])
    m = ss(p['arm_ex0'], p['arm_ex1'], exA) * ss(0.6, 0.7, z) * ss(p['arm_d0'], p['arm_d1'], dArm)
    m = smooth_field(m, E, nu, 6)
    moveL = Wn[:, armL].sum(1) * m; moveR = Wn[:, armR].sum(1) * m
    Wn[:, armL] *= (1 - m)[:, None]; Wn[:, armR] *= (1 - m)[:, None]
    sh = p['mantle_sh']
    Wn[:, B('Spine2')] += (moveL + moveR) * (1 - sh)
    Wn[:, B('LeftShoulder')] += moveL * sh
    Wn[:, B('RightShoulder')] += moveR * sh

    # ---------- hood
    rad = np.hypot(x, (y - p['hood_yc']) / p['hood_ky'])
    hood = ss(p['hood_z0'], p['hood_z1'], z) * np.maximum(1 - ss(p['hood_r0'], p['hood_r1'], rad), ss(p['hood_zfree0'], p['hood_zfree1'], z))
    hood = smooth_field(hood, E, nu, 4)
    fb = ss(p['fb0'], p['fb1'], y)
    hz0 = p['head_z0'] * (1 - fb) + p['headb_z0'] * fb
    hz1 = p['head_z1'] * (1 - fb) + p['headb_z1'] * fb
    hs = np.maximum(np.clip((z - hz0) / (hz1 - hz0), 0, 1) ** 2 * (3 - 2 * np.clip((z - hz0) / (hz1 - hz0), 0, 1)), np.minimum(WU[:, headb].sum(1), 1))
    q = p['rim_spine'] * fb * (1 - ss(p['rim_z0'], p['rim_z1'], z))
    Wh = np.zeros_like(Wn); Wh[:, B('Head')] = hs; Wh[:, B('Neck')] = (1 - hs) * (1 - q); Wh[:, B('Spine2')] = (1 - hs) * q
    Wn = (1 - hood)[:, None] * Wn + hood[:, None] * Wh
    # head weights leaking outside the hood -> neck
    hw = Wn[:, headb].sum(1) * (1 - hood) * (1 - ss(1.55, 1.62, z))
    Wn[:, headb] *= (1 - (1 - hood) * (1 - ss(1.55, 1.62, z)))[:, None]
    Wn[:, B('Neck')] += hw

    # ---------- lower cloth (cape + skirt)
    c_ex = ss(p['ex0'], p['ex1'], exL)
    c_r = ss(p['r0'], p['r1'], rlegs)
    foot = WU[:, [B(n) for n in ('LeftFoot','LeftToeBase','LeftToe_End','RightFoot','RightToeBase','RightToe_End')]].sum(1)
    foot = smooth_field(ss(0.02, 0.2, foot), E, nu, 4)
    c = np.maximum(c_ex, c_r) * (1 - ss(p['belt0'], p['belt1'], z)) * (1 - Wn[:, armL + armR].sum(1)) * (1 - foot) * ss(0.12, 0.20, z)
    c = smooth_field(c, E, nu, p['csmooth'])
    front = 1 - ss(-0.16, -0.06, y)
    A = p['A'] * (1 - front) + p['A_front'] * front
    s = A * ss(p['z_top'], p['z_hem'], z)
    sp = p['spine'] * ss(0.85, 1.12, z)
    fL = ss(-0.07, 0.07, x)
    Wc = np.zeros_like(Wn)
    Wc[:, B('LeftUpLeg')] = s * fL; Wc[:, B('RightUpLeg')] = s * (1 - fL)
    Wc[:, B('Spine')] = sp; Wc[:, B('Hips')] = 1 - s - sp
    Wn = (1 - c)[:, None] * Wn + c[:, None] * Wc
    sm = (c > 0.02) & (z < 1.15)
    Wn = smooth_weights(Wn, E, nu, p['wsmooth'], sm)

    # ---------- normalize, top-4
    Wn = np.maximum(Wn, 0)
    idx = np.argsort(-Wn, axis=1)[:, 4:]
    np.put_along_axis(Wn, idx, 0, axis=1)
    Wn[Wn < 0.005] = 0
    Wn /= Wn.sum(1, keepdims=True)
    if debug is not None:
        debug.update(dict(c=c[inv], hood=hood[inv], m=m[inv], exL=exL[inv], exA=exA[inv]))
    return names, Wn[inv]

def apply(mesh, names, W):
    for vg in list(mesh.vertex_groups):
        mesh.vertex_groups.remove(vg)
    groups = [mesh.vertex_groups.new(name=n) for n in names]
    for i in range(W.shape[0]):
        nz = np.nonzero(W[i])[0]
        for j in nz:
            groups[j].add([i], float(W[i, j]), 'REPLACE')
