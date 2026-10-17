"""Placeholder pixel-art ability icons (the user's call: Claude draws them in code, for the UI; real art later).

Each icon is 48 x 48: the hooded wanderer (brown hood with a black void for a face, olive cloak, bandaged legs) in a
pose for its slot (spell: casting, one hand out; weapon: swinging the sword up; dash: leaning into a dash), with
the ability's own effect, on a dark tile washed in its element's colour.

Writes game/assets/ui/icons/<element>_<slot>.png (and sword_special.png), plus art/icons/preview.png (every icon,
4x, labelled) to check them by eye.

    python art/icons/draw_icons.py
"""

import math
import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "game", "assets", "ui", "icons")
PREVIEW = os.path.join(ROOT, "art", "icons", "preview.png")
S = 48

ELEMENT_COLOURS = {  # (ElementCatalog.COLORS)
    "earth": (0xB5, 0xA2, 0x60), "fire": (0xFF, 0x68, 0x28), "water": (0x25, 0x8B, 0xFF),
    "cold": (0x9A, 0xEF, 0xFF), "lightning": (0xC1, 0x6B, 0xFF), "life": (0x7E, 0xE3, 0x52),
    "holy": (0xFF, 0xE5, 0xA1), "none": (0xA0, 0xA0, 0xA0),
}

# (his colours, from the Meshy "Hooded Wanderer" model: a pointed grey-brown hood with a gold-olive rim, an olive
# shoulder cape and long ragged cape behind, a laced brown vest, a belt with a silver buckle, a ragged grey tunic,
# grey-wrapped forearms and shins, bare hands and feet)
HOOD = (0x52, 0x49, 0x44)
HOOD_DARK = (0x33, 0x2D, 0x2A)
RIM = (0xA8, 0x9C, 0x5E)
CLOAK = (0x7E, 0x80, 0x52)
CLOAK_DARK = (0x56, 0x58, 0x36)
CLOAK_EDGE = (0xA8, 0xA4, 0x66)
VEST = (0x5E, 0x3E, 0x2A)
LACE = (0x8E, 0x6A, 0x4A)
BELT = (0x7A, 0x4C, 0x2C)
BUCKLE = (0xC8, 0xC8, 0xC0)
TUNIC = (0x70, 0x68, 0x62)
TUNIC_DARK = (0x50, 0x4A, 0x46)
ROBE = TUNIC_DARK  # (the arms' sleeves)
SKIN = (0xE0, 0xA0, 0x78)
WRAP = (0x80, 0x7A, 0x74)
WRAP_DARK = (0x56, 0x52, 0x4E)
VOID = (0x08, 0x06, 0x05)
OUTLINE = (0x12, 0x0C, 0x08, 255)
STEEL = (0xC8, 0xCC, 0xD2)
STEEL_DARK = (0x6E, 0x74, 0x7C)


def rgba(c, a=255):
    return (c[0], c[1], c[2], a)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def lighten(c, t):
    return mix(c, (255, 255, 255), t)


def darken(c, t):
    return mix(c, (0, 0, 0), t)


def layer():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


def px(img, x, y, c, a=255):
    if 0 <= x < S and 0 <= y < S:
        img.putpixel((int(x), int(y)), rgba(c, a) if len(c) == 3 else c)


def line(img, x0, y0, x1, y1, c, w=1, a=255):
    d = ImageDraw.Draw(img)
    d.line([(x0, y0), (x1, y1)], fill=rgba(c, a), width=w)


def outline(img, colour=OUTLINE):
    """A 1-pixel dark outline round everything opaque in `img` (pixel-art style)."""
    out = img.copy()
    src = img.load()
    dst = out.load()
    for y in range(S):
        for x in range(S):
            if src[x, y][3] > 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < S and 0 <= ny < S and src[nx, ny][3] > 128:
                    dst[x, y] = colour
                    break
    return out


# -- the wanderer ------------------------------------------------------------------------------------------------

