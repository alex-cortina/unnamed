# Wanderer I: upper right waist repair — 2026-10-01

The user reported the sharp inward fold in the dark robe immediately below the
right side of the belt. The same kink was visible with Godot's skeleton reset to
its rest pose. The original `../meshy-hooded-wanderer.glb` has clean cloth there:
the port baked the deformation into the mesh.

The installed repair restores that small patch from the original sculpt through
UV correspondence, with a smooth boundary into the current mesh. It retains the
current rig, skin weights, animations, UVs, textures, topology and overall bounds.
Only 1,241 vertex positions and 1,499 local normals differ from the exact runtime
backup (20,813 changed bytes). The largest local displacement is 5.94 cm.

## Files

- `runtime-original.glb`: exact pre-repair runtime asset; keep for recovery.
- `geometry-candidate.glb`: installed repaired asset, identical to
  `game/assets/characters/wanderer_i/wanderer_i.glb`.
- `geometry-candidate.blend`: Blender repair source/reference.
- `geometry-patch.npz`: final local edit data used by the binary serializer.
- `binary-patch-report.json`: hashes and byte-preservation checks.
- `checks-before/idle_090.png` and `checks-after/idle_090.png`: matching Godot
  close-ups showing the reported kink and repaired shape.
- `checks-before/rest_090.png`: verifies the original kink was baked into the mesh.

The older `../wanderer-i.blend` and `../wanderer-i.glb` are not the runtime
baseline. Rebuilding those and copying them into the game would discard later
character work as well as this repair.

## Reproduction

Run Blender scripts in this order from the repository root: `inspect_runtime.py`,
`map_source.py`, `repair_upper_robe.py`. Then run `patch_runtime_glb.py` with
Blender's bundled Python. The serializer changes only local POSITION and NORMAL
bytes in the exact original GLB, preserves authored smoothing, and asserts that
all other bytes and global bounds are unchanged. Godot generates the tangents.

Import the resulting model in Godot, then run
`res://tests/waist_visual_check.gd -- --out=<existing output directory>` at fixed
60 fps and 960×720 for front, three-quarter, side and whole-body pictures.
`--rest` freezes the model in its rest pose for comparison.

## Validation and limits

- Godot import succeeded; close-ups at several angles confirm the upper kink is gone.
- Blender idle, running and walking samples show the restored folds.
- The existing 1,082-frame Godot movement replay completed with the repaired mesh,
  covering running/stopping, combo attacks, dash attacks, special attacks,
  mashing, boulder holding/throwing, and spell charging/casting.
- An exact before/after recording comparison was interrupted by external window
  focus changes. The test now sets `ignore_focus_loss` for scripted runs.
- During the repeat, concurrent edits to `elemental_abilities.gd` caused a parse
  error and blocked the repaired-model replay. No exact replay equality is claimed.
- The initial successful runs emitted four pre-existing null-material renderer
  messages, also present before the mesh repair.
- No gameplay scripts were changed for this repair. Only the inspection test and
  the replay's focus isolation were added/updated.

A separate lower-right-hip weight discontinuity was detected during diagnosis.
It is outside the reported upper kink and was not changed. The actual fix here
is the local rest-shape restoration.
