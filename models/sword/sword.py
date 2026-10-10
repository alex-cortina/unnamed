# blender -b --python sword.py -- IN.glb OUT.glb [--tris N] [--length M] [--tex PX] [--dry]
# Makes the game's sword from a Meshy model (stormrend-meshy.glb: a curved one-edged sword, spikes on its spine, a
# wrapped grip, a ring pommel with a tassel): placed as the game's sword is held (WandererModel.build_sword): the
# grip's middle at the origin, the blade down the game's -Y, the cutting edge toward +X (the spine and its spikes
# toward -X), the blade's flat facing Z (in Blender: the blade down -Z; the glTF export turns Z-up into Y-up). Scaled so the tip is --length m from the grip's middle (default 0.98, as the old
# placeholder). Cut to about --tris triangles (default 4000) and its textures to --tex px (default 1024: the base
# colour and the normal map; the metal/roughness map is dropped, the game's shader does not use it).
#  - The grip: the leather-wrapped part, found by colour (the texture under each vertex is brown-red; the blade and
#    guard are grey steel). Its middle and its axis (principal axis) place the sword.
#  - The blade's way: from the grip toward the far end; the edge: across the blade, away from the side the spikes
#    (and the curved tip) stick out to.
# It prints the grip (length, thickness), where the guard and the tip end up, and the triangles.
import bpy, sys, math
import numpy as np
from mathutils import Vector, Matrix

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]


def opt(name, default):
    return float(args[args.index(name) + 1]) if name in args else default


TRIS = int(opt('--tris', 4000))
LENGTH = opt('--length', 0.98)
TEX = int(opt('--tex', 1024))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]
me = ob.data
mat = me.materials[0]

# ---- the texture colour under each vertex (the base colour image)
base_img = None
for node in mat.node_tree.nodes:
    if node.type == 'BSDF_PRINCIPLED':
        link = node.inputs['Base Color'].links
        if link:
            base_img = link[0].from_node.image
W, H = base_img.size
px = np.array(base_img.pixels[:], dtype=np.float32).reshape(H, W, 4)
uv = me.uv_layers.active.data
vcol = np.zeros((len(me.vertices), 3))
vcnt = np.zeros(len(me.vertices))
for loop in me.loops:
    u, v = uv[loop.index].uv
    x = min(W - 1, max(0, int(u * W)))
    y = min(H - 1, max(0, int(v * H)))
    vcol[loop.vertex_index] += px[y, x, :3]
    vcnt[loop.vertex_index] += 1
vcol /= np.maximum(vcnt, 1)[:, None]
P = np.array([ob.matrix_world @ v.co for v in me.vertices])

# ---- the grip: brown-red (leather) vertices; the main cluster near the middle of their spread
r, g, b = vcol[:, 0], vcol[:, 1], vcol[:, 2]
leather = (r > g * 1.18) & (r > b * 1.18) & (r > 0.06)
L = P[leather]
c0 = L.mean(0)
ev, evec = np.linalg.eigh(np.cov((L - c0).T))
axis = evec[:, 2]  # the grip's long axis
# the main part of the wrap: within its central spread along the axis (the tassel hangs off to one side)
s = (L - c0) @ axis
lo, hi = np.percentile(s, 5), np.percentile(s, 95)
core = L[(s >= lo) & (s <= hi)]
grip_mid = core.mean(0)
grip_len = hi - lo
# the blade's way: toward the far end of the whole sword along the axis
sa = (P - grip_mid) @ axis
if -sa.min() > sa.max():
    axis = -axis
    sa = -sa
down = axis                            # toward the tip
tip = P[np.argmax(sa)]
# the blade's plane: its flat faces the smallest spread of the blade's vertices across the axis
blade = P[sa > 0.25 * sa.max()]
bc = blade - blade.mean(0)
bc_perp = bc - np.outer(bc @ down, down)
ev2, evec2 = np.linalg.eigh(np.cov(bc_perp.T))
across = evec2[:, 2]                   # in the blade's plane, across it
across = across - down * (across @ down)
across /= np.linalg.norm(across)
# the spine: the side the spikes and the curved tip stick out to, on the outer half of the blade
outer = P[sa > 0.5 * sa.max()]
w = (outer - grip_mid) @ across
if w.max() < -w.min():  # the far side reaches further: that is the spine
    across = -across
