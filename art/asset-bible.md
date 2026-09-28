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
| Ivy curtains | from the back walls' tops, 0.75 to 1.35 wide, up to 4.8 long (short over the gate and the doorways); places in `blockout.gd` `_plants` |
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
