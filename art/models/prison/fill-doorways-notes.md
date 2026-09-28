# Gate wall from the cell wall: where it stands (2026-09-28)

Goal (the user's idea): make the gate wall from the approved cell wall (`cell-wall-v2-meshy-4k.glb`, in the game as
`game/assets/props/prison/cell_wall_v2.glb`): fill its two outer doorways with stone copied from the same wall, then
make the middle doorway into the bigger gate. Nothing here is in the game yet.

## Try 1 (built, the user: "pretty damn close")

`fill_doorways.py` (Blender) fills each doorway course by course: each gap, cut along joints, is filled with whole
stones of the same course from elsewhere in the wall, some from the back face (turned to face front), some from this
face (mirrored), stretched at most 5%. Its plan came from a planner in Claude's scratchpad (`plan_fill.py`, with the
hand-read gap edges and the joint map). The result (not saved in the project) reads as solid wall from a distance.
Close up in flat light it shows three flaws:
1. thin lines through a few stones (a few joints found where there were none);
2. faint level slivers in a few rows (the back's courses sit about 1 mm off the front's);
3. one-sided joints at the jamb edges (wall stones that ended against a jamb or post have no painted border there).

## Try 2 (dead end)

Stricter rules (only joints showing both as a groove and as a dark painted line; gaps ending one stone beyond each
jamb; no stones from beside posts or jambs) left too little stone to borrow: 12 of 36 gaps planned.

## Next (Claude's lean, not yet chosen by the user)

A: try 1 again, fixed: piece ends on the clean joint map from try 2 (fixes 1), the back's stones cut along its own
courses and fitted to the front's (fixes 2), and at the jamb edges pieces that also ended against a post (fixes 3).
B (other option): keep the outer arch rings and wall up only the openings, set back a little (walled-up cells).

Then: the middle doorway made into the gate (about 2.85 m wide, 3.9 m tall at game scale, see `art/asset-bible.md`),
one plain section added for the west wall's 17.7 m, bars built in code, and a check in the game next to the player.

Measurements (wall units, the Meshy model: 2.0 long, 0.667 tall, 1 unit = 5.49 m at 3.66 m tall): front face at
y = -0.050, rings and jambs stand 0.012 proud; doorways' jambs x = -0.7061..-0.3515, -0.1696..0.1711, 0.4298..0.7673;
end posts' inner edges -0.8604, 0.8939; courses about 0.047 tall, at the same heights on both faces within 1 mm.
