# blender -b --python mbuild.py -- OUT.blend [params-json|-] [--export GLB] [--viz]
import sys, json; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *; from wlib import *
import mweights
args = sys.argv[sys.argv.index("--")+1:]
out = args[0]; prm = json.loads(args[1]) if len(args) > 1 and args[1] != '-' else {}
export = args[args.index('--export')+1] if '--export' in args else None
bpy.ops.wm.open_mainfile(filepath=os.path.join(SCR, "base.blend"))
arm = bpy.data.objects['wanderer_rig']; mesh = bpy.data.objects['wanderer']
act = arm.animation_data.action
arm.animation_data.action = None
rest_pose(arm)
dbg = {}
names, W = mweights.compute(arm, mesh, prm, dbg)
mweights.apply(mesh, names, W)
mweights.stats(mesh, names, W, positions(mesh))
print("maxinf", (W > 0).sum(1).max(), "wsum", W.sum(1).min(), W.sum(1).max())
for k, v in dbg.items(): np.save(os.path.join(SCR, f"dbg_{k}.npy"), v)
if '--viz' in args:
    paint_blend(mesh, names, W)
arm.animation_data.action = act
arm.animation_data.action_slot = act.slots[0]
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
print("DONE")