edge = -across                         # the cutting edge: away from the spine
flat = np.cross(edge, down)            # right-handed: X edge, Y up the grip (-down), Z = X x Y
# the frame, in Blender's axes: X = edge, Z = up the grip (the blade along -Z), Y = Z x X. The glTF export turns
# Blender's Z-up into Y-up (Blender Z becomes the game's Y), so in the game the blade runs along -Y, the edge along
# +X and the flat faces Z: as WandererModel.build_sword holds it.
X = Vector(edge)
Z = Vector(-down)
Y = Z.cross(X).normalized()
Z = X.cross(Y).normalized()
rot = Matrix((X, Y, Z))  # rows: world -> sword axes
tip_d = float((tip - grip_mid) @ down)
scale = LENGTH / tip_d
M = Matrix.Diagonal((scale, scale, scale, 1.0)) @ rot.to_4x4() @ Matrix.Translation(-Vector(grip_mid))
me.transform(M @ ob.matrix_world)
ob.matrix_world = Matrix.Identity(4)
me.update()

Q = np.array([v.co for v in me.vertices])
leather_q = Q[leather]
thick = np.percentile(np.linalg.norm(leather_q[:, [0, 1]], axis=1), 50) * 2.0
# the guard: the widest part across X near the grip, on the blade side
ys = np.linspace(-0.3, 0.0, 31)
widths = []
for y0 in ys:
    sl = Q[(Q[:, 2] > y0 - 0.005) & (Q[:, 2] <= y0 + 0.005)]
    widths.append(sl[:, 0].max() - sl[:, 0].min() if len(sl) else 0.0)
gi = int(np.argmax(widths))
print("GRIP wrap %.3f m long, about %.3f m thick; guard widest at y %.3f (%.3f m across); tip at y %.3f; pommel end at y %.3f" % (
    grip_len * scale, thick, ys[gi], widths[gi], Q[:, 2].min(), Q[:, 2].max()))
# the blade's start (for the trail): where the guard ends, going down
g_end = ys[gi]
for k in range(gi, -1, -1):
    if widths[k] < 0.6 * widths[gi]:
        g_end = ys[k]
        break
print("BLADE from y %.3f to %.3f (the game's y: Blender's z)" % (g_end, Q[:, 2].min()))

# ---- fewer triangles
tris0 = sum(len(p.vertices) - 2 for p in me.polygons)
mod = ob.modifiers.new("dec", 'DECIMATE')
mod.ratio = min(1.0, TRIS / tris0)
mod.use_collapse_triangulate = True
bpy.context.view_layer.objects.active = ob
bpy.ops.object.modifier_apply(modifier=mod.name)
tris1 = sum(len(p.vertices) - 2 for p in ob.data.polygons)
print("TRIS %d -> %d" % (tris0, tris1))

# ---- smaller textures; no metal/roughness
for node in list(mat.node_tree.nodes):
    if node.type == 'TEX_IMAGE' and node.image is not None:
        used = [l.to_socket.name for l in node.outputs['Color'].links] + [l.to_node.type for l in node.outputs['Color'].links]
        name = node.image.name.lower()
        if any('Metallic' in u or 'Roughness' in u or u == 'SEPARATE_COLOR' for u in used) or 'metal' in name or 'rough' in name:
            mat.node_tree.nodes.remove(node)
            continue
        if node.image.size[0] > TEX:
            node.image.scale(TEX, TEX)
for im in list(bpy.data.images):
    if im.users == 0 or 'metal' in im.name.lower() or 'rough' in im.name.lower():
        bpy.data.images.remove(im)
for im in bpy.data.images:
    print("IMG", im.name, tuple(im.size))
if '--dry' in args:
    sys.exit(0)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_image_format='AUTO', export_apply=True)
print("DONE", out)
