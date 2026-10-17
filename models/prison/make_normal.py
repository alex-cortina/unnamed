# python make_normal.py IN.png OUT_normal.png [--strength S] : a normal map (the fake bumps) from a painted texture.
# Its brightness is taken as height (lighter stone stands out, the dark joints sink), smoothed a little, then turned
# into normals (OpenGL style, green up), wrapping round the edges so a seamless texture stays seamless.
import sys
import numpy as np
from PIL import Image, ImageFilter
src, out = sys.argv[1], sys.argv[2]
strength = float(sys.argv[sys.argv.index('--strength') + 1]) if '--strength' in sys.argv else 4.0
im = Image.open(src).convert('L').filter(ImageFilter.GaussianBlur(1.5))
h = np.asarray(im).astype(float) / 255.0
dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
n = np.dstack([-dx, dy, np.ones_like(h)])
n /= np.linalg.norm(n, axis=2, keepdims=True)
Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(out)
print("NORMAL saved %s (%dx%d, strength %.1f)" % (out, im.width, im.height, strength))
