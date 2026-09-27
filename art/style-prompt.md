# Art style prompts

Every image prompt has two parts:

- **Style block.** The same words every time, for the whole project. Do not change it unless the whole game's look changes. There are two: one for characters and props, one for places (environments).
- **Subject block.** What this image is. It changes each time.

Paste the style block first, then the subject block.

## Style block (characters and props)

```
STYLE: 3D low-poly dark fantasy game character, in an early-2000s console style. Simple, chunky shapes with clear silhouettes. All detail is hand-painted into smooth, detailed textures: stitching, straps, folds, highlights and dark creases are painted on, not modeled. Strong painted shading and strong contrast: pale trim, buckles and cuffs stand out against dark cloth. Muted, cool, desaturated colors, mostly blacks, greys, dark greens and browns, with only small color accents. Tall, slim, heroic proportions. Late-1990s dark fantasy game aesthetic. Smooth edges, no jagged pixels on the outline. No modern high-detail realism.
```

## Style block (places)

For levels, their textures and their pieces (walls, ground, plants).

```
STYLE: 3D low-poly dark fantasy game environment in an early-2000s console style. Simple, clean shapes with clear silhouettes and slightly faceted surfaces, covered in smooth, detailed hand-painted textures: stone cracks, moss, grime, leaf veins and highlights are painted on, not modeled. Soft painted shading with readable contrast. Muted, earthy, slightly desaturated colors: olive and moss greens, tan and grey stone, dark browns, with only small color accents like wildflowers. Smooth edges, no jagged pixels. No modern high-detail realism.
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

## Editing tips

- **Stay in the same chat** when editing an image. It keeps the design consistent.
- **Change one or two things at a time.** Add: "Keep everything else exactly the same."
- **Never attach old versions of the design.** The AI copies too much from them and undoes later changes.
- **Use Markup** to change one area. Scribble over the area, then describe the change. Add "Change nothing else, and remove the red marks."
- **Know when to stop.** The concept is a guide, not final art. Small fixes can happen later on the 3D model.
- **Make pieces that must match close together.** For a place, first make one target picture of the whole scene (like `art/concepts/prison-yard-target.png`). Fork each new kind of piece off the message that made the target. Pieces that must look alike (like the low wall and the tall wall with the arch) go one after another in the same fork. ChatGPT copies what it can see much better than it follows words. In a separate fork it cannot see the other piece, so the look drifts. And words overcorrect: asking for "clean, smooth" stones gave flat, plastic ones.

## Why some lines are there

- **"Original character":** we take inspiration from other games, but never copy their characters.
- **A-pose:** a standard pose for building 3D models. Arms away from the body make it easier to build and animate.
- **Neutral lighting, plain background:** keeps colors true. The fire's glow comes later, in the game.
