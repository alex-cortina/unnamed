# Alien SPELLSWORN title

September 29, 2026. Owner approved the flat alien wordmark, asked to remove the thin
string crossing the W, and place it in the title-screen area shown in
`Screenshot 2026-09-29 141625.png`.

Tool: built-in image generation, image edit with transparent background enabled.
The RGBA result is preserved without pixel edits in
`game/assets/ui/start-menu/spellsworn_alien.png` (2172 x 724).

Source design: `exec-0b28926b-6396-40d7-a865-e378785333fc.png` in this chat's generated
images folder. Selected edited result: `exec-9328b876-8bc2-4196-bb14-3f17aed00e75.png`.
The separate W detail screenshot was the second edit reference.

## Selected edit prompt

Precise edit of Image 1, the approved flat alien SPELLSWORN wordmark. Image 2 is a
detail reference showing the unwanted hair-thin horizontal curved STRING across the
upper valleys of the W. Remove this thin connecting string completely on both sides
of the W's central tall stroke. Leave clean open negative space between the three
upper tips of W. Preserve the rest of the W, all main thick strokes and their shape.

Also remove the black background entirely, producing a genuinely TRANSPARENT ALPHA
background, including all inner holes in letters and spaces between letters. The
wordmark is an in-game overlay: only pale ivory lettering should remain; no black
plaque, no checkerboard baked in.

Preserve the approved alien letter shapes, the crescent inside the O, the detached
diamond flourishes, kerning, exact spelling SPELLSWORN (S P E L L S W O R N), and
single horizontal line. Do not redesign any of the lettering. Use a single even,
flat warm ivory fill similar to #e8ddc2, crisp antialiased contours. No surface
texture, dimensionality, shading, gradients, bevels, shadows or glow. Wide landscape
transparent canvas with the full wordmark and modest clear margins, no clipping of
any tips. Only changes: remove the fine W string, remove black background, enforce
the already-requested flat ivory fill.

## Placement

Image-feature matching locates the owner's crop at (554, 170), size 1631 x 390,
within a 2560 x 1440 game window. The title uses those normalized bounds and retains
the original aspect ratio. Meaningful ink spans (117,116)-(2061,616); the draw region
includes two pixels of padding to preserve antialiased tips. Low-alpha export
pixels outside the lettering do not influence its size.

Verified in native Godot: the title composites cleanly over the painting, without
the W string or a background panel. All 54 existing menu checks passed, including
three window sizes, music looping/fade, repeated Start clicks, opening-cell entry
and audio cleanup. In-game preview: `art/start-menu/preview.png`.

Later owner refinement: horizontal position now centres the visible wordmark precisely
in the window. The crop's original size and vertical position are preserved. Start Game
and Quit now have no visible panels or borders in any button state. The 54 menu checks
still pass after this refinement.
