# Asset bible

How big everything is, where it goes, and how each piece is made, so every piece fits the first time and stays in
scale with the rest. Level 1 (the prison yard) for now; later levels add their own sections.

## Scale

- **The player is the ruler:** the wanderer is **1.85 m** tall. Sizes below are in metres and in players.
- **The world's scale is 1.5** (`Stage.WORLD_SCALE`). The yard is built at the target picture's measured size (11 m
  across), then everything but the player and the creatures is made 1.5 times bigger. "Everything is just really
  giant", like Hades: doors and walls are bigger than a person would need. The sizes below are the final ones, in
  the game (the picture's measured size times 1.5).
- **The camera:** the player is 11% of the screen's height, and the yard fills a 16:9 screen side to side, as the
  target picture fills its frame. Up and down, the camera scrolls a little after the player.
- **One top line for all tall walls:** 4.9 m (3.27 m in the picture), raised blocks and end posts up to 5.5 m.
  Every tall piece must match it, or the walls step up and down where they meet.
- **Front walls are 40% of the back walls,** and fade where they hide the player.

## Creatures

Creatures are not scaled by `Stage.WORLD_SCALE`: like the player, they stay at their own size.

| Piece | Size (m) | In players | Where | Notes |
|---|---|---|---|---|
| **The Shackled** (look test) | 2.4 tall (the model is 1.9 m as built; the game scales it, `shackled.gd` SIZE) | 1.3 tall | Any room; key 2 puts one in front of the player | A heavier enemy. Remodelled 2026-10-07/08 (the user's call: the new concept fits the wanderer's style): concept turnaround `art/concepts/shackled-turnaround.jpg` (views `shackled-front/left/back.png`, made in Nano Banana); Meshy "The Shackled Colossus", 99k faces, 4K colour and normal maps (source files in `art/models/shackled/colossus-meshy/`); rigged by Mixamo from a plain OBJ (Mixamo refused the FBX); built by `art/models/shackled/scripts/build.py`. 2.4 m is a first try (the user's to judge in the game). All his chains rebuilt by `scripts/chains.py` (the user's ask, 2026-10-07: Meshy's chains looked "really messed up"; "grab the chains from our other model"): the chains are found by colour and bump, pressed flat into him, and 166 even links (the old model's: wire 1.6 cm, 5.5 x 9.3 cm, its baked texture `shackled-chain-baked.png`) laid along them, lifted where chains cross; the short chains at his wrists hang new links. The pressed-flat skin under them is laid on a smooth surface (the backward middles of the folds left in it removed) and has its own 2048 px texture: its colour blended in from the skin round it, its grain from a 9 cm square of clean skin on his belly, fading into the old texture at its edge (the user saw it blurry, then streaked and specked, 2026-10-08). His right hand: Mixamo put every finger's bones one digit over (the thumb's on the wrist chain); `scripts/hand.py` puts them back and cleans stray finger weights on both hands; `scripts/fingers.py` fits the four fingers' bones to their skin and turns the thumb across them for his fist. His fingers hold still in his clips but for the punching fist. His textures are painted in the wanderer's style by `scripts/paint_style.py` (the user, 2026-10-08: "make the Shackled look like he belongs with the wanderer"; both use the same shader, so the difference was the textures): fine detail smoothed away, painted-in shading pressed flatter, skin moved to the wanderer's peach, cloth to his olive cape, the chains to dark matte iron, the bumps weaker. His upper body is skinned by Blender's own auto-rig (`scripts/upper_body.py`). Clips: walk (Mixamo "Mutant Walking"), hit ("Standing React Small From Left"), punch ("Right Hook"). |

## Level 1: the prison yard

Two target pictures, the user's call ("the layout of the golden one, but the look of the original"):
- **The look:** `art/concepts/prison-yard-target.png` (the original painting). Its colours, materials and mood: the
  warm-cool contrast (amber sunlight and sky against blue-violet shadows, hills and distance: warm light, cool
  shade), muted olive greens and grey-tan stone, paving broken and fading into grass and dirt, heavy ivy.
- **The layout:** `art/concepts/prison-yard-layout.png` (a paint-over of the blockout from the game camera, framed as
  the game: where everything lands on screen, at the game's scale). Only its layout: its all-golden colours (no cool
  shade), tidy paving and light ivy are not the look. Game metres: x east, z south, y up; the yard's middle at 0.
The yard is 16.5 x 16.5 m (`Stage.HALF` 8.25). The camera looks from the south-east: the west wall is the back left,
the north wall the back right. The blockout (`game/scripts/blockout.gd`) lays every piece out in these places.

### Walls

