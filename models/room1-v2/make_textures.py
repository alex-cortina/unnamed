# python make_textures.py OUT_DIR
# Room 1 v2's textures, painted in code (the user's experiment, 2026-10-11: "3D model everything ... just make it look
# good"). Two kinds:
#  - detail maps (grayscale, seamless, 1024): painterly light and dark strokes multiplied over a surface's own colour
#    (its vertex colours carry the colour; these carry the brushwork). stone, slab, wood, iron, bark, straw.
#  - card atlas (RGBA, 2048, a 4 x 4 grid of 512 cells): plants and litter drawn as see-through cards. Cells, in order:
#    0 ivy cascade, 1 ivy cascade (2), 2 fern frond, 3 fern frond (2), 4 grass tuft, 5 grass tuft (2), 6 flowers white,
#    7 flowers purple, 8-11 fallen leaves (one each), 12 moss clump, 13 moss clump (2), 14 small rubble, 15 loose straw.
import sys, os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1011)


# ---------------------------------------------------------------- seamless noise
def tile_noise(n, scale, seed, aniso=(1.0, 1.0)):
    """Seamless noise: white noise filtered in frequency space (so it wraps exactly), features about n/scale px."""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((n, n)))
    fy = np.fft.fftfreq(n)[:, None] * aniso[1]
    fx = np.fft.fftfreq(n)[None, :] * aniso[0]
    k = np.sqrt(fx * fx + fy * fy) * n / scale
    out = np.real(np.fft.ifft2(f * np.exp(-k * k)))
    out -= out.mean()
    return out / (out.std() + 1e-9)


def save_gray(name, a):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), "L").save(os.path.join(OUT, name))


def detail(name, layers, lo, hi, posterize=0):
    n = 1024
    a = sum(w * tile_noise(n, s, seed, an) for w, s, seed, an in layers)
    a = (a - a.min()) / (a.max() - a.min())
    if posterize:  # (soft steps: dabs of paint, not smooth gradients)
        a = np.round(a * posterize) / posterize * 0.6 + a * 0.4
    save_gray(name, lo + (hi - lo) * a)


# stone: broad soft patches, mid dabs, a little fine grain
detail("stone_detail.png", [(1.0, 6, 1, (1, 1)), (0.6, 18, 2, (1, 1)), (0.25, 60, 3, (1, 1)), (0.35, 30, 4, (2.5, 1))],
       0.72, 1.0, posterize=5)
# floor slabs: calmer (the quiet stage: visual hierarchy), broad and soft
detail("slab_detail.png", [(1.0, 5, 11, (1, 1)), (0.4, 16, 12, (1, 1)), (0.15, 50, 13, (1, 1))], 0.8, 1.0, posterize=4)
# wood: long grain along x
detail("wood_detail.png", [(1.0, 10, 21, (0.15, 1)), (0.5, 30, 22, (0.1, 1)), (0.2, 80, 23, (1, 1))], 0.66, 1.0)
# bark: deep vertical furrows along y
detail("bark_detail.png", [(1.0, 14, 31, (1, 0.12)), (0.5, 40, 32, (1, 0.2)), (0.3, 8, 33, (1, 1))], 0.55, 1.0, posterize=6)
# iron: dull, a little mottled
detail("iron_detail.png", [(1.0, 8, 41, (1, 1)), (0.4, 40, 42, (1, 1))], 0.75, 1.0)
# straw: fine streaks
detail("straw_detail.png", [(1.0, 60, 51, (0.08, 1)), (0.6, 120, 52, (0.05, 1)), (0.4, 10, 53, (1, 1))], 0.6, 1.0)


# ---------------------------------------------------------------- card atlas
CELL = 512
SS = 2  # (drawn at twice the size, then shrunk: soft edges)
atlas = Image.new("RGBA", (CELL * 4, CELL * 4), (0, 0, 0, 0))


def cell_canvas():
    return Image.new("RGBA", (CELL * SS, CELL * SS), (0, 0, 0, 0))


