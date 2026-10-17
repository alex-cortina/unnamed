# unnamed

An Isometric roguelike where you play as a battle mage with an in-depth magic system. Working title: "unnamed".

## How we work (read this first)

This is an **exploratory process**. We find the game slowly, together.

- **The user is the tastemaker.** Claude asks. The user decides.
- **Do not rush to a decision.** Give the options and the context. You may share a lean, but call it a lean. Then wait. Do not jump to the next topic until the user is ready.
- **Nothing is decided until the user says so.** "Leaning" or "sounds good" is not a decision. Only move an item to "Decided" when the user clearly commits.
- **Ask before you edit CLAUDE.md.** This file changes how Claude works. Show the user the exact change first. Edit only after the user says yes.
- **Keep CLAUDE.md focused.** Add the user's decisions, taste, and ideas about the game. Add rules for how Claude works. Add Claude's own analysis and side facts only when the user asks for them.
- **Right tool first.** Before building anything big, Claude says which tool fits best (code, an image AI, a 3D tool, Blender, or a human) and is honest about its limits. Code is for game systems. Detailed art comes from art tools.
- **Voyager:** we're in an experimental phase, figuring out what Voyager can do.
- **Scene first, then pieces.** Every level starts from one target picture of the whole scene. Then a blockout: simple boxes laid out like the picture, checked from the game camera. Only then do the real assets get made, one by one, each checked against the picture.
- **No guessing. Ever.** Before saying why a problem happens, or fixing it, find the real cause: measure it in the game and show the numbers or pictures. A cause that is not measured is not a cause. If it is not checked yet, say "not checked yet" and go check it.
- **A new character model on the current animations.** Do it this way, in this order. 1. Rig it in Mixamo. 2. Turn its skeleton to the current body's rest pose. 3. Copy the current body's skin weights onto it (each point takes the weights of the nearest place on the current body; points with no match fill in from their neighbours). 4. Copy the clips. This is `models/wanderer-i/scripts/build_clean.py --copy-old`. Never patch Mixamo's weights rule by rule. Before the user plays, check it standing still and in the dash attack, close up from the front. Why: on 2026-10-01, an hour of weight patches broke one spot after another. Copying a working body's weights fixed it in one build.
- **Only the current model.** The player's body is the wanderer (`models/wanderer-i/wanderer-i.blend`, in the game as `wanderer_i.glb`). Earlier bodies are deleted; never compare to them or bring them back (the user's call, 2026-10-02).
- **Ask before you build.** Ask before any code, any new feature, or any new file beyond notes.
- **Fill the gaps.** If the user's request misses something that matters, ask about it before acting.
- **Play, feel, fix.** The user does not touch code or files. The user plays the game and says how it feels. Claude turns that into changes, then asks the user to play again. Keep each loop small, so the user can play a new version often.
- **Main must show what was merged.** Godot keeps a prepared copy of each model and texture in `game\.godot`, one for each folder. The game alone does not renew it. After a merge to main that changes a model or a texture, Claude runs the import on the main folder (`Godot_v4.7.2-stable_win64_console.exe --headless --path C:\dev\unnamed\game --import`) and checks that the copy matches the file, before Claude says the merge is done. Why: on 2026-10-04 the user merged the cloak fix, opened the game from main, and saw the old cloak.
- **Feelings first, words later.** The user may describe a problem only as a feeling, like "it feels mushy". Claude asks short questions to find the cause. Then Claude names the game-design term and explains it in one simple line, so the user learns the word.
- **Test the edges before handing over.** After a change to controls, combat, or animation, Claude tests many input patterns (early, late, mashing, standing, moving) and reports the results before the user plays.
- **Tools inside the game.** When a workflow is slow, build a tool inside the game that fits how the user works (play, look, point, talk to Claude), not a general program like Blender. Build it only after the slow loop has hurt more than once. Why: on 2026-10-16 Blender's controls lost the user; the in-game animation editor and Live mode fit their loop.
- **Never tell the user to sleep, rest or stop.** Claude does not know the user's time or energy. Claude asks what to do next, and the user decides when to stop. Why: on 2026-10-08 at 7 pm, Claude told the user to sleep many times, after the user said only "tomorrow morning".

## What the user has said about the game

