# The vest: single vertices that stand out of the smooth cloth are put back in line.
# Why: two dark specks on his chest (the user's report, 2026-10-03). Measured: the texture is clean there; two single
# vertices of Meshy's mesh stand 2.4 and 3.8 mm out of the surface round them (the edges there are 8 mm long), so
# the faces round each one tilt and take the light as a dark speck.
# How: a vertex of the brown vest, not on an open edge, with 4 edges or more, that stands more than OUT from the mean
# of its neighbours (along its normal) while every neighbour is within FLAT of its own, is a spike. It moves to the
# mean of its neighbours (along its own normal was tried: the normal of a spike leans, and it stayed 2 mm off).
# It and its neighbours then take the shape's own normals (the mesh keeps stored normals). The laces and the belt's edges are real shape: their vertices stand out in rows, not alone.
#   blender -b wanderer-i.blend --python chest_spikes.py -- OUT.blend
import bpy, bmesh, numpy as np, sys
from mathutils import Vector
OUT_FILE = sys.argv[sys.argv.index("--") + 1]
OUT = 0.002          # metres
FLAT = 0.001         # metres
m = bpy.data.objects["wanderer"]; me = m.data; MW = m.matrix_world
img = bpy.data.images["texture_0.001"]; W, H = img.size
px = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(H, W, 4)
stored = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get("vector", stored); stored = stored.reshape(-1, 3)
bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bm.normal_update()
uvl = bm.loops.layers.uv[0]
def depth(v):
    nb = [e.other_vert(v).co for e in v.link_edges]
    return (sum(nb, Vector()) / len(nb) - v.co).dot(v.normal) if nb else 0.0
def vest(v):
    u = v.link_loops[0][uvl].uv; c = px[int(u.y * H) % H, int(u.x * W) % W, :3]
    return c[0] > 0.18 and c[0] > c[1] * 1.3 and c[1] > c[2] * 1.15 and c[0] < 0.6
spikes = []
for v in bm.verts:
    w = MW @ v.co
    if w.z < 1.0 or w.z > 1.62 or abs(w.x) > 0.25 or not v.link_loops or v.is_boundary or len(v.link_edges) < 4: continue
    if not vest(v): continue
    d = depth(v)
    if abs(d) < OUT or max(abs(depth(e.other_vert(v))) for e in v.link_edges) > FLAT: continue
    spikes.append((v, d)); print("SPIKE vert %d: %+.2f mm out, at x %+.3f y %+.3f z %.3f" % (v.index, -d * 1000, w.x, w.y, w.z))
touched = set()
for v, d in spikes:
    nb = [e.other_vert(v) for e in v.link_edges]; v.co = sum((n.co for n in nb), Vector()) / len(nb)
    touched.add(v.index); touched.update(n.index for n in nb)
bm.normal_update()
new = {i: np.array(bm.verts[i].normal) for i in touched}
for v, d in spikes: print("   vert %d now %+.2f mm out" % (v.index, -depth(v) * 1000))
bm.to_mesh(me); bm.free()
lv = np.empty(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", lv)
for i, n in new.items(): stored[lv == i] = n
me.normals_split_custom_set([tuple(n) for n in stored]); me.update()
print("SPIKES %d; normals reset on %d vertices; mesh %d vertices" % (len(spikes), len(touched), len(me.vertices)))
bpy.ops.wm.save_as_mainfile(filepath=OUT_FILE, copy=True, compress=True)
print("SAVED", OUT_FILE)