| Piece | Size (m) | In players | Where | Notes |
|---|---|---|---|---|
| **Cell wall** (done) | 16.5 wide, 5.5 tall (top line 4.9), 1.2 deep | 3 tall | north wall, its front at z = -8.25 | 3 arched doorways at x = -4.65, -0.6, 4.2, each about 1.5 m wide and 3 m tall (1.6 players). They go through: dark cells stand behind. |
| Gate wall | 17.7 long, 5.5 tall (top line 4.9), about 1.1 deep | 3 tall | west wall, x = -8.25 to -9.6 | One round-arched gate in the middle (z = -0.4): opening 2.85 wide, 3.9 tall at the arch top (2.1 players), straight sides to 2.5, a ring of arch stones 0.5 wide. Raised top blocks at z = 6, 3, -0.45, -2.25, -4.8. Iron bars built by Claude, not in the model. Installed for play review 2026-09-28: `game/assets/props/prison/gate_wall_astra.glb`, from `art/models/prison/gate-wall-astra-texture-02.glb`; original 4K colour texture kept. |
| Corner tower | 1.8 x 1.8, 5.9 tall | 3.2 tall | north-west corner | A flat pillar (pilaster) down its yard face. |
| Front walls | Main top about 2.2 tall (40% of 5.5); surviving top stones and end posts up to 2.75. Body about 0.9 thick, end posts about 1.1 | Main wall 1.2 tall; raised stones up to 1.5 | South wall from the west corner to end-post centre x = 2.55; east wall from the north corner to end-post centre z = 2.8; the south-east corner open. Total lengths including posts: about 12.25 south and 12.51 east | User direction 2026-09-28: match the existing stone size and texture, using the approved three-arch cell wall as the primary source. Two distinct Blender assemblies installed for play review: `front_wall_south_reused.glb` and `front_wall_east_reused.glb`. Original 4K maps retained; eight fading sections per side. South joining end extends inward to meet the gate wall. See `models/prison/reused-front-walls-review.md`. |
| Front wall end post | 1.1 x 1.1, 2.75 tall | 1.5 tall | the two open ends, by the south-east opening | Fades too. |

2026-09-28 local exception: at the user's request, the east front wall's dark olive mark at its northern top step
was lightened to match adjacent stone. Its separate 4K colour map is `models/prison/front-wall-east-stone-touchup.png`.
The original source maps, wall geometry and other materials are preserved; details are in the front-wall review.
The user then requested smoothing the small rocky lumps at this join; the east wall now has a local Blender
geometry touch-up there, with its size, UVs and textures retained. See `models/prison/smooth_east_wall.py`.

### Props

| Piece | Size (m) | In players | Where |
|---|---|---|---|
| Broken column | 1.2 across, 1.95 tall, on a plinth 1.6 square and 0.36 tall | 1.05 tall | x 0.1, z -2.1 |
| Fallen column | 3.3 long, 1.05 across, a capital 1.35 across at its north end | 0.6 tall lying | lying north to south, middle x 4.6, z -3.6 |
| Fallen blocks, like steps | 3 blocks, 0.8 to 1.2 | | against the north wall by the tower, x -6.45, z -7.65 |
| Rubble | 24 blocks, 0.3 to 0.9 | | round both columns, along the walls' feet; exact places in `blockout.gd` `_props` |

### Ground

| Piece | Where |
|---|---|
| Paving | a path from the cells south across the yard (2.4 wide); one from the gate east to it (2.55 wide); one east to the east wall (2.1 wide); a square round the broken column; a step before each cell door. Exact places in `blockout.gd`. |
| Bare dirt | a few patches: bottom middle, by the east cell, south-west, by the fallen column's foot |

### Plants

| Piece | Where |
|---|---|
| Ivy curtains | from the back walls' tops, 0.75 to 1.35 wide, up to 4.8 long (short over the gate and the doorways); places in `blockout.gd` `_ivy_cards` |
| Ivy top mats | on the walls' tops, over each group of curtains and in short sprigs between; 0.6 to 2.0 long, about 0.2 to 0.6 wide, folding a little over the front edge. Three painted mats (`ivy-mats.png`, cut by `cut_ivy_mats.py`). Places in `blockout.gd` `_ivy_mats`. On the near walls they fade with the wall piece under them |
| Bushes and tufts | thick along the west wall's foot, in the north-east and south-east corners, along the south edge, round both columns |
| Flowers | white and purple, in about half the tufts |
| Trees | outside only: tall and dark behind the back walls; lower in front, their crowns just over the front walls |

## How a piece is made

1. **Its size first.** The piece has its row in the tables above, in metres and in players, before its prompt.
2. **ChatGPT concept.** Fork from the approved piece of its family (the cell wall, for walls), as a sibling: never
   chained off the last new piece. Use the style block and the piece's proportions from its row. One piece per
   image. Check with 1 image, then make 3.
3. **Pick.** The user squints; Claude compares with the approved pieces and the target: block size, moss, color,
   and the proportions measured against the row. The whole family's set is checked together before any Meshy.
4. **Meshy shape.** High Detail, Meshy 7.1, Ultra, Texture off, Image Enhancement off, the highest triangle count
   offered. 4 tries, saved as `shape-1.glb` to `shape-4.glb` (check each is really new). Claude renders and scores.
5. **Meshy texture.** The winning shape, textured at 4K from the same concept image. 4 tries, saved as `tex-1.glb`
   to `tex-4.glb`. Claude scores them. No recolouring afterwards: the colour comes from the concept.
6. **Fit.** Claude runs `art/models/prison/fit_piece.py` with the piece's height from its row, down to about 150k
   triangles, the texture kept. It keeps the original in `art/models/...`.
7. **Check in the game,** next to the player and the pieces beside it, from the game camera, and against the target
   picture, and for twins (below). It is done only then.

## No twins

