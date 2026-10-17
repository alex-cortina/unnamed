# blender -b --python build_layout_room.py -- ROOM OUT.glb OUT_PROPS.json
# Rooms 2 to 7, version 2 (the user's ask, 2026-10-11: "do that for the rest of the rooms"): each built in code as
# room 1 v2 is (build_room.py: its stones, slabs, piers, arches, torches, plants, cards and colour passes are used
# here), on its layout (game/scripts/room_layouts.gd, copied in LAYOUTS: change both together), in world space (these
# stages are not turned). The walls follow LowPolyPrison._build_layout's cells: a wall cell is any cell next to the
# floor (diagonals too), tall on the floor's -x and -z sides (away from the camera), low toward it. Each straight run
# of wall cells is one wall; corners and ends are piers. The exit (on the -x wall) is a tall arch; the entry (+x) a
# gap in the low wall. The room stands on a rock of stones, as room 1. The rooms break more as the run goes on
# (BROKEN: fallen cap stones, rubble, missing slabs, more ivy and moss and roots: the user's Act 1, "the prison
# breaks"). The props' footprints go to OUT_PROPS.json, for the game to block them.
import sys, os, math, re, json

ARGS = sys.argv[sys.argv.index("--") + 1:]
ROOM = int(ARGS[0])
HERE = os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1]))
SRC = open(os.path.join(HERE, "build_room.py"), encoding="utf-8").read()
HEAD = SRC[:SRC.index("# ---------------------------------------------------------------- the main room")]
TAIL = SRC[SRC.rindex("# =====================================================================\n# Colour passes"):]
sys.argv = [sys.argv[0], "--", ARGS[1]]  # (build_room's head reads OUT from argv)
exec(HEAD)
R.seed(1011 + ROOM * 97)


def take(name):
    """A top-level def from build_room.py's middle (crate, barrel, chain, ivy_on, fern, grass)."""
    m = re.search(r"^def %s\(.*?(?=^\S)" % name, SRC, re.S | re.M)
    exec(m.group(0), globals())


for n in ("crate", "barrel", "chain", "ivy_on", "fern", "grass"):
    take(n)

GATE_W = 3.0
LAYOUTS = {
    2: dict(floors=[(-6, -10, 12, 20)], blocks=[], entry=(6, 0), exit=(-6, 0)),
    3: dict(floors=[(-9, -8, 18, 8), (0, 0, 9, 9)], blocks=[], entry=(9, 4.5), exit=(-9, -4)),
    4: dict(floors=[(-9, -9, 18, 18)], blocks=[(-5.2, -5.2, 1.4, 1.4), (-5.2, 3.8, 1.4, 1.4), (-0.7, -0.7, 1.4, 1.4),
                                                (3.8, -5.2, 1.4, 1.4), (3.8, 3.8, 1.4, 1.4)], entry=(9, 0), exit=(-9, 0)),
    5: dict(floors=[(-6, -11, 12, 22), (-11, -4, 5, 8), (6, -4, 5, 8)], blocks=[], entry=(11, 0), exit=(-11, 0)),
    6: dict(floors=[(3, -8, 9, 16), (-3, -3, 6, 6), (-12, -8, 9, 16)], blocks=[], entry=(12, 0), exit=(-12, 0)),
    7: dict(floors=[(-11, -11, 22, 22)], blocks=[(-4, -4, 8, 8)], entry=(11, 0), exit=(-11, 0)),
}
L = LAYOUTS[ROOM]
BROKEN = (ROOM - 2) / 5.0  # 0 in room 2, 1 in room 7

cells = set()
for (x, z, w, d) in L["floors"]:
    for i in range(int(x), int(x + w)):
        for j in range(int(z), int(z + d)):
            cells.add((i, j))


def in_gate(c, gate):
    gx, gz = gate
    on = (c[0] == int(gx)) if gx > 0 else (c[0] == int(gx) - 1)
    return on and abs(c[1] + 0.5 - gz) < GATE_W / 2


walls = set()
for (i, j) in cells:
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            n = (i + di, j + dj)
            if n not in cells:
                walls.add(n)
