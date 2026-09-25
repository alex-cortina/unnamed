# The wanderer model (for Blender)

`wanderer.glb` is the player: the hooded wanderer, model E, standing straight with his arms down.
You can change his **shapes** in Blender. The game then shows your version as **model F**.

The game still gives him his colors, textures and cloth sway. Blender only changes the shapes.

## What is inside

- **Parts** (mesh objects) with plain names: `hood`, `hood_face`, `cape`, `shoulder_cape`,
  `cord_left`, `cord_end_left`, `cord_knot`, `vest`, `belt`, `buckle`, `tunic`,
  `trousers_left`, `shin_left`, `foot_left`, `upper_arm_left`, `forearm_left`, `hand_left`,
  `sword_blade`, and so on. "Left" means *his* left, the fire hand.
- **Joints** (empties, the small crosses), named `joint_...`: `joint_pelvis`, `joint_waist`,
  `joint_hip_left`, `joint_knee_left`, `joint_shoulder_left`, `joint_hand_right`, `joint_sword`, and so on.
  The game bends him at these. Each part hangs under its joint.
- Real size: he is about 1.93 m tall and stands on the ground. He faces the **front view**
  (numpad 1).
- In the rest pose, the sword tip goes a little below the ground. That is fine.

## Open it in Blender

1. **File > New > General.** Delete the cube, camera and light (press A, then X).
2. **File > Import > glTF 2.0 (.glb/.gltf)**, then pick `wanderer.glb`.
3. Keep the default import settings. Check that:
   - **Pack Images** is on.
   - **Merge Vertices** is off.
   - **Shading** is "Use Normal Data".
4. Save your work as `wanderer.blend` in this folder, so you never lose it.

**To see the textures:** click the **Material Preview** button (the round button at the top
right of the 3D view). The pixels are already crisp. If a texture looks blurry, open the
Shading tab, click the texture box, and set its interpolation to **Closest**.

## The rules

1. **Change shapes only.** Pick a part, press **Tab** for Edit Mode, then move points
   (G), turn them (R) or scale them (S). You can also add points if you need them.
2. **Do not rename parts.** The game finds each part by its name.
3. **Do not move, turn, rename or delete the joints** (the `joint_...` crosses).
4. **Do not apply scale** (Ctrl+A). `sword_blade` is scaled flat on purpose.
5. Don't worry about the colors in Blender. The game ignores them for known parts.

If you break a rule, the game does not crash. It shows a warning and does its best:
- A missing part is left out.
- A new part is put on the joint above it in Blender. If it has no joint above it, it goes
  on the joint (or part) its name starts with. A new part named `hand_left_ring` goes on
  the left hand and looks like `hand_left`. If nothing matches, it goes on the waist.
- A copy like `hood.001` looks like the hood.

## Save it back for the game

**File > Export > glTF 2.0 (.glb/.gltf)**, with these settings:

| Section | Setting | Value |
|---|---|---|
| (top) | Format | **glTF Binary (.glb)** |
| Include > Limit to | Selected / Visible / Renderable / Active Collection | all **off** |
| Include > Data | Custom Properties, Cameras, Punctual Lights | **off** |
| Transform | +Y Up | **on** |
| Data > Mesh | Apply Modifiers | **on** |
| Data > Mesh | UVs | **on** |
| Data > Mesh | Normals | **on** |
| Data > Mesh | Tangents | off |
| Data > Mesh > Vertex Color | Use Vertex Color | **Active** (important: the default "Material" loses the cloth sway weights) |
| Data > Mesh > Vertex Color | Export All Vertex Colors | **on** |
| Data > Material | Materials | Export |
| Data > Material | Images | Automatic |
| Animation | Animation | **off** |
| (bottom) | Remember Export Settings | **on** (so you set all this only once) |

Save it over this file: **`C:\dev\unnamed\art\models\wanderer\wanderer.glb`**

## See it in the game

- In the game, press **6** for model F. Press **5** for model E to compare.
- Or start the game with `--variant=f`.
- Press **Tab** to look up close. Use the mouse wheel to zoom, Q/E to go around him, and R/F to tilt.

Model F keeps model E's joints, textures and cloth motion, with your shapes.

## Start over

Warning: this command **overwrites `wanderer.glb`** with the original model E, and your edits are
lost. Only your `wanderer.blend` keeps them.

```
godot --path game -- --export-model --variant=e
```