Visible repetition is the surest sign of cheap or AI-made art: the eye catches the same stone or bush twice at once.
(The user: "it comes from people copy-pasting shit. I can tell the most.")

- **Big pieces the eye rests on are made once per scene:** each wall, the gate, the tower, each column. Never the
  same model twice in one scene, not even flipped. Both front walls, say, are separate pieces (or cut from different
  stretches of one), in the same stone.
- **Small things may repeat, never as identical twins:** rubble, grass, flowers, ivy. Every copy is flipped, turned,
  resized, tilted or partly buried, so no two read the same.
- **Checked every time:** before a piece is done, Claude looks at a game screenshot for any repeat the eye could
  catch, and fixes it before calling it done.


## Level 3: Ember Cloister style study (September 29, 2026)

User requested the approved interactive Ember Cloister room as a third L-key destination.
This is an isolated style study; the prison yard's art direction is unchanged.
Target: `art/concepts/ember-cloister-target.png`; editable source: `art/cloister/ember-cloister.html`.
The exact procedural meshes are exported to GLB; Godot supplies the game's player, combat,
lighting pipeline, portal shader, animated fire and sparks. Dimensions below include the 1.2 fitting scale.

| Piece | Size (m) | In players (1.85 m) | Place / construction |
|---|---|---|---|
| Courtyard foundation | 16.56 x 14.28, 1.5 deep | 8.95 x 7.72 across | Beveled stone plinth, floor at player ground height |
| Back and west walls | about 4.8 high, 0.78 thick | 2.6 tall | Individually varied beveled masonry; front and east open |
| Shrine arch | about 3.8 wide, 5.1 tall | 2.05 x 2.76 | Back wall, cyan portal and inset runes |
| Columns | 1.25-square bases; 1.5–3.2 tall | 0.68 wide; 0.8–1.7 tall | Three standing/stump variants and a fallen column |
| Floor medallion | 4.18 diameter | 2.26 across | Sun emblem with brass rings at the room center |
| Foliage | ferns 0.5–1.0; tree about 5.5 tall | 0.27–0.54; tree 3 tall | Diamond leaves, amber canopy, wall vines, moss and mushrooms |
| Braziers | 0.84 diameter, fire to about 2.4 | 0.45 across, 1.3 tall | Two at shrine, one beside west wall; flame and ember animation |
| Urns, coffer, altar, rubble | 0.3–1.7 across | 0.16–0.92 across | Same limited stone, brass, wood and terracotta palette |

Controls remain the game's controls. L cycles prison yard, desert, cloister; `--cloister` starts
at the study directly. Export script: `art/cloister/export-cloister.mjs` (Three.js 0.170.0).

## Level 4: low-poly square prison study — September 29, 2026

The owner requested a square prison level in the original Cloister's restrained low-poly style.
Separate fourth L-key destination; existing rooms remain available. Whole-scene reference:
`art/concepts/low-poly-prison-target.png`. Build and check a square blockout before finishing geometry.

| Piece | Size (m) | In players (1.85 m) | Placement / construction |
|---|---|---|---|
| Square foundation / tiled yard | 16.5 x 16.5, 1.0 deep | 8.92 across | Flat walkable square, bevelled plinth, slate tiles |
| North / west walls | 3.8 high, 0.7 thick | 2.05 tall | Chunky grey-green masonry, capstones and irregular piers |
| South / east cutaway walls | 1.0 high, 0.7 thick | 0.54 tall | Low wall perimeter for player visibility |
| Barred gate | opening 3.0 wide x 3.8 high | 1.62 x 2.05 | North centre; stone arch and dark iron portcullis, closed for this study |
| Two barred cell fronts | 2.4 wide x 2.5 high | 1.30 x 1.35 | West wall recesses; bars, stone arches and dark recesses |
| Wall torches | flame about 0.6 high | 0.32 tall | Four iron sconces; warm fire contrasting with cool stone |
| Crates / barrels | 0.7–1.2 wide, 0.8–1.1 high | 0.38–0.65 wide | Edge clusters with collision boxes, leaving centre open |
| Floor drain / moss / rubble | drain 1.0 square, loose stones 0.15–0.35 | drain 0.54 | Small central drain; restrained corner dressing |

Broad facets and existing Cloister-like material colors; no photographic textures or intricate carving.
Square-prison validation: blockout and final room checked from the native gameplay camera.
Final capture: `art/low-poly-prison/gameplay.png`. Model: 26,675 triangles, 12 static material
batches, 12 animated flame meshes; four torch lights. Eight stage switches passed, including
key releases/repeats, movement, sword/rock/dodge inputs, animated flames, prop collisions,
and square bounds including long-frame containment. Existing renderer shutdown and prison-yard
ivy warnings also occur in the earlier levels; this pass does not change those systems.
L order: original yard → desert → Cloister → square prison → original yard.
Direct launch: `--prison-square`. Editable generator: `art/low-poly-prison/build-prison.mjs`.
The concept was generated with built-in image_gen; exact prompt in `art/low-poly-prison/reference-prompt.txt`.

Square prison orientation (owner, September 29): rotate the whole scene 90 degrees counterclockwise as viewed from above. Stage yaw is +PI/2; art, lights and fire inherit it. Prop collision rectangles are transformed into world x/z. The square perimeter and gameplay camera are unchanged. Generator/layout coordinates remain room-local.

