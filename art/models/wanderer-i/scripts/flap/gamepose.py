# Puts the game's recorded poses (tests/parity_moves.gd pose.txt: each bone's global pose in Godot skeleton space) on
# the wanderer's rig in Blender, frame by frame, and measures the cloth's stretch.
import bpy, sys, numpy as np
from mathutils import Matrix, Quaternion, Vector
args = sys.argv[sys.argv.index("--") + 1:]
pose_file = args[0]; frames = [int(x) for x in args[1].split(",")] if len(args) > 1 else None
arm = bpy.data.objects["wanderer_rig"]; mesh = bpy.data.objects["wanderer"]; me = mesh.data
if arm.animation_data: arm.animation_data.action = None
C = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))   # Blender (x,y,z) -> Godot (x, z, -y)
Ci = C.inverted()
def tr(q, o):
    m = Quaternion((q[3], q[0], q[1], q[2])).to_matrix().to_4x4(); m.translation = Vector(o); return m
names = []; rest = {}; data = {}
for line in open(pose_file):
    if line.startswith("REST "):
        for part in line[5:].strip().split(" | "):
            f = part.split(); n = f[0].replace("mixamorig_", "mixamorig:")
            names.append(n); rest[n] = tr(list(map(float, f[1:5])), list(map(float, f[5:8])))
        continue
    head, bones = line.split(" bones ")
    fr = int(head.split()[0])
    if frames is None or fr in frames:
        data[fr] = [tr(list(map(float, b.split()[:4])), list(map(float, b.split()[4:7]))) for b in bones.strip().split(" | ")]
order = []
def visit(b):
    order.append(b.name)
    for c in b.children: visit(c)
for b in arm.data.bones:
    if b.parent is None: visit(b)
idx = {n: i for i, n in enumerate(names)}
def apply(fr):
    for pb in arm.pose.bones: pb.matrix_basis = Matrix.Identity(4)
    for n in order:
        if n not in idx: continue
        D = Ci @ (data[fr][idx[n]] @ rest[n].inverted()) @ C
        arm.pose.bones[n].matrix = D @ arm.data.bones[n].matrix_local
        bpy.context.view_layer.update()
def pos():
    dg = bpy.context.evaluated_depsgraph_get(); ev = mesh.evaluated_get(dg); m = ev.to_mesh()
    c = np.empty(len(m.vertices) * 3); m.vertices.foreach_get("co", c); ev.to_mesh_clear(); return c.reshape(-1, 3)
