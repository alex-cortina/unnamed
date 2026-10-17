# blender -b --python build_room.py -- OUT.glb
# Room 1, version 2 (the user's experiment, 2026-10-11: "3D model everything, design it, just make it ... make it look
# good"). The whole room built in code: every wall stone, arch stone, floor slab, cap, pier, bar, torch, prop, root and
# plant, each a little irregular, with rounded edges. No textures are baked: each surface carries its colour in vertex
# colours (each stone its own shade; moss on what faces up; dirt low down; shade where corners and gaps hide it, by
# rays), and a material name the game paints with a painted detail map (Room1V2). Plants and litter are cards (see-
# through painted quads) from the card atlas (make_textures.py).
#
# The layout is the old room's (art/low-poly-prison/build-prison.mjs), in its local space (the stage turns it), so the
# game's walls, gates, spawns, torches and obstacles stay as they were. Coordinates below are Godot's (y up), turned to
# Blender's (z up) only when a mesh is made. The flames are their own nodes, named PrisonFlame0.. as the old room's (the
# stage flickers them).
import bpy, bmesh, sys, math, random
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree

OUT = sys.argv[sys.argv.index("--") + 1]
R = random.Random(1011)
bpy.ops.wm.read_factory_settings(use_empty=True)


def srgb(h):
    """A '#rrggbb' colour, made linear (vertex colours and lights are linear)."""
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return Vector([v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c])


def jitter_col(c, amount):
    k = 1 + R.uniform(-amount, amount)
    return Vector((c.x * k * (1 + R.uniform(-0.03, 0.03)), c.y * k, c.z * k * (1 + R.uniform(-0.03, 0.03))))


def lerp(a, b, t):
    return a + (b - a) * t


STONE = [srgb(h) for h in ('#a39278', '#958a76', '#ab9b7f', '#8b8371', '#9d9180', '#8f8068')]
CAP = [srgb(h) for h in ('#b0a48a', '#a69a80', '#b8ab90')]
CORE = srgb('#2d2924')
SLAB = [srgb(h) for h in ('#76705f', '#7c7464', '#706b5d', '#7a7362', '#6d685c')]  # (calmer and darker than the walls)
GROUT = srgb('#3a3326')
FOUND = [srgb(h) for h in ('#6e675a', '#78705f', '#655f54', '#716a5c')]
MOSS = [srgb(h) for h in ('#5d7a34', '#6b8a3a', '#4f6a2e')]
WOOD = srgb('#7a5a3c')
WOOD_DARK = srgb('#5a4029')
IRON = srgb('#3e4245')
BARK = srgb('#5e4632')
STRAW = srgb('#b99d5c')
WHITE = Vector((1, 1, 1))


# =====================================================================
# Mesh building: parts gathered per material, in Godot space
# =====================================================================

class Batch:
    def __init__(self):
        self.verts, self.faces, self.cols, self.uvs, self.solid = [], [], [], [], True


BATCHES = {}


def batch(name):
    if name not in BATCHES:
        BATCHES[name] = Batch()
    return BATCHES[name]


def add_bm(bm, mat, col, sharp=40.0):
    """Adds a bmesh (Godot space) to `mat`'s batch: its sharp edges split (smooth shading elsewhere), every vertex
    coloured `col` (a Vector, or a function of the position)."""
    if sharp is not None:
        edges = [e for e in bm.edges if len(e.link_faces) == 2 and
                 e.link_faces[0].normal.angle(e.link_faces[1].normal, 0) > math.radians(sharp)]
        bmesh.ops.split_edges(bm, edges=edges)
    b = batch(mat)
    base = len(b.verts)
    for v in bm.verts:
        b.verts.append(v.co.copy())
        b.cols.append(col(v.co) if callable(col) else col.copy())
    bm.verts.index_update()
    for f in bm.faces:
        b.faces.append([base + v.index for v in f.verts])
    bm.free()


def box_bm(size, jit=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if jit:
            v.co += Vector((R.uniform(-jit, jit), R.uniform(-jit, jit), R.uniform(-jit, jit)))
    return bm


def bevel(bm, width, segs=2):
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=width, segments=segs, profile=0.5, affect='EDGES',
                    clamp_overlap=True)


def place(bm, centre, rot_y=0.0, rot=None):
    m = Matrix.Rotation(rot_y, 3, 'Y')
    if rot is not None:
        m = m @ rot
    for v in bm.verts:
        v.co = m @ v.co + Vector(centre)


def stone(centre, size, mat='stone', col=None, rot_y=0.0, jit=0.018, bev=0.045, rot=None):
    bm = box_bm(size, jit)
    bevel(bm, min(bev, min(size) * 0.3))
    place(bm, centre, rot_y, rot)
    add_bm(bm, mat, col if col is not None else jitter_col(R.choice(STONE), 0.07))


def poly_stone(points, mat='stone', col=None, bev=0.04):
    """A stone from 8 corners (Godot space): the front face's 4 then the back face's 4, in the same order."""
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in points]
    for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bevel(bm, bev)
    add_bm(bm, mat, col if col is not None else jitter_col(R.choice(STONE), 0.07))


def cylinder(a, b, r, mat, col, sides=8, r2=None, caps=True):
    a, b = Vector(a), Vector(b)
    axis = (b - a)
    length = axis.length
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, cap_tris=False, segments=sides, radius1=r, radius2=r2 if r2 is not None
                          else r, depth=length)
    # (made along z, centred: turned onto a..b)
    rot = Vector((0, 0, 1)).rotation_difference(axis.normalized()).to_matrix()
    for v in bm.verts:
        v.co = rot @ v.co + (a + b) / 2
    add_bm(bm, mat, col, sharp=50)


