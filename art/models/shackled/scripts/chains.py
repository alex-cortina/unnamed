# The new Shackled's chains, rebuilt (Blender 5.2). The user's ask, 2026-10-07, on the new Meshy model ("The Shackled
# Colossus"): Meshy's chains look "really messed up"; "grab the chains from our other model and just put it on this
# guy" - all of his chains. The old model's links were made by chain.py: clean, even links, coloured from a baked
# texture (shackled-chain-baked.png). Here the same links, with that same texture, go on every chain of the new model.
#  1. The chains are found (measured 2026-10-07): faces that stick out of the body (bump: more than BUMP over a smoothed
#     copy of it) and are coloured like the rusty chain (hue below HUE_MAX, saturation above SAT_MIN, darker than
#     VAL_MAX; his skin is lighter, his cloth greener). Joined pieces of at least MIN_FACES faces are chains, but the
#     wrist cuffs (leather, at CUFFS).
#  2. Each piece is shrunk to its middle line (each point moved to the middle of its neighbours, across the chain), and
#     the line is traced (straight through crossings), joined where pieces meet, and smoothed.
#  3. The old chain is pressed flat into the body (chain.iron: the body's points near it moved onto a smooth surface
#     spanning the skin round them, with the nearest skin's texture). Chain pieces not joined to the body (the short
#     chains hanging from the wrists) are removed; new ones hang in their place.
#  4. New links (chain.py's link: WIRE, WIDE, LONG) are laid along each line at an even pitch, flat on the body and
#     standing on edge in turn. Where a chain crosses another (or itself), the later one is lifted LIFT over it.
#  5. Their colour: the old model's chain texture, one of its TILES_USED tiles per link, in turn.
# It prints CHAINS lines.
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

import chain as old

BUMP = 0.003         # m over the smoothed body
HUE_MAX = 28.0       # degrees
SAT_MIN = 0.32
VAL_MAX = 0.42
MIN_FACES = 300
CUFFS = [(0.545, -0.035, 0.105), (-0.545, -0.035, 0.105)]   # measured: the wrist cuffs' middles
CUFF_RADIUS = 0.06
HANG_NEAR = 0.15     # m: a chain piece this near a cuff, its line steep (HANG_STEEP), hangs from it
HANG_STEEP = 0.8
CONTRACT_R = 0.03    # m: the neighbours a point moves to the middle of
CONTRACT_STEPS = 12
MIN_LINE = 0.12      # m: a shorter line on the body (a stub between crossings) gets no links
CLOSE_GAP = 0.15     # m: a line longer than CLOSE_MIN whose ends are this near is a ring (Meshy left its hidden side out)
CLOSE_MIN = 0.30
LIFT = 0.018         # m a chain is lifted where it crosses another
CROSS_NEAR = 0.035   # m: closer than this to another chain is a crossing
SHIFT = 0.06        # m across the chain: where the flattened skin's texture comes from (_retexture)
PATCH_PX = 2048     # the repainted skin's own texture, square
GROW = 0.012        # m round the flattened skin: repainted too (the rust round the old chain)
BLUR_PX = 10        # the texture softened this much: its colour and shading, below it its grain
GRAIN_MAX = 0.06    # the grain's strength at most (colour; ...
NRM_GRAIN_MAX = 0.15  # ... bumps): next to a seam of the texture, its 'grain' is the gap between pieces
RELAX = 0.015       # m round the flattened skin where its edge is smoothed into the body (_relax)
RELAX_STEPS = 15
TILES_USED = 26      # the old texture's tiles that hold a link (chain.py: 26 links)
PITCH = old.PITCH


def _kd(points):
    kd = KDTree(len(points))
    for i, p in enumerate(points):
        kd.insert(Vector(p), i)
    kd.balance()
    return kd


