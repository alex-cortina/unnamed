# python measure.py GAME.png : the target picture lined up with the game camera (the blockout's measured fit), and the
# mean colour and brightness of the same spots in both, side by side
import sys
import numpy as np
from PIL import Image
A = np.array([[1.291, -0.337, 86.129], [-0.06, 1.214, 156.441]])  # game px -> target px (blockout-v1, 2026-10-10)
target = Image.open('C:/dev/unnamed/concepts/forest-prison/cell-block-target-v1.jpg').convert('RGB')
target = target.transform((1920, 1080), Image.AFFINE, tuple(A.flatten()), resample=Image.BICUBIC)
game = Image.open(sys.argv[1]).convert('RGB')
SPOTS = {  # (game px, 1920 x 1080, the room's camera)
    "floor, middle":        (1100, 300, 1350, 450),
    "floor, by gate torch": (450, 250, 600, 350),
    "gate wall, torch-lit": (330, 60, 420, 200),
    "cell wall, face":      (700, 760, 860, 900),
    "low wall, right":      (1450, 600, 1700, 700),
    "forest, top right":    (1500, 40, 1900, 250),
    "stone base, right":    (1550, 750, 1850, 1000),
}
def stat(im, box):
    a = np.asarray(im.crop(box)).astype(float)
    m = a.reshape(-1, 3).mean(0)
    return m, 0.2126 * m[0] + 0.7152 * m[1] + 0.0722 * m[2]
print("%-22s %-22s %-22s %s" % ("spot", "target RGB (bright)", "game RGB (bright)", "game / target"))
for k, box in SPOTS.items():
    tm, tl = stat(target, box); gm, gl = stat(game, box)
    print("%-22s %-22s %-22s %.2f" % (k, "%3d %3d %3d (%3d)" % (*tm, tl), "%3d %3d %3d (%3d)" % (*gm, gl), gl / max(tl, 1)))
target.save(sys.argv[1].replace('.png', '-target-lined-up.png'))
