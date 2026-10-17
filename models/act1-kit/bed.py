# blender -b --python bed.py -- OUT.glb
# The Act 1 kit's bed (act1-kit-sheet_v1): a low wooden frame, 0.70 x 1.55 m (its length along y), four corner posts
# (taller at its head, at +y), side and end boards, slats, and a lumpy straw mattress.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1])))
import kit
from mathutils import Matrix

out = kit.args()[0]
W, L = 0.70, 1.55
POST = 0.07
for sx in (-1, 1):
    for sy, top in ((-1, 0.42), (1, 0.55)):  # (foot, head)
        kit.box((sx * (W / 2 - POST / 2), sy * (L / 2 - POST / 2), top / 2), (POST, POST, top), "worn_wood")
for sx in (-1, 1):  # the side boards
    kit.box((sx * (W / 2 - 0.02), 0, 0.26), (0.04, L - 2 * POST, 0.13), "worn_wood")
for sy in (-1, 1):  # the end boards
    kit.box((0, sy * (L / 2 - 0.02), 0.28), (W - 2 * POST, 0.04, 0.16), "worn_wood")
for k in range(7):  # the slats
    kit.box((0, -L / 2 + 0.16 + k * (L - 0.32) / 6, 0.30), (W - 0.06, 0.08, 0.025), "worn_wood#a07850")
kit.box((0, 0, 0.36), (W - 0.10, L - 0.16, 0.10), "straw", bevel=0.03)  # the mattress ...
for (x, y, s, a) in [(-0.12, -0.45, 0.22, 20), (0.10, -0.05, 0.26, -15), (-0.05, 0.40, 0.24, 35), (0.14, 0.52, 0.18, 0)]:
    kit.box((x, y, 0.42), (s, s * 1.4, 0.07), "straw", turn=Matrix.Rotation(math.radians(a), 3, 'Z'), bevel=0.025)  # ... lumps
kit.finish(out, "Bed")
