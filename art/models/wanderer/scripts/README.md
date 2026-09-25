# Wanderer H scripts (Blender 5.2, headless)

How `../wanderer-mixamo.blend` / `.glb` (model H) were made. Run with
`blender -b IN.blend --python SCRIPT.py -- OUT.blend [options]`.

Build order:

1. `convert.py`: `../mixamo/wanderer-idle.fbx` to `base.blend` (in this folder). Meter scale, rig `wanderer_rig`, mesh `wanderer`, action `idle`.
2. `mbuild.py` (uses `mweights.py`, `weights.py`, `wlib.py`, `common.py`): fixes the cloth, hood and torso weights.
3. `retarget.py`: copies G's `walking` (and an old `running`) from `../wanderer-rigged.blend`, and retimes the idle to 24 fps.
4. `sprint.py`: makes `running` from `../mixamo/wanderer-sprint.fbx` (Mixamo "Run Forward"). It resamples one cycle to 22 frames and removes the forward travel. It also steadies the neck and head, and softly limits the end of the arms' back swing (`--back DEG`, default 12). It prints `STRIDE`, the metres per cycle. The game needs this number: `wanderer_model_h.gd` RUN_STRIDE, and runstop.py STRIDE (old).
5. `capearm.py`: gives the cape next to each arm a small weight to that upper arm (`--amp`, default 0.6), so the arm pushes the cape out instead of going through it. **Run it only once.** It adds to the weights that are already there.
6. `mstop.py` (`--export OUT.glb` to stop here): makes `run_stop` and `run_stop_right` from `../mixamo/wanderer-run-to-stop.fbx` (Mixamo "Run To Stop"; it brakes on the left foot, `run_stop_right` is its mirror). It plays the clip faster at the start, so he enters at the sprint's 5.2 m/s, with the same ground covered (the feet land where Mixamo puts them). The root motion goes on the rig object (x and y). The back foot swings through low instead of dragging its toes (`--drag-lift`). At the end he gathers into the idle's first frame: the back foot steps up, the front foot turns on its heel (`--gather`, `--gtime`). It prints `ENTRY`, the sprint phase to start at: `wanderer_skinned.gd` STOP_ENTRY. It also prints the speed per frame and the foot slide. (`runstop.py` made the older hand-made stop. It is no longer in the chain.)

The sprint lands toe-out; the game turns the feet forward live while he runs (`TOE_IN_HIP` / `TOE_IN_FOOT` in `game/scripts/wanderer_model_h.gd`), so the clips stay as Mixamo made them. (An earlier script that rewrote the clips instead broke turning and put the feet into the ground; don't bring it back.)

7. `capecolor.py` (`--export OUT.glb`): repaints the dark V on the back of the mantle (the short torn cape under the hood) as the mantle's olive cloth. It was painted in the hood's charcoal and read as the hood running down onto the cloak. It keeps the painted folds and wear; the hood and the front are not touched. It only changes the `texture_0` image, so it can run at any point. It is safe to run again: the first run keeps the untouched texture in the blend as `texture_0_orig` (not exported), and every run works from that. `--dry --debug DIR` writes the weight mask and the new texture as .npy files instead of saving.

8. `slash.py` (`--export OUT.glb`): makes the sword combo `slash_1`, `slash_2`, `slash_3` from `../mixamo/wanderer-sword-slash.fbx` (Mixamo "Sword And Shield Slash", 60 fps). It holds the hips' horizontal place still (the FBX walks 2.3 m forward). It finds each swing from the right hand's speed: a strike is a fast peak, and a swing ends at the first dip after it (its short recover). The next swing starts on that same frame, so the clips chain end to start; the last runs to the FBX's end, which is its first frame (the ready stance), so it leads back into the first. It keeps one key per FBX frame, so the clips are stored 2.5 times slower than they play (the game's `SLASH_KEY_RATE`). It prints `SWING` lines: frames, and the length and strike time at the game's speed (`--speed`, default 1.6, the game's `SLASH_SPEED`). It is safe to run again (it replaces the old slash clips). The game takes only the upper body from these clips.

Copy the glb to `../wanderer-mixamo.glb` and to `game/assets/characters/wanderer_mixamo/wanderer_mixamo.glb`. Then import it in Godot.

To remake only the clips from the current blend, run `sprint.py`, then `mstop.py`, then `slash.py --export OUT.glb`. Skip `capearm.py`, because the blend already has those weights. The texture fix (`capecolor.py`) is saved in the blend, so it carries over.

`poke.py -- running` is a check. It counts, per frame, the arm vertices that show on top of the back cloth when seen from behind.