gates = {c for c in walls if in_gate(c, L["entry"]) or in_gate(c, L["exit"])}
# (for the art: the cells beside each gate too: the exit's arch wall spans them, the entry's piers stand in them)
EXIT_CELLS = {c for c in walls if c[0] == int(L["exit"][0]) - 1 and abs(c[1] + 0.5 - L["exit"][1]) < GATE_W / 2 + 1}
ENTRY_SIDES = {c for c in walls if c[0] == int(L["entry"][0]) and
               GATE_W / 2 < abs(c[1] + 0.5 - L["entry"][1]) < GATE_W / 2 + 1}
gates_art = gates | EXIT_CELLS | ENTRY_SIDES


def back_wall(w):
    low = False
    for d in ((1, 0), (0, 1), (-1, 0), (0, -1)):
        if (w[0] + d[0], w[1] + d[1]) in cells:
            if d[0] > 0 or d[1] > 0:
                return True
            low = True
    if low:
        return False
    return (w[0] - 1, w[1] - 1) not in cells


TALL, LOW = 7, 2  # courses (+ the caps: 3.44 m and 1.14 m; the layout's walls: 3.4 and 1.36)
WT = 0.9           # wall thickness (in a 1 m cell)


def floor_side(c):
    """The direction (dx, dz) to the floor from a straight wall cell, or None (a corner or end: a pier)."""
    sides = [d for d in ((1, 0), (-1, 0), (0, 1), (0, -1)) if (c[0] + d[0], c[1] + d[1]) in cells]
    return sides[0] if len(sides) == 1 else None


# straight runs: cells along x (floor at +-z) or along z (floor at +-x), the same side; the gate cells break them
runs = []
seen = set()
for c in sorted(walls - gates_art):
    if c in seen:
        continue
    fs = floor_side(c)
    if fs is None:
        continue
    along = (1, 0) if fs[0] == 0 else (0, 1)
    if (c[0] - along[0], c[1] - along[1]) in walls and floor_side((c[0] - along[0], c[1] - along[1])) == fs and \
            (c[0] - along[0], c[1] - along[1]) not in gates_art:
        continue  # (not a run's start)
    run = [c]
    while True:
        n = (run[-1][0] + along[0], run[-1][1] + along[1])
        if n in walls and n not in gates_art and floor_side(n) == fs:
            run.append(n)
        else:
            break
    seen.update(run)
    runs.append((run, fs, along))

piers = [c for c in walls - gates_art if floor_side(c) is None]

exit_gate = L["exit"]
for run, fs, along in runs:
    tall = back_wall(run[0])
    rows = TALL if tall else LOW
    a0 = (run[0][0] if along == (1, 0) else run[0][1])
    a1 = a0 + len(run)
    if along == (1, 0):
        wall('x', run[0][1] + 0.5, a0, a1, rows, thick=WT)
    else:
        wall('z', run[0][0] + 0.5, a0, a1, rows, thick=WT)
for c in piers:
    tall = back_wall(c)
    top = (TALL * ROW + 0.22 + 0.12) if tall else (LOW * ROW + 0.22 + 0.06)
    pier(c[0] + 0.5, c[1] + 0.5, top)

# the exit: a tall arch over the gap, in a short wall over it, piers each side (in the wall row, at its ends)
ex, ez = exit_gate
EXIT_X = int(ex) - 1 + 0.5
wall('z', EXIT_X, ez - GATE_W / 2 - 1, ez + GATE_W / 2 + 1, TALL, openings=[(ez, 1.5, 1.25)], thick=WT)
# the entry: low piers each side of its gap
nx, nz = L["entry"]
for side in (-1, 1):
    pier(int(nx) + 0.5, nz + side * (GATE_W / 2 + 0.5), LOW * ROW + 0.22 + 0.25)

# the floor (and the gates' gaps), the earth under it
for (x, z, w, d) in L["floors"]:
    floor_slabs(x, x + w, z, z + d, seed_skip=0.01 + 0.04 * BROKEN)
    earth(x - 0.1, x + w + 0.1, z - 0.1, z + d + 0.1)
