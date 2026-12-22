---
tags: [external-vault, source]
retrieved: 2026-12-22
---
# Source: Filament PBR Docs (Google)

| | |
|---|---|
| URL | https://google.github.io/filament/Filament.html and https://google.github.io/filament/Materials.html (source: https://github.com/google/filament) |
| Author | Romain Guy, Mathias Agopian and the Filament team (Google) |
| Licence | Apache-2.0 (`LICENSE`). |
| Version | 3cd45c525741b83078ae0559b2ec213b70f60462 (2026-12-19), retrieved 2026-12-22 |

**What it is.** 'Physically Based Rendering in Filament' (about 33,000 words) and the Filament Materials Guide: a complete, expert explanation of real-time PBR, physical light units, exposure and colour temperature, with charts and render comparisons.

**What was copied.** Both Markdeep pages saved as Markdown (scripts and styles removed; LaTeX math kept), 150 referenced images (downscaled).

**What was left out.** The rest of the Filament repository (engine code, samples, API docs).

**Good for (PATROLRIDER).** Authoritative ranges for base colour (non-metals sRGB 50–240, metals 170–255), 4% dielectric reflectance, clear-coat car paint, light units (sun ≈ 100,000 lux), colour temperatures of real lights.

**Quality caveat.** Theory-heavy; Markdeep diagrams and some tables may not render in Obsidian.

**Changes made by PATROLRIDER.** Copied Markdown and images only; no scripts, plugins or agent-instruction files (`CLAUDE.md`, `AGENTS.md`); images downscaled/recompressed to keep the repository small. Text otherwise unchanged unless stated above. Index and digests: [[00 Index]].

**Link fixes.** The cross-link to the Materials guide points to our local copy; the Material Properties PDF link points to google.github.io.