def figure(pose):
    """The hooded wanderer, facing right, in `pose`: 'cast', 'swing', 'dash' or 'stand'. Returns (layer, hand)."""
    img = layer()
    d = ImageDraw.Draw(img)
    # the long ragged cape behind him, down to his calves, its hem in points
    d.polygon([(14, 17), (19, 17), (17, 38), (11, 39), (10, 30)], fill=rgba(CLOAK_DARK))
    for x, y in ((10, 41), (12, 42), (14, 40), (16, 41)):
        d.polygon([(x - 1, 37), (x + 2, 37), (x, y)], fill=rgba(CLOAK_DARK))
    # legs: grey-wrapped shins, bare feet
    for lx in (18, 23):
        d.rectangle([lx, 35, lx + 2, 42], fill=rgba(WRAP))
        for y in range(36, 43, 2):
            px(img, lx, y, WRAP_DARK)
            px(img, lx + 1, y + 1, WRAP_DARK)
            px(img, lx + 2, y, WRAP_DARK)
        d.rectangle([lx, 43, lx + 3, 44], fill=rgba(SKIN))
    # the ragged grey tunic below the belt, in layered points
    d.polygon([(17, 28), (27, 28), (28, 34), (16, 34)], fill=rgba(TUNIC))
    for x, y in ((16, 37), (19, 36), (22, 38), (25, 36), (28, 37)):
        d.polygon([(x - 2, 33), (x + 1, 33), (x, y)], fill=rgba(TUNIC_DARK if x % 2 else TUNIC))
    # the laced brown vest, the belt and its silver buckle
    d.rectangle([18, 18, 26, 27], fill=rgba(VEST))
    for y in range(19, 27, 2):
        px(img, 22, y, LACE)
        px(img, 23, y + 1, LACE)
    d.rectangle([17, 27, 27, 28], fill=rgba(BELT))
    d.rectangle([22, 27, 23, 28], fill=rgba(BUCKLE))
    # the olive shoulder cape, ragged, over both shoulders
    d.polygon([(15, 15), (25, 15), (28, 19), (14, 21)], fill=rgba(CLOAK))
    for x, y in ((15, 24), (18, 22), (21, 23), (24, 21), (27, 23)):
        d.polygon([(x - 2, 19), (x + 1, 19), (x, y)], fill=rgba(CLOAK))
    for x in (16, 20, 24):
        px(img, x, 16, CLOAK_EDGE)
    # the pointed hood, its peak back and up, a gold-olive rim round the black void of the face (toward the right)
    d.polygon([(13, 16), (14, 9), (17, 4), (20, 6), (25, 9), (27, 15), (25, 18), (16, 18)], fill=rgba(HOOD))
    d.polygon([(13, 16), (14, 9), (17, 4), (17, 17)], fill=rgba(HOOD_DARK))
    d.ellipse([20, 9, 26, 17], fill=rgba(RIM))
    d.ellipse([21, 10, 26, 16], fill=rgba(VOID))
    hand = (24, 25)
    # the arm (grey-wrapped, a bare hand) for the pose
    if pose == "cast":
        line(img, 25, 21, 32, 22, WRAP, 3)
        for x in (27, 30):
            line(img, x, 21, x + 1, 23, WRAP_DARK)
        d.rectangle([32, 21, 34, 23], fill=rgba(SKIN))
        hand = (36, 22)
    elif pose == "swing":
        line(img, 25, 20, 29, 14, WRAP, 3)
        for y in (18, 16):
            line(img, 26, y, 28, y, WRAP_DARK)
        d.rectangle([28, 12, 30, 14], fill=rgba(SKIN))
        hand = (29, 13)
    else:
        line(img, 25, 21, 27, 28, WRAP, 3)
        for y in (23, 26):
            line(img, 25, y, 27, y, WRAP_DARK)
        d.rectangle([26, 28, 28, 30], fill=rgba(SKIN))
    return img, hand


def lean(img):
    """The dash: the figure leans forward (sheared toward its top), shifted back to stay on its tile."""
    return img.transform((S, S), Image.AFFINE, (1, 0.35, -9, 0, 1, 0), resample=Image.NEAREST)