def _mesh_arrays(me):
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    lv = np.empty(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", lv)
    ls = np.empty(len(me.polygons), np.int64)
    me.polygons.foreach_get("loop_start", ls)
    lt = np.empty(len(me.polygons), np.int64)
    me.polygons.foreach_get("loop_total", lt)
    return co.reshape(-1, 3), lv, ls, lt


def _face_colours(me, color, ls, lt):
    W, H = color.size
    px = np.empty(W * H * 4, np.float32)
    color.pixels.foreach_get(px)
    px = px.reshape(H, W, 4)[:, :, :3]
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    nf = len(ls)
    c = np.zeros((nf, 2))
    for j in range(4):
        c += uv[ls + np.minimum(j, lt - 1)]
    c /= 4
    col = np.zeros((nf, 3))
    for k in range(4):
        corner = uv[ls + np.minimum(k, lt - 1)]
        for t in (0.0, 0.5):
            p = c * (1 - t) + corner * t
            x = np.clip((p[:, 0] * W).astype(int), 0, W - 1)
            y = np.clip((p[:, 1] * H).astype(int), 0, H - 1)
            col += px[y, x]
    return col / 8


def _bumps(co, lv, ls, lt):
    """Each face's height over a smoothed copy of the body (m)."""
    nv = len(co)
    r, c = [], []
    for k in range(4):
        a = lv[ls + np.minimum(k, lt - 1)]
        b = lv[ls + np.where(k + 1 < lt, k + 1, 0)]
        r += [a, b]
        c += [b, a]
    key = np.unique(np.concatenate(r) * nv + np.concatenate(c))
    r, c = key // nv, key % nv
    deg = np.maximum(np.bincount(r, minlength=nv), 1).astype(float)[:, None]

    def lap(x):
        o = np.zeros_like(x)
        np.add.at(o, r, x[c])
        return o / deg
    p = co.copy()
    for _ in range(60):
        p = 0.5 * p + 0.5 * lap(p)
    fv = [lv[ls + np.minimum(k, lt - 1)] for k in range(4)]
    P = [co[x] for x in fv]
    fn = np.cross(P[2] - P[0], P[3] - P[1])
    fn /= np.linalg.norm(fn, axis=1, keepdims=True) + 1e-12
    vn = np.zeros_like(co)
    for x in fv:
        np.add.at(vn, x, fn)
    for _ in range(20):
        vn = lap(vn)
        vn /= np.linalg.norm(vn, axis=1, keepdims=True) + 1e-12
    h = ((co - p) * vn).sum(1)
    return np.mean([h[x] for x in fv], 0)


def find_chains(mesh, color):
    """Chain faces (bool per face) and the pieces: a list of face index arrays (see 1)."""
    me = mesh.data
    co, lv, ls, lt = _mesh_arrays(me)
    col = _face_colours(me, color, ls, lt)
    mx, mn = col.max(1), col.min(1)
    val = mx
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    r, g, b = col.T
    d = np.maximum(mx - mn, 1e-6)
    hue = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    bump = _bumps(co, lv, ls, lt)
    cand = (bump > BUMP) & (hue < HUE_MAX) & (sat > SAT_MIN) & (val < VAL_MAX)
    rust = (hue < HUE_MAX) & (sat > SAT_MIN) & (val < VAL_MAX)   # (rust-coloured, sticking out or not: see _retexture)
    tag = me.attributes.new("rusty", 'INT', 'FACE')   # (a tag: face numbers change when faces go)
    tag.data.foreach_set("value", rust.astype(np.int32))
    idx = np.where(cand)[0]
    parent = {int(f): int(f) for f in idx}

    def root(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    first = {}
    for f in idx:
        for k in range(lt[f]):
            v = int(lv[ls[f] + k])
            if v in first:
                ra, rb = root(int(f)), root(first[v])
                if ra != rb:
                    parent[ra] = rb
            else:
                first[v] = int(f)
    roots = np.array([root(int(f)) for f in idx])
    fc = np.empty(len(me.polygons) * 3)
    me.polygons.foreach_get("center", fc)
    fc = fc.reshape(-1, 3)
    pieces = []
    for rt in np.unique(roots):
        fs = idx[roots == rt]
        if len(fs) < MIN_FACES:
            continue
        mid = fc[fs].mean(0)
        if any(np.linalg.norm(mid - np.array(c)) < CUFF_RADIUS for c in CUFFS):
            continue
        pieces.append(fs)
    chain_faces = np.zeros(len(me.polygons), bool)
    for fs in pieces:
        chain_faces[fs] = True
    print("CHAINS found: %d faces in %d pieces (%s faces each)" % (chain_faces.sum(), len(pieces),
                                                                 ", ".join(str(len(fs)) for fs in pieces)))
    return chain_faces, pieces


# --- 2. the middle lines

def _contract(P):
    for _ in range(CONTRACT_STEPS):
        kd = _kd(P)
        Q = P.copy()
        for i, p in enumerate(P):
            nb = kd.find_range(Vector(p), CONTRACT_R)
            if len(nb) < 4:
                continue
            X = np.array([tuple(n[0]) for n in nb])
            c = X.mean(0)
            t = np.linalg.svd(X - c, full_matrices=False)[2][0]
            Q[i] = c + t * ((p - c) @ t)
        P = Q
    key = np.round(P / 0.006).astype(np.int64)
    _, first = np.unique(key, axis=0, return_index=True)
    return P[np.sort(first)]


def _walk(C, start, d, closed_to):
    path = [start]
    p = C[start]
    for _ in range(2000):
        v = C - p
        dist = np.linalg.norm(v, axis=1)
        ok = np.where((dist > 0.008) & (dist < 0.024))[0]
        if not len(ok):
            break
        cosv = (v[ok] @ d) / dist[ok]
        good = cosv > 0.8
        if not good.any():
            break
        cand, cosv = ok[good], cosv[good]
        j = cand[np.argmax(cosv - 0.15 * np.abs(dist[cand] - 0.016) / 0.016)]
        nd = (C[j] - p) / np.linalg.norm(C[j] - p)
        d = 0.6 * d + 0.4 * nd
        d /= np.linalg.norm(d)
        p = C[j]
        path.append(j)
        if len(path) > 8 and np.linalg.norm(p - C[closed_to]) < 0.024 and (C[closed_to] - p) @ d > 0:
            return path, True
    return path, False


def _length(P):
    return float(np.linalg.norm(np.diff(P, axis=0), axis=1).sum())


def _resample(P, step, closed=False):
    Q = np.vstack([P, P[:1]]) if closed else P
    s = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))])
    t = np.arange(0.0, s[-1] - (step * 0.5 if closed else 0.0), step)
    return np.stack([np.interp(t, s, Q[:, k]) for k in range(3)], 1)


