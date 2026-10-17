# python make_swatch.py SHEET.jpg NAME X0 Y0 X1 Y1 OUT.png [SIZE]
# A seamless swatch from one material sample on a concept sheet (a stand-in until a real seamless swatch is painted):
# the sample cropped (inset from its frame), scaled to SIZE, then made to tile: the picture is blended with itself
# shifted by half, through a soft cross that hides the shifted copy's middle seams.
import sys
import numpy as np
from PIL import Image
sheet, name, x0, y0, x1, y1, out = sys.argv[1], sys.argv[2], *map(int, sys.argv[3:7]), sys.argv[7]
size = int(sys.argv[8]) if len(sys.argv) > 8 else 512
a = np.asarray(Image.open(sheet).convert('RGB').crop((x0, y0, x1, y1)).resize((size, size), Image.LANCZOS)).astype(float)
b = np.roll(np.roll(a, size // 2, 0), size // 2, 1)  # (its edges now meet in the middle; its middle is at the edges)
t = np.abs(np.linspace(-1, 1, size))                 # 1 at the edges, 0 in the middle
w = np.maximum(t[None, :], t[:, None]) ** 2           # take the shifted copy near the edges, the original inside
w = w[..., None]
Image.fromarray((a * (1 - w) + b * w).clip(0, 255).astype(np.uint8)).save(out)
d = lambda p, q: np.abs(p - q).mean()
img = np.asarray(Image.open(out)).astype(float)
print("SWATCH %s: %s, edges left/right %.1f, top/bottom %.1f (neighbour rows %.1f)" % (name, out, d(img[:, 0], img[:, -1]), d(img[0], img[-1]), d(img[100], img[101])))