def sword(img, hand, blade=STEEL, edge=STEEL_DARK, tip=(42, 2)):
    """The sword up from `hand` to `tip`: a crossguard, a 2-pixel blade with a dark edge."""
    hx, hy = hand
    line(img, hx - 2, hy + 2, hx + 2, hy - 2, (0x5A, 0x4A, 0x2E), 1)  # crossguard
    line(img, hx + 1, hy - 1, tip[0], tip[1], edge, 3)
    line(img, hx + 1, hy - 1, tip[0], tip[1], blade, 1)
    return (hx + 1, hy - 1), tip


def recolour(img, light, dark, alpha=255):
    """Every pixel of the figure mapped by its brightness between `dark` and `light` (a form's body)."""
    out = img.copy()
    p = out.load()
    for y in range(S):
        for x in range(S):
            r, g, b, a = p[x, y]
            if a == 0:
                continue
            t = min(1.0, (0.3 * r + 0.59 * g + 0.11 * b) / 160.0)
            c = mix(dark, light, t)
            p[x, y] = (c[0], c[1], c[2], min(a, alpha))
    return out


# -- the tile ------------------------------------------------------------------------------------------------------

def tile(element):
    """A dark rounded tile, washed in the element's colour from the middle, with a thin border in it."""
    c = ELEMENT_COLOURS[element]
    img = layer()
    base = (0x16, 0x19, 0x1E)
    p = img.load()
    for y in range(1, S - 1):
        for x in range(1, S - 1):
            if (x in (1, S - 2) and y in (1, S - 2)):
                continue  # (rounded corners)
            dist = math.hypot(x - S / 2, y - S / 2) / (S * 0.6)
            t = max(0.0, 0.42 - dist * 0.45)
            t = round(t * 8) / 8  # (banded: pixel-art steps, not a smooth gradient)
            col = mix(base, c, t)
            p[x, y] = rgba(col)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, S - 1, S - 1], radius=3, outline=rgba(darken(c, 0.35)), width=1)
    return img


def glow_dot(img, x, y, c, r=1):
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r * r:
                px(img, x + dx, y + dy, c)


# -- the abilities -------------------------------------------------------------------------------------------------