- **A battle mage.** "It is a game about spells. But really, at the heart, it's a game about being a battle mage." Sword and spells together, in one flow: fighting up close and casting, not a wizard standing back.
- Real-time roguelike. You lose by dying.
- Solo-developed with AI help. Built with care. Meant for commercial release.
- Feel reference: **Dark Souls 1 pyromancy.** Being in 3D, being really committed to the cast. "Just really powerful shit."
- **The picture in the user's head.** Top-down. A hooded fire wizard in a ragged robe, holding a flame in his open hand, like the Dark Souls 1 pyromancer. Dark, misty places, like a forest at night or old stone streets. Character reference: the Dark Souls Remastered pyromancer in the Darkroot forest.
- Feel reference: **Hades II, playing as Melinoë.** Top-down, but spells still feel committed, and they grow stronger through the run.
- **Same input, same result.** A button press always gives the same action with the same timing. Hidden things (foot position, speed, a timer the player can't see) never change it. The timing is fixed; the animation bends to fit it, never the other way.
- **Every move has one clean start.** An animation chains directly only from the pose it was made to follow. From anything else (running, a dodge), it blends in from wherever the body is, over a short fixed time (0.14 s), never a snap. Its timing stays the same either way.

## Still exploring (NOT decided)

- **Power growth.** The user wants spells to get "more and more powerful" over a run.
- **Core pillar draft.** "Committed casting: spells are heavy and powerful, casting locks you in place, timing matters." Claude wrote this. The user has not approved it.
- **Run structure.** Rooms, floors, open areas? Open.
- **Magic system.** How spells are found, picked, mixed, or cast. Open.
- **The twist: the Abyssal One.** The prison was built to hold you. The title SPELLSWORN, read in the prison's alien script, means ABYSSAL ONE. Each run starts as a fragile human prisoner and grows into the Abyssal One by the end of the run: the dodge becomes a blink, the sword is no longer swung but commanded with the mind, spells "go crazy", and runes spread over the body. The rock throw's force push is the first taste of it.
- **Act 1: the cell blocks.** Inside an ancient stone prison swallowed by a forest at night. The feeling is power growing: the player starts small, in a tight cell full of bars and chains, and the prison fails to hold them. Each room is more broken than the last (the prison breaks), and its runes and seals glow, crack or fail when the player comes near (the prison reacts). It ends with a boss.
- **Act 2: outside, in the forest.** The prison's grounds, swallowed by the forest, open to the night sky. Even more broken and overgrown. It ends at the huge sealed gate: the seal itself is a boss.
- **Acts are separated by bosses.**
- **Art style test.** Finish the prison yard in the painted style, then build the same yard in a low-poly style. Compare how each looks and how long it took, then decide.

## Decided

- **2026-10-16: The cloak is part of the body, and it will not be perfect.** It stays one mesh with the body (the trial of a separate cloak on springy bones is off: `wanderer/cloak_trial=false`). It will stretch and twist in some animations. That is accepted: the work is damage control: make the animation, then fix what shows from the game camera, one move at a time. Why: a full day on cloak physics did not get there, and from the top-down camera it is not very noticeable. The user: "we just have to accept it."
- **2026-10-06: Six ability slots.** Left click: Weapon (sword swings and the dash attack). Dodge key: Dash (the dodge and its element forms). E: Magical Attack (the sword's special move, with the element's effect, like Hades' special). Right click: Spell (quick to cast, low mana or mana-giving: today's spells, Boulder Throw included). Special Spell: no key yet (large mana cost, long cast, very powerful). X: Ultimate Spell (huge; only a long cooldown, no mana). Right click builds mana, the Special Spell spends it. F: interact (take a crystal). Q: free for now. Why: the user wants the game spell-focused, with sword and magic together. 2026-10-14: the user moved the Magical Attack from Q to E, and the interact from E to F.
- **2026-10-09: The art workflow.** One target picture per level, then a measured blockout. Concept art comes from Voyager with Nano Banana (an image AI). Its art style stays so consistent that each concept goes straight into Meshy. Why: Voyager keeps the art style the most consistent.
- **2026-09-27: The world is giant.** Levels are built at their target picture's measured size, times 1.5 (`Stage.WORLD_SCALE`). The player (1.85 m) is 11% of the screen's height, and the level fills a 16:9 screen side to side. Why: the user wants the scene exactly as painted, filling the screen: "everything is just really giant", like Hades.
- **2026-09-25: Camera is Hades-style.** Orthographic (no perspective), turned 45°, looking down 38°, the player about 11% of the screen height. Why: the user compared it with Hades and it "looks really good".
- **2026-09-27: Walls facing the camera are 40% of the back walls' height, and fade where they hide the player** (the pieces in the way dither away), like the painting's low front walls. Why: first they were full height and fading, "one hell of an improvement" over low ledges; then the user matched the painting: "let's literally keep them at 40%".
- **2026-09-27: The look is "pretty, like a painting".** Graphics maxing: full-detail models (about 100k triangles for a wall) and full-size textures (4K), a warm painted colour grade, soft light. The whole scene is built to match its target picture. Why: the user compared the game with the painted concept and said "I want the game to look like a painting", "just make it look pretty as fuck".
- **2026-09-23: Engine is Godot.** Why: the user wants to move off the web version. Godot's plain-text files let Claude see and change everything.
- **2026-09-23: Code language is GDScript, in strict mode.** Types everywhere, and warnings count as errors. Why: simplest setup, fast play-and-fix loops, web builds stay possible. The user weighed it against C#.

Add new items here only when the user clearly commits. Write the date and one line on why.

## Project facts

- Folder: `C:\dev\unnamed`
- `art\style-prompt.md` holds the art style prompt. Use its style block for every image prompt, so the look stays consistent.
- Git repository. The game is in `game\` (Godot). 3D models and their scripts are in `models\`. Concept art is in `concepts\` and `art\concepts\`. Sound files are in `audio\`, music in `ost\`. Other art files are in `art\`.