for (gx, gz), xs in ((exit_gate, (int(exit_gate[0]) - 1, int(exit_gate[0]))), (L["entry"], (int(L["entry"][0]),
                                                                                             int(L["entry"][0]) + 1))):
    stone(((xs[0] + xs[1]) / 2, 0.04, gz), (1.0, 0.1, GATE_W - 0.04), mat='slab', col=jitter_col(SLAB[0], 0.04) * 1.08,
          bev=0.03)

# blocks: pillars of stone (small), a walled middle block (big)
for (bx, bz, bw, bd) in L["blocks"]:
    if bw < 3:
        pier(bx + bw / 2, bz + bd / 2, 3.4)
    else:
        wall('x', bz + 0.45, bx, bx + bw, TALL - 2, thick=WT)
        wall('x', bz + bd - 0.45, bx, bx + bw, TALL - 2, thick=WT)
        wall('z', bx + 0.45, bz + 0.9, bz + bd - 0.9, TALL - 2, thick=WT)
        wall('z', bx + bw - 0.45, bz + 0.9, bz + bd - 0.9, TALL - 2, thick=WT)
        bm = box_bm((bw - 1.6, (TALL - 2) * ROW, bd - 1.6))
        place(bm, (bx + bw / 2, (TALL - 2) * ROW / 2, bz + bd / 2))
        add_bm(bm, 'core', CORE)
        # its top: an old raised bed, earth up to just under the caps, overgrown with moss, grass and ferns
        top = (TALL - 2) * ROW + 0.16
        bm = box_bm((bw - 1.0, 0.2, bd - 1.0))
        place(bm, (bx + bw / 2, top - 0.1, bz + bd / 2))
        add_bm(bm, 'grout', lambda p: lerp(MOSS[1] * 0.8, srgb('#4a3d2a'), max(0.0, min(1.0, noise.noise(p * 0.8) + 0.5))),
               sharp=None)
        for k in range(60):
            flat_card(R.uniform(bx + 0.8, bx + bw - 0.8), top + 0.01, R.uniform(bz + 0.8, bz + bd - 0.8),
                      R.uniform(0.4, 0.8), 'moss', tint=WHITE * R.uniform(0.8, 1.1))
        for k in range(14):
            x, z = R.uniform(bx + 1, bx + bw - 1), R.uniform(bz + 1, bz + bd - 1)
            for f in range(7):
                a = 2 * math.pi * f / 7 + R.uniform(-0.2, 0.2)
                dv = Vector((math.cos(a), 0, math.sin(a)))
                Lf = R.uniform(0.6, 1.0)
                v = (dv + Vector((0, R.uniform(0.35, 0.65), 0))).normalized() * Lf / 2
                card((x + v.x, top + v.y, z + v.z), dv.cross(Vector((0, 1, 0))).normalized() * Lf * 0.28, v, 'fern',
                     tint=WHITE * R.uniform(0.8, 1.05))
        for k in range(40):
            gx_, gz_ = R.uniform(bx + 0.8, bx + bw - 0.8), R.uniform(bz + 0.8, bz + bd - 0.8)
            for i2 in range(2):
                a = R.uniform(0, math.pi) + i2 * math.pi / 2
                sz = R.uniform(0.3, 0.55)
                card((gx_, top + sz * 0.45, gz_), Vector((math.cos(a), 0, math.sin(a))) * sz * 0.5, (0, sz * 0.45, 0),
                     'grass', tint=WHITE * R.uniform(0.75, 1.0))

# ---------------------------------------------------------------- the rock under the room
solid = cells | walls
edges = []
for (i, j) in solid:
    for d, (p0, p1) in (((1, 0), ((i + 1, j), (i + 1, j + 1))), ((-1, 0), ((i, j + 1), (i, j))),
                        ((0, 1), ((i + 1, j + 1), (i, j + 1))), ((0, -1), ((i, j), (i + 1, j)))):
        if (i + d[0], j + d[1]) not in solid:
            edges.append((p0, p1, d))
for (p0, p1, d) in edges:
    a, b = Vector((p0[0], 0, p0[1])), Vector((p1[0], 0, p1[1]))
    out = Vector((d[0], 0, d[1]))
    y = -0.05
    while y > -7.2:
        h = R.uniform(0.6, 0.95)
        m = (a + b) / 2 + out * (-0.3 + R.uniform(-0.08, 0.06))
        yaw = math.atan2((b - a).x, (b - a).z)
        c = jitter_col(R.choice(FOUND), 0.08) * (1 - (y / -7.2) * 0.25)
        stone((m.x, y - h / 2, m.z), (0.7, h - 0.03, 1.06), col=c, rot_y=yaw + R.uniform(-0.05, 0.05), jit=0.05, bev=0.07)
        y -= h