def tube(points, radii, mat, col, sides=8):
    """A tapering tube through `points` (Godot space): roots, branches. Catmull-Rom smoothed."""
    pts = [Vector(p) for p in points]
    dense, rads = [], []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        steps = max(2, int((p2 - p1).length / 0.12))
        for s in range(steps):
            t = s / steps
            t2, t3 = t * t, t * t * t
            dense.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 +
                                (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
            rads.append(lerp(radii[i], radii[i + 1], t))
    dense.append(pts[-1])
    rads.append(radii[-1])
    bm = bmesh.new()
    rings = []
    up = Vector((0, 1, 0))
    for i, p in enumerate(dense):
        d = (dense[min(i + 1, len(dense) - 1)] - dense[max(i - 1, 0)]).normalized()
        side = d.cross(up)
        if side.length < 0.1:
            side = d.cross(Vector((1, 0, 0)))
        side.normalize()
        up2 = side.cross(d).normalized()
        r = rads[i] * (1 + 0.12 * noise.noise(p * 2.0))
        wob = min(0.12, rads[i] * 0.35)  # (gnarled: wandering a little; little on the thick trunk, no stacked plates)
        p = p + Vector((noise.noise(p * 0.9 + Vector((5, 0, 0))), noise.noise(p * 0.9 + Vector((0, 7, 0))) * 0.4,
                        noise.noise(p * 0.9 + Vector((0, 0, 9))))) * wob
        ring = []
        for s in range(sides):
            a = 2 * math.pi * s / sides
            ring.append(bm.verts.new(p + (side * math.cos(a) + up2 * math.sin(a)) * r))
        rings.append(ring)
    for ra, rb in zip(rings, rings[1:]):
        for s in range(sides):
            bm.faces.new((ra[s], ra[(s + 1) % sides], rb[(s + 1) % sides], rb[s]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    add_bm(bm, mat, col, sharp=None)


def lathe(profile, centre, mat, col, sides=20):
    bm = bmesh.new()
    rings = []
    for r, y in profile:
        rings.append([bm.verts.new(Vector(centre) + Vector((r * math.cos(2 * math.pi * s / sides), y,
                                                              r * math.sin(2 * math.pi * s / sides))))
                      for s in range(sides)])
    for ra, rb in zip(rings, rings[1:]):
        for s in range(sides):
            bm.faces.new((ra[s], ra[(s + 1) % sides], rb[(s + 1) % sides], rb[s]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    add_bm(bm, mat, col, sharp=50)


def torus(centre, axis_rot, R1, r1, mat, col, seg=10, sides=6):
    bm = bmesh.new()
    rings = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        c = Vector((math.cos(a) * R1, math.sin(a) * R1, 0))
        n = Vector((math.cos(a), math.sin(a), 0))
        rings.append([bm.verts.new(c + n * math.cos(2 * math.pi * s / sides) * r1 +
                                   Vector((0, 0, 1)) * math.sin(2 * math.pi * s / sides) * r1) for s in range(sides)])
    for i in range(seg):
        ra, rb = rings[i], rings[(i + 1) % seg]
        for s in range(sides):
            bm.faces.new((ra[s], ra[(s + 1) % sides], rb[(s + 1) % sides], rb[s]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for v in bm.verts:
        v.co = axis_rot @ v.co + Vector(centre)
    add_bm(bm, mat, col, sharp=None)


# ---------------------------------------------------------------- cards
CELLS = {'ivy': (0, 1), 'fern': (2, 3), 'grass': (4, 5), 'flower_white': (6,), 'flower_purple': (7,),
         'leaf': (8, 9, 10, 11), 'moss': (12, 13), 'rubble': (14,), 'straw': (15,)}


def card(centre, u, v, kind, tint=WHITE, cell=None):
    """A see-through card: centre, half-width vector u, half-height vector v (v up the picture), one atlas cell."""
    c = cell if cell is not None else R.choice(CELLS[kind])
    cx, cy = c % 4, c // 4
    u0, u1 = cx / 4 + 0.002, (cx + 1) / 4 - 0.002
    v0, v1 = 1 - (cy + 1) / 4 + 0.002, 1 - cy / 4 - 0.002  # (Blender's v runs up; the exporter turns it)
    centre, u, v = Vector(centre), Vector(u), Vector(v)
    b = batch('card')
    base = len(b.verts)
    for p, uv in ((centre - u - v, (u0, v0)), (centre + u - v, (u1, v0)), (centre + u + v, (u1, v1)),
                  (centre - u + v, (u0, v1))):
        b.verts.append(p)
        b.cols.append(tint.copy())
        b.uvs.append(uv)
    b.faces.append([base, base + 1, base + 2, base + 3])


def flat_card(x, y, z, size, kind, turn=None, tint=WHITE, tilt=0.0):
    a = R.uniform(0, 2 * math.pi) if turn is None else turn
    u = Vector((math.cos(a), 0, math.sin(a))) * size
    v = Vector((math.sin(a), 0, -math.cos(a))) * size  # (u x v points up: the card faces the sky)
    v.y += tilt * size
    card((x, y, z), u, v, kind, tint)


# =====================================================================
# The room (local space: the old room's)
# =====================================================================
WALL_T = 0.7
ROW = 0.46
TALL_ROWS = 8          # (to 3.68; the caps to 3.95)
LOW_ROWS = 2           # (to 0.92; the caps to 1.1)
RING = 0.42            # the arch rings' width
GATE = (0.0, 1.5, 1.75)  # the gate's arch (centre, r, spring): its ring's top meets the wall's top (the old: spring 2.0)


def wall(axis, fixed, a0, a1, rows, openings=(), top_cap=True, thick=WALL_T):
    """A wall along `axis` ('x': it runs along x at z = fixed; 'z': along z at x = fixed), from a0 to a1, `rows`
    courses of stones, the openings [(centre, r, spring)] arched holes, with jamb stones and an arch ring (RING wide); a
    dark core behind the stones (no see-through gaps); cap stones on top. `thick`: the wall's thickness."""
    def P(along, y, across):
        return (along, y, fixed + across) if axis == 'x' else (fixed + across, y, along)

    def excl(y0, y1):
        out = []
        for c, r, spring in openings:
            Rr = r + RING
            ym = (y0 + y1) / 2
            if ym < spring:
                half = r + 0.42
            elif ym - spring < Rr:
                half = math.sqrt(max(0.0, Rr * Rr - (ym - spring) ** 2))
            else:
                continue
            out.append((c - half, c + half))
        return out

    H = rows * ROW
    for row in range(rows):
        y0, y1 = row * ROW, (row + 1) * ROW
        segs = [(a0, a1)]
        for e0, e1 in excl(y0, y1):
            nxt = []
            for s0, s1 in segs:
                if e1 <= s0 or e0 >= s1:
                    nxt.append((s0, s1))
                else:
                    if e0 > s0:
                        nxt.append((s0, e0))
                    if e1 < s1:
                        nxt.append((e1, s1))
            segs = nxt
        for s0, s1 in segs:
            x = s0
            first = True
            while x < s1 - 0.05:
                length = R.uniform(0.55, 1.05) if not first or row % 2 else R.uniform(0.3, 0.6)
                first = False
                e = min(x + length, s1)
                if s1 - e < 0.25:
                    e = s1
                gap = 0.016
                h = ROW - gap
                d = thick + R.uniform(-0.04, 0.03)
                out = R.uniform(-0.02, 0.02)
                cx = (x + e) / 2
                size = ((e - x) - gap, h, d) if axis == 'x' else (d, h, (e - x) - gap)
                stone(P(cx, y0 + ROW / 2, out), size, rot_y=R.uniform(-0.012, 0.012))
                x = e
    # the core, as columns between the openings' holes
    step = 0.12
    a = a0
    while a < a1:
        b = min(a + step, a1)
        m = (a + b) / 2
        top_of_hole = 0.0
        for c, r, spring in openings:
            if abs(m - c) < r:
                top_of_hole = spring + math.sqrt(max(0.0, r * r - (m - c) ** 2))
        lo = top_of_hole + 0.05 if top_of_hole else 0.0
        if H - lo > 0.05:
            size = (b - a, H - lo, thick - 0.16) if axis == 'x' else (thick - 0.16, H - lo, b - a)
            bm = box_bm(size)
            place(bm, P(m, (lo + H) / 2, 0))
            add_bm(bm, 'core', CORE)
        a = b
    # the openings' jambs and arch rings
    for c, r, spring in openings:
        for side in (-1, 1):
            y = 0.0
            k = 0
            while y < spring - 0.05:
                h = min(R.uniform(0.38, 0.48), spring - y)
                w = 0.42 if k % 2 else 0.5
                cx = c + side * (r + w / 2)
                size = (w, h - 0.016, thick + 0.04) if axis == 'x' else (thick + 0.04, h - 0.016, w)
                stone(P(cx, y + h / 2, 0), size, col=jitter_col(R.choice(CAP), 0.06))
                y += h
                k += 1
        count = 11 if r > 1.3 else 9
        for i in range(count):
            a0_, a1_ = math.pi * i / count, math.pi * (i + 1) / count
            pts = []
            for depth in (-thick / 2 - 0.03, thick / 2 + 0.03):
                for rad, ang in ((r, a0_), (r, a1_), (r + RING, a1_), (r + RING, a0_)):
                    ang2 = ang + (0.004 if ang == a0_ else -0.004)
                    pts.append(P(c + math.cos(ang2) * rad, spring + math.sin(ang2) * rad, depth))
            key = i == count // 2
            poly_stone(pts, col=jitter_col(R.choice(CAP), 0.05) * (1.06 if key else 1.0))
    if top_cap:
        x = a0 - 0.2
        while x < a1 + 0.15:
            length = R.uniform(0.8, 1.2)
            e = min(x + length, a1 + 0.2)
            cx = (x + e) / 2
            size = ((e - x) - 0.03, 0.22, thick + 0.16) if axis == 'x' else (thick + 0.16, 0.22, (e - x) - 0.03)
            stone(P(cx, H + 0.13 + R.uniform(-0.01, 0.01), R.uniform(-0.02, 0.02)), size,
                  col=jitter_col(R.choice(CAP), 0.06), rot_y=R.uniform(-0.02, 0.02), bev=0.05)
            x = e


def pier(x, z, top):
    y = 0.0
    k = 0
    while y < top - 0.35:
        h = min(R.uniform(0.42, 0.5), top - 0.22 - y)
        w = 0.97 + (0.04 if k % 2 else -0.02)
        stone((x, y + h / 2, z), (w, h - 0.018, w), rot_y=R.uniform(-0.03, 0.03))
        y += h
        k += 1
    stone((x, top - 0.11, z), (1.16, 0.22, 1.16), col=jitter_col(R.choice(CAP), 0.05), bev=0.06)


def bars(cx, r, spring, wall_axis, plane, open_gate=False, inward=1):
    """The iron in an arch (build-prison.mjs barredArch): upright bars to the arch, three cross bars and a lock box;
    open: swung in against the wall. wall_axis 'x': the wall runs along x at z = plane."""
    def P(along, y, across):
        return Vector((along, y, plane + across)) if wall_axis == 'x' else Vector((plane + across, y, along))
    n = int(r * 2 / 0.24)
    for i in range(n + 1):
        u = -r + 0.12 + i * (r * 2 - 0.24) / n
        top = spring + math.sqrt(max(0.0, r * r - u * u)) - 0.08
        if open_gate:  # (hinged at cx + r: build-prison.mjs's cx - r in its mirrored group)
            a, b = P(cx + r, 0.04, inward * (r + u)), P(cx + r, top, inward * (r + u))
        else:
            a, b = P(cx + u, 0.04, 0), P(cx + u, top, 0)
        cylinder(a, b, 0.028, 'iron', IRON * R.uniform(0.85, 1.1), sides=6)
    for y in (0.35, 1.2, 2.05):
        if y < spring + r - 0.25:
            half = min(r - 0.05, math.sqrt(max(0.0, r * r - max(0.0, y - spring) ** 2)) - 0.05)
            if open_gate:
                cylinder(P(cx + r, y, inward * (r - half)), P(cx + r, y, inward * (r + half)), 0.04, 'iron', IRON)
            else:
                cylinder(P(cx - half, y, 0.05), P(cx + half, y, 0.05), 0.04, 'iron', IRON)
    lock = P(cx + r, 1.12, inward * (r * 2 - 0.3)) if open_gate else P(cx + 0.3, 1.12, 0.12)
    stone(tuple(lock), (0.2, 0.26, 0.1) if wall_axis == 'x' else (0.1, 0.26, 0.2), mat='iron', col=IRON, bev=0.015, jit=0)


# ---------------------------------------------------------------- floor
def floor_slabs(x0, x1, z0, z1, pitch=1.0, cols=SLAB, seed_skip=0.02):
    """Slabs of `pitch` in a grid over the rect, some joined into doubles, each irregular; a few missing (earth)."""
    nx, nz = int(round((x1 - x0) / pitch)), int(round((z1 - z0) / pitch))
    used = set()
    for i in range(nx):
        for j in range(nz):
            if (i, j) in used:
                continue
            w, d = 1, 1
            if R.random() < 0.22 and i + 1 < nx and (i + 1, j) not in used:
                w = 2
            elif R.random() < 0.22 and j + 1 < nz and (i, j + 1) not in used:
                d = 2
            for a in range(w):
                for b in range(d):
                    used.add((i + a, j + b))
            if w == 1 and d == 1 and R.random() < seed_skip:
                continue  # (missing, only a single slab: the earth below shows)
            gap = R.uniform(0.035, 0.07)
            cx = x0 + (i + w / 2) * pitch + R.uniform(-0.02, 0.02)
            cz = z0 + (j + d / 2) * pitch + R.uniform(-0.02, 0.02)
            th = 0.09
            y = -th / 2 + 0.03 + R.uniform(-0.012, 0.008)
            tilt = Matrix.Rotation(R.uniform(-0.012, 0.012), 3, 'X') @ Matrix.Rotation(R.uniform(-0.012, 0.012), 3, 'Z')
            stone((cx, y, cz), (w * pitch - gap, th, d * pitch - gap), mat='slab', col=jitter_col(R.choice(cols), 0.045),
                  rot_y=R.uniform(-0.015, 0.015), jit=0.012, bev=0.03, rot=tilt)


def earth(x0, x1, z0, z1, y=0.0):
    """The earth under the slabs (seen in their gaps): a grid, so its colour can vary (dirt, moss)."""
    bm = bmesh.new()
    n = 0.35
    nx, nz = max(1, int((x1 - x0) / n)), max(1, int((z1 - z0) / n))
    vs = [[bm.verts.new((x0 + (x1 - x0) * i / nx, y, z0 + (z1 - z0) * j / nz)) for j in range(nz + 1)]
          for i in range(nx + 1)]
    for i in range(nx):
        for j in range(nz):
            bm.faces.new((vs[i][j], vs[i][j + 1], vs[i + 1][j + 1], vs[i + 1][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.normal.y < 0:
            f.normal_flip()

    def col(p):
        m = noise.noise(p * 0.7)
        return lerp(GROUT, MOSS[0] * 0.75, max(0.0, min(1.0, m * 1.4 + 0.3)))
    add_bm(bm, 'grout', col, sharp=None)


# ---------------------------------------------------------------- the main room
floor_slabs(-7.4, 7.4, -7.4, 7.4)  # (under the walls' inner faces: no gap at their feet)
earth(-7.5, 7.5, -7.5, 7.5)

# the two tall walls (the gate wall, north; the cells' wall, west) and the two low walls toward the camera
wall('x', -7.75, -7.4, 7.4, TALL_ROWS, openings=[GATE])
wall('z', -7.75, -7.4, 7.4, TALL_ROWS, openings=[(-3.4, 1.2, 1.65), (2.25, 1.2, 1.65)])
wall('x', 7.75, -7.4, 7.4, LOW_ROWS)
wall('z', 7.75, -7.4, 7.4, LOW_ROWS)
# (the old room's piers; the one ending the tall cells' wall where it meets the low south wall is tall, 4.1, so the
# wall's end is finished, not a flat slab)
for x, z, top in ((-7.7, -7.7, 4.30), (-7.7, 7.7, 4.10), (7.7, -7.7, 4.03), (7.7, 7.7, 1.22), (-7.7, -0.7, 3.82)):
    pier(x, z, top)
# thresholds under the arches
for (x, z, w, d) in ((0.0, -7.75, 3.6, WALL_T + 0.4), (-7.75, -3.4, WALL_T + 0.4, 3.0), (-7.75, 2.25, WALL_T + 0.4, 3.0)):
    stone((x, 0.04, z), (w, 0.1, d), mat='slab', col=jitter_col(SLAB[0], 0.04) * 1.08, bev=0.03)
# the arches' iron, and the dark beyond the shut ones
bars(*GATE, 'x', -7.75)
bars(-3.4, 1.2, 1.65, 'z', -7.75)
bars(2.25, 1.2, 1.65, 'z', -7.75, open_gate=True, inward=-1)
for (cx, r, spring, axis) in (GATE + ('x',), (-3.4, 1.2, 1.65, 'z')):
    pts = [(cx + math.cos(math.pi * i / 16) * r, spring + math.sin(math.pi * i / 16) * r) for i in range(17)]
    bm = bmesh.new()
    vs = [bm.verts.new((cx - r, 0.0, 0)), bm.verts.new((cx + r, 0.0, 0))]
    vs += [bm.verts.new((u, y, 0)) for u, y in pts]
    bm.faces.new(vs)
    for v in bm.verts:
        u, y = v.co.x, v.co.y
        v.co = Vector((u, y, -8.05)) if axis == 'x' else Vector((-8.05, y, u))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    add_bm(bm, 'core', CORE * 0.4, sharp=None)

# ---------------------------------------------------------------- the start cell (its own space, then turned in)
CELL_AT = Vector((-10.25, 0.0, 2.25))


def C(p):
    """Cell space (build-prison.mjs's cell group: turned -90 degrees about y) to the room's."""
    x, y, z = p
    return (CELL_AT.x - z, y, CELL_AT.z + x)


mark = {k: len(b.verts) for k, b in BATCHES.items()}
floor_slabs(-2.1, 2.1, -2.1, 2.1, pitch=0.84)
earth(-2.3, 2.3, -2.3, 2.3)
wall('z', -2.25, -2.25, 2.25, 6, thick=0.3)            # (the tall back wall)
wall('z', 2.25, -2.25, 2.25, LOW_ROWS, thick=0.3)
wall('x', 2.25, -2.25, 2.25, LOW_ROWS, thick=0.3)
# the bed, its straw, a bowl, a bucket
for x in (-1.5, -0.9):
    for z in (-0.2, 1.2):
        stone((x, 0.17, z), (0.08, 0.34, 0.08), mat='wood', col=WOOD_DARK, bev=0.012, jit=0.004)
for x in (-1.53, -0.87):
    stone((x, 0.28, 0.5), (0.06, 0.12, 1.5), mat='wood', col=WOOD * 0.9, bev=0.012, jit=0.004)
for z in (-0.22, 1.22):
    stone((-1.2, 0.28, z), (0.7, 0.12, 0.06), mat='woodv', col=WOOD * 0.9, bev=0.012, jit=0.004)
stone((-1.2, 0.38, 0.5), (0.62, 0.12, 1.42), mat='straw', col=STRAW * 0.85, bev=0.05, jit=0.03)
STRAW_CARDS = []  # (loose straw over the mattress and spilled round the bed: cards, made in the room's space below)
for k in range(46):
    on_bed = k < 30
    x = -1.2 + (R.uniform(-0.3, 0.3) if on_bed else R.uniform(-0.7, 0.7))
    z = 0.5 + (R.uniform(-0.68, 0.68) if on_bed else R.uniform(-1.1, 1.1))
    STRAW_CARDS.append((x, 0.45 + R.uniform(0, 0.03) if on_bed else 0.04, z, R.uniform(0.12, 0.22) if on_bed else
                        R.uniform(0.08, 0.16)))
lathe([(0.1, 0), (0.16, 0.03), (0.19, 0.12), (0.17, 0.12), (0.12, 0.05)], (1.5, 0.0, 1.55), 'wood', WOOD)
lathe([(0.17, 0), (0.2, 0.36), (0.18, 0.36), (0.15, 0.04)], (1.55, 0.0, -1.3), 'woodv', WOOD * 0.85, sides=14)
for k, b in BATCHES.items():  # (turn everything made since `mark` into the room's space)
    for i in range(mark.get(k, 0), len(b.verts)):
        b.verts[i] = Vector(C(b.verts[i]))
for (x, y, z, size) in STRAW_CARDS:
    rx, ry, rz = C((x, y, z))
    a = R.uniform(0, 2 * math.pi)
    u = Vector((math.cos(a), 0, math.sin(a))) * size
    v = Vector((math.sin(a), 0, -math.cos(a))) * size * 0.45 + Vector((0, size * 0.25, 0))
    card((rx, ry, rz), u, v, 'straw', tint=WHITE * R.uniform(0.75, 1.0))

# ---------------------------------------------------------------- the foundation: the room stands on a rock of stones
FOUND_EDGES = [((-8.25, -8.25), (8.25, -8.25)), ((8.25, -8.25), (8.25, 8.25)), ((8.25, 8.25), (-8.25, 8.25)),
               ((-8.25, 8.25), (-8.25, 4.75)), ((-8.25, 4.75), (-12.75, 4.75)), ((-12.75, 4.75), (-12.75, -0.25)),
               ((-12.75, -0.25), (-8.25, -0.25)), ((-8.25, -0.25), (-8.25, -8.25))]
for (ax, az), (bx, bz) in FOUND_EDGES:
    d = Vector((bx - ax, 0, bz - az))
    L = d.length
    d.normalize()
    out = Vector((d.z, 0, -d.x))  # (to the right of the walk: outward, the outline runs clockwise from above)
    y = -0.05
    while y > -7.2:
        h = R.uniform(0.6, 0.95)
        s = -R.uniform(0.0, 0.5)
        while s < L:
            e = min(s + R.uniform(0.9, 1.8), L + 0.3)
            m = Vector((ax, 0, az)) + d * ((s + e) / 2) + out * (-0.075 + R.uniform(-0.1, 0.08))  # (its face ~0.35 out)
            yaw = math.atan2(d.x, d.z)
            depth = (1 - (y / -7.2)) * 0.25
            c = jitter_col(R.choice(FOUND), 0.08) * (1 - depth)
            stone((m.x, y - h / 2, m.z), (0.85, h - 0.03, (e - s) - 0.04), col=c, rot_y=yaw + R.uniform(-0.04, 0.04),
                  jit=0.05, bev=0.07)
            s = e
        y -= h
for (x0, z0, x1, z1) in ((-8.3, -8.3, 8.3, 8.3), (-12.8, -0.3, -8.2, 4.8)):
    bm = box_bm((x1 - x0 - 0.3, 7.0, z1 - z0 - 0.3))
    place(bm, ((x0 + x1) / 2, -3.6, (z0 + z1) / 2))
    add_bm(bm, 'core', CORE)

# ---------------------------------------------------------------- torches (build-prison.mjs's sconces)
TORCHES = [(-2.25, 2.35, -6.87), (2.25, 2.35, -6.87), (-6.90, 2.1, -0.85), (-6.90, 2.1, 4.45), (-10.6, 2.2, 0.38)]
FLAMES = []
for index, (tx, ty, tz) in enumerate(TORCHES):
    turn = math.pi / 2 if index in (2, 3) else 0.0
    rot = Matrix.Rotation(turn, 3, 'Y')

    def T(p):
        return tuple(rot @ Vector(p) + Vector((tx, ty, tz)))
    stone(T((0, -0.24, -0.17)), (0.2, 0.48, 0.08), mat='iron', col=IRON, rot_y=turn, bev=0.015, jit=0)
    cylinder(T((0, -0.3, -0.13)), T((0, -0.16, 0.15)), 0.05, 'iron', IRON, sides=6)
    lathe([(0.09, -0.11), (0.16, 0.11), (0.14, 0.11), (0.08, -0.08)], T((0, -0.07, 0.15)), 'iron', IRON, sides=8)
    for k in range(3):
        FLAMES.append((index * 3 + k, T(((k - 1) * 0.06, 0.30 if k == 0 else 0.24, 0.15)), 0.115 if k == 0 else 0.075,
                       0.57 if k == 0 else 0.35, (k - 1) * 0.18, turn, k == 1))

# ---------------------------------------------------------------- props (build-prison.mjs's spots: its obstacles)
def crate(x, z, s, y=0.0, turn=0.0):
    rot = Matrix.Rotation(turn, 3, 'Y')

    def T(p):
        return tuple(rot @ Vector(p) * s + Vector((x, y, z)))
    stone(T((0, 0.5, 0)), (s * 0.94, s * 0.94, s * 0.94), mat='wood', col=WOOD * 0.95, rot_y=turn, bev=0.01 * s, jit=0)
    f = 0.09
    for sx in (-1, 1):
        for sz in (-1, 1):
            stone(T((sx * 0.47, 0.5, sz * 0.47)), (s * f, s * 1.0, s * f), mat='woodv', col=WOOD_DARK, rot_y=turn,
                  bev=0.012, jit=0)
        for yy in (0.04, 0.96):
            stone(T((sx * 0.47, yy, 0)), (s * f, s * f, s * 0.95), mat='wood', col=WOOD_DARK, rot_y=turn, bev=0.012, jit=0)
            stone(T((0, yy, sx * 0.47)), (s * 0.95, s * f, s * f), mat='wood', col=WOOD_DARK, rot_y=turn, bev=0.012, jit=0)
    for sx in (-1, 1):
        stone(T((sx * 0.48, 0.5, 0)), (s * 0.03, s * 0.09, s * 1.18), mat='wood', col=WOOD_DARK, rot_y=turn,
              rot=Matrix.Rotation(sx * 0.785, 3, 'X'), bev=0.008, jit=0)
        stone(T((0, 0.5, sx * 0.48)), (s * 1.18, s * 0.09, s * 0.03), mat='wood', col=WOOD_DARK, rot_y=turn,
              rot=Matrix.Rotation(-sx * 0.785, 3, 'Z'), bev=0.008, jit=0)


def barrel(x, z, s, turn=0.0):
    prof = [(0.34, 0), (0.40, 0.12), (0.44, 0.3), (0.45, 0.5), (0.44, 0.7), (0.40, 0.88), (0.34, 1.0)]
    lathe([(r * s, y * s) for r, y in prof], (x, 0, z), 'woodv', WOOD * R.uniform(0.85, 1.0), sides=18)
    for yy in (0.15, 0.85):
        lathe([(0.415 * s, (yy - 0.035) * s), (0.415 * s, (yy + 0.035) * s)], (x, 0, z), 'iron', IRON, sides=18)
    lathe([(0.30 * s, 0.99 * s), (0.30 * s, 1.005 * s)], (x, 0, z), 'wood', WOOD_DARK, sides=18)


crate(-5.92, 4.32, 0.94, 0, 0.06)
crate(-6.10, 4.34, 0.65, 0.94, -0.12)
crate(6.05, -5.80, 1.12, 0, -0.08)
crate(6.10, -5.80, 0.76, 1.12, 0.12)
barrel(-5.65, -5.8, 1.05)
barrel(-4.85, -5.8, 0.78)
barrel(5.40, 6.02, 0.95)
crate(6.24, 6.08, 0.78, 0, -0.13)

# the drain grate (build-prison.mjs: at (0, 0.8))
GX, GZ = 0.0, 0.8
stone((GX, 0.012, GZ), (1.1, 0.02, 1.1), mat='core', col=CORE * 0.3, bev=0.0, jit=0)
for s in (-1, 1):
    stone((GX + s * 0.57, 0.045, GZ), (0.08, 0.06, 1.22), mat='iron', col=IRON, bev=0.012, jit=0)
    stone((GX, 0.045, GZ + s * 0.57), (1.22, 0.06, 0.08), mat='iron', col=IRON, bev=0.012, jit=0)
for i in range(-2, 3):
    stone((GX + i * 0.18, 0.04, GZ), (0.045, 0.035, 1.04), mat='iron', col=IRON, bev=0.008, jit=0)
    stone((GX, 0.04, GZ + i * 0.18), (1.04, 0.035, 0.045), mat='iron', col=IRON, bev=0.008, jit=0)

# chains on the walls: rings in the stone, and a few links hanging, one a shackle
def chain(top, links, angle=0.0):
    p = Vector(top)
    for i in range(links):
        rot = Matrix.Rotation(angle + (math.pi / 2 if i % 2 else 0), 3, 'Y') @ Matrix.Rotation(math.pi / 2, 3, 'X')
        torus(p, rot, 0.045, 0.012, 'iron', IRON * 0.9, seg=8, sides=5)
        p = p + Vector((0, -0.075, 0))
    torus(p + Vector((0, -0.06, 0)), Matrix.Rotation(angle, 3, 'Y') @ Matrix.Rotation(math.pi / 2, 3, 'X'), 0.09, 0.02,
          'iron', IRON * 0.9, seg=12, sides=6)


chain((-4.6, 2.2, -7.36), 12)
chain((-3.9, 2.2, -7.36), 9)
chain((4.2, 1.9, -7.36), 14)
chain((-7.36, 2.0, -5.6), 11, math.pi / 2)
chain((-7.36, 2.0, 5.5), 8, math.pi / 2)

# ---------------------------------------------------------------- the old tree outside the back corner
TREE = Vector((9.7, 0, -9.7))
tube([TREE + Vector((0.3, -7.4, 0.2)), TREE + Vector((0, -4, 0)), TREE + Vector((-0.2, -0.5, 0.1)),
      TREE + Vector((0.1, 3, 0.0)), TREE + Vector((0.2, 7, -0.2)), TREE + Vector((0.6, 12, -0.4))],
     [2.2, 1.7, 1.5, 1.35, 1.2, 0.95], 'bark', BARK, sides=18)
for k in range(7):  # buttress roots flaring from its foot, down the rock and onto the room's foundation
    a = 2 * math.pi * k / 7 + 0.3
    d = Vector((math.cos(a), 0, math.sin(a)))
    tube([TREE + d * 0.9 + Vector((0, 1.5, 0)), TREE + d * 1.9 + Vector((0, -0.8, 0)), TREE + d * 2.8 + Vector((0, -3.5, 0)),
          TREE + d * 3.3 + Vector((0, -6.8, 0))], [0.75, 0.6, 0.4, 0.15], 'bark', BARK * R.uniform(0.85, 1.0), sides=10)
for (d, rise, length, r) in (((1, 0.5, 0.3), 9.5, 5.5, 0.45), ((0.6, 0.6, -0.9), 10, 5, 0.4), ((0.3, 0.7, -1), 8, 4.5, 0.35),
                             ((1, 0.9, -0.2), 11.5, 4, 0.3)):  # (away from the room: +x, -z, and up)
    a = TREE + Vector((0.3, rise, -0.2))
    dv = Vector(d).normalized()
    tube([a, a + dv * length * 0.5 + Vector((0, 1.2, 0)), a + dv * length + Vector((0, 2.5, 0))], [r, r * 0.7, r * 0.3],
         'bark', BARK * 0.95)
# its roots: over the back corner's walls into the room, and down the foundation
ROOTS = [
    # over the east (low) wall, onto the floor
    ([TREE + Vector((-1.2, -0.3, 0.6)), (8.7, 0.2, -6.4), (8.35, 0.9, -5.7), (8.0, 1.32, -5.3), (7.6, 1.36, -5.1),
      (7.25, 1.0, -4.95), (7.05, 0.35, -4.8), (6.6, 0.1, -4.5), (5.6, 0.06, -3.9), (4.4, 0.05, -3.4), (3.2, 0.05, -3.0)],
     [0.55, 0.42, 0.34, 0.3, 0.28, 0.27, 0.25, 0.2, 0.15, 0.09, 0.04]),
    ([TREE + Vector((-0.8, -0.3, 1.0)), (8.7, 0.1, -4.6), (8.35, 0.8, -3.9), (8.0, 1.27, -3.5), (7.6, 1.32, -3.3),
      (7.25, 0.95, -3.15), (7.05, 0.3, -3.0), (6.4, 0.07, -2.4), (5.2, 0.05, -0.9)],
     [0.45, 0.36, 0.3, 0.26, 0.25, 0.24, 0.2, 0.12, 0.04]),
    # over the north (tall) wall's top at the corner pier, down its inner face
    ([TREE + Vector((-0.8, 3.0, 0.5)), (8.4, 3.9, -8.4), (7.6, 4.3, -7.9), (6.8, 4.22, -7.75), (6.2, 3.9, -7.35),
      (5.9, 2.8, -7.2), (5.6, 1.4, -7.12), (5.3, 0.15, -6.95), (4.0, 0.06, -6.5), (2.8, 0.05, -6.6)],
     [0.5, 0.4, 0.34, 0.3, 0.27, 0.26, 0.24, 0.2, 0.12, 0.05]),
    # down the foundation, hanging into the mist
    ([TREE + Vector((-1.2, -0.5, 0.4)), (8.6, -1.0, -4.0), (8.7, -3.0, -2.6), (8.9, -5.5, -1.4), (9.4, -7.2, -0.6)],
     [0.5, 0.42, 0.35, 0.25, 0.12]),
    ([TREE + Vector((-0.4, -0.6, 1.2)), (8.6, -0.8, 1.5), (8.75, -2.6, 2.6), (8.9, -4.6, 3.1), (9.3, -6.6, 3.6)],
     [0.45, 0.36, 0.28, 0.2, 0.1]),
    ([TREE + Vector((0.6, -0.5, 1.4)), (5.0, -1.0, -8.6), (3.5, -3.4, -8.75), (2.0, -6.0, -8.9)],
     [0.45, 0.32, 0.22, 0.1]),
]
# and others: the forest coming in over the low south wall and down the gate wall, left of the gate
ROOTS += [
    ([(1.3, -6.5, 10.0), (1.5, -3.0, 9.0), (1.3, -0.4, 8.8), (1.15, 0.9, 8.5), (1.05, 1.4, 8.05), (1.0, 1.43, 7.6),
      (0.9, 1.15, 7.2), (0.7, 0.4, 7.0), (0.45, 0.1, 6.5), (0.26, 0.07, 5.9), (-0.4, 0.06, 5.1), (-1.0, 0.05, 4.4)],
     [0.5, 0.45, 0.4, 0.36, 0.33, 0.32, 0.3, 0.28, 0.24, 0.2, 0.12, 0.05]),
    ([(0.26, 0.07, 5.9), (-1.8, 0.05, 5.8), (-2.95, 0.05, 6.6)], [0.18, 0.1, 0.04]),
    ([(-3.8, -2.5, -8.8), (-3.7, 0.5, -8.75), (-3.65, 2.6, -8.45), (-3.6, 3.9, -8.15), (-3.6, 4.2, -7.75),
      (-3.5, 3.9, -7.35), (-3.3, 2.6, -7.2), (-3.1, 1.0, -7.1), (-3.0, 0.12, -6.95), (-2.2, 0.06, -6.6),
      (-0.7, 0.05, -5.2)], [0.4, 0.36, 0.32, 0.3, 0.27, 0.26, 0.24, 0.22, 0.2, 0.12, 0.04]),
]
for pts, rads in ROOTS:
    tube([tuple(p) for p in pts], rads, 'bark', BARK * R.uniform(0.85, 1.05), sides=8)

# ---------------------------------------------------------------- plants and litter (cards)
def ivy_on(axis, fixed, normal_sign, along0, along1, top, count, max_drop):
    for k in range(count):
        a = R.uniform(along0, along1)
        w = R.uniform(0.45, 0.85)
        h = R.uniform(0.5, max_drop) / 2
        c = Vector((a, top - h, fixed)) if axis == 'x' else Vector((fixed, top - h, a))
        n = Vector((0, 0, normal_sign)) if axis == 'x' else Vector((normal_sign, 0, 0))
        u = Vector((w, 0, 0)) if axis == 'x' else Vector((0, 0, w))
        card(c + n * (0.03 + 0.005 * k % 3), u, Vector((0, h, 0)) + n * 0.04, 'ivy',
             tint=WHITE * R.uniform(0.75, 1.0))


ivy_on('x', -7.38, 1, -6.5, -2.2, 3.95, 6, 2.6)     # the gate wall's inside, left of the gate
ivy_on('x', -7.38, 1, 2.3, 6.8, 3.95, 7, 3.2)       # ... and right of it, by the tree
ivy_on('z', -7.38, 1, -7.0, -5.0, 3.95, 4, 2.4)     # the cells' wall, inside, by the gate corner
ivy_on('z', -7.38, 1, 4.0, 6.8, 3.95, 4, 2.0)
ivy_on('x', 8.13, 1, -6.0, 6.0, 1.1, 7, 1.0)        # the low south wall's outside (toward the camera)
ivy_on('z', -8.13, -1, -7.0, -0.6, 3.95, 6, 3.3)    # the cells' wall, outside (toward the camera), but the cell
ivy_on('z', -8.13, -1, 4.9, 7.0, 3.95, 3, 3.0)
# down the foundation faces the camera sees
for k in range(12):
    a = R.uniform(-7.5, 7.5)
    h = R.uniform(0.8, 2.2)
    card((a, -0.1 - h, 8.73), (R.uniform(0.4, 0.8), 0, 0), (0, h, 0), 'ivy', tint=WHITE * R.uniform(0.6, 0.85))
for k in range(9):
    a = R.uniform(-8.0, 7.8)
    h = R.uniform(0.8, 2.0)
    card((-13.23 if -0.25 < a < 4.75 else -8.73, -0.1 - h, a), (0, 0, R.uniform(0.4, 0.8)), (0, h, 0), 'ivy',
         tint=WHITE * R.uniform(0.6, 0.85))


def fern(x, z, size, n=7):
    a0 = R.uniform(0, 2 * math.pi)
    for i in range(n):
        a = a0 + 2 * math.pi * i / n + R.uniform(-0.2, 0.2)
        d = Vector((math.cos(a), 0, math.sin(a)))
        L = size * R.uniform(0.75, 1.1)
        rise = R.uniform(0.35, 0.65)
        v = (d + Vector((0, rise, 0))).normalized() * L / 2
        u = d.cross(Vector((0, 1, 0))).normalized() * L * 0.28
        card((x + v.x, 0.03 + v.y, z + v.z), u, v, 'fern', tint=WHITE * R.uniform(0.8, 1.05))


def grass(x, z, size):
    for i in range(2):
        a = R.uniform(0, math.pi) + i * math.pi / 2
        u = Vector((math.cos(a), 0, math.sin(a))) * size * 0.5
        card((x, 0.02 + size * 0.45, z), u, (0, size * 0.45, 0), 'grass', tint=WHITE * R.uniform(0.75, 1.0))


for (x, z, s) in ((-6.6, -6.4, 1.0), (-5.9, -6.8, 0.7), (6.7, 1.4, 0.8), (6.8, -2.6, 0.9), (2.4, -6.7, 0.75),
                  (-6.6, 5.9, 0.85), (-1.5, 6.7, 0.7), (6.7, 6.6, 0.6), (-6.7, -1.9, 0.65)):
    fern(x, z, s)
# grass at the walls' feet, flowers and moss among it
for k in range(70):
    side = R.randrange(4)
    a = R.uniform(-7.1, 7.1)
    off = 7.38 - R.uniform(0.0, 0.35)
    x, z = ((a, -off), (off, a), (a, off), (-off, a))[side]
    grass(x, z, R.uniform(0.25, 0.5))
for k in range(26):
    side = R.randrange(4)
    a = R.uniform(-6.9, 6.9)
    off = 7.3 - R.uniform(0.0, 0.9)
    x, z = ((a, -off), (off, a), (a, off), (-off, a))[side]
    flat_card(x, 0.045, z, R.uniform(0.18, 0.32), R.choice(['flower_white', 'flower_white', 'flower_purple']), tilt=0.15)
for k in range(40):
    side = R.randrange(4)
    a = R.uniform(-7.0, 7.0)
    off = 7.3 - abs(R.gauss(0, 0.9))
    x, z = ((a, -off), (off, a), (a, off), (-off, a))[side]
    flat_card(x, 0.04, z, R.uniform(0.3, 0.6), 'moss', tint=WHITE * R.uniform(0.7, 0.95))
# moss on the caps
for k in range(30):
    side = R.randrange(4)
    a = R.uniform(-7.2, 7.2)
    top = 3.96 if side in (0, 3) else 1.11
    x, z = ((a, -7.75), (7.75, a), (a, 7.75), (-7.75, a))[side]
    flat_card(x, top + 0.005, z, R.uniform(0.22, 0.4), 'moss', tint=WHITE * R.uniform(0.75, 1.0))
# fallen leaves: many, drifted to the walls and corners, fewer in the open
for k in range(300):
    if R.random() < 0.65:
        side = R.randrange(4)
        a = R.uniform(-7.2, 7.2)
        off = 7.35 - abs(R.gauss(0, 1.3))
        x, z = ((a, -off), (off, a), (a, off), (-off, a))[side]
    else:
        x, z = R.uniform(-7, 7), R.uniform(-7, 7)
    if abs(x - GX) < 0.7 and abs(z - GZ) < 0.7:
        continue
    flat_card(x, 0.035 + R.uniform(0, 0.012), z, R.uniform(0.06, 0.11), 'leaf', tint=WHITE * R.uniform(0.65, 1.0),
              tilt=R.uniform(-0.08, 0.08))
# rubble by the walls
for k in range(14):
    side = R.randrange(4)
    a = R.uniform(-6.8, 6.8)
    x, z = ((a, -7.0), (7.0, a), (a, 7.0), (-7.0, a))[side]
    flat_card(x, 0.045, z, R.uniform(0.25, 0.45), 'rubble', tint=WHITE * R.uniform(0.7, 0.95))
for k in range(26):
    side = R.randrange(4)
    a = R.uniform(-6.9, 6.9)
    x, z = ((a, -7.1), (7.1, a), (a, 7.1), (-7.1, a))[side]
    s = R.uniform(0.08, 0.2)
    stone((x + R.uniform(-0.3, 0.3), s * 0.35, z + R.uniform(-0.3, 0.3)), (s, s * 0.7, s * 1.2),
          col=jitter_col(R.choice(STONE), 0.1) * 0.9, rot_y=R.uniform(0, 3), jit=s * 0.15, bev=s * 0.25)
# in the cell: straw on the floor, a few leaves
for k in range(30):
    x, z = R.uniform(-12.4, -8.1), R.uniform(0.0, 4.4)
    flat_card(x, 0.035, z, R.uniform(0.07, 0.12), 'leaf', tint=WHITE * R.uniform(0.5, 0.8))


# =====================================================================
# Colour passes: shade (rays), moss, dirt
# =====================================================================
SOLID = ['stone', 'slab', 'grout', 'core', 'wood', 'woodv', 'iron', 'bark', 'straw']
all_v, all_f = [], []
for name in SOLID:
    b = BATCHES.get(name)
    if not b:
        continue
    base = len(all_v)
    all_v += b.verts
    all_f += [[base + i for i in f] for f in b.faces]
bvh = BVHTree.FromPolygons(all_v, all_f, epsilon=0.0)


def vertex_normals(b):
    acc = [Vector((0, 0, 0)) for _ in b.verts]
    for f in b.faces:
        a, c, d = b.verts[f[0]], b.verts[f[1]], b.verts[f[2]]
        n = (c - a).cross(d - a)
        for i in f:
            acc[i] += n
    return [n.normalized() if n.length > 1e-9 else Vector((0, 1, 0)) for n in acc]


DIRS = []
for i in range(14):  # (a fixed spread over the hemisphere, turned to each normal)
    z = (i + 0.5) / 14
    a = i * 2.39996
    rr = math.sqrt(1 - z * z)
    DIRS.append(Vector((rr * math.cos(a), z, rr * math.sin(a))))


def occlusion(p, n):
    t = n.cross(Vector((0, 1, 0)) if abs(n.y) < 0.9 else Vector((1, 0, 0))).normalized()
    bt = n.cross(t)
    hit = 0.0
    origin = p + n * 0.012
    for d in DIRS:
        w = t * d.x + n * d.y + bt * d.z
        loc, _, _, dist = bvh.ray_cast(origin, w, 1.4)
        if loc is not None:
            hit += 1.0 - dist / 1.4 * 0.6
    return hit / len(DIRS)


for name in SOLID:
    b = BATCHES.get(name)
    if not b:
        continue
    normals = vertex_normals(b)
    for i, (p, n) in enumerate(zip(b.verts, normals)):
        c = b.cols[i]
        if name in ('stone', 'slab') and p.y > -0.2:
            # moss: on what faces up (caps, slab tops by the walls), patchy; and creeping up the walls' feet
            m = noise.noise(p * 1.3 + Vector((3.1, 0, 1.7))) * 0.5 + noise.noise(p * 4.0) * 0.25
            near_wall = max(abs(p.x), abs(p.z)) > 6.3
            up = max(0.0, n.y)
            amount = 0.0
            if name == 'stone':
                amount = up * max(0.0, m - 0.05) * 1.1 + max(0.0, 0.5 - p.y) * max(0.0, m + 0.1) * 1.2
            elif near_wall:
                amount = up * max(0.0, m + 0.05) * 1.1
            amount = min(0.7, amount)
            if amount > 0:
                c = lerp(c, MOSS[int(abs(m) * 30) % 3], amount)
            # dirt low down
            if name == 'stone':
                c = c * (0.78 + 0.22 * min(1.0, max(0.0, p.y / 0.8)))
        occ = occlusion(p, n)
        c = c * (1.0 - 0.62 * occ)
        b.cols[i] = c


# =====================================================================
# Out: one mesh per material, the flames as their own nodes
# =====================================================================
def to_blender(p):
    return Vector((p.x, -p.z, p.y))


def material(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    return m


EMIT = {'flame_orange': ('#ffa042', '#ff6f20', 1.8), 'flame_cream': ('#ffe3a0', '#ffc864', 2.5)}


def emit_material(name):
    base, glow, strength = EMIT[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = list(srgb(base)) + [1]
    p.inputs["Emission Color"].default_value = list(srgb(glow)) + [1]
    p.inputs["Emission Strength"].default_value = strength
    return m


root = bpy.data.objects.new("Room1V2", None)
bpy.context.collection.objects.link(root)
tris = 0
for name, b in BATCHES.items():
    if not b.verts:
        continue
    me = bpy.data.meshes.new(name)
    me.from_pydata([to_blender(p) for p in b.verts], [], b.faces)
    me.update()
    attr = me.color_attributes.new("Color", 'FLOAT_COLOR', 'POINT')
    for i, c in enumerate(b.cols):
        attr.data[i].color = (max(0.0, c.x), max(0.0, c.y), max(0.0, c.z), 1.0)
    me.color_attributes.active_color = attr
    if b.uvs:
        uv = me.uv_layers.new(name="UVMap")
        for poly in me.polygons:
            for li in poly.loop_indices:
                uv.data[li].uv = b.uvs[me.loops[li].vertex_index]
    for poly in me.polygons:
        poly.use_smooth = name not in ('card',)
    me.materials.append(material(name))
    o = bpy.data.objects.new("Room1V2_" + name, me)
    bpy.context.collection.objects.link(o)
    o.parent = root
    tris += sum(len(p.vertices) - 2 for p in me.polygons)
    print("PART %-8s %7d verts %7d triangles" % (name, len(b.verts), sum(len(p.vertices) - 2 for p in me.polygons)))

flame_mats = {k: emit_material(k) for k in EMIT}
for idx, centre, r, h, tilt, turn, cream in FLAMES:
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=5, radius1=r, radius2=0.0, depth=h)
    # (made along Blender z, centred: as three.js's cone, its height on y; turned and tilted as the old flames)
    me = bpy.data.meshes.new("PrisonFlame%d" % idx)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(flame_mats['flame_cream' if cream else 'flame_orange'])
    o = bpy.data.objects.new("PrisonFlame%d" % idx, me)
    bpy.context.collection.objects.link(o)
    o.parent = root
    o.location = to_blender(Vector(centre))
    o.rotation_mode = 'XYZ'
    o.rotation_euler = (0.0, -tilt, turn)  # (three.js: rotation.z (Blender: -y) on the group turned by `turn` (z))
    tris += 6 * 2

print("ROOM v2: %d triangles in all" % tris)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_vertex_color='ACTIVE', export_all_vertex_colors=True)
print("ROOM v2 written", OUT)
