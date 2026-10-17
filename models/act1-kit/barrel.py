# blender -b --python barrel.py -- OUT.glb
# The Act 1 kit's barrel (act1-kit-sheet_v1): 1 m tall, its foot at 0. A bulging body of upright staves (the wood swatch
# turned upright), two iron hoops, and a lid set a little into its top.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1])))
import kit

out = kit.args()[0]
PROFILE = [(0.34, 0.0), (0.40, 0.12), (0.44, 0.30), (0.45, 0.50), (0.44, 0.70), (0.40, 0.88), (0.34, 1.0)]
kit.lathe(PROFILE, "worn_wood@90#dcb48c", sides=20)
for z, r in [(0.15, 0.408), (0.85, 0.408)]:  # the hoops, a little proud of the staves
    kit.hoop(r, z, 0.07, "iron", sides=20)
kit.lathe([(0.30, 0.985), (0.30, 1.004)], "worn_wood#8a6a4a", sides=20)  # the lid
kit.finish(out, "Barrel")
