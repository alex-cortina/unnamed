# The Shackled's textures, painted in the wanderer's style (2026-10-08, the user: "make the Shackled look like he belongs
# with the wanderer"). Measured: both are lit by the same shader (lit_actor_gltf); the difference is the textures. The
# wanderer's (wanderer_i_texture_0.png) is flat colour with soft painted blends: warm peach skin, olive cloth, no pores
# or painted-in shadows. Meshy's Shackled is photo-like: pores, painted-in shadows in every fold, grey-green cloth,
# pale pink skin. So, on each texture (numpy only: it runs in Blender's Python too):
#  1. the fine detail smoothed away, edges kept (a guided filter, twice), inside each UV island only (the black
#     between islands is left out of every average, so islands do not bleed into each other);
#  2. the painted-in shading pressed toward each colour's mean lightness (FLATTEN of it kept);
#  3. each colour moved to the wanderer's: skin to his skin, the rest to his cloth (their means in Lab, each pixel
#     weighted by how skin-like it is; its own spread kept: the wanderer's "skin" took in his leather, and copying
#     its spread made blotches); the chains to dark worn iron, their baked highlights pressed flatter;
#  4. the bumps (normal map) softened the same way as 1, and weakened (NORMAL_KEEP of them kept).
import numpy as np

GUIDE_R = 5          # px (on a 4096 texture): the guided filter's reach
GUIDE_EPS = 0.002    # its edge keeping (smaller keeps more edges; 0.004, twice, melted his eyes and brows)
GUIDE_PASSES = 1
FLATTEN = 0.6        # of the shading kept (its lightness's spread about each colour's mean: the same rule on every UV
                     # island; pressed toward a local mean instead, each small island went its own way, in blocks)
NORMAL_KEEP = 0.45   # of the bumps kept
SKIN_HUE = (0.0, 42.0)   # degrees: skin's hues
SKIN_TARGET = (64.0, 25.0, 28.0)   # Lab: the wanderer's skin (measured on his texture: hue 5..35, saturation over
                     # 0.3, value over 0.6: Lab 66, 27, 30, rgb 220, 140, 108; his "skin" by the loose test took in his
                     # leather, Lab 48, 8, 18)
REST_TARGET = (35.0, -1.0, 11.0)   # Lab: his cloth and leather, toward the wanderer's olive cape (measured: Lab 38,
                     # -2, 12; his dark robe 27, 2, 6; the Shackled's cloth was 23, 4, 8: near black in the game)
CHAIN_TARGET = (30.0, 3.0, 8.0)    # Lab: the chains, dark worn iron (they were bright orange rust with baked
                     # highlights; the wanderer's one metal, his buckle, is plain grey)
CHAIN_FLATTEN = 0.35 # of the chains' baked shading kept (their highlights read as shiny metal)
CHAIN_SPREAD = 0.6


def _box(img, r):
    """Box mean over (2r+1)^2, the image's own size (edges clamped)."""
    out = img.astype(np.float64)
    for axis in (0, 1):
        pad = [(0, 0)] * out.ndim
        pad[axis] = (r + 1, r)
        c = np.cumsum(np.pad(out, pad, mode='edge'), axis=axis)
        n = out.shape[axis]
        out = (np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=axis) - np.take(c, np.arange(n), axis=axis)) / (2 * r + 1)
    return out.astype(np.float32)


def _mbox(img, m, r):
    """Box mean of the masked pixels only."""
    w = _box(m, r)
    return _box(img * m[..., None] if img.ndim == 3 else img * m, r) / np.maximum(w[..., None] if img.ndim == 3 else w, 1e-6)


def guided(img, m, r=GUIDE_R, eps=GUIDE_EPS):
    """Edge-keeping smoothing (He et al.'s guided filter, guided by its own luminance), island by island (mask m)."""
    g = img @ np.array([0.299, 0.587, 0.114], np.float32)
    mg = _mbox(g, m, r)
    vg = _mbox(g * g, m, r) - mg * mg
    out = np.empty_like(img)
    for c in range(3):
        p = img[..., c]
        mp = _mbox(p, m, r)
        cov = _mbox(g * p, m, r) - mg * mp
        a = cov / (vg + eps)
        b = mp - a * mg
        out[..., c] = _mbox(a, m, r) * g + _mbox(b, m, r)
    return np.clip(out, 0, 1)


def _lab(rgb):
    lin = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    M = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]], np.float32)
    xyz = lin @ M.T / np.array([0.9505, 1.0, 1.089], np.float32)
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def _rgb(lab):
    fy = (lab[..., 0] + 16) / 116
    fx, fz = fy + lab[..., 1] / 500, fy - lab[..., 2] / 200
    f = np.stack([fx, fy, fz], -1)
    xyz = np.where(f ** 3 > 0.008856, f ** 3, (f - 16 / 116) / 7.787) * np.array([0.9505, 1.0, 1.089], np.float32)
    M = np.array([[3.2406, -1.5372, -0.4986], [-0.9689, 1.8758, 0.0415], [0.0557, -0.2040, 1.0570]], np.float32)
    lin = np.clip(xyz @ M.T, 0, 1)
    return np.where(lin <= 0.0031308, 12.92 * lin, 1.055 * lin ** (1 / 2.4) - 0.055).astype(np.float32)