def _smooth(P, closed, n):
    P = P.copy()
    for _ in range(n):
        if closed:
            P = 0.25 * np.roll(P, 1, 0) + 0.5 * P + 0.25 * np.roll(P, -1, 0)
        else:
            P[1:-1] = 0.25 * P[:-2] + 0.5 * P[1:-1] + 0.25 * P[2:]
    return P


def _trace(C):
    """Ordered lines through a piece's middle points: [(points, closed)]."""
    n = len(C)
    visited = np.zeros(n, bool)
    lines = []
    while True:
        free = np.where(~visited)[0]
        if len(free) < 6:
            break
        s = free[0]
        near = C[np.linalg.norm(C - C[s], axis=1) < 0.02]
        if len(near) < 3:
            visited[s] = True
            continue
        d = np.linalg.svd(near - near.mean(0))[2][0]
        a, closed = _walk(C, s, d, s)
        path = a if closed else _walk(C, s, -d, s)[0][::-1] + a[1:]
        P = C[path]
        for q in P:
            visited[np.linalg.norm(C - q, axis=1) < 0.012] = True
        if _length(P) > 0.05:
            lines.append([P, closed])
    # drop a line lying on a longer one
    lines.sort(key=lambda L: -_length(L[0]))
    kept = []
    for P, c in lines:
        if any((np.min(np.linalg.norm(P[:, None] - Q[None], axis=2), axis=1) < 0.015).mean() > 0.6 for Q, _ in kept):
            continue
        kept.append([P, c])
    lines = kept

    def tang(P, end):
        a, b = (P[-1], P[max(0, len(P) - 5)]) if end else (P[0], P[min(len(P) - 1, 4)])
        t = a - b
        return t / np.linalg.norm(t)
    # join ends that meet, facing each other
    while True:
        best = None
        for i, (Pi, ci) in enumerate(lines):
            if ci:
                continue
            for j, (Pj, cj) in enumerate(lines):
                if cj:
                    continue
                for ei in (0, 1):
                    for ej in (0, 1):
                        if (i == j and ei == ej) or (i == j and len(Pi) < 10):
                            continue
                        a = Pi[-1] if ei else Pi[0]
                        b = Pj[-1] if ej else Pj[0]
                        g = float(np.linalg.norm(a - b))
                        if g > 0.05:
                            continue
                        ta, tb = tang(Pi, ei), tang(Pj, ej)
                        c1 = float(ta @ -tb)
                        c2 = float(ta @ ((b - a) / g)) if g > 0.005 else 1.0
                        if c1 < 0.6 or c2 < 0.5:
                            continue
                        sc = g - 0.02 * c1
                        if best is None or sc < best[0]:
                            best = (sc, i, ei, j, ej)
        if best is None:
            break
        _, i, ei, j, ej = best
        if i == j:
            lines[i][1] = True
            continue
        A = lines[i][0] if ei else lines[i][0][::-1]
        B = lines[j][0] if not ej else lines[j][0][::-1]
        for x in sorted((i, j), reverse=True):
            lines.pop(x)
        lines.append([np.vstack([A, B]), False])
    out = []
    for P, c in lines:
        if _length(P) < 0.06:
            continue
        if not c and _length(P) > CLOSE_MIN and np.linalg.norm(P[0] - P[-1]) < CLOSE_GAP:
            c = True
        out.append((_smooth(_resample(P, 0.006, c), c, 6), c))
    return out


def middle_lines(mesh, pieces):
    """[(points, closed, hanging)], and the hanging pieces' faces (bool per face)."""
    me = mesh.data
    co, lv, ls, lt = _mesh_arrays(me)
    lines = []
    hanging_faces = np.zeros(len(me.polygons), bool)
    for fs in pieces:
        vs = np.unique(np.concatenate([lv[ls[f]:ls[f] + lt[f]] for f in fs]))
        traced = _trace(_contract(co[vs]))
        mid = co[vs].mean(0)
        steep = all(abs((P[-1] - P[0])[2]) / max(_length(P), 1e-6) > HANG_STEEP for P, _ in traced)
        hang = steep and any(np.linalg.norm(mid - np.array(c)) < HANG_NEAR for c in CUFFS)
        if hang:
            hanging_faces[fs] = True
        lines += [(P, c, hang) for P, c in traced if hang or _length(P) >= MIN_LINE]
    print("CHAINS middle lines: %s" % ", ".join("%.2f m%s%s" % (_length(P), " (loop)" if c else "",
                                                                 " (hanging)" if h else "") for P, c, h in lines))
    return lines, hanging_faces