### Playable starting cell — September 29, 2026

Owner: the player starts inside a prison cell. Use the large barred arch as the back of
an open-roof cell projecting into the yard. Preserve the square footprint and current rotation.

| Piece | Size (m) | In players | Placement / construction |
|---|---|---|---|
| Starting cell | 3.6 wide x 3.3 deep | 1.95 x 1.78 | Room-local x +/-1.8, z -7.35 to -4.05, beneath the large arch |
| Side walls / barred front | walls 1.15 high; bars 2.2 high | 0.62 / 1.19 tall | Low sides retain sight of the player; central 1.4 m doorway and open hinged gate |
| Sleeping cot | 0.7 x 1.55, 0.42 high | 0.38 x 0.84 | Left interior side; wood frame and muted cloth, collision footprint |
| Player spawn | local (0, 0, -5.8) | — | Rotated with the room; clear route straight through the open doorway into the yard |
Starting-cell validation: verified spawn at world (-5.8, 0, 0), visible player in the gameplay camera, and actual movement inputs through the open door. Eight level switches, movement/combat, bounds, and prop collision checks passed. Final room mesh is 28,503 triangles with the same 12 static batches.

### Correction: cell outside the courtyard — September 29, 2026

The owner clarified that the starting cell is a separate room beyond the front-right gate
shown in Screenshot 2026-09-29 120105.png. This supersedes the interior-cell layout above.
Remove the interior enclosure entirely. The referenced gate is the west-wall opening at
room-local z=2.25, which is world (2.25, 0, 7.75) after the quarter-turn.

| Piece | Size (m) | In players | Placement / construction |
|---|---|---|---|
| Exterior cell foundation | 4.8 x 4.8 | 2.59 across | World centre (2.25, 0, 10.25), attached beyond the existing wall |
| Cell walls | west 2.6 high; front/right 1.0 | 1.41 / 0.54 tall | Same bevelled masonry; open roof and camera-side cutaway |
| Connecting gate | existing 2.4 m opening | 1.30 wide | Swing the existing gate open into the new cell; remove dark recess backing |
| Cot, bowl, torch | cot 0.7 x 1.55 | 0.38 x 0.84 | Inside the exterior room; existing low-poly palette |
| Spawn / path | world (2.25, 0, 10.75) | — | Walk north through the gate to the courtyard; camera follows across the boundary |
Exterior-cell verification: native gameplay preview updated in `art/low-poly-prison/gameplay.png`.
Verified exact exterior spawn, walking through the selected gate in both directions, dodging
through the doorway, blocked movement beside the opening and at the cell's back wall, camera
follow, projectile travel outside the former yard limit, and eight switches across all four stages.
The finished model is 29,596 triangles / 12 static material batches, with five animated torches.
### First spell reward: Earth crystal — September 29, 2026

Owner requested a nearby E interaction that opens one spell choice: the existing Rock Throw.
Target: `art/concepts/earth-crystal-target.svg`; use simple ochre/olive facets and a soft glow.

| Piece | Size (m) | In players | Placement / construction |
|---|---|---|---|
| Earth crystal | about 0.65 wide x 1.2 tall | 0.35 x 0.65 | Floating above a small stone base at the courtyard centre; faceted pointed prism |
| Pickup reach | 1.8 m radius | 0.97 | E prompt appears nearby; selecting Rock Throw consumes the crystal and enables right-click |

This prison run begins without Rock Throw. Other test levels retain their existing spell access.
Spell selection pauses gameplay; Back/Escape cancels without consuming the crystal. Reloading the
prison stage starts a fresh test run with its crystal and locked spell again.

Verified in-game next to the player: `art/low-poly-prison/earth-crystal-gameplay.png` and
`art/low-poly-prison/earth-spell-menu.png`. Pickup tests pass for distance, held/released E,
inspect mode, movement while opening, paused selection, cancellation, a real mouse click,
repeated claims, the existing right-click projectile, and a fresh-run reset.

## Opening cell block — September 29, 2026

Owner asked for a new playable level closely matching the supplied Spellsworn concepts.
Primary whole-scene target: opening-cell-block panel (upper left) in
`art/opening-cell-block/references/spellsworn-concept-2.png`. Concept 1 supplies additional
cell and prop details; concept 4 supplies stone wear. The enemy sheet is reference only.
This is a fifth L-key destination, with the existing player and combat. Start in the left
cell, whose open gate connects to the main hall. Check a measured blockout from the game
camera before replacing it with finished pieces.