def put(img, i):
    img = img.resize((CELL, CELL), Image.LANCZOS)
    # (the colour bleeds under the see-through part: no dark fringe where it is filtered)
    a = img.split()[3]
    bled = img.filter(ImageFilter.MaxFilter(9))
    base = Image.composite(img, bled, a.point(lambda v: 255 if v > 8 else 0))
    base.putalpha(a)
    atlas.paste(base, ((i % 4) * CELL, (i // 4) * CELL))


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3]) + (255,)


def leaf_shape(d, cx, cy, length, width, angle, fill, edge, vein=None):
    """An ovate leaf: a polygon from its stalk (cx, cy) out along `angle`."""
    pts = []
    for t in np.linspace(0, 1, 18):
        w = width * math.sin(math.pi * t) ** 0.8 * (1.0 - 0.25 * t)
        pts.append((t * length, w))
    pts = pts + [(x, -y) for x, y in reversed(pts)]
    ca, sa = math.cos(angle), math.sin(angle)
    poly = [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]
    d.polygon(poly, fill=fill, outline=edge)
    if vein:
        d.line([(cx, cy), (cx + length * 0.85 * ca, cy + length * 0.85 * sa)], fill=vein, width=max(1, int(width * 0.12)))


def ivy(i, seed):
    r = np.random.default_rng(seed)
    img = cell_canvas()
    d = ImageDraw.Draw(img)
    S = CELL * SS
    greens = [(52, 86, 40), (64, 102, 46), (44, 72, 34), (78, 112, 52), (58, 94, 38)]
    stems = []
    for s in range(7):  # stems hanging from the top, wandering down, shorter at the edges
        x = S * (0.15 + 0.7 * s / 6) + r.uniform(-30, 30)
        y = 0
        reach = S * r.uniform(0.55, 0.98) * (1 - 0.35 * abs(s - 3) / 3)
        pts = [(x, y)]
        while y < reach:
            y += r.uniform(30, 60)
            x += r.uniform(-28, 28)
            pts.append((x, y))
        stems.append(pts)
        d.line(pts, fill=(70, 58, 38, 255), width=5)
    for pts in stems:  # leaves along each stem, bigger near the top
        for j, (x, y) in enumerate(pts):
            for side in (-1, 1):
                if r.random() < 0.85:
                    size = r.uniform(34, 62) * (1.15 - 0.4 * y / S)
                    g = greens[r.integers(len(greens))]
                    ang = math.pi / 2 + side * r.uniform(0.5, 1.3)
                    lx, ly = x + side * r.uniform(4, 16), y + r.uniform(-10, 10)
                    leaf_shape(d, lx, ly, size, size * 0.62, ang, g + (255,), shade(g, 0.7), shade(g, 1.35))
                    if r.random() < 0.5:  # a lit edge
                        leaf_shape(d, lx - 2, ly - 2, size * 0.5, size * 0.25, ang, shade(g, 1.25), None)
    put(img, i)


def fern(i, seed):
    r = np.random.default_rng(seed)
    img = cell_canvas()
    d = ImageDraw.Draw(img)
    S = CELL * SS
    # one frond: its stalk along the cell's height (bottom = base), pinnae out to both sides, smaller toward the tip
    base_c = (70, 108, 44)
    x0, y0 = S / 2, S * 0.98
    n = 22
    pts = [(x0 + math.sin(t * 2.2) * S * 0.04, y0 - t * S * 0.94) for t in np.linspace(0, 1, n)]
    d.line(pts, fill=(84, 96, 44, 255), width=8)
    for j, (x, y) in enumerate(pts[1:-1], 1):
        t = j / n
        length = S * 0.26 * math.sin(math.pi * min(1.0, 0.25 + t)) * (1 - t * 0.55)
        for side in (-1, 1):
            g = shade(base_c, r.uniform(0.8, 1.2))
            ang = -math.pi / 2 + side * (math.pi / 2 - 0.45 - t * 0.3)
            leaf_shape(d, x, y, length, length * 0.22, ang, g, shade(g, 0.65), shade(g, 1.3))
    put(img, i)


def grass(i, seed):
    r = np.random.default_rng(seed)
    img = cell_canvas()
    d = ImageDraw.Draw(img)
    S = CELL * SS
    for b in range(46):
        x = S / 2 + r.normal(0, S * 0.12)
        h = S * r.uniform(0.35, 0.95)
        bend = r.uniform(-0.35, 0.35) * h
        w = r.uniform(10, 20)
        g = (int(r.uniform(70, 110)), int(r.uniform(100, 140)), int(r.uniform(40, 60)), 255)
        tip = (x + bend, S - h)
        poly = [(x - w, S), (x + w, S), (x + bend * 0.6 + w * 0.3, S - h * 0.6), tip, (x + bend * 0.6 - w * 0.3, S - h * 0.6)]
        d.polygon(poly, fill=g, outline=shade(g, 0.7))
    put(img, i)


def flowers(i, seed, petal):
    r = np.random.default_rng(seed)
    img = cell_canvas()
    d = ImageDraw.Draw(img)
    S = CELL * SS
    for k in range(9):  # a few leaves under them
        g = (int(r.uniform(60, 90)), int(r.uniform(96, 126)), 44)
        leaf_shape(d, S / 2 + r.normal(0, 60), S / 2 + r.normal(0, 60), r.uniform(120, 200), r.uniform(30, 50),
                   r.uniform(0, 2 * math.pi), g + (255,), shade(g + (255,), 0.7), shade(g + (255,), 1.3))
    for k in range(14):  # five-petal flowers, seen from above
        cx, cy = S / 2 + r.normal(0, S * 0.17), S / 2 + r.normal(0, S * 0.17)
        rad = r.uniform(26, 42)
        c = shade(petal, r.uniform(0.9, 1.1))
        for p in range(5):
            a = 2 * math.pi * p / 5 + r.uniform(0, 1)
            px, py = cx + math.cos(a) * rad * 0.7, cy + math.sin(a) * rad * 0.7
            d.ellipse([px - rad * 0.55, py - rad * 0.55, px + rad * 0.55, py + rad * 0.55], fill=c, outline=shade(c, 0.8))
        d.ellipse([cx - rad * 0.3, cy - rad * 0.3, cx + rad * 0.3, cy + rad * 0.3], fill=(236, 196, 70, 255))
    put(img, i)


def fallen_leaf(i, seed):
    r = np.random.default_rng(seed)
    img = cell_canvas()
    d = ImageDraw.Draw(img)
    S = CELL * SS
    cols = [(150, 80, 36), (170, 104, 40), (120, 70, 38), (180, 130, 60)]
    c = cols[i % len(cols)] + (255,)
    leaf_shape(d, S * 0.12, S * 0.55, S * 0.78, S * 0.3, -0.15 + r.uniform(-0.1, 0.1), c, shade(c, 0.6), shade(c, 0.7))
    put(img, i)


def moss(i, seed):
    r = np.random.default_rng(seed)
    img = cell_canvas()
    d = ImageDraw.Draw(img)
    S = CELL * SS
    for k in range(260):
        x, y = S / 2 + r.normal(0, S * 0.15), S / 2 + r.normal(0, S * 0.12)
        rad = r.uniform(16, 44)
        g = (int(r.uniform(66, 104)), int(r.uniform(96, 132)), int(r.uniform(40, 60)), 255)
        d.ellipse([x - rad, y - rad, x + rad, y + rad], fill=g)
    for k in range(80):  # lighter tips
        x, y = S / 2 + r.normal(0, S * 0.13), S / 2 + r.normal(0, S * 0.1)
        rad = r.uniform(8, 18)
        d.ellipse([x - rad, y - rad, x + rad, y + rad], fill=(132, 160, 70, 255))
    img = img.filter(ImageFilter.GaussianBlur(2))
    put(img, i)


def rubble(i, seed):
    r = np.random.default_rng(seed)
    img = cell_canvas()
    d = ImageDraw.Draw(img)
    S = CELL * SS
    for k in range(18):
        x, y = S / 2 + r.normal(0, S * 0.18), S / 2 + r.normal(0, S * 0.18)
        rad = r.uniform(20, 60)
        n = r.integers(5, 8)
        pts = [(x + math.cos(2 * math.pi * j / n) * rad * r.uniform(0.7, 1.1),
                y + math.sin(2 * math.pi * j / n) * rad * r.uniform(0.7, 1.1)) for j in range(n)]
        c = (int(r.uniform(110, 150)),) * 2 + (int(r.uniform(95, 125)), 255)
        d.polygon(pts, fill=c, outline=shade(c, 0.6))
        d.polygon([(px * 0.7 + x * 0.3 - 4, py * 0.7 + y * 0.3 - 4) for px, py in pts], fill=shade(c, 1.15))
    put(img, i)


def straw(i, seed):
    r = np.random.default_rng(seed)
    img = cell_canvas()
    d = ImageDraw.Draw(img)
    S = CELL * SS
    for k in range(150):  # straight dry stalks, every which way
        cx, cy = S / 2 + r.normal(0, S * 0.14), S / 2 + r.normal(0, S * 0.14)
        a = r.uniform(0, math.pi)
        L = r.uniform(80, 260)
        c = (int(r.uniform(175, 225)), int(r.uniform(145, 185)), int(r.uniform(70, 105)), 255)
        d.line([(cx - math.cos(a) * L / 2, cy - math.sin(a) * L / 2), (cx + math.cos(a) * L / 2, cy + math.sin(a) * L / 2)],
               fill=c, width=int(r.uniform(4, 8)))
    put(img, i)


def tendril(i, seed):
    r = np.random.default_rng(seed)
    img = cell_canvas()
    d = ImageDraw.Draw(img)
    S = CELL * SS
    for k in range(5):
        x, y, w = S * 0.5 + r.uniform(-40, 40), 0, r.uniform(16, 26)
        pts = [(x, y)]
        while y < S * 0.95:
            y += 40
            x += r.uniform(-30, 30)
            pts.append((x, y))
        for j in range(len(pts) - 1):
            d.line([pts[j], pts[j + 1]], fill=(88, 64, 44, 255), width=max(3, int(w * (1 - j / len(pts)))))
    put(img, i)


ivy(0, 1)
ivy(1, 2)
fern(2, 3)
fern(3, 4)
grass(4, 5)
grass(5, 6)
flowers(6, 7, (238, 234, 226))
flowers(7, 8, (170, 120, 210))
for k in range(4):
    fallen_leaf(8 + k, 20 + k)
moss(12, 9)
moss(13, 10)
rubble(14, 11)
straw(15, 12)
atlas.save(os.path.join(OUT, "cards.png"))
print("TEXTURES written to", OUT)