xs = [c[0] for c in solid]
zs = [c[1] for c in solid]
for c in solid:
    bm = box_bm((1.0, 7.0, 1.0))
    place(bm, (c[0] + 0.5, -3.6, c[1] + 0.5))
    add_bm(bm, 'core', CORE)

# ---------------------------------------------------------------- torches by the exit (LowPolyPrison: on its wall)
FLAMES = []
for index, side in enumerate((-1, 1)):
    tx, ty, tz = exit_gate[0] + 0.1, 2.35, exit_gate[1] + side * (GATE_W / 2 + 0.9)
    turn = math.pi / 2
    rot = Matrix.Rotation(turn, 3, 'Y')

    def T(p):
        return tuple(rot @ Vector(p) + Vector((tx, ty, tz)))
    stone(T((0, -0.24, -0.17)), (0.2, 0.48, 0.08), mat='iron', col=IRON, rot_y=turn, bev=0.015, jit=0)
    cylinder(T((0, -0.3, -0.13)), T((0, -0.16, 0.15)), 0.05, 'iron', IRON, sides=6)
    lathe([(0.09, -0.11), (0.16, 0.11), (0.14, 0.11), (0.08, -0.08)], T((0, -0.07, 0.15)), 'iron', IRON, sides=8)
    for k in range(3):
        FLAMES.append((index * 3 + k, T(((k - 1) * 0.06, 0.30 if k == 0 else 0.24, 0.15)), 0.115 if k == 0 else 0.075,
                       0.57 if k == 0 else 0.35, (k - 1) * 0.18, turn, k == 1))

# ---------------------------------------------------------------- dressing: props, chains, ivy, plants, litter, roots
PROPS = []  # (x, z, half size): footprints, for the game to block


def free_spot_by_wall(margin=0.9, avoid=()):
    """A floor spot just inside a tall wall, clear of the gates and of the props so far."""
    for _ in range(200):
        c = R.choice(sorted(cells))
        n = [(c[0] + d[0], c[1] + d[1]) for d in ((-1, 0), (0, -1))]
        if not any(w in walls and w not in gates and back_wall(w) for w in n):
            continue
        x, z = c[0] + 0.5, c[1] + 0.5
        if abs(x - exit_gate[0]) < 2.5 and abs(z - exit_gate[1]) < GATE_W:
            continue
        if abs(x - L["entry"][0]) < 3.5 and abs(z - L["entry"][1]) < GATE_W:
            continue
        if any(abs(x - p[0]) < margin * 2 and abs(z - p[1]) < margin * 2 for p in PROPS):
            continue
        if any(bx - 1 < x < bx + bw + 1 and bz - 1 < z < bz + bd + 1 for (bx, bz, bw, bd) in L["blocks"]):
            continue
        return x, z
    return None