| Piece | Size (m) | In players (1.85 m) | Placement / construction |
|---|---|---|---|
| Foundation / worn paving | 17 x 15; 0.8 deep | 9.19 x 8.11 across | Raised dark stone base, irregular chipped polygon paving; floor y=0 |
| Outer masonry | 4.3 high, 0.75 thick | 2.32 high | Cool slate-grey staggered chamfered blocks, cracked faces; front/right cut to about 1.3 m |
| Three cell fronts | 5.15 wide bays; opening 2.0 x 3.15 | 2.78 wide; 1.70 door height | Front z=-3.55; centres x=-5.15, 0, 5.15; wedge-stone arches, iron bars, rivets, locks |
| Cell interiors / partitions | 3.0 deep; partitions 0.55 thick | 1.62 deep | Separate north cells; start near the open left gate at (-5.35, 0, -4.25), clear of the banner in the camera view |
| Foreground barred cell | 4.4 x 5.0 | 2.38 x 2.70 | Right side; cutaway outer wall, bars on hall-facing partition |
| Stone piers / cornices | 0.95 square, up to 4.6 high | 0.51 wide, 2.49 high | Ends of walls and cell divisions; chipped caps and stepped bases |
| Sconces / braziers | fire 0.5–0.75 tall; stands 1.5–2.0 high | 0.27–0.41 flames | Amber animated flame clusters, iron baskets, cool room fill |
| Benches / straw pallet | bench 2.2 x 0.55; bed 0.8 x 1.9 | 1.19 x 0.30; 0.43 x 1.03 | West hall, rear cell and starting-cell corner; worn wood and straw |
| Crates / barrels / bowl | 0.4–1.1 across | 0.22–0.59 | Edge clusters, iron hoops and planks; collision for substantial props |
| Torn banners / glyphs | 0.85 wide x 2.2 tall | 0.46 x 1.19 | Muted rust cloth, ragged silhouette and ochre geometric marks on cell-front piers |
| Chains / shackles / rubble / moss | links 0.08–0.14; stones 0.1–0.4 | small dressing | Restrained perimeter dressing, leaving the walking route clear |

Art is generated as fitted 3D geometry with flat facets, local wear and stone colour variation.
Torch lighting, shadow contrast and the isometric framing are checked against the supplied image.

Finished playable study: `art/opening-cell-block/gameplay.png`; opening view in
`art/opening-cell-block/spawn.png`; checked blockout in `art/opening-cell-block/blockout.png`.
Editable source: `art/opening-cell-block/build-cell-block.mjs` and `props.mjs`.
The exported room has 118,694 triangles, 36 static batches, eight torch positions,
40 animated flame meshes and 48 drifting embers. Worn stone uses vertex colours plus
subtle material mottling; the tall cell fronts fade locally where they cover the player.
A small light affects only the character, preserving dark room shadows.

Native verification passed 125 checks: starting cell, walking out and returning, dodge
through the doorway, 33 obstacle-face sweeps, long moves, projectile bounds, wall fading,
fire/ember animation, and the five-level cycle with repeated combat and movement input.
Existing original-yard ivy and renderer shutdown warnings remain outside this level change.
L order: original yard → desert → Cloister → square prison → opening cell block → original yard.
Direct launch: `--cell-block`; layout preview: `--cell-block-blockout`.

## Spellsworn start menu — September 29, 2026

Owner requested concept 4 as the start-menu background, the Spellsworn title from the
concepts at the very top, and Downloads/The Forest Prison.m4a as menu music.

| Piece | Size / placement | Construction |
|---|---|---|
| Menu painting | Full window, original 1672 x 941 aspect | Original concept-4 PNG, aspect-preserving cover |
| SPELLSWORN wordmark | Owner's cropped upper scene area, responsive width | Flat ivory alien lettering on transparent PNG; crescent in the O; W string removed |
| Menu actions | Bottom centre | Start Game enters Level 1's exterior prison cell; Quit closes game |
| SPELLSWORN main-menu score | Menu only; looping | Converted directly from main-menu-spell-sworn.m4a to Vorbis, fade on Start |

Target composition comes from the user's attached concepts. The approved alien title uses
a transparent image; controls remain native UI. Both scale with the window.

Menu verification: 68 native checks passed for the artwork, controls at 800×600,
1280×720 and 1920×1080, audio playback and end-to-start looping, mute without changing
the game's master audio, mouse release activation, repeated Start presses, music fade,
opening-cell-block entry and audio cleanup. Preview: `art/start-menu/preview.png`.
Font licence: `game/assets/fonts/cinzel/OFL.txt`; music provenance: `art/start-menu/audio-source.md`.
Default game launch now uses `start_menu.tscn`; explicit level/demo launch flags bypass it.

Owner refinement: remove the Act I / Forest Prison subtitle and the bottom-left music
button. Keep the SPELLSWORN title, Start Game, Quit, and automatic background music.

### Alien title lettering — September 29, 2026

Owner selected the flat ivory alien SPELLSWORN concept, with the thin string across the
W removed. Target placement is the upper scene band in Screenshot 2026-09-29 141625.png.

| Piece | Size / placement | Construction |
|---|---|---|
| Alien SPELLSWORN wordmark | Crop (554, 170, 1631, 390) within the 2560 x 1440 menu; preserve letter proportions | Transparent flat-ivory raster from the approved concept; image-tool edit removes the W string; replaces the serif title |

Asset: `game/assets/ui/start-menu/spellsworn_alien.png`. Drawing uses the visible ink region
with two pixels of edge padding, centred inside the requested crop. Provenance and the
selected image-edit prompt: `art/start-menu/wordmark-source.md`.

Owner refinement: centre the visible title horizontally in the window, preserving its
cropped size and vertical position. Start Game and Quit are text-only buttons in every
state; hover and focus brighten the lettering without drawing boxes or borders.

