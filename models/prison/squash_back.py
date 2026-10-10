# blender -b --python squash_back.py -- IN.glb OUT.glb --ratio R [--keep K] [--dry]
# Thins a Meshy wall from the back only. Meshy guesses a wall's depth from one picture (seen nearly straight on, it
# made the gate wall 1.6 times as thick as the cell wall); this brings it to R times its height (the cell wall's: 0.20)
# without touching its front: the front K of its plain depth (default 0.3: its face and the blocks' relief standing out
# of it, the arch ring, all of it) stays exactly as it is; only what is behind that is pulled in, evenly, so the back
# face (outside the yard, never seen from the game camera) comes forward. Length, height, UVs and materials stay.
# The front is found, not assumed: the side the arch ring stands out on (the ring about the wall's middle, the plain
# wall at 20 to 30% and 70 to 80% of its length, between 35 and 60% of its height).
# Prints FRONT (which side, how far the ring stands out on each), PLAIN (its depth before and after, as a share of the
# height) and KEEP (the front zone left exactly as it was: none of its vertices moved).
import bpy, sys
import numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
src, out = a[0], a[1]
R = float(a[a.index('--ratio') + 1])
K = float(a[a.index('--keep') + 1]) if '--keep' in a else 0.3
DRY = '--dry' in a
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = [x for x in bpy.data.objects if x.type == 'MESH'][0]
bpy.context.view_layer.objects.active = o
bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
v = np.array([x.co[:] for x in o.data.vertices])
mn, mx = v.min(0), v.max(0)
L, H = mx[0] - mn[0], mx[2] - mn[2]
cx = (mn[0] + mx[0]) / 2
band = (v[:, 2] > mn[2] + 0.35 * H) & (v[:, 2] < mn[2] + 0.6 * H)
fx = (v[:, 0] - mn[0]) / L
plain = v[band & (((fx > 0.2) & (fx < 0.3)) | ((fx > 0.7) & (fx < 0.8)))]
ring = v[band & (np.abs(v[:, 0] - cx) > 0.045 * L) & (np.abs(v[:, 0] - cx) < 0.07 * L)]
out_neg = plain[:, 1].min() - ring[:, 1].min()
out_pos = ring[:, 1].max() - plain[:, 1].max()
front = -1.0 if out_neg >= out_pos else 1.0
print("FRONT the %sy side (the ring stands out %.4f on -y, %.4f on +y)" % ('-' if front < 0 else '+', out_neg, out_pos))
# depth measured from the plain wall's front face, backwards
face = plain[:, 1].min() if front < 0 else plain[:, 1].max()
d = (v[:, 1] - face) * -front   # 0 at the front face, growing toward the back (negative: standing out in front)
D = d[band & (((fx > 0.2) & (fx < 0.3)) | ((fx > 0.7) & (fx < 0.8)))].max()
keep = K * D
f = (R * H - keep) / (D - keep)
assert 0.0 < f <= 1.0, "nothing to thin (the plain depth is %.3f of the height)" % (D / H)
nd = np.where(d <= keep, d, keep + (d - keep) * f)
moved = np.abs(nd - d) > 1e-9
print("PLAIN depth %.3f of the height -> %.3f (the back pulled in by %.0f%%)" % (D / H, (keep + (D - keep) * f) / H, 100 * (1 - f)))
print("KEEP the front %.4f (%.0f%% of the depth) untouched: %d of %d vertices moved, none of them in it" % (
    keep, 100 * K, moved.sum(), len(d)))
assert not moved[d <= keep].any()
if not DRY:
    for i, x in enumerate(o.data.vertices):
        if moved[i]:
            x.co.y = face - front * nd[i]
    o.data.update()
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB')
    print("WROTE", out)
