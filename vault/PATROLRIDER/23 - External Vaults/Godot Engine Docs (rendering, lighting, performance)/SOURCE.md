---
tags: [external-vault, source]
retrieved: 2026-12-22
---
# Source: Godot Engine Docs (rendering, lighting, performance)

| | |
|---|---|
| URL | https://docs.godotengine.org/en/stable/ (source: https://github.com/godotengine/godot-docs) |
| Author | Juan Linietsky, Ariel Manzur and the Godot community |
| Licence | CC BY 3.0 (`LICENSE.txt`); code samples MIT. |
| Version | a272665d44635ec24da0d73835198b3273c58053 (2026-12-10), retrieved 2026-12-22 |

**What it is.** Official documentation of the Godot engine. Engine-specific, but its rendering chapters are some of the clearest open explanations of game lighting, post-processing, PBR materials and GPU performance, with comparison screenshots.

**What was copied.** 30 pages, converted from reStructuredText to Markdown with pandoc (each page has a header with its source path): environment and post-processing, lights and shadows, standard material, HDR, physical light and camera units, global illumination (all), mesh LOD, occlusion culling, visibility ranges, volumetric fog, decals, rendering limitations, anti-aliasing, resolution scaling, multimesh, performance (general, CPU, GPU, 3D), UI containers/skinning/anchors, multiple resolutions. 210 images (downscaled).

**What was left out.** Everything else (scripting, 2D, editor, class reference).

**Good for (PATROLRIDER).** How tonemapping, glow/bloom, fog (depth, height, sun scatter, aerial perspective), SSAO and exposure interact; why mobile GPUs hate overdraw and dense small geometry; light count limits per mesh; real-world light units.

**Quality caveat.** Godot property names do not exist in Roblox; use it for concepts and look-dev reasoning, then map to Roblox properties.

**Changes made by PATROLRIDER.** Copied Markdown and images only; no scripts, plugins or agent-instruction files (`CLAUDE.md`, `AGENTS.md`); images downscaled/recompressed to keep the repository small. Text otherwise unchanged unless stated above. Index and digests: [[00 Index]].

**Link fixes.** Small score icons in the global illumination comparison were replaced by bold text labels ([good], [average], ...); cross-references to pages we did not copy were simplified by pandoc to plain text.