Owner refinement: Start Game and Quit use Figtree Regular at the same 22 px size.
The proposed arch removal and alien button lettering were cancelled before execution.

Owner refinement: replace the Forest Prison menu track with `main-menu-spell-sworn.m4a`
from the project folder. The title music still loops and fades out when starting a run.

## Playable prison opening — September 29, 2026

Owner selected Screenshot 2026-09-29 162954.png as Level 1's starting view: the existing
square prison's exterior cell. Start Game begins there. The Earth crystal sits ahead
of the player toward the open cell door. Clicking the large gate across the yard enters
Level 2, a copy of the square with its cells removed and large gates at opposite ends.
Use the existing kit, palette, rotation, paving and props. Check a derived blockout first.

| Piece | Size / placement | Construction |
|---|---|---|
| Level 1 starting cell | Existing world spawn (2.25, 0, 10.75) | Existing exterior cell, no art changes |
| Earth crystal | World (2.25, 0, 9.05), 1.7 m ahead | Existing crystal and E / Rock Throw selection |
| Level 1 exit | Local (0, 0, -7.29), width 3 m, height 3.5 m | Existing large barred arch becomes clickable |
| Level 2 square | 16.5 x 16.5 m, existing quarter-turn | Copy existing paving/props, remove exterior cell and both cell openings |
| Level 2 gates | Local z = -7.29 and +7.29; 3 m wide, 3.5 m high | Reuse large barred arch at both ends; entry gate open; north gate closed for later development |

The lower entry gate returns to Level 1. Carry learned Rock Throw and current health
through gate transitions; a consumed crystal stays consumed. Starting a new game resets them.

Level 2 uses `prison_gate_hall.glb`: 27,265 triangles, 12 static material batches,
six sconces, 18 animated flames and 24 embers. Entry spawn is world (4, 0, 0), clear
of the foreground gate's silhouette. The north gate is scenery until a later room is built.
Blockout: `art/low-poly-prison/gate-hall-blockout.png`.
Playable views: `art/low-poly-prison/level-1-start.png`, `level-2-entry.png`, and
`level-2-gate-hall.png` in that same directory. L still cycles all older studies and
now includes the two-gate room. Direct development launch: `--gate-hall`.

Verified in native Godot: 37 progression checks, 54 menu checks, the complete Earth
pickup/casting test, and 129 existing opening-cell / six-stage-cycle checks passed.
Checks include repeated clicks while moving, release-only clicks, paused/dead/inspect
guards, skipped and claimed crystals, round trips, fresh-run reset and long movement
at the new room's boundaries. The existing renderer shutdown material warnings remain.

## Elemental reward crystals — September 29, 2026

Target: the existing Earth crystal pickup, with the user's Magicka element reference
(Screenshot 2026-09-29 192153.png) defining the element identities and colors.
Reuse the approved faceted crystal mesh and pedestal. All gems are 0.56 m wide,
1.21 m tall (0.65 players); hover center 1.08 m. Reward position: room center (0,0,0).

| Piece | Size / placement | Construction |
|---|---|---|
| Fire crystal | Shared reward size, room center | Existing gem, orange-red emission and sparks |
| Water crystal | Shared reward size, room center | Existing gem, deep blue emission and drifting motes |
| Cold crystal | Shared reward size, room center | Existing gem, ice cyan emission and drifting motes |
| Lightning crystal | Shared reward size, room center | Existing gem, violet emission and sparks |
| Life crystal | Shared reward size, room center | Existing gem, green emission and drifting motes |
| Holy crystal | Shared reward size, room center | Existing gem, warm ivory-gold emission and drifting motes |

Spell and enchantment VFX reuse the game's fire particles, faceted motes, and expanding
rings. These are the first playable effects, sized to the existing 1.85 m player.

The first playable reward pass uses one uniformly random element per cleared room.
E opens three choices: spell, weapon enchantment, or dash. A choice replaces that slot;
repeat choices strengthen that ability by 25% per rank. Slots/ranks persist through
room transitions and reset on Restart. For this first pass, collecting the reward
unlocks the exit. The original Earth crystal remains at the initial cell spawn.

Definitions and choice text: `game/scripts/element_catalog.gd`. Combat, mana and VFX:
`game/scripts/elemental_abilities.gd`. Fireball reuses Caster/Effects; other elements
reuse pooled faceted particles and rings. Wet doubles lightning damage, wet + cold
freezes, fire burns and thaws, and water extinguishes burning.

Visual checks: `art/low-poly-prison/element-crystal-family.png`, `reward-fire.png`
and the other five `reward-*.png` menus; `element-fireball-charge.png`,
`element-flame-blade.png`, `element-flame-dash.png`.
Native validation passed: 85 elemental reward/ability checks, 14 real-input/VFX
checks, and the original Earth pickup UI/cast regression. Seven-room progression
passed 695 checks; Game Over/restart passed 59 headless checks. Existing renderer
material teardown warnings remain. Balance and effects are the initial playable pass.

## Element crystals — September 29, 2026

The pickups for each element, like Hades' boons: one family, each with its own colour and emblem.
Target: `art/concepts/element-crystals.png` (the user's pick, "Elemental Relics": no bases, each floating with small
shards round it; the earlier sheet, with stone bases: `element-crystals-first-sheet.png`). Built by Astra (no Meshy).
Colours: `ElementCatalog.COLORS`; arcane, ice and poison are new (the sheet: crimson, clear blue-white, acid
yellow-green). Mist (cold), glow and any light around them are game effects (Claude), not modelled.