# --- 3. the old chain away

def _free_pieces(mesh, chain_faces, hanging_faces):
    """Chain faces in pieces of the mesh not joined to the body, and the hanging chains' faces: removed. Returns how
    many, and the chain faces left (bool per face)."""
    me = mesh.data
    tag = me.attributes.new("chain_tag", 'INT', 'FACE')   # (face numbers change when faces go: a tag keeps them)
    tag.data.foreach_set("value", chain_faces.astype(np.int32))
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    seen = set()
    body = None
    parts = []
    for f in bm.faces:
        if f.index in seen:
            continue
        part = [f]
        seen.add(f.index)
        k = 0
        while k < len(part):
            for e in part[k].edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index)
                        part.append(g)
            k += 1
        parts.append(part)
    body = max(parts, key=len)
    gone = [f for f in bm.faces if hanging_faces[f.index]]
    for part in parts:
        if part is body:
            continue
        if np.mean([chain_faces[f.index] for f in part]) > 0.3:
            gone += [f for f in part if not hanging_faces[f.index]]
    bmesh.ops.delete(bm, geom=gone, context='FACES')
    bm.to_mesh(me)
    bm.free()
    me.update()
    left = np.empty(len(me.polygons), np.int32)
    me.attributes["chain_tag"].data.foreach_get("value", left)
    me.attributes.remove(me.attributes["chain_tag"])
    return len(gone), left.astype(bool)


# --- 4. the links

def _frames(tree, faces_normal, P, closed, hanging):
    S = np.zeros_like(P)
    Nn = np.zeros_like(P)
    for i, p in enumerate(P):
        loc, nor, fi, _ = tree.find_nearest(Vector(p))
        S[i] = loc
        Nn[i] = faces_normal[fi]
    if hanging:   # (a hanging chain: its own points, and a level normal across it)
        S = P.copy()
        t = P[-1] - P[0]
        side = np.cross(t, [0, 0, 1.0])
        Nn[:] = side / (np.linalg.norm(side) + 1e-9)
    S = _smooth(S, closed, 20)
    Nn = _smooth(Nn, closed, 30)
    Nn /= np.linalg.norm(Nn, axis=1)[:, None]
    return S, Nn


def _places(S, Nn, closed, lift):
    seg = np.linalg.norm(np.diff(np.vstack([S, S[:1]]) if closed else S, axis=0), axis=1)
    s = np.concatenate([[0.0], np.cumsum(seg)])
    total = s[-1]
    Sc = np.vstack([S, S[:1]]) if closed else S
    Nc = np.vstack([Nn, Nn[:1]]) if closed else Nn
    Lc = np.concatenate([lift, lift[:1]]) if closed else lift
    n = max(1, 2 * round(total / PITCH / 2)) if closed else max(1, round(total / PITCH))
    pitch = total / n

    def at(d, arr):
        d = d % total if closed else min(max(d, 0.0), total)
        return np.array([np.interp(d, s, arr[:, j]) for j in range(arr.shape[1])]) if arr.ndim == 2 \
            else float(np.interp(d, s, arr))
    places = []
    for k in range(n):
        d = k * pitch if closed else (k + 0.5) * pitch
        nrm = Vector(at(d, Nc)).normalized()
        p = Vector(at(d, Sc)) + nrm * at(d, Lc)
        tan = Vector(at(d + pitch / 2, Sc)) - Vector(at(d - pitch / 2, Sc))
        tan = (tan - tan.dot(nrm) * nrm).normalized()
        side = nrm.cross(tan)
        if k % 2 == 0:
            R = Matrix(((tan.x, side.x, nrm.x), (tan.y, side.y, nrm.y), (tan.z, side.z, nrm.z)))
            c = p + nrm * (old.WIRE / 2 + old.GAP)
        else:
            R = Matrix(((tan.x, nrm.x, -side.x), (tan.y, nrm.y, -side.y), (tan.z, nrm.z, -side.z)))
            c = p + nrm * (old.WIDE / 2 - old.SINK)
        places.append((Matrix.Translation(c) @ R.to_4x4(), p))
    return places, pitch


def _lifts(lines):
    """Per line, per point: how far it is lifted over a chain it crosses (the later line, or the later part of a line,
    goes over)."""
    lifts = [np.zeros(len(P)) for P, _ in lines]
    arcs = []
    for P, c in lines:
        arcs.append(np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]))
    for i, (P, ci) in enumerate(lines):
        under = []
        for j in range(i + 1):
            Q = lines[j][0]
            d = np.linalg.norm(P[:, None] - Q[None], axis=2)
            if j == i:   # itself: only the part well before this point along it
                far = np.abs(arcs[i][:, None] - arcs[i][None]) > 0.15
                d = np.where(far & (np.arange(len(P))[:, None] > np.arange(len(P))[None]), d, 9.0)
            under.append(d.min(1))
        near = np.min(under, 0) < CROSS_NEAR
        # spread the lift smoothly over 6 cm either side of the crossing
        lf = near.astype(float)
        for _ in range(10):
            lf = np.maximum(lf, 0.5 * (np.roll(lf, 1) + np.roll(lf, -1)) if ci else
                            np.concatenate([[lf[0]], 0.5 * (lf[:-2] + lf[2:]), [lf[-1]]]))
        lifts[i] = LIFT * _smooth(lf, ci, 5)
    return lifts


