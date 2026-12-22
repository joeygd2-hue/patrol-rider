---
tags: [external-vault, source]
retrieved: 2026-12-22
---
# Source: Blender Manual (selected chapters)

| | |
|---|---|
| URL | https://docs.blender.org/manual/en/latest/ (source: https://projects.blender.org/blender/blender-manual) |
| Author | Blender Documentation Team |
| Licence | CC BY-SA 4.0 (`LICENSE`). |
| Version | de59faa1dc83f7b4b77b15526fe9d88d8716df5e (2026-12-13), retrieved 2026-12-22 |

**What it is.** The official Blender reference manual.

**What was copied.** 50 chapters converted from reStructuredText to Markdown with pandoc: UV unwrapping (all), edge bevel, mesh normals, cleanup, retopology, mesh structure, modifiers (bevel, decimate, triangulate, weld, mirror, array, solidify, booleans, all normals modifiers incl. Weighted Normal), Cycles baking, Principled BSDF, Bevel shader node, glTF 2.0 add-on, FBX, texture painting, scene units. 152 images from docs.blender.org (downscaled).

**What was left out.** The rest of the manual (about 5,700 files).

**Good for (PATROLRIDER).** Exact meaning of every bake, UV and normals setting used in a game-asset pipeline; glTF channel packing (occlusion R, roughness G, metallic B); tangent-space +Y normal maps.

**Quality caveat.** Reference, not tutorial; Sphinx-only markup (option tables) converts to plain divs.

**Changes made by PATROLRIDER.** Copied Markdown and images only; no scripts, plugins or agent-instruction files (`CLAUDE.md`, `AGENTS.md`); images downscaled/recompressed to keep the repository small. Text otherwise unchanged unless stated above. Index and digests: [[00 Index]].

**Link fixes.** Sphinx cross-references and table-of-contents blocks were reduced to plain text by the RST-to-Markdown conversion (for example a chapter index may just list `introduction.rst seams.rst`); open the chapter files directly or read online.