def spell(element):
    fig, hand = figure("cast")
    fx = layer()
    d = ImageDraw.Draw(fx)
    hx, hy = hand
    c = ELEMENT_COLOURS[element]
    if element == "earth":  # Boulder Throw: a rock held over the hand
        rock = [(32, 6), (41, 4), (46, 11), (43, 19), (34, 19), (30, 13)]
        d.polygon(rock, fill=rgba((0x7A, 0x5E, 0x3E)))
        d.polygon([(33, 7), (40, 5), (41, 10), (34, 12)], fill=rgba((0xA8, 0x86, 0x5A)))
        d.line([(36, 13), (40, 16), (42, 12)], fill=rgba((0x4A, 0x38, 0x24)))
        for x, y in ((31, 22), (44, 21), (38, 22)):
            px(fx, x, y, (0x8A, 0x6E, 0x4A))
    elif element == "fire":  # Fireball
        for r, col in ((7, (0xC0, 0x30, 0x10)), (5, (0xFF, 0x80, 0x20)), (3, (0xFF, 0xD0, 0x60)), (1, (0xFF, 0xF4, 0xD0))):
            d.ellipse([39 - r, 20 - r, 39 + r, 20 + r], fill=rgba(col))
        for i in range(5):
            px(fx, 31 - i, 18 + (i % 2), (0xFF, 0x90, 0x30))
            px(fx, 31 - i, 23 - (i % 2), (0xC0, 0x40, 0x10))
    elif element == "water":  # Tidal Wave: a wave rolling out, its crest curling over
        for i in range(15):
            x = 32 + i
            top = 40 - int(14 * math.sin(i / 14 * math.pi * 0.85))
            d.line([(x, top), (x, 43)], fill=rgba((0x25, 0x6B, 0xD8)))
            d.line([(x, top + 3), (x, 43)], fill=rgba((0x1A, 0x50, 0xA8)))
            px(fx, x, top, (0xD0, 0xF0, 0xFF))
            px(fx, x, top + 1, (0x7A, 0xC0, 0xFF))
        # the crest, curling forward over itself, and its spray
        d.arc([37, 22, 46, 32], 190, 360, fill=rgba((0xD0, 0xF0, 0xFF)), width=2)
        d.pieslice([40, 25, 46, 31], 200, 360, fill=rgba((0x7A, 0xC0, 0xFF)))
        for x, y in ((36, 20), (44, 18), (40, 17), (47, 22)):
            px(fx, x, y, (0x9A, 0xD8, 0xFF))
    elif element == "cold":  # Frost Lance: an ice spear flying out of the hand
        d.polygon([(34, 21), (46, 19), (34, 23)], fill=rgba((0xC8, 0xF4, 0xFF)))
        d.line([(34, 22), (45, 20)], fill=rgba((0xFF, 0xFF, 0xFF)))
        for x, y in ((31, 18), (33, 26), (29, 22)):
            px(fx, x, y, (0x9A, 0xEF, 0xFF))
    elif element == "lightning":  # Chain Lightning: a bolt jumping between two marks
        pts = [(36, 22), (39, 17), (41, 21), (44, 12), (45, 15), (47, 8)]
        d.line(pts, fill=rgba((0xE8, 0xC8, 0xFF)), width=2)
        d.line(pts, fill=rgba((0xFF, 0xFF, 0xFF)), width=1)
        for x, y in ((41, 21), (44, 12)):
            glow_dot(fx, x, y, (0xC1, 0x6B, 0xFF), 1)
    elif element == "life":  # Life Pulse: a ring round him, a cross of healing
        d.ellipse([6, 4, 34, 46], outline=rgba((0x7E, 0xE3, 0x52)))
        d.ellipse([4, 2, 36, 47], outline=rgba((0x4A, 0x9A, 0x30)))
        d.rectangle([38, 14, 40, 22], fill=rgba((0x9A, 0xF0, 0x70)))
        d.rectangle([35, 17, 43, 19], fill=rgba((0x9A, 0xF0, 0x70)))
    elif element == "holy":  # Smite: a pillar of light down onto the mark
        d.rectangle([37, 0, 43, 40], fill=rgba((0xFF, 0xE5, 0xA1), 150))
        d.rectangle([39, 0, 41, 40], fill=rgba((0xFF, 0xF8, 0xE0)))
        d.ellipse([33, 38, 47, 44], outline=rgba((0xFF, 0xD0, 0x70)))
    return [fig, fx]


def special_spell(element):
    """The special spells (key E). Water: Maelstrom, a whirlpool opening where he aims, its arms spiralling in to a
    dark eye, foam on its rim."""
    fig, hand = figure("cast")
    fx = layer()
    d = ImageDraw.Draw(fx)
    if element == "water":
        cx, cy = 37, 33  # (on the ground ahead of him: a flat disc, seen from above at an angle)
        for r, col in ((10, (0x14, 0x3C, 0x80)), (8, (0x1A, 0x50, 0xA8)), (6, (0x25, 0x6B, 0xD8)), (4, (0x1A, 0x50, 0xA8)), (2, (0x0C, 0x24, 0x50))):
            d.ellipse([cx - r, cy - r * 0.55, cx + r, cy + r * 0.55], fill=rgba(col))
        # three spiral arms, winding in to the eye
        for arm in range(3):
            prev = None
            for i in range(22):
                t = i / 21.0
                a = arm * 2.0 * math.pi / 3.0 + t * 2.4 * math.pi
                r = 10.5 * (1.0 - t) + 1.0
                pt = (int(round(cx + math.cos(a) * r)), int(round(cy + math.sin(a) * r * 0.55)))
                col = mix((0xD0, 0xF0, 0xFF), (0x5A, 0xA8, 0xFF), t)
                if prev is not None:
                    d.line([prev, pt], fill=rgba(col))
                prev = pt
        # foam flecks on the rim, and spray
        for x, y in ((27, 31), (47, 34), (30, 37), (44, 29), (38, 26), (35, 39), (26, 34), (46, 37)):
            px(fx, x, y, (0xE8, 0xF8, 0xFF))
        for x, y in ((33, 22), (41, 21), (37, 19)):
            px(fx, x, y, (0x9A, 0xD8, 0xFF))
        # a thin stream of water from his hand down to the eye
        hx, hy = hand
        d.line([(hx + 1, hy + 1), (cx - 1, cy - 3)], fill=rgba((0x7A, 0xC0, 0xFF)))
    return [fig, fx]