def _snapshot(mesh):
    """The body before the old chain is pressed flat: its points, and its triangles with their texture places, minus
    the rust-coloured ones (the source _retexture copies skin from)."""
    me = mesh.data
    me.calc_loop_triangles()
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    rusty = np.empty(len(me.polygons), np.int32)
    me.attributes["rusty"].data.foreach_get("value", rusty)
    me.attributes.remove(me.attributes["rusty"])
    uv = me.uv_layers.active.data
    tris, tri_uv = [], []
    for t in me.loop_triangles:
        if rusty[t.polygon_index]:
            continue
        tris.append(tuple(t.vertices))
        tri_uv.append([uv[li].uv.copy() for li in t.loops])
    return co, tris, tri_uv


def _relax(mesh, co0):
    """Smooths the flattened skin's edge into the body (2026-10-08: where chain.iron's smooth surface met the body round
    it, the shape had a step that caught the light, in shiny ridges): the flattened points and those within RELAX of
    them move toward their neighbours' middle, RELAX_STEPS times; the body further out stays."""
    me = mesh.data
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    region = np.linalg.norm(co - co0, axis=1) > 1e-6
    rkd = _kd(co[region])
    band = region.copy()
    for i in np.where(~region)[0]:
        if rkd.find(Vector(co[i]))[2] < RELAX:
            band[i] = True
    ed = np.empty(len(me.edges) * 2, np.int64)
    me.edges.foreach_get("vertices", ed)
    ed = ed.reshape(-1, 2)
    local = ed[band[ed[:, 0]] | band[ed[:, 1]]]
    deg = np.maximum(np.bincount(local.ravel(), minlength=len(co)), 1).astype(float)[:, None]
    x = co.copy()
    for _ in range(RELAX_STEPS):
        acc = np.zeros_like(x)
        np.add.at(acc, local[:, 0], x[local[:, 1]])
        np.add.at(acc, local[:, 1], x[local[:, 0]])
        x[band] = 0.5 * x[band] + 0.5 * (acc[band] / deg[band])
    me.vertices.foreach_set("co", x.ravel())
    me.update()
    print("CHAINS the flattened skin's edge smoothed in: %d points (%d of them round it), deepest move %.4f m"
          % (band.sum(), band.sum() - region.sum(), np.linalg.norm(x - co, axis=1).max()))


def _box_blur(img, r, passes=3):
    """A soft blur (box blurs one after another, about a Gaussian), the image's own size."""
    out = img.astype(np.float32)
    for _ in range(passes):
        for axis in (0, 1):
            pad = [(0, 0)] * out.ndim
            pad[axis] = (r + 1, r)
            c = np.cumsum(np.pad(out, pad, mode='edge'), axis=axis, dtype=np.float64)
            n = out.shape[axis]
            hi = np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=axis)
            lo = np.take(c, np.arange(0, n), axis=axis)
            out = ((hi - lo) / (2 * r + 1)).astype(np.float32)
    return out


def _pixels(image):
    W, H = image.size
    px = np.empty(W * H * 4, np.float32)
    image.pixels.foreach_get(px)
    return px.reshape(H, W, 4)[:, :, :3]


def _sample(img, uv):
    """Bilinear samples of img (H x W x 3) at texture places uv (n x 2)."""
    H, W = img.shape[:2]
    sx = np.clip(uv[:, 0] * W - 0.5, 0, W - 1.001)
    sy = np.clip(uv[:, 1] * H - 0.5, 0, H - 1.001)
    ix, iy = sx.astype(int), sy.astype(int)
    fx, fy = (sx - ix)[:, None], (sy - iy)[:, None]
    return (img[iy, ix] * (1 - fx) * (1 - fy) + img[iy, ix + 1] * fx * (1 - fy)
            + img[iy + 1, ix] * (1 - fx) * fy + img[iy + 1, ix + 1] * fx * fy)


def _rusty(col):
    mx, mn = col.max(1), col.min(1)
    r, g, b = col.T
    d = np.maximum(mx - mn, 1e-6)
    hue = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    return (hue < HUE_MAX) & (sat > SAT_MIN) & (mx < VAL_MAX)


