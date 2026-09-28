# Art style prompts

Every image prompt has two parts:

- **Style block.** The same words every time, for the whole project. Do not change it unless the whole game's look changes. There are two: one for characters and props, one for places (environments).
- **Subject block.** What this image is. It changes each time.

Paste the style block first, then the subject block.

## Style block (characters and props)

```
STYLE: A richly detailed, hand-painted dark fantasy game character, like a digital painting brought to life. Clear, readable silhouette. Fully detailed forms and materials: worn cloth with real folds and frayed edges, cracked leather, stitching, straps and buckles. Soft, painterly shading with rich contrast. Muted, earthy colors, mostly charcoal, dark greens and browns, with small warm accents. Tall, slim, heroic proportions.
```

## Style block (places)

For levels, their textures and their pieces (walls, ground, plants). It describes the look of `art/concepts/prison-yard-target.png`, the target picture for level 1.

```
STYLE: A richly detailed, hand-painted dark fantasy game environment, like a digital painting brought to life. Fully detailed stone, moss, ivy, grass and wildflowers, with real depth: chunky, broken, weathered blocks, overgrown and sunk into earth. Warm golden-hour sunset light: a low, soft sun with long shadows, a gentle glow on the lit edges, and warm, soft shade. Rich, earthy, harmonious colors: tan and grey stone, olive and moss greens, warm browns, with small accents of white and purple wildflowers. Painterly, cohesive, beautiful.
```

Never name existing games in a prompt. Describe the look in words instead. Naming games got a prompt blocked.

## Subject blocks

### The wanderer (player character), turnaround sheet

Final concept: `art/concepts/wanderer-concept.png`.

This block describes the final design. To make a new version from scratch, attach loose costume references and give each file a plain name (like `costume-ref-1.png`), then name them in the prompt.

```
SUBJECT: A character turnaround sheet of an original character: a ragged wanderer who wields fire magic. Show front view, side view, and back view, side by side, full body, same scale.
Pose: standing straight, arms slightly away from the body (A-pose), so the whole outfit is visible.
Outfit: a plain dark hood (charcoal, no patterns) that hides the face in shadow. A torn green-brown burlap cape over the shoulders, trailing to just above the ankles, with ragged edges and no holes. From behind, the cape is one continuous piece that hides the belt. A laced brown leather vest, no chest straps. A worn brown leather belt with a small plain buckle. Below the belt, a burlap tunic split into separate hanging flaps, with slits at the front center and sides, ending at mid-thigh, ragged edges, no holes. Loose, worn grey-brown cloth trousers, torn at the knees. Cloth wrappings around the forearms and the shins. Feet wrapped in cloth strips, with the toes and heels showing bare. No boots.
Build: a normal adult man, broad shoulders.
Lighting and background: even, neutral lighting with no strong colored light. Plain light-grey background.
```

### Prison yard: the cell wall (stone tree, first piece)

Fork from the message that made `art/concepts/prison-yard-target.png`. Paste the places style block first.

```
SUBJECT: The right-hand back wall from the prison yard picture above, the one with the three arched cell doorways, as a single game asset. The same stone as the walls in that picture: small cut blocks, about twelve rows from the ground to the top, greyer tan, with soft green-grey moss mostly low down and in the joints. The same three arches in the same places. The doorways are narrow and tall like in the picture, and dark inside: empty openings, no bars, no gates. The top is broken and uneven, with chunky loose blocks, like in the picture. Both ends are cut flat and straight. Bare stone with a little moss only: no ivy, no vines, no plants, so the whole stone face shows. Show the whole wall alone, from the front, turned a little to one side and seen a little from above, so its top and thickness show, on a plain light-grey background. For this piece only, use soft, even, neutral daylight with no strong shadows instead of the sunset light.
```

Why: "about twelve rows" (the first try gave big blocks, 7 rows); "no bars" (Meshy makes thin bars lumpy; the game builds them); "no ivy" (so Meshy sees all the stone; ivy is its own tree); "neutral daylight" (no shading baked into the texture).

## Editing tips

- **Stay in the same chat** when editing an image. It keeps the design consistent.
- **Change one or two things at a time.** Add: "Keep everything else exactly the same."
- **Never attach old versions of the design.** The AI copies too much from them and undoes later changes.
- **Use Markup** to change one area. Scribble over the area, then describe the change. Add "Change nothing else, and remove the red marks."
- **Know when to stop.** The concept is a guide, not final art. Small fixes can happen later on the 3D model.
- **Kit pieces grow in fork trees.** For a place, first make one target picture of the whole scene (like `art/concepts/prison-yard-target.png`). Then one fork tree per family of pieces: walls; ground and props; vegetation. Each tree starts from the message that made the target, and pieces of the same family go one after another in the same tree. ChatGPT copies what it can see much better than it follows words. In a separate fork it cannot see the other pieces, so the look drifts. And words overcorrect: asking for "clean, smooth" stones gave flat, plastic ones.
- **Check the prompt with 1 first.** Make one image. If it is badly off, fix the prompt and fork again from the same message (never reply in that chat: the bad image would stay in view and get copied). Once one looks good, do the 3.
- **Best of 3 at every step (4 in Meshy).** Make 3 versions in ChatGPT. In Meshy, use all 4 free retries, for the shape and again for the texture: its results are finicky (the cell wall's best came at try 2 in both rounds, but a bad one can come at any try). Save each retry's screenshot and .glb with matching numbers before the next one replaces it, and check the download is really the new one. Squint at each one next to the target, and ask Claude to compare too. Continue the tree from the best one only: the others are never seen again, so their faults do not leak. If a tree gets long and starts to drift, start a new branch from the target again.
- **In Meshy, shape first, then texture.** Generate the model with Texture off (High Detail, Meshy 7.1, Image Enhancement off). Pick the best shape of 3. Then texture that shape in a separate step, at 4K, from the same concept image (not the target picture: it would bake in its sunset shading and ivy). Texturing in the same step as the shape only gives a 2K texture. Smart Topology is not for kit pieces: it flattens their shape.
- **Make each piece Meshy-ready.** One piece alone, all of it visible, a 3/4 view from a little above, a plain background, soft even light (the sunset light comes from the game). Make reusable blocks (a plain wall section, a wall with a cell door, a corner), not one-off scenes.

## Why some lines are there

- **"Original character":** we take inspiration from other games, but never copy their characters.
- **A-pose:** a standard pose for building 3D models. Arms away from the body make it easier to build and animate.
- **Neutral lighting, plain background:** keeps colors true. The fire's glow comes later, in the game.