def blade(element):
    fig, hand = figure("swing")
    fx = layer()
    c = ELEMENT_COLOURS[element]
    if element == "earth":  # Sharpened Blade: bright steel and a glint
        base, edge = sword(fig, hand, (0xE8, 0xEC, 0xF2), STEEL_DARK)
        for x, y in ((37, 6), (36, 6), (38, 6), (37, 5), (37, 7), (35, 6), (39, 6), (37, 4), (37, 8)):
            px(fx, x, y, (0xFF, 0xFF, 0xFF))
        return [fig, fx]
    colours = {
        "fire": ((0xFF, 0xA0, 0x40), (0xA0, 0x20, 0x08)), "water": ((0x8C, 0xC8, 0xFF), (0x1A, 0x50, 0xA8)),
        "cold": ((0xE8, 0xFA, 0xFF), (0x6A, 0xB8, 0xD8)), "lightning": ((0xE8, 0xC8, 0xFF), (0x6A, 0x30, 0xA8)),
        "life": ((0xB8, 0xF8, 0x90), (0x3A, 0x8A, 0x28)), "holy": ((0xFF, 0xF0, 0xB8), (0xC0, 0x90, 0x30)),
    }
    light, dark = colours[element]
    (bx, by), (tx, ty) = sword(fig, hand, light, dark)
    rnd = random.Random(element)
    for i in range(14):  # (its enchantment, along the blade)
        t = rnd.random()
        x = bx + (tx - bx) * t + rnd.randint(-2, 2)
        y = by + (ty - by) * t + rnd.randint(-2, 2)
        if element == "fire":
            px(fx, x, y - 1, (0xFF, 0xC0, 0x40) if i % 2 else (0xFF, 0x60, 0x10))
        elif element == "water":
            px(fx, x, y + 2, (0x7A, 0xC0, 0xFF))
        elif element == "cold":
            px(fx, x, y, (0xFF, 0xFF, 0xFF) if i % 3 == 0 else (0xB8, 0xEC, 0xFF))
        elif element == "lightning":
            if i % 3 == 0:
                line(fx, x, y, x + rnd.randint(-3, 3), y + rnd.randint(-3, 3), (0xF0, 0xE0, 0xFF))
        elif element == "life":
            px(fx, x, y, (0x9A, 0xF0, 0x70))
        elif element == "holy":
            px(fx, x, y, (0xFF, 0xF4, 0xC8))
    if element == "holy":  # (a halo of gold light round the blade)
        for t in range(0, 11):
            x = bx + (tx - bx) * t / 10
            y = by + (ty - by) * t / 10
            for ox, oy in ((-2, -2), (2, 2)):
                px(fx, x + ox, y + oy, (0xFF, 0xD8, 0x70) if t % 2 else (0xFF, 0xF0, 0xC0))
    if element == "life":
        for x, y in ((40, 18), (42, 22), (38, 24)):
            px(fx, x, y, (0x7E, 0xE3, 0x52))
    return [fig, fx]


def speed_lines(img, c, rnd):
    for i in range(6):
        y = 12 + i * 5 + rnd.randint(-1, 1)
        x0 = rnd.randint(1, 6)
        line(img, x0, y, x0 + rnd.randint(4, 9), y, c)


