# blender -b --python grate.py -- OUT.glb
# The Act 1 kit's floor grate (act1-kit-sheet_v1): 1.22 m square, flush with the floor (0 to 5 cm up): an iron frame,
# a grid of 5 by 5 bars, and the dark drain under them.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1])))
import kit

out = kit.args()[0]
S, F = 1.22, 0.08
kit.box((0, 0, 0.005), (S - F, S - F, 0.01), "iron#262626", bevel=0)  # the drain's dark
for s in (-1, 1):
    kit.box((s * (S / 2 - F / 2), 0, 0.025), (F, S, 0.05), "iron", bevel=0.008)
    kit.box((0, s * (S / 2 - F / 2), 0.025), (S - 2 * F, F, 0.05), "iron", bevel=0.008)
for k in range(5):
    t = -0.36 + k * 0.18
    kit.box((t, 0, 0.033), (0.045, S - F, 0.03), "iron", bevel=0.005)
    kit.box((0, t, 0.033), (S - F, 0.045, 0.03), "iron", bevel=0.005)
kit.finish(out, "Grate")