| Piece | Size (m) | In players | Placement / construction |
|---|---|---|---|
| Crystal (each of the 10) | about 0.65 wide x 1.2 tall, floating about 0.4 over the floor | 0.35 x 0.65 | As the Earth crystal: at a reward spot, E to take it |
| Floating shards (each) | 4 to 8 small shards, about 0.1 to 0.2 tall, round each crystal | 0.05 to 0.1 | Separate pieces, so the game can make them orbit and bob |
| Earth | about 0.75 wide x 1.2 tall | 0.4 x 0.65 | A rough dark rock with glowing ochre cracks, not a crystal |
| Ice | about 0.9 wide x 1.2 tall | 0.5 x 0.65 | A cluster of spiky shards, not one crystal |
| Glow under it | about 1.2 across | 0.65 | A soft pool of its colour on the floor: a game effect, not modelled |

Model replacement implemented from this target: `art/models/element-crystals/element_crystals.blend`
contains all ten pieces; `build.py` is the reproducible Blender construction source. Individual
runtime GLBs live in `game/assets/props/element-crystals/`. Each has a stationary segmented
basalt/bronze base and an independent hovering Gem, with raised emissive geometry for its emblem.
Earth has a fractured stone shell and flakes; Ice has a central crystal and eight angled shards.
Actual pedestal diameter is about 0.84 m including chipped edges. Gem center is 1.02 m,
height about 1.2 m, overall height about 1.62 m (0.88 players), with a 0.13 m hover gap.
The ordinary crystals are about 0.65 m wide; Earth about 0.8 m; Ice about 0.65 m across.

`EarthCrystal` imports the selected model, fits its materials to the existing game lighting,
and adds a small colored light plus gentle bob/rock motion. The emblem faces the default camera.
The initial Earth pickup and all six active reward elements now use these models. Arcane,
Ice and Poison have finished model assets but are not added to the reward pool or ability list.
These are faceted models with material colors, not baked copies of the concept's painted textures.

Checked all ten imports and hover pivots in native Godot and captured each beside the player.
Views: `art/models/element-crystals/earth-in-cell.png`, `family-in-game.png`, and `*-detail.png`.
The 79 elemental reward checks passed, as did the native Earth interaction test (range,
held/released E, cancel/reopen, one-time claim, real menu click, casting and reset). Existing
renderer teardown material warnings remain. Owner edits to Main/enemy bars were preserved.

Icon cleanup: `art/models/element-crystals/clean_icons.py` replaces only the emblem
faces in the Blender source and GLBs. Smooth planar outlines replace the old tubes;
Fire and Poison have actual cutouts, Water a curled wave, Life curved leaves, Holy
a solid sun, and Arcane three pointed loops. Stroke weights and spacing are unified.
Full rebuilds apply this finishing pass automatically. All ten models were reimported
and visually checked in Godot, both close up and beside the player; preview checks passed.

## Elemental relics replacement — September 29, 2026

Owner approved modelling the new concept sheet `art/concepts/elemental-relics-target.png`.
Target is the new rough, asymmetric mineral family on square sandstone plinths, with
smaller inset elemental runes, warm prison lighting and restrained glow. This supersedes
the oval jewels, large flat emblems and round bronze/basalt bases. Keep existing pickup
positions, E interaction, active elements and abilities.

| Piece | Size (metres / players) | Placement / construction |
|---|---|---|
| Shared broken sandstone base | 0.95 x 0.8 x 0.27 / 0.51 x 0.43 x 0.15 players | Existing pickup locations; irregular fitted blocks and small edge chips in Blender |
| Earth | 0.64 x 1.2 high / 0.35 x 0.65 players | Rough ochre asymmetric rock, amber seams, small mountain rune |
| Fire | 0.60 x 1.2 high / 0.32 x 0.65 players | Rust-orange narrow shard with side splinters and flame rune |
| Water | 0.60 x 1.2 high / 0.32 x 0.65 players | Leaning deep-blue mineral, small curled wave incision |
| Cold | 0.62 x 1.2 high / 0.34 x 0.65 players | Broad pale-blue broken shard with six-arm snowflake |
| Lightning | 0.68 x 1.2 high / 0.37 x 0.65 players | Split violet mineral, bright zigzag in the opening |
| Life | 0.62 x 1.2 high / 0.34 x 0.65 players | Olive-green rough stone, twin-leaf rune and moss patches |
| Holy | 0.62 x 1.2 high / 0.34 x 0.65 players | Warm ivory asymmetric mineral with recessed sun |
| Arcane | 0.62 x 1.2 high / 0.34 x 0.65 players | Crimson mineral, small three-loop rune |
| Ice | 0.74 x 1.2 high / 0.40 x 0.65 players | Five broad angular blue shards, central diamond rune |
| Poison | 0.62 x 1.2 high / 0.34 x 0.65 players | Olive-yellow mineral with droplet rune and sparse moss |

Gem center stays 1.02 m above ground. Satellite fragments belong to the hovering mineral,
not the base. Inspect Earth in its cell first and each model beside the 1.85 m player.