def dash(element):
    fig, _hand = figure("dash")
    fig = lean(fig)
    rnd = random.Random("dash" + element)
    back = layer()
    fx = layer()
    d = ImageDraw.Draw(fx)
    c = ELEMENT_COLOURS[element]
    speed_lines(back, lighten(c, 0.2), rnd)
    if element == "earth":  # Diamond Form: stone, set with diamonds
        fig = recolour(fig, (0xB0, 0xB4, 0xB8), (0x40, 0x44, 0x4A))
        for _ in range(9):
            x, y = rnd.randint(14, 32), rnd.randint(8, 38)
            if fig.getpixel((x, y))[3] > 0:
                px(fig, x, y, (0xF0, 0xFA, 0xFF))
                px(fig, x + 1, y, (0xA8, 0xD8, 0xFF))
    elif element == "water":  # Water Form: a body of water, splashing
        fig = recolour(fig, (0x6A, 0xB8, 0xFF), (0x0A, 0x30, 0x80))
        for _ in range(10):
            px(fx, rnd.randint(4, 16), rnd.randint(10, 40), (0x7A, 0xC0, 0xFF))
    elif element == "life":  # Spirit Form: a see-through green ghost, with its afterimages
        ghost = recolour(fig, (0xB8, 0xF8, 0x90), (0x2A, 0x70, 0x30), 150)
        for shift, a in ((-12, 60), (-6, 100)):
            trail = recolour(fig, (0x7E, 0xE3, 0x52), (0x2A, 0x70, 0x30), a)
            back.alpha_composite(trail.transform((S, S), Image.AFFINE, (1, 0, -shift, 0, 1, 0), resample=Image.NEAREST))
        fig = ghost
    elif element == "holy":  # Seraph Form: gilded, in its barrier
        fig = recolour(fig, (0xFF, 0xE8, 0x90), (0x8A, 0x60, 0x18))
        d.ellipse([7, 2, 41, 46], outline=rgba((0xFF, 0xE5, 0xA1), 220))
        d.arc([9, 4, 39, 44], 200, 300, fill=rgba((0xFF, 0xF8, 0xE0)))
    elif element == "cold":  # Winter Form: frosted, in a whirl of snow
        frost = recolour(fig, (0xE8, 0xF8, 0xFF), (0x3A, 0x5A, 0x78))
        fig = Image.blend(fig, frost, 0.6)
        for _ in range(26):
            a = rnd.random() * math.tau
            r = rnd.uniform(12, 22)
            px(fx, 24 + math.cos(a) * r, 25 + math.sin(a) * r * 0.9, (0xFF, 0xFF, 0xFF) if rnd.random() < 0.6 else (0x9A, 0xEF, 0xFF))
    elif element == "fire":  # Phoenix Form: two great wings of fire spread from the shoulders, behind him
        ox, oy = 23, 17
        for side in (-1, 1):
            for f in range(7):  # (feathers, fanned from straight up to out and a little down)
                ang = math.radians(-85 + f * 16)
                length = 20 - abs(f - 2) * 1.5
                dx, dy = math.cos(ang) * side, math.sin(ang)
                tx, ty = ox + dx * length, oy + dy * length * 0.8
                nx, ny = -dy * 2.2, dx * 2.2  # (each feather's half-width)
                col = mix((0xFF, 0xE8, 0x90), (0xC8, 0x28, 0x08), f / 6)
                d.polygon([(ox + nx, oy + ny), (tx, ty), (ox - nx, oy - ny)], fill=rgba(col))
        back.alpha_composite(fx)
        fx = layer()
        for _ in range(6):
            px(fx, rnd.randint(16, 30), rnd.randint(6, 30), (0xFF, 0xB0, 0x40))
    elif element == "lightning":  # Lightning Dash: crackling with sparks
        for _ in range(5):
            x, y = rnd.randint(14, 32), rnd.randint(6, 36)
            pts = [(x, y)]
            for _k in range(3):
                x += rnd.randint(-4, 4)
                y += rnd.randint(-4, 4)
                pts.append((x, y))
            d.line(pts, fill=rgba((0xF0, 0xE0, 0xFF)), width=1)
        line(back, 2, 30, 14, 30, (0xFF, 0xFF, 0xFF), 2)
    return [back, fig, fx]


def sword_special():
    fig, hand = figure("swing")
    fig = lean(fig)
    fx = layer()
    d = ImageDraw.Draw(fx)
    d.arc([10, 3, 46, 43], 260, 40, fill=rgba((0xFF, 0xF0, 0xD0)), width=2)
    d.arc([13, 6, 43, 40], 270, 30, fill=rgba((0xC8, 0xCC, 0xD2)), width=1)
    sword(fig, (hand[0] + 4, hand[1]), tip=(44, 4))
    return [fig, fx]


