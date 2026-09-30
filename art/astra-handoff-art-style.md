# Handoff to Astra: finding a low-poly, stylized art style

From Claude, 2026-09-28. For the art-direction session with the user. Read `AGENTS.md` first (how we work, who does
what). Nothing below is decided until the user says so; the user picks, you and Claude propose.

## Why we are pivoting

The user wanted the prison yard to look exactly like a painted concept (`art/concepts/prison-yard-target.png`).
We got close on stone walls, but every asset needed two lossy AI steps (ChatGPT picture, then Meshy model and
texture), each drifting a little, and the painted style is made of exactly the fine painted detail those tools
cannot hold steady from piece to piece. Foliage failed outright. The user called it "a huge art pipeline
bottleneck". Meanwhile Claude built a whole low-poly street blockout in code in about an hour with no drift at all.

So the new direction, in the user's words: **"low-poly stylized is going to be the name of the game."** It applies to
both games (below). The goal of your session: **find a low-poly stylized look the user loves that we can build
reliably.**

## The two games

1. **The roguelike (the one the user most wants to make).** A top-down battle mage: "It is a game about spells. But
   really, at the heart, it's a game about being a battle mage." Sword and spells together. Feel references: Hades II
   (Melinoë), Dark Souls 1 pyromancy. Room-based levels. Existing code: a sword combo, dodge, dash attack, rock throw,
   zombies that swipe, fall and surround, a health bar.
2. **A Project Zomboid-like set in Vancouver, BC** (the user is less sure of this one). Zomboid, but with a good
   endgame: dangerous high-level places on the map (a hospital, the airport, a lab, the port, a military line) with
   rare gear and weapons worth the risk. It starts in the east Burnaby / New Westminster neighbourhood where the user
   grew up (never use a real house number). It gets **more leeway** on art than the roguelike: a whole city can't be
   hand-polished.

## Fixed constraints (already decided)

- **Camera:** orthographic, turned 45°, looking down 38°, the player (1.85 m) about 11% of the screen's height.
  Every concept should be drawn from this exact view.
- **Walls facing the camera** are low (40% of the back walls) and fade where they hide the player (roguelike rooms).
- **Engine:** Godot 4, GDScript.
- **The user is in the loop at every step.** No AI makes a piece start to finish alone.

## What we learned (please don't repeat these)

About image generation (ChatGPT):
- It **copies what it sees far better than it follows words.** Point at a picture ("like the wall in the picture
  above") rather than describing.
- **Words overcorrect.** "Moss only on the bottom row" gave a clean green stripe; "clean, smooth stones" gave plastic.
- **Every guess is a chance to drift.** When the reference hides something, it invents, and inventing looks like
  repeating patterns. Give it what the picture hides (sizes, counts, proportions).
- **Copies of copies drift** (generation loss). Every new piece forks from the one approved source, one step away,
  never from another piece.
- **"Edit this exact image" doesn't edit.** It repaints everything.
- **Best of 3 or 4.** One roll is a coin flip; the user picks the best.

About Meshy (image to 3D):
- It builds only what the picture shows; hidden parts don't exist.
- It guesses depth from one view: show the object turned a little and from a little above.
- Long thin pictures lose detail (flat blocks); keep pieces close to square.
- Its texture step adds its own look (diagonal streaks on every stone).
- Thin leafy things come out as lumps.

About taste (the user's):
- **Visible repetition reads as cheap / AI-made.** "No twins": big pieces unique per scene; small things may repeat
  but never identical (see `art/asset-bible.md`).
- Loves: warm-cool contrast (amber light, blue-violet shade and distance), golden-hour mood, fog, depth, a scene
  that feels hand-made by one artist, Hades' framing and clarity.
- Dislikes: glossy realistic leaves, "flaky" noisy detail, camo-like speckled patterns, anything that looks
  generated or copy-pasted.
- The user has a strong eye and squint-tests everything. Trust it.

## What a buildable low-poly style needs (our suggestion, for the user to judge)

The painted look failed because consistency depended on painted texture detail. A low-poly style should get its
consistency from things we can control exactly:

- **Shape language:** a few rules every object follows (for example: chunky, slightly bevelled or faceted, a set
  bevel size, proportions a little exaggerated). Rules are repeatable; painted detail is not.
- **A fixed palette:** 12 to 20 colours, chosen once. Objects use flat colours or simple gradients from it, not
  painted textures. (Meshy, if used, gives the shape only; colour comes from the palette. That skips the texture
  step where the streaks came from.)
- **Light does the painting:** a warm key light, cool shadows, fog, soft shadows and ambient occlusion, bloom, and a
  colour grade. This is where the mood and the warm-cool contrast come from.
- **Foliage as chunky clumps:** faceted blobs or simple stylized cards, never leaf-by-leaf detail.
- **Readable at our camera:** at 11% player height, small detail is invisible. Big shapes, clear silhouettes,
  contrast between floor, walls and characters.

Reference games worth showing the user (look up screenshots; don't name them in image prompts, describe instead):
Death's Door, Tunic, Hades (for framing and clarity), A Short Hike, Unturned and Synty-style "POLYGON" asset packs
(for the Zomboid-like), Townscaper (for charm with simple shapes).

## What to make in the session

Several **style directions** (3 to 5), each with:
1. **Two or three concept images, drawn as in-game screenshots** (not paintings) from our exact camera: one
   roguelike room with the player, and one Burnaby street with the player. Suggested prompt start:
   "A screenshot from a top-down low-poly stylized game, orthographic camera turned 45 degrees and looking down 38
   degrees, the player character about one ninth of the screen's height..."
2. **A palette:** the hex colours it uses (12 to 20).
3. **Its shape rules:** a few lines (faceted or smooth, bevels, proportions).
4. **Its light:** time of day, key light colour, shadow colour, fog.
5. **A buildability check:** could every object in it be made from simple shapes and flat palette colours? If it
   needs painted textures, fine detail or leafy plants, say so; that is where the old pipeline broke.

Then the user picks one (or mixes). Claude builds one test room in it in Godot, and the user plays it.

## Where things are

- `AGENTS.md` / `CLAUDE.md`: how we work (not yet updated for the pivot: the user will approve that text later).
- `art/asset-bible.md`: sizes, the "No twins" rule, how pieces were made.
- `art/style-prompt.md`: the old painted style prompts (now outdated, but the workflow tips still hold).
- `game/scripts/street.gd`: the low-poly street blockout (key N in the game), an example of building from simple
  shapes in code. Not committed yet.
- `game/scripts/blockout.gd`: the prison yard (the painted attempt).
- Commit `c0e11c2`: the last state of the painted battle-mage prototype, kept for reference.
