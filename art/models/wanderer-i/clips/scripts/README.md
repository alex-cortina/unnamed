# Wanderer clip scripts (Blender 5.2, headless)

They make the wanderer's animation clips from the motion files beside them (`../mixamo/*.fbx`, `../actionforge/*.glb`).
Run them on the wanderer's own file, `../../wanderer-i.blend` (rig `wanderer_rig`, mesh `wanderer`):
`blender -b ../../wanderer-i.blend --python SCRIPT.py -- OUT.blend [options] [--export OUT.glb]`.

- `sprint.py`: `running` from `wanderer-sprint.fbx` (Mixamo "Run Forward"). Prints `STRIDE` (the game's RUN_STRIDE).
- `mstop.py`: `run_stop` and `run_stop_right` from `wanderer-run-to-stop.fbx`. Prints `ENTRY` (the game's STOP_ENTRY).
- `slash.py`: `slash_1..3` from `wanderer-sword-slash.fbx` (Mixamo "Sword And Shield Slash").
- `quickcast.py`: `cast_quick` (Lightning Bolt's jab, left arm only) from `wanderer-quickcast.fbx` (Mixamo quick cast).
  Prints `REACH` (the game's CAST_REACH).
- `heavy.py`: `slash_heavy` (ActionForge "Sword Heavy A"), `slash_heavy_2/3` (`sword-heavy-combo.glb`, with `--src`,
  `--name`, `--to`, `--gather`), and `slash_dash` (`wanderer-upward-thrust.fbx`, `--sub 1`).

The game's timings in `game/scripts/wanderer_model_h.gd` follow what these scripts print. Copy the exported glb to
`game/assets/characters/wanderer_i/wanderer_i.glb`, then import it in Godot.
