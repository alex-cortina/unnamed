# Approved cell wall: reuse inspection

2026-09-28. Read-only inspection authorized by the user. No model exported or modified, no game changes, no Meshy credits spent.

## Source and evidence

- Source: `cell-wall-v2-meshy-4k.glb`, 523,092 triangles, one mesh and one material, existing UVMap.
- Embedded images: 4096×4096 base colour, 2048×2048 packed material map, 4096×4096 normal.
- At a uniform 5.5 m height, bounds are approximately 16.503 m long and 1.221 m deep. Scaling was in memory for inspection only.
- 646 components before welding are import/UV splits, not a kit of loose stones. A temporary 1e-6-distance weld in original imported units produced ONE connected component, with no boundary or nonmanifold edges. No weld was saved to the source.
- Front, back and top renders inspected. All three surfaces are textured. Source has some painted mottling and directional marks itself; reuse preserves that existing appearance rather than removing all surface patterns.

## Potential donor areas

At heights 0.2, 1.1 and 2.2 m, front-to-back ray samples find four masonry spans, roughly x = -8.20 to -5.25, -3.50 to -0.80, 0.82 to 4.15, and 5.75 to 8.22 m. These span limits include door-jamb masonry. They are sampled occupancy, NOT certified clean cut boundaries; safe cuts must follow actual stone joints.

The wall is continuous at sampled heights 3.2–4.4 m. The intact top strip above the arches is shallower than the required 2.2 m wall body, so one horizontal slice cannot produce the intended low wall. Additional lower donor masonry would be necessary.

## Feasibility and limits

Suitable donor masonry exists and its original UVs/textures can be retained. However, this is a fused surface: cutting exposes uncapped cross sections. New visible caps/ends must be patched with compatible source surfaces and checked for texture joins. Repeating one donor section along two walls risks obvious twins; existing detail should be distributed and varied through different source areas and geometry, not colour edits or stone-size changes.

Recommended next step, not yet authorized or built: one short proof section at target height, including a finished top and an exposed end, beside the approved model at equal world scale under identical lighting. Judge seams, stone scale, texture and repeated marks before committing to two complete walls. No guarantee of successful full-wall assembly from inspection alone.

Inspection reports and front/back/top renders are in `C:/Users/User1/.codex/visualizations/2026/09/28/01a0e6eb-5c17-7343-ae36-a76c6d97691b/`, named `cell-wall-reuse-inspection.json`, `cell-wall-reuse-topology.json`, and `cell-wall-reuse-{front,back,top}.png`.
