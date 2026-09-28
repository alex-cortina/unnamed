# Reused cell-wall masonry: south and east foreground walls

2026-09-28. User requested both 40%-height walls built from the existing approved masonry, touched up in Blender and installed. They requested coherent style and avoidance of obvious repeating brick patterns. Installed for play review; final art approval remains with the user.

## Source and construction

- Source preserved: `cell-wall-v2-meshy-4k.glb`.
- Editable Blender master: `reused-front-walls.blend`. Reproducible assembly: `build_reused_front_walls.py`.
- World-scale masters: `front_wall_south_reused-master.glb`, `front_wall_east_reused-master.glb`.
- Game assets: `game/assets/props/prison/front_wall_south_reused.glb` and `front_wall_east_reused.glb`, exported at world size divided by 1.5 for Stage.WORLD_SCALE.
- Reused upper-wall courses preserve real top surfaces and native exposed end posts. Different source extents and opposite visible faces give each side a different silhouette and surface. Lower courses use reordered source masonry. No new image generation, Meshy job, recolouring, or texture repainting.
- Stone size retained; height is reduced by taking fewer courses. Main top varies around 2.2 m, highest surviving stones/posts 2.75 m. South total length 12.253 m; east 12.505 m. Native depth reduced modestly to about 0.9 m body/1.1 m posts. South corner has a local inward extension, total depth about 1.238 m, to meet the existing gate wall without shifting the yard.
- New hidden cut faces capped plane by plane; a narrow deformation blends the lower course into the upper mortar profile. Original UVs remain. Initial cap triangulation and dark seam were caught in Blender renders and repaired before final delivery.
- Each continuous assembly is partitioned into eight stationary sections solely for the existing player-fading effect. No layout gaps introduced at section boundaries. Source mesh detail retained: about 202k triangles south and 217k east including section cuts; not decimated further.

## Verification

- Independently inspected front/back Blender renders and in-game overview, southeast opening, both back-corner connections and both player-occlusion positions.
- Godot imports and strict runtime capture checks passed. Runtime reports correct bounds, eight sections per wall, 4K colour maps, correct fade material and fade AABBs. At either wall's test position, three nearby sections fade while the other five remain solid.
- Embedded base-colour, normal and packed material image hashes match the source byte-for-byte in BOTH exports. This confirms no new texture pattern or recolouring was introduced. Source itself retains its existing painterly marks; this is not a claim that every brick has globally unique detail.
- A few small cropped arch-crown shapes remain at the base, reading as foundation fragments from the game camera. Ground contact and corner coverage checked. No further visual blocker identified in final captures.
- Capture exits with result 0; four renderer null-material messages appear during shutdown, matching the earlier gate-wall capture. No gameplay script errors observed.
- Updated game opened for user review. No Meshy credits spent on this work.

Evidence in `C:/Users/User1/.codex/visualizations/2026/09/28/01a0e6eb-5c17-7343-ae36-a76c6d97691b/`: `reused-front-walls-build.json`, `reused-wall-texture-hashes.json`, `reused-walls-overview.png`, `reused-walls-opening.png`, `reused-walls-south-corner.png`, `reused-walls-east-corner.png`, `reused-walls-south-fade.png`, `reused-walls-east-fade.png` and the capture script/logs.

## Local east-wall colour touch-up — 2026-09-28

User explicitly requested lightening the dark patch at the east wall's top step to match the surrounding stone. This supersedes the no-recolouring preference for this one spot. Emission-only inspection confirmed dark olive pigment in the original base colour at Blender-local X about -3.62, Z 1.84–2.04 (game Z about -6.52).

- `touch_up_east_wall.py` applies a feathered Blender colour-image brush, restricted to the dark olive pigment. Its target colour is sampled from the adjacent stone. Brightness is capped at that sampled stone; fine tonal detail remains. The builder calls the same function to retain the correction on rebuild.
- `front-wall-east-stone-touchup.png` is the separate 4096 × 4096 corrected colour map. About 0.15% of pixels are visibly changed. The original cell-wall textures and the south wall remain untouched.
- Both east-wall GLBs replace only their embedded colour-image buffer. Meshes, UVs, normals, node transforms and other texture buffers match their pre-touch-up versions byte-for-byte. The editable Blender master packs the corrected image too.
- Backups and verification are in the visualization folder under `wall-patch-originals/`, `wall-patch-integrity.json`, and `east-wall-stone-touchup.json`. Before/after game captures use the same camera and lighting. The initial pale spill on adjacent edges was caught and reduced before delivery.
- The initial texture-hash evidence above describes the original assembly. After this user-requested touch-up, the east colour image intentionally differs; its normal and packed material maps still match the source.

## Local east-wall geometry smoothing — 2026-09-28

User then requested buffing down the small rocky lumps in that same join. `smooth_east_wall.py` applies a feathered Blender smoothing brush to the strip, pinning the neighbouring upper block's upright face. A broad first preview was tightened to preserve the block edges. Final movement is limited to 5.5 cm across 2,743 vertices; geometry outside the brush is fixed. The builder applies this after the colour correction.

The east game export, world master and editable Blender file are updated. Verification confirms unchanged UVs and topology, and all three embedded material-image hashes match the immediately preceding version. The source cell wall and south wall are unchanged. Before-edit copies are in `wall-smoothing-originals/` in the visualization folder, with `east-wall-smoothing.json` and `east-wall-smoothing-integrity.json`. The game close-up comparison uses the `east-wall-patch-geom-before-*` and `east-wall-patch-geom-after-*` captures.
