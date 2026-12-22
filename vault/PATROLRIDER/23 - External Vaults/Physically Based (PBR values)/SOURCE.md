---
tags: [external-vault, source]
retrieved: 2026-12-22
---
# Source: Physically Based (PBR values)

| | |
|---|---|
| URL | https://github.com/AntonPalmqvist/physically-based (API: https://api.physicallybased.info/v2) |
| Author | Anton Palmqvist and contributors |
| Licence | CC0 1.0 (`LICENSE`). |
| Version | bed520ab9800de4fc9800304f6557f85ce788e69 (data header 'updated 202611031901'), retrieved 2026-12-22 |

**What it is.** A community database of measured physically based values for CG artists: 122 materials (base colour, metalness, roughness, IOR, references) and 25 light sources (colour temperature, intensity).

**What was copied.** `materials.json` and `lightsources.json` (v2) plus two tables we generated from them: `Materials Table.md` and `Light Sources Table.md` (linear colours converted to 8-bit sRGB).

**What was left out.** Cameras data, website code.

**Good for (PATROLRIDER).** Ready-to-type colours: fresh asphalt sRGB (58,57,56), tyre (42,42,42), concrete (189,189,189), brick, grass, chrome; light colours and temperatures for halogen/LED headlights, sodium street lights, moon and sky.

**Quality caveat.** Values are physically measured; stylised scenes may push them, but start here.

**Changes made by PATROLRIDER.** Copied Markdown and images only; no scripts, plugins or agent-instruction files (`CLAUDE.md`, `AGENTS.md`); images downscaled/recompressed to keep the repository small. Text otherwise unchanged unless stated above. Index and digests: [[00 Index]].