def skin_weight(rgb):
    """How skin-like each pixel is (0..1): warm hue, some saturation, not dark."""
    mx, mn = rgb.max(-1), rgb.min(-1)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    d = np.maximum(mx - mn, 1e-6)
    hue = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    # (a smooth function of the colour alone, with wide ramps: the same colour always gets the same weight, so
    # neighbouring UV islands match; a hard test flipped single pixels to cloth (blotches), and a weight blurred
    # island by island differed from island to island (blocks))
    w = np.clip((SKIN_HUE[1] + 10 - hue) / 20.0, 0, 1) * np.clip((hue + 20) / 20.0, 0, 1) * (hue < 300)
    w *= np.clip((sat - 0.08) / 0.2, 0, 1) * np.clip((mx - 0.2) / 0.25, 0, 1)
    return w.astype(np.float32)


def mask_of(rgb):
    return (rgb.max(-1) > 0.02).astype(np.float32)


def stats(rgb, w):
    lab = _lab(rgb)
    s = w.sum()
    mu = (lab * w[..., None]).sum((0, 1)) / s
    sd = np.sqrt((((lab - mu) ** 2) * w[..., None]).sum((0, 1)) / s)
    return mu, sd


def targets():
    """The colours to move to (Lab means; the spreads are each texture's own, within SPREAD)."""
    return {"skin": np.array(SKIN_TARGET, np.float32), "rest": np.array(REST_TARGET, np.float32)}


def paint(rgb, own=None, smooth=True, chain=False):
    """rgb: H x W x 3 in 0..1 (sRGB). own: the stats to map from (the main texture's, so the patch moves the same way
    as the body); None: this texture's own. chain: the chains' texture (all iron: CHAIN_TARGET)."""
    m = mask_of(rgb)
    out = rgb.copy()
    for _ in range(GUIDE_PASSES if smooth else 0):
        out = guided(out, m)
    if chain:
        mu, sd = stats(out, m)
        lab = (_lab(out) - mu) * np.array([CHAIN_FLATTEN, CHAIN_SPREAD, CHAIN_SPREAD], np.float32)             + np.array(CHAIN_TARGET, np.float32)
        return np.where(m[..., None] > 0, _rgb(lab), rgb), None
    sw = skin_weight(out) * m
    if own is None:
        own = {"skin": stats(out, sw), "rest": stats(out, (1 - sw) * m)}
    lab = _lab(out)
    res = np.zeros_like(lab)
    for key, w in (("skin", sw), ("rest", 1 - sw)):
        mu0 = own[key][0]
        d = lab - mu0
        d[..., 0] *= FLATTEN   # (the painted-in shading, pressed toward the colour's mean lightness)
        res += (d + targets()[key]) * w[..., None]
    out = _rgb(res)
    return np.where(m[..., None] > 0, out, rgb), own


def soften_normal(nrm, m):
    """nrm: H x W x 3 in 0..1 (tangent space). Smoothed island by island and weakened toward flat."""
    v = nrm * 2 - 1
    v = _mbox(v, m, GUIDE_R)
    v[..., :2] *= NORMAL_KEEP
    v /= np.linalg.norm(v, axis=-1, keepdims=True) + 1e-6
    return np.where(m[..., None] > 0, v * 0.5 + 0.5, nrm).astype(np.float32)


def _px(image):
    W, H = image.size
    a = np.empty(W * H * 4, np.float32)
    image.pixels.foreach_get(a)
    return a.reshape(H, W, 4)


def _put(image, rgb, alpha):
    image.pixels.foreach_set(np.concatenate([rgb, alpha[..., None]], -1).ravel())
    image.update()
    image.pack()


def paint_images(color, patch, chain, normal=None, patch_normal=None):
    """In Blender (build.py, after chains.build: it finds the chains by their colour, so it reads the unpainted map):
    the images painted in place. Their pixels are the files' own values (no colour conversion)."""
    c = _px(color)
    out, own = paint(c[..., :3])
    m = mask_of(c[..., :3])
    _put(color, out, c[..., 3])
    if normal is not None:
        n = _px(normal)
        _put(normal, soften_normal(n[..., :3], m), n[..., 3])
    p = _px(patch)
    _put(patch, paint(p[..., :3], own)[0], p[..., 3])
    if patch_normal is not None:
        pn = _px(patch_normal)
        _put(patch_normal, soften_normal(pn[..., :3], mask_of(p[..., :3])), pn[..., 3])
    ch = _px(chain)
    _put(chain, paint(ch[..., :3], chain=True)[0], ch[..., 3])
    print("PAINTED in the wanderer's style: %s, %s, %s (skin to Lab %s, the rest to %s, the chains to %s)"
          % (color.name, patch.name, chain.name, SKIN_TARGET, REST_TARGET, CHAIN_TARGET))