### Floating revision (supersedes the sandstone-base specification)

Owner selected the final clean Poison sheet and requested modelling it into the game.
Exact target: `art/concepts/elemental-relics-floating-approved.png`. There are NO bases.
Keep the above mineral sizes and 1.02 m hover center; remove the physical plinth entirely.
Each mineral has its own small orbiting/floating shards and a soft element-colored ground
light. Poison is sulfur/acid yellow-green with NO moss or dark patch. Life retains its
olive color and moss. Main silhouettes, smaller luminous runes and irregular facets are
matched to this sheet. Existing initial pickup and six-element reward pool stay the same.

### Floating implementation — September 30, 2026 (art review pending)

All ten models are in `game/assets/props/element-crystals/`. Source is
`art/models/element-crystals/floating_relics_textured.blend`, with its concept texture
packed into the file and embedded in each GLB. Rebuild geometry with
`build_floating_relics.py`, then finish with `texture_floating_relics.py`.
These supersede the older pedestal generator and icon cleanup scripts.

The meshes have real thickness, asymmetric outlines, facets and separate floating shards.
The concept's painted colors and emblems are projected onto their front faces; rear faces
retain shaded mineral materials. Runtime adds gentle bobbing, restrained rocking and a
soft ground glow. No stone base remains. Initial Earth and six active reward elements
use them; Arcane, Ice and Poison remain available art without new gameplay abilities.

Validation: all ten imported models passed pivot, no-base, fragment count and bounded
animation checks at 0.016, 0.1, 1 and 10 second steps. All 79 reward checks passed.
Native Earth pickup passed range, held/released E, cancel/reopen, UI selection, one-time
claim, casting and reset. Existing renderer material cleanup warnings remain.

Visual limitation: projected textures are soft at close range, and some outline regions
catch the concept background, especially Holy and Ice. Two shader cleanup attempts failed
to improve this clearly; reverted those attempts and paused further art refinement under
the project's stop rule. Do not mark the visual match approved. A next pass should use
proper per-piece UVs and separate mineral/rune textures rather than shader edge patching.
Current in-game review images: `earth-in-cell.png`, `family-in-game.png`, `*-detail.png`
in the model source folder. Main/enemy-bar owner edits were preserved.

### Second surface pass — September 30, 2026

Owner explicitly requested flat facet colors instead of concept projection, using
`art/concepts/element-crystals.png` for the emblems. Preserve existing mineral geometry,
dimensions, pickup positions and floating fragments. Use `ElementCatalog.COLORS` for
the seven active elements; retain the existing Arcane/Ice/Poison art colors. Earth is
muted craggy rock with ochre luminous cracks; Life uses the catalog's fresh green.

| Piece | Size / placement | Construction |
|---|---|---|
| Emblem (each element) | About 0.3 m wide; on front of existing mineral | Separate flat emissive mesh, exported as `Emblem`, no image texture |
| Floating fragments | Existing dimensions and positions | Existing meshes, exported as `Shard_0`, `Shard_1`, etc.; flat mineral palette |
| Earth cracks | Narrow seams on existing rock surface | Separate ochre emissive geometry following the craggy facets |

Emblems: mountain, flame, wave, snowflake, bolt, sprout, sun, three-loop knot,
diamond and drop, in sheet order. No ability or reward-pool changes in this pass.

### Meshy gift integration — September 30, 2026

Owner supplied `Meshy_AI_Spellsworn_Elemental__0930072307_texture.glb` and approved
putting all ten into the game. This supersedes the procedural flat-color surfaces.
Preserve the supplied painted textures and geometry. Split the two-row sheet into
individual elements, each with a 1.22 m main mineral and a 1.02 m hover pivot, at the
existing pickup positions. Retain uniform proportions. Large side formations stay
with the body; small disconnected fragments become `Shard_N` children of `Gem`.
Meshy's emblems are part of its textured mineral, not separate emblem geometry.
All ten assets are installed; the existing seven gameplay elements keep their abilities.
Arcane/Ice/Poison remain art assets, without introducing new abilities in this import.
Textures are shared between ten `.gltf` scenes to avoid ten copies of the same atlas.

Installed under `game/assets/props/element-crystals/meshy/`; `EarthCrystal` now loads
these scenes. Rebuild with `art/models/element-crystals/import_meshy_relics.py` from
the preserved `meshy-source.glb`. Editable source: `meshy_relics.blend` in that folder.
The procedural `.glb` assets and sources are retained as the previous version.
The original supplied file is unchanged. Models retain 22k–32k triangles apiece,
their color and normal textures, and 2–7 independent shards. Runtime keeps their
gentle bob/rock motion and ground glow. A dedicated mineral material adds a small
paint-colored fill and softens the normal-map strength for the game's lighting.

Verified all ten beside the player with the game camera. Import, texture presence,
named shards, hover pivots and bounded animation checks passed. All 79 elemental
reward checks passed; native Earth pickup passed range, held/released E, cancel,
real UI selection, one-time claim, cast and reset. Existing renderer material
cleanup warnings remain. The latest family and close-up captures are saved in
`art/models/element-crystals/`. Owner Main/enemy-bar edits were preserved.
