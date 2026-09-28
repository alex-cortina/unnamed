# Prison yard textures

- `ground-grass-chatgpt.png`: the yard's ground (ChatGPT). Made seamless by `make_tile.py`, then its small white and purple flowers painted out by `remove_specks.py` (the user wanted them gone), into `game/assets/textures/prison/ground_grass.png`. 6 m per tile in the game.
- `sandstone-paving-chatgpt.png`: the paths (ChatGPT, made in the walls' fork): rows of sandstone slabs. Made seamless by `make_tile.py --crop-y 17:1170` (cut on two joint lines, so it wraps on a joint), then recoloured to the walls' pale stone by `match_stone.py IN.png game/assets/textures/prison/sandstone_paving_slabs.png game/assets/props/prison/plain_wall.glb OUT.png` (the user's call: the paving had come out more orange than the walls), into `game/assets/textures/prison/sandstone_paving.png`. 4.4 m per tile, laid in world space, rows 0.6 m deep like the wall blocks.
- `flagstones-chatgpt.png`: the old flagstone paths (ChatGPT). No longer used (its game copy is removed).

- `grass-sprites-chatgpt.png`: 6 grass clumps on flat magenta (ChatGPT, in the ground texture's fork). Cut by `blender -b --python cut_sprites.py -- grass-sprites-chatgpt.png game/assets/textures/prison/grass`, into `grass_0.png` to `grass_5.png` (short, medium, tall, white flowers, purple flowers, weeds). In the game they are tinted greener and darker (`GRASS_HEX` in room.gd). Import them with mipmaps on.

- `iron-chatgpt.png`: rusty wrought iron for the gates' bars (ChatGPT, in the walls' fork). Made seamless by `make_tile.py`, into `game/assets/textures/prison/iron.png` (mipmaps on). The gates themselves are built in code (room.gd `_arch_gate`, `_west_gate`): Meshy fuses thin bars into plates.

Make seamless: `blender -b --python make_tile.py -- IN.png OUT.png` (then turn on mipmaps in the game's `.import` file for it).

Slab map: `blender -b --python slab_map.py -- game/assets/textures/prison/sandstone_paving.png game/assets/textures/prison/sandstone_paving_slabs.png --preview P.png` finds each slab (the joint lines) and writes which slab each pixel is on, so the game drops and tints whole slabs at the paths' edges. Check the preview: cracks must not be taken for joints. Import the map with no compression, no mipmaps, `fix_alpha_border` off and `detect_3d/compress_to=0`, so its bytes stay exact.

For rows of slabs or bricks, use `--crop-y Y0:Y1` (two joint lines, in px from the top) instead of the default cross-fade across y: the cross-fade leaves a thin ghost row where the edge rows overlap.
