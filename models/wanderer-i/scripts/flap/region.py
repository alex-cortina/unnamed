# Writes the shared vertex sets for round 2 (same vertex order in every build):
#   allowed.npy  cloak (green) vertices, and the flap's back face, within ALLOW m (rest) of the right shoulder flap (island 72975): a fix MAY change their weights
#   measure.npy  vertices measured: within MEAS m of the flap (the allowed set plus the ring around it that must not tear)
#   flap.npy / back.npy  the flap and its back face (island 69446)
import os, bpy, numpy as np
from mathutils.kdtree import KDTree
S = os.path.join(os.path.dirname(os.path.abspath(__file__)), "")
ALLOW, MEAS = 0.10, 0.14
isl = np.load(S + "islands.npy"); me = bpy.data.objects["wanderer"].data; nv = len(me.vertices)
co = np.array([v.co[:] for v in me.vertices]); flap = np.nonzero(isl == 72975)[0]; back = np.nonzero(isl == 69446)[0]
kd = KDTree(len(flap))
for k, i in enumerate(flap): kd.insert(co[i], k)
kd.balance()
d = np.array([kd.find(co[i])[2] for i in range(nv)])
kind = np.load(S + "w_now.npz")["kind"]; inback = np.isin(np.arange(nv), back)
allowed = np.nonzero((d <= ALLOW) & ((kind == 1) | inback))[0]; meas = np.nonzero(d <= MEAS)[0]
for n, a in (("allowed", allowed), ("measure", meas), ("flap", flap), ("back", back)): np.save(S + "flap2/%s.npy" % n, a)
print("REGION allowed %d, measure %d, flap %d, back %d; islands in allowed %d" % (len(allowed), len(meas), len(flap), len(back), len(set(isl[allowed]))))
