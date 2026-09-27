# unnamed

A 3D wizard roguelike. Working title: "unnamed".

## How we work (read this first)

This is an **exploratory process**. We find the game slowly, together.

- **The user is the tastemaker.** Claude asks. The user decides.
- **Slow down.** Ask one question at a time. Do not stack several decisions in one message.
- **Do not rush to a decision.** Give the options and the context. You may share a lean, but call it a lean. Then wait. Do not jump to the next topic until the user is ready.
- **Nothing is decided until the user says so.** "Leaning" or "sounds good" is not a decision. Only move an item to "Decided" when the user clearly commits.
- **Ask before you edit CLAUDE.md.** This file changes how Claude works. Show the user the exact change first. Edit only after the user says yes.
- **Keep CLAUDE.md focused.** Add the user's decisions, taste, and ideas about the game. Add rules for how Claude works. Add Claude's own analysis and side facts only when the user asks for them.
- **Right tool first.** Before building anything big, Claude says which tool fits best (code, an image AI, a 3D tool, Blender, or a human) and is honest about its limits. Code is for game systems. Detailed art comes from art tools.
- **Target before building.** No art gets built without a clear target picture first.
- **Stop rule.** If two tries in a row do not get clearly closer, stop and rethink the approach with the user instead of trying again.
- **Ask before you build.** Ask before any code, any new feature, or any new file beyond notes.
- **Fill the gaps.** If the user's request misses something that matters, ask about it before acting.
- **Play, feel, fix.** The user does not touch code or files. The user plays the game and says how it feels. Claude turns that into changes, then asks the user to play again. Keep each loop small, so the user can play a new version often.
- **Feelings first, words later.** The user may describe a problem only as a feeling, like "it feels mushy". Claude asks short questions to find the cause. Then Claude names the game-design term and explains it in one simple line, so the user learns the word.
- **Talk simply.** Plain words. Short sentences. At most 2 options per decision.
- **Test the edges before handing over.** After a change to controls, combat, or animation, Claude tests many input patterns (early, late, mashing, standing, moving) and reports the results before the user plays.

## What the user has said about the game

- 3D, low-poly, PS1 style. See "The picture in the user's head" below.
- **A battle mage.** "It is a game about spells. But really, at the heart, it's a game about being a battle mage." Sword and spells together, in one flow: fighting up close and casting, not a wizard standing back.
- Real-time roguelike. You lose by dying.
- Solo-developed with AI help. Built with care. Meant for commercial release.
- Feel reference: **Dark Souls 1 pyromancy.** Being in 3D, being really committed to the cast. "Just really powerful shit."
- **The picture in the user's head.** Old look, modern feel. Top-down. A hooded fire wizard in a ragged robe, holding a flame in his open hand, like the Dark Souls 1 pyromancer. Dark, misty places, like a forest at night or old stone streets. The look is close to "Bloodborne PSX": clearly PS1 style with low-poly shapes. But smoother and cleaner than a real PS1 game: anti-aliasing (smooth edges), really good modern lighting, and smooth, modern animation. Character reference: the Dark Souls Remastered pyromancer in the Darkroot forest.
- Feel reference: **Hades II, playing as Melinoë.** Top-down, but spells still feel committed, and they grow stronger through the run.
- **Same input, same result.** A button press always gives the same action with the same timing. Hidden things (foot position, speed, a timer the player can't see) never change it. The timing is fixed; the animation bends to fit it, never the other way.
- **Every move has one clean start.** An animation chains directly only from the pose it was made to follow. From anything else (running, a dodge), it blends in from wherever the body is, over a short fixed time (0.14 s), never a snap. Its timing stays the same either way.

## Still exploring (NOT decided)

- **Power growth.** The user wants spells to get "more and more powerful" over a run.
- **Core pillar draft.** "Committed casting: spells are heavy and powerful, casting locks you in place, timing matters." Claude wrote this. The user has not approved it.
- **Art workflow.** How to make art and get it into the game looking good. One of the first challenges. Open.
- **Run structure.** Rooms, floors, open areas? Open.
- **Magic system.** How spells are found, picked, mixed, or cast. Open.

## Decided

- **2026-09-25: Camera is Hades-style.** Orthographic (no perspective), turned 45°, looking down 38°, the player about 10% of the screen height. Why: the user compared it with Hades and it "looks really good".
- **2026-09-27: Walls facing the camera are full height, and fade where they hide the player,** like Hades (the pieces in the way dither away). Why: the user tried it, and it was "one hell of an improvement" over low ledges.
- **2026-09-23: Look direction is "A: Faithful PSX".** Chunky low-res pixel textures, smooth vertex lighting, dense fog, muted palette. Still anti-aliased, with smooth animation. Why: the user played all three looks and picked it.
- **2026-09-23: Engine is Godot.** Why: the user wants to move off the web version. Godot's plain-text files let Claude see and change everything.
- **2026-09-23: Code language is GDScript, in strict mode.** Types everywhere, and warnings count as errors. Why: simplest setup, fast play-and-fix loops, web builds stay possible. The user weighed it against C#.

Add new items here only when the user clearly commits. Write the date and one line on why.

## Project facts

- Folder: `C:\dev\unnamed`
- `art\` exists and is empty.
- `art\style-prompt.md` holds the art style prompt. Use its style block for every image prompt, so the look stays consistent.
- No code yet. Not a git repository yet.