for k in range(2 + ROOM // 2):  # crate stacks and barrels against the back walls
    s = free_spot_by_wall()
    if s is None:
        break
    x, z = s
    if R.random() < 0.55:
        size = R.uniform(0.75, 1.0)
        crate(x, z, size, 0, R.uniform(-0.2, 0.2))
        if R.random() < 0.5:
            crate(x + R.uniform(-0.08, 0.08), z + R.uniform(-0.08, 0.08), size * 0.7, size, R.uniform(-0.4, 0.4))
        PROPS.append((x, z, size * 0.55))
    else:
        barrel(x, z, R.uniform(0.85, 1.0))
        PROPS.append((x, z, 0.48))
        if R.random() < 0.6:
            x2 = x + R.choice((-0.85, 0.85)) if R.random() < 0.5 else x
            z2 = z if x2 != x else z + R.choice((-0.85, 0.85))
            if (int(math.floor(x2)), int(math.floor(z2))) in cells:
                barrel(x2, z2, R.uniform(0.7, 0.85))
                PROPS.append((x2, z2, 0.42))

# chains on the tall walls' inner faces
for run, fs, along in runs:
    if not back_wall(run[0]) or len(run) < 3:
        continue
    for k in range(max(1, len(run) // 6)):
        t = R.uniform(0.5, len(run) - 0.5)
        if along == (1, 0):
            p = (run[0][0] + t, 2.2, run[0][1] + 0.5 + fs[1] * (WT / 2 + 0.03))
            ang = 0.0
        else:
            p = (run[0][0] + 0.5 + fs[0] * (WT / 2 + 0.03), 2.2, run[0][1] + t)
            ang = math.pi / 2
        chain(p, R.randrange(7, 14), ang)

# ivy: on the tall walls' inner faces, the low walls' outer faces, and down the rock; more as the prison breaks
for run, fs, along in runs:
    tall = back_wall(run[0])
    top = (TALL if tall else LOW) * ROW + 0.22
    n = int(len(run) * (0.25 + 0.45 * BROKEN)) + 1
    if along == (1, 0):
        face = run[0][1] + 0.5 + (fs[1] if tall else -fs[1]) * (WT / 2 + 0.03)
        ivy_on('x', face, fs[1] if tall else -fs[1], run[0][0] + 0.3, run[0][0] + len(run) - 0.3, top, n,
               2.6 if tall else 1.0)
    else:
        face = run[0][0] + 0.5 + (fs[0] if tall else -fs[0]) * (WT / 2 + 0.03)
        ivy_on('z', face, fs[0] if tall else -fs[0], run[0][1] + 0.3, run[0][1] + len(run) - 0.3, top, n,
               2.6 if tall else 1.0)
for (p0, p1, d) in edges:
    if d[0] < 0 or d[1] < 0 or R.random() > 0.35 + 0.3 * BROKEN:
        continue  # (only the faces the camera sees: +x, +z)
    a, b = Vector((p0[0], 0, p0[1])), Vector((p1[0], 0, p1[1]))
    m = (a + b) / 2 + Vector((d[0], 0, d[1])) * 0.06
    h = R.uniform(0.8, 2.2)
    u = (b - a) / 2 * R.uniform(0.7, 1.0)
    card((m.x, -0.1 - h, m.z), u, (0, h, 0), 'ivy', tint=WHITE * R.uniform(0.6, 0.85))

# plants and litter along the walls
inner = []  # floor cells next to a wall
for c in cells:
    if any((c[0] + d[0], c[1] + d[1]) in walls for d in ((1, 0), (-1, 0), (0, 1), (0, -1))):
        inner.append(c)
inner.sort()
for k in range(int(len(inner) * (0.06 + 0.06 * BROKEN))):
    c = R.choice(inner)
    fern(c[0] + 0.5 + R.uniform(-0.25, 0.25), c[1] + 0.5 + R.uniform(-0.25, 0.25), R.uniform(0.55, 0.95))
for k in range(int(len(inner) * 1.2)):
    c = R.choice(inner)
    grass(c[0] + R.uniform(0.1, 0.9), c[1] + R.uniform(0.1, 0.9), R.uniform(0.25, 0.5))
for k in range(int(len(inner) * 0.5)):
    c = R.choice(inner)
    flat_card(c[0] + R.uniform(0.1, 0.9), 0.045, c[1] + R.uniform(0.1, 0.9), R.uniform(0.18, 0.3),
              R.choice(['flower_white', 'flower_white', 'flower_purple']), tilt=0.15)
for k in range(int(len(inner) * (0.6 + 0.8 * BROKEN))):
    c = R.choice(inner)
    flat_card(c[0] + R.uniform(0, 1), 0.04, c[1] + R.uniform(0, 1), R.uniform(0.3, 0.6), 'moss',
              tint=WHITE * R.uniform(0.7, 0.95))
for k in range(int(len(cells) * 0.9)):
    if R.random() < 0.65:
        c = R.choice(inner)
    else:
        c = R.choice(sorted(cells))
    flat_card(c[0] + R.uniform(0, 1), 0.035 + R.uniform(0, 0.012), c[1] + R.uniform(0, 1), R.uniform(0.06, 0.11), 'leaf',
              tint=WHITE * R.uniform(0.65, 1.0), tilt=R.uniform(-0.08, 0.08))
# moss on the caps
for k in range(int(len(walls) * (0.15 + 0.25 * BROKEN))):
    c = R.choice(sorted(walls - gates))
    top = (TALL if back_wall(c) else LOW) * ROW + 0.25
    flat_card(c[0] + 0.5 + R.uniform(-0.3, 0.3), top, c[1] + 0.5 + R.uniform(-0.3, 0.3), R.uniform(0.22, 0.4), 'moss',
              tint=WHITE * R.uniform(0.75, 1.0))
# the prison breaking: rubble heaps and fallen cap stones by the walls, more room by room
for k in range(int(len(inner) * (0.04 + 0.16 * BROKEN))):
    c = R.choice(inner)
    x, z = c[0] + 0.5, c[1] + 0.5
    if any(abs(x - p[0]) < 1 and abs(z - p[1]) < 1 for p in PROPS):
        continue
    for j in range(R.randrange(3, 8)):
        s = R.uniform(0.12, 0.32)
        stone((x + R.uniform(-0.4, 0.4), s * 0.35, z + R.uniform(-0.4, 0.4)), (s * 1.3, s * 0.7, s),
              col=jitter_col(R.choice(STONE), 0.1) * 0.9, rot_y=R.uniform(0, 3), jit=s * 0.15, bev=s * 0.25)
    if R.random() < 0.5:
        stone((x, 0.13, z), (1.0, 0.22, 0.85), col=jitter_col(R.choice(CAP), 0.06) * 0.9, rot_y=R.uniform(0, 3),
              rot=Matrix.Rotation(R.uniform(-0.25, 0.25), 3, 'X'), bev=0.05)
    flat_card(x, 0.045, z, R.uniform(0.35, 0.55), 'rubble', tint=WHITE * R.uniform(0.7, 0.95))

# roots coming in over the low walls toward the camera (the forest pushing in): more as the prison breaks
low_runs = [r for r in runs if not back_wall(r[0][0])]
for k in range(0):  # (off: over a low wall they read as horns; roots need a better shape first)
    if not low_runs:
        break
    run, fs, along = R.choice(low_runs)
    t = R.uniform(1, len(run) - 1)
    top = LOW * ROW + 0.25
    if along == (1, 0):
        x, zw = run[0][0] + t, run[0][1] + 0.5
        o = -fs[1]  # (outside: away from the floor)
        pts = [(x + 0.2, -6.0, zw + o * 1.4), (x + 0.1, -2.5, zw + o * 0.9), (x, 0.3, zw + o * 0.65),
               (x, top - 0.05, zw + o * 0.35), (x - 0.05, top + 0.12, zw), (x - 0.1, top - 0.1, zw - o * 0.4),
               (x - 0.2, 0.4, zw - o * 0.6), (x - 0.4, 0.08, zw - o * 1.1), (x - 0.9, 0.05, zw - o * 2.4),
               (x - 1.6, 0.05, zw - o * 3.4)]
    else:
        xw, z = run[0][0] + 0.5, run[0][1] + t
        o = -fs[0]
        pts = [(xw + o * 1.4, -6.0, z + 0.2), (xw + o * 0.9, -2.5, z + 0.1), (xw + o * 0.65, 0.3, z),
               (xw + o * 0.35, top - 0.05, z), (xw, top + 0.12, z - 0.05), (xw - o * 0.4, top - 0.1, z - 0.1),
               (xw - o * 0.6, 0.4, z - 0.2), (xw - o * 1.1, 0.08, z - 0.4), (xw - o * 2.4, 0.05, z - 0.9),
               (xw - o * 3.4, 0.05, z - 1.6)]
    tube(pts, [0.42, 0.38, 0.34, 0.31, 0.3, 0.28, 0.25, 0.18, 0.1, 0.04], 'bark', BARK * R.uniform(0.85, 1.05), sides=9)

json.dump([{"x": p[0], "z": p[1], "r": p[2]} for p in PROPS], open(ARGS[2], "w"))
exec(TAIL.replace('"Room1V2"', '"Room%dV2"' % ROOM).replace('"Room1V2_"', '"Room%dV2_"' % ROOM))