def lightning_special():
    """Lightning Rod (key Q): his sword stuck point-down in the ground before him, a bolt from the sky striking its
    hilt, sparks and a ring of light at its foot; his open hand out toward it (the recall: it comes back to him)."""
    fig, hand = figure("cast")
    fx = layer()
    d = ImageDraw.Draw(fx)
    c = ELEMENT_COLOURS["lightning"]
    gx, gy, tipy = 40, 24, 42  # (the grip's top, and where the point goes into the ground)
    # a ring of light on the ground round its foot, and cracks
    d.ellipse([33, tipy - 2, 47, tipy + 3], outline=rgba(lighten(c, 0.2)), width=1)
    for x0, y0, x1, y1 in ((40, 43, 36, 45), (40, 43, 45, 46), (41, 43, 44, 41)):
        line(fx, x0, y0, x1, y1, darken(c, 0.4))
    # the sword: blade straight down into the ground, crossguard, grip, pommel
    line(fx, gx, gy + 3, gx, tipy, STEEL_DARK, 3)
    line(fx, gx, gy + 3, gx, tipy, STEEL, 1)
    line(fx, gx - 3, gy + 3, gx + 3, gy + 3, (0x5A, 0x4A, 0x2E), 1)
    line(fx, gx, gy, gx, gy + 2, (0x4A, 0x36, 0x24), 2)
    px(fx, gx, gy - 1, (0x8A, 0x7A, 0x5A))
    # the bolt from the sky, zigzag, onto the pommel: a violet glow round a white core
    bolt = [(44, 0), (41, 5), (45, 9), (40, 14), (43, 18), (40, gy - 1)]
    for i in range(len(bolt) - 1):
        line(fx, *bolt[i], *bolt[i + 1], c, 3)
    for i in range(len(bolt) - 1):
        line(fx, *bolt[i], *bolt[i + 1], (0xF4, 0xEC, 0xFF), 1)
    # sparks off the blade
    for x, y in ((36, 28), (44, 30), (35, 35), (45, 37), (37, 21), (44, 23)):
        px(fx, x, y, lighten(c, 0.5))
    # a faint violet glow from his open hand toward it (the call back)
    hx, hy = hand
    for k, (x, y) in enumerate(((hx + 1, hy), (hx + 2, hy + 1))):
        px(fx, x, y, lighten(c, 0.3), 200 - k * 60)
    return [fig, fx]


def compose(element, parts):
    img = tile(element)
    for i, part in enumerate(parts):  # (the figure, always second from last, before its effects, outlined)
        img.alpha_composite(outline(part) if i == len(parts) - 2 else part)
    return img


def build():
    os.makedirs(OUT, exist_ok=True)
    icons = {}
    for element in ("earth", "fire", "water", "cold", "lightning", "life", "holy"):
        icons[element + "_spell"] = compose(element, spell(element))
        icons[element + "_weapon"] = compose(element, blade(element))
        icons[element + "_dash"] = compose(element, dash(element))
    icons["water_special_spell"] = compose("water", special_spell("water"))
    icons["sword_special"] = compose("none", sword_special())
    icons["lightning_special"] = compose("lightning", lightning_special())
    for name, img in icons.items():
        img.save(os.path.join(OUT, name + ".png"))
    # the preview: every icon at 4x, in rows by element
    scale = 4
    names = list(icons)
    cols = 3
    rows = math.ceil(len(names) / cols)
    sheet = Image.new("RGBA", (cols * (S * scale + 12) + 12, rows * (S * scale + 26) + 12), (0x30, 0x30, 0x36, 255))
    d = ImageDraw.Draw(sheet)
    for i, name in enumerate(names):
        x = 12 + (i % cols) * (S * scale + 12)
        y = 12 + (i // cols) * (S * scale + 26)
        sheet.alpha_composite(icons[name].resize((S * scale, S * scale), Image.NEAREST), (x, y))
        d.text((x, y + S * scale + 4), name, fill=(230, 230, 230, 255))
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    sheet.save(PREVIEW)
    print("wrote %d icons to %s" % (len(icons), OUT))


if __name__ == "__main__":
    build()