def _retexture(mesh, before, lines, color, normal=None):
    """The pressed-flat skin's texture, painted again to look like the rest of his skin (2026-10-08, the user: "this
    blurry spot on his chest here with the chain"; then, of a first repaint copying the skin 6 cm beside the chain,
    "make it look like the rest of his body, nice and natural ... nicely blend it in and make it smooth"). Measured:
    chain.iron gave each flattened point the texture of the nearest skin, still rust-coloured next to the chain, and
    half its faces straddled one of the texture's seams (Meshy cut it in about 3,500 pieces) and took one colour, in
    blocks; the copy from beside the chain brought that skin's shadows and creases along, and had no fine bumps.
    So the flattened faces, and the faces within GROW of them (the rust round the old chain), get a texture of their
    own, PATCH_PX square, laid out afresh, painted pixel by pixel in two layers:
     1. the colour and shading: blended smoothly (harmonic) from the skin round them, as it is at their edge (the
        texture there softened, BLUR_PX; rust-coloured edge points left out), so it meets it without a seam;
     2. the fine grain: only the texture's finest detail (it, less its softened copy), colour and bumps, from the skin
        SHIFT across the chain (the body as it was, rust-coloured faces and the old chain left out), so it is skin.
    (The bumps: their own normal map, the grain of the old one round a flat normal.)"""
    import bpy
    from mathutils.geometry import barycentric_transform
    co0, tris, tri_uv = before
    me = mesh.data
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    region = np.linalg.norm(co - co0, axis=1) > 1e-6
    keep = [k for k, t in enumerate(tris) if not any(region[j] for j in t)]   # (the grain's source: skin only)
    stris = [tris[k] for k in keep]
    suv = np.array([[tuple(u) for u in tri_uv[k]] for k in keep])
    tree = BVHTree.FromPolygons([tuple(p) for p in co0], stris)
    pts, tans = [], []
    for P, closed, hanging in lines:
        if hanging:
            continue
        t = np.gradient(P, axis=0)
        t /= np.linalg.norm(t, axis=1)[:, None] + 1e-12
        pts.append(P)
        tans.append(t)
    pts = np.vstack(pts)
    tans = np.vstack(tans)
    kd = _kd(pts)
    # the patch: the flattened faces and the faces within GROW of them
    rkd = _kd(co[region])
    grown = region.copy()
    for i in np.where(~region)[0]:
        if rkd.find(Vector(co[i]))[2] < GROW:
            grown[i] = True
    pv = np.empty(len(me.polygons), np.int64)
    in_patch = np.zeros(len(me.polygons), bool)
    for p in me.polygons:
        in_patch[p.index] = any(grown[v] for v in p.vertices)
    faces = list(np.where(in_patch)[0])
    verts = sorted({v for f in faces for v in me.polygons[f].vertices})
    vidx = {v: k for k, v in enumerate(verts)}
    # 1. the colour and shading: fixed at the patch's edge, blended in between
    tex = _pixels(color)
    soft = _box_blur(tex, BLUR_PX)
    uv = me.uv_layers.active.data
    edge_uv = {}
    for p in me.polygons:
        if in_patch[p.index]:
            continue
        for v, li in zip(p.vertices, p.loop_indices):
            if v in vidx and v not in edge_uv:
                edge_uv[v] = tuple(uv[li].uv)
    n = len(verts)
    low = np.zeros((n, 3), np.float32)
    fixed = np.zeros(n, bool)
    if edge_uv:
        ev = list(edge_uv)
        ec = _sample(soft, np.array([edge_uv[v] for v in ev]))
        ok = ~_rusty(ec)
        for v, c, good in zip(ev, ec, ok):
            if good:
                low[vidx[v]] = c
                fixed[vidx[v]] = True
    low[~fixed] = low[fixed].mean(0) if fixed.any() else 0.5
    ed = np.empty(len(me.edges) * 2, np.int64)
    me.edges.foreach_get("vertices", ed)
    ed = ed.reshape(-1, 2)
    inside = np.array([a in vidx and b in vidx for a, b in ed])
    e = np.array([(vidx[a], vidx[b]) for a, b in ed[inside]])
    deg = np.maximum(np.bincount(e.ravel(), minlength=n), 1).astype(np.float32)[:, None]
    free = ~fixed
    for step in range(20000):
        acc = np.zeros_like(low)
        np.add.at(acc, e[:, 0], low[e[:, 1]])
        np.add.at(acc, e[:, 1], low[e[:, 0]])
        new = acc / deg
        moved = float(np.abs(new[free] - low[free]).max()) if free.any() else 0.0
        low[free] = new[free]
        if moved < 1e-5:
            break
    # 2. the fine grain's source: SHIFT across the chain
    src_p = {}
    for i in verts:
        v = Vector(co[i])
        if region[i]:
            _, k, _ = kd.find(v)
            c, t = Vector(pts[k]), Vector(tans[k])
            off = v - c
            side = off - off.dot(t) * t
            if side.length < 1e-4:
                side = t.orthogonal()
            v = v + side.normalized() * SHIFT
        src_p[i] = np.array(tuple(v))

    def look_up(p):
        loc, _, ti, _ = tree.find_nearest(Vector(p))
        if ti is None:
            return None
        a, b, c = (Vector(co0[j]) for j in stris[ti])
        ua, ub, uc = (Vector((u[0], u[1], 0.0)) for u in suv[ti])
        r = barycentric_transform(loc, a, b, c, ua, ub, uc)
        return (r.x, r.y)
    src_uv = {i: look_up(p) for i, p in src_p.items()}
    grain = tex - soft
    nrm_grain = None
    if normal is not None:
        nt_px = _pixels(normal)
        nrm_grain = nt_px - _box_blur(nt_px, BLUR_PX)
    del soft
    # the patch's own layout
    uv_before = np.empty(len(me.loops) * 2)
    uv.foreach_get("uv", uv_before)
    bpy.ops.object.select_all(action='DESELECT')
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = mesh
    bpy.context.tool_settings.mesh_select_mode = (False, False, True)
    bpy.ops.object.mode_set(mode='EDIT')
    bm = bmesh.from_edit_mesh(me)   # (set here: a selection set outside edit mode is not what it sees)
    bm.faces.ensure_lookup_table()
    for f in bm.faces:
        f.select_set(False)
    for f in faces:
        bm.faces[int(f)].select_set(True)
    bm.select_flush_mode()
    bmesh.update_edit_mesh(me)
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.004, area_weight=0.0,
                             correct_aspect=True, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    uv = me.uv_layers.active.data
    uv_after = np.empty(len(me.loops) * 2)
    uv.foreach_get("uv", uv_after)
    mine = np.zeros(len(me.loops), bool)
    for f in faces:
        p = me.polygons[int(f)]
        mine[p.loop_start:p.loop_start + p.loop_total] = True
    mine2 = np.repeat(mine, 2)
    uv_after[~mine2] = uv_before[~mine2]   # (every other face keeps its own: the layout may reach past the selection)
    uv.foreach_set("uv", uv_after)
    # paint it, pixel by pixel
    N = PATCH_PX
    out = np.zeros((N, N, 3), np.float32)
    nout = np.zeros((N, N, 3), np.float32)
    have = np.zeros((N, N), bool)
    me.calc_loop_triangles()
    slow = 0
    for t in me.loop_triangles:
        if not in_patch[t.polygon_index]:
            continue
        P = np.array([tuple(uv[li].uv) for li in t.loops]) * N
        vs = list(t.vertices)
        x0, y0 = np.floor(P.min(0)).astype(int)
        x1, y1 = np.ceil(P.max(0)).astype(int)
        xs, ys = np.meshgrid(np.arange(max(x0 - 1, 0), min(x1 + 2, N)), np.arange(max(y0 - 1, 0), min(y1 + 2, N)))
        q = np.stack([xs.ravel() + 0.5, ys.ravel() + 0.5], 1)
        a, b, c = P
        m = np.array([[b[0] - a[0], c[0] - a[0]], [b[1] - a[1], c[1] - a[1]]])
        if abs(np.linalg.det(m)) < 1e-12:
            continue
        l12 = np.linalg.solve(m, (q - a).T).T
        w = np.column_stack([1.0 - l12.sum(1), l12])
        ins = (w > -0.02).all(1)   # (a little over the edge: no gaps between triangles)
        if not ins.any():
            continue
        q, w = q[ins], w[ins]
        base = w @ low[[vidx[v] for v in vs]]
        us = [src_uv[v] for v in vs]
        if all(u is not None for u in us) and max(math.hypot(us[i][0] - us[j][0], us[i][1] - us[j][1])
                                                  for i in range(3) for j in range(3)) < 0.02:
            suv_px = w @ np.array(us)
            ok = np.ones(len(q), bool)
        else:   # (its corners' skin lies across a seam: each pixel looked up on its own)
            slow += 1
            p3 = w @ np.array([src_p[v] for v in vs])
            got = [look_up(p) for p in p3]
            ok = np.array([g is not None for g in got])
            suv_px = np.array([g if g is not None else (0.0, 0.0) for g in got])
        detail = np.clip(_sample(grain, suv_px), -GRAIN_MAX, GRAIN_MAX) * ok[:, None]   # (at a seam it is the gap)
        px = np.clip(q.astype(int), 0, N - 1)
        out[px[:, 1], px[:, 0]] = np.clip(base + detail, 0.0, 1.0)
        if nrm_grain is not None:
            nd = np.clip(_sample(nrm_grain, suv_px), -NRM_GRAIN_MAX, NRM_GRAIN_MAX) * ok[:, None]
            nout[px[:, 1], px[:, 0]] = np.clip(np.array([0.5, 0.5, 1.0]) + nd, 0.0, 1.0)
        have[px[:, 1], px[:, 0]] = True
    filled = have.mean()
    for _ in range(8):   # (a margin round each piece, for its smaller copies)
        acc = np.zeros_like(out)
        nacc = np.zeros_like(nout)
        cnt = np.zeros((N, N), np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            acc += np.roll(np.roll(out * have[:, :, None], dy, 0), dx, 1)
            nacc += np.roll(np.roll(nout * have[:, :, None], dy, 0), dx, 1)
            cnt += np.roll(np.roll(have, dy, 0), dx, 1)
        add = (~have) & (cnt > 0)
        out[add] = acc[add] / cnt[add][:, None]
        nout[add] = nacc[add] / cnt[add][:, None]
        have = have | add
    img = bpy.data.images.new("shackled_patch", N, N)
    img.pixels.foreach_set(np.concatenate([out, np.ones((N, N, 1), np.float32)], 2).ravel())
    img.pack()
    mat = bpy.data.materials.new("shackled_patch")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(nd for nd in nt.nodes if nd.type == 'BSDF_PRINCIPLED')
    node = nt.nodes.new('ShaderNodeTexImage')
    node.image = img
    nt.links.new(node.outputs['Color'], bsdf.inputs['Base Color'])
    if normal is not None:
        nimg = bpy.data.images.new("shackled_patch_normal", N, N)
        nimg.colorspace_settings.name = 'Non-Color'
        nout[~have] = (0.5, 0.5, 1.0)
        nimg.pixels.foreach_set(np.concatenate([nout, np.ones((N, N, 1), np.float32)], 2).ravel())
        nimg.pack()
        tn = nt.nodes.new('ShaderNodeTexImage')
        tn.image = nimg
        nm = nt.nodes.new('ShaderNodeNormalMap')
        nt.links.new(tn.outputs['Color'], nm.inputs['Color'])
        nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
    bsdf.inputs['Metallic'].default_value = 0.0
    bsdf.inputs['Roughness'].default_value = 0.9
    me.materials.append(mat)
    slot = len(me.materials) - 1
    mi = np.zeros(len(me.polygons), np.int32)
    me.polygons.foreach_get("material_index", mi)
    mi[in_patch] = slot
    me.polygons.foreach_set("material_index", mi)
    me.update()
    print("CHAINS repainted %d faces round the flattened chain on their own %d px texture (%.0f%% of it used): the "
          "colour blended in from %d edge points (%d steps), the grain from the skin %.2f m beside the chain (%d "
          "triangles looked up pixel by pixel)" % (len(faces), N, filled * 100, int(fixed.sum()), step, SHIFT, slow))


def build(mesh, color, old_texture, arm=None, normal=None):
    """Finds his chains, presses them flat, and lays the old model's links on them. Returns the chain object."""
    chain_faces, pieces = find_chains(mesh, color)
    lines, hanging_faces = middle_lines(mesh, pieces)
    n_free, chain_faces = _free_pieces(mesh, chain_faces, hanging_faces)
    print("CHAINS removed %d faces of hanging chain; %d chain faces left to press flat" % (n_free, chain_faces.sum()))
    before = _snapshot(mesh)
    old.iron(mesh, chain_faces)
    _relax(mesh, before[0])
    _retexture(mesh, before, lines, color, normal)
    me = mesh.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    tree = BVHTree.FromBMesh(bm)
    fnorm = np.array([tuple(f.normal) for f in bm.faces])
    bm.free()
    lifts = _lifts([(P, c) for P, c, _ in lines])
    places = []
    report = []
    for (P, closed, hanging), lift in zip(lines, lifts):
        S, Nn = _frames(tree, fnorm, P, closed, hanging)
        pl, pitch = _places(S, Nn, closed, lift)
        if hanging:   # (all its links follow the body where it hangs from: its top)
            top = Vector(P[int(np.argmax(P[:, 2]))])
            pl = [(M, top) for M, _ in pl]
        places += pl
        report.append("%d%s" % (len(pl), " hanging" if hanging else ""))
    print("CHAINS links per line: %s (%d in all)" % (", ".join(report), len(places)))
    kd = _kd([tuple(v.co) for v in me.vertices])
    groups = {g.index: g.name for g in mesh.vertex_groups}
    links = []
    cols = old.TILES[0]
    for k, (M, p) in enumerate(places):
        t = k % TILES_USED
        ob = old._link_mesh("link_%03d" % k, (t % cols, t // cols))
        ob.matrix_world = M
        if arm is not None:
            _, vi, _ = kd.find(Vector(p))
            for g in me.vertices[vi].groups:
                if g.weight > 0.0:
                    vg = ob.vertex_groups.get(groups[g.group]) or ob.vertex_groups.new(name=groups[g.group])
                    vg.add(list(range(len(ob.data.vertices))), g.weight, 'REPLACE')
        links.append(ob)
    mat = bpy.data.materials.new("shackled_chain")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(nd for nd in nt.nodes if nd.type == 'BSDF_PRINCIPLED')
    tex = nt.nodes.new('ShaderNodeTexImage')
    tex.image = old_texture
    nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Metallic'].default_value = 0.0
    bsdf.inputs['Roughness'].default_value = 0.9
    for ob in links:
        ob.data.materials.append(mat)
    ch = old._join(links, "shackled_chain")
    if arm is not None:
        ch.parent = arm
        ch.matrix_parent_inverse = Matrix.Identity(4)
        mod = ch.modifiers.new("Armature", 'ARMATURE')
        mod.object = arm
    return ch
