---
tags: [external-vault, index]
created: 2026-12-22
---
# 23 — External Vaults (index)

**What this is.** Existing expert knowledge bases written by other people (Obsidian vaults, official manuals, community wikis), downloaded on 2026-12-22 so the team can study them offline next to our own notes. Our own graphics notes stay in [[00 - Index|22 — Graphics Library]]; this folder is the outside reference shelf behind them.

**How to use it.**
1. Find your task in **Use this for** below and open the linked notes. Short versions: the ten **Digest** notes (10 to 20 concrete techniques each, mapped to PATROLRIDER files).
2. Each source folder has a `SOURCE.md` (URL, author, licence, version, what was copied or left out, quality caveats).
3. **Licences.** Committed sources are redistributable (MIT, Apache-2.0, CC BY, CC BY-SA, CC0); keep their LICENSE files and headers. Polycount and the Blender Manual are **share-alike**: if you edit or adapt their text, the result must stay CC BY-SA. Sources with NonCommercial terms or no licence are **local-only** in `research/vaults/` (git-ignored, never committed); for those we committed only our own summary notes.
4. **Trust levels.** The official manuals (Blender, Godot, Filament, Luau) and the Polycount/Level Design wikis are expert-written. The Roblox community vaults (LihFolk, Filhao, zawarudoovaheaven, Kaffein, MintCodes, Roman) are recent and **largely AI-assisted**; they label facts by source, but check engine identifiers against `research/05-roblox-platform-docs.md` and [[29 - Verified Engine Identifiers Cheat Sheet]] before coding, and verify in Studio.
5. Nothing in here is executable: scripts, plugins (`.obsidian`, Claude plugins), agent-instruction files (`CLAUDE.md`, `AGENTS.md`, `llms.txt`) and binaries were stripped before copying. The `SKILL.md` files in Gamedev Agent Skills are plain Markdown kept as reading material; they are not installed as skills.
6. About 26 note names exist in two of these vaults (for example `StreamingEnabled`, `MicroProfiler`, `Lighting`, `PBR`). A plain `[[link]]` inside one vault may open the other vault's note in Obsidian; check the folder shown in the note's path. None of them clash with PATROLRIDER's own note names.

## Sources

| # | Source | Link | Licence | Size in repo (files) | Where | Best for |
|---|---|---|---|---|---|---|
| 1 | [[23 - External Vaults/LihFolk Vault V2/SOURCE\|LihFolk Vault V2]] | github.com/lihfolk-cy/v2-vault | CC BY 4.0 | 9.7 MB (839 notes of 1,300+) | committed | Roblox lighting, art budgets, vehicles, streaming, HUD, mobile — the top Roblox source |
| 2 | [[23 - External Vaults/Roblox-Obsidian-Vault (Filhao2019)/SOURCE\|Roblox-Obsidian-Vault (Filhao2019)]] | github.com/Filhao2019/Roblox-Obsidian-Vault | MIT (+ Roblox media CC BY 4.0) | 2.8 MB (186 notes, 22 images) | committed | UI/HUD of top Roblox games, fidelity tiers, budgets |
| 3 | [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/SOURCE\|Roblox Dev Vault (zawarudoovaheaven)]] | github.com/zawarudoovaheaven/roblox-dev-vault | CC BY 4.0 | 0.7 MB (211 notes) | committed | Performance, profiling, networking, UI engineering |
| 4 | [[23 - External Vaults/Gamedev Vault (zawarudoovaheaven)/SOURCE\|Gamedev Vault (zawarudoovaheaven)]] | github.com/zawarudoovaheaven/gamedev-vault | CC BY 4.0 | 0.3 MB (54 notes) | committed | VFX and UI tricks (low priority) |
| 5 | [[23 - External Vaults/Kaffeins Dev Vault/SOURCE\|Kaffein's Dev Vault]] | github.com/kaffeindecaf/kaffeins-dev-vault | CC0 1.0 | 0.2 MB (108 notes) | committed | Short UI rules: safe areas, anchor points, tokens, text scaling |
| 6 | [[23 - External Vaults/Roblox Dev Skills Guide (MintCodes)/SOURCE\|Roblox Dev Skills Guide (MintCodes)]] | github.com/MintCodes/roblox-dev-skills | MIT | 0.3 MB (38 notes) | committed | Readable chapters incl. Blender, lighting, VFX for Roblox |
| 7 | [[23 - External Vaults/Luau Language Site (luau-lang)/SOURCE\|Luau Language Site]] | github.com/luau-lang/site | MIT | 0.3 MB (27 pages) | committed | Official Luau performance and profiling guides |
| 8 | [[23 - External Vaults/Polycount Wiki/SOURCE\|Polycount Wiki]] | wiki.polycount.com | CC BY-SA 3.0 | 0.6 MB (73 pages; 235 images local-only) | committed (text) | Normal maps, baking, modular environments, texturing |
| 9 | [[23 - External Vaults/Blender Manual (selected chapters)/SOURCE\|Blender Manual (selected chapters)]] | docs.blender.org/manual | CC BY-SA 4.0 | 5.0 MB (50 chapters, 152 images) | committed | UVs, bevel/normals modifiers, baking, glTF/FBX |
| 10 | [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/SOURCE\|Godot Engine Docs (rendering, lighting, performance)]] | docs.godotengine.org | CC BY 3.0 | 8.7 MB (30 pages, 210 images) | committed | Lighting, tonemapping, fog, mobile GPU cost (concepts) |
| 11 | [[23 - External Vaults/Filament PBR Docs (Google)/SOURCE\|Filament PBR Docs (Google)]] | google.github.io/filament | Apache-2.0 | 8.6 MB (2 long docs, 150 images) | committed | PBR value ranges, light units, colour temperature |
| 12 | [[23 - External Vaults/Physically Based (PBR values)/SOURCE\|Physically Based (PBR values)]] | github.com/AntonPalmqvist/physically-based | CC0 1.0 | 0.4 MB (2 tables + JSON) | committed | Measured colours: asphalt, concrete, tyres, headlights, street lights, moon |
| 13 | [[23 - External Vaults/Gamedev Agent Skills (gamedev-skills)/SOURCE\|Gamedev Agent Skills]] | github.com/gamedev-skills/awesome-gamedev-agent-skills | Apache-2.0 | 0.5 MB (64 notes) | committed | Engine-neutral checklists: visuals, UI/UX, camera, game feel, physics |
| 14 | [[23 - External Vaults/awesome-blender/SOURCE\|awesome-blender]] | github.com/agmmnn/awesome-blender | CC0 1.0 | 0.1 MB (1 list) | committed | Finding Blender add-ons and tutorials |
| 15 | [[23 - External Vaults/magictools/SOURCE\|magictools]] | github.com/ellisonleao/magictools | MIT | 0.1 MB (1 list) | committed | Finding game art and dev tools |
| 16 | [[Local-only - The Level Design Book\|The Level Design Book]] | book.leveldesignbook.com | CC BY-NC-SA 4.0 | 0 (8.9 MB local: 65 pages, 323 images) | **local-only** | Night lighting, composition, wayfinding, kits, draw-call budgets |
| 17 | [[Local-only - All-in-One Vault\|All-in-One Vault]] | github.com/all-in-one-vault/all-in-one | CC BY-NC 4.0 (notes) | 0 (34 MB local: 797 notes) | **local-only** | UI design fundamentals, HUD types, dark/neon styles, review checklist |
| 18 | [[Local-only - Roblox Dev Mastery Vault\|Roblox Dev Mastery Vault]] | github.com/romangigliotti123-arch/vault-notes-01 | none stated | 0 (47 MB local: 4,531 notes) | **local-only** | Blender → Roblox pipeline facts with source labels |
| 19 | [[Local-only - Xbox Accessibility Guidelines\|Xbox Accessibility Guidelines]] | docs.xbox.com (XAG) | none stated | 0 (0.2 MB local: 21 pages) | **local-only** | HUD readability, contrast, motion and photosensitivity rules |
| — | Roblox Creator Docs (baseline, already in the project) | github.com/Roblox/creator-docs | CC BY 4.0 (prose), MIT (code) | in `22 - Graphics Library/Sources` (54 pages) | committed earlier | Official API behaviour; see [[00 - Index\|Graphics Library index]] |

Total added to the repository by this folder: 15 committed sources, about 1,720 Markdown files and 554 images. Local-only copies (four vaults and the Polycount images): about 100 MB, not in git.

## Digests (start here)

- [[Digest - LihFolk Vault V2]] — Roblox lighting, budgets, vehicles, streaming, HUD, phones
- [[Digest - The Level Design Book]] — readable night lighting, landmarks, wayfinding, kits
- [[Digest - Polycount Wiki]] — baking, face weighted normals, padding, LOD, modular
- [[Digest - Blender Manual]] — the exact Blender settings for all of the above
- [[Digest - Roblox Dev Mastery Vault (Blender for Roblox)]] — importer scale, export settings, mesh/texture limits
- [[Digest - Physically Based]] — measured colours for road, cars and lights
- [[Digest - Filament PBR Docs]] — albedo/metal/roughness ranges, light units, colour temperature
- [[Digest - Godot Engine Docs]] — tonemapping, fog, light counts, fake bounce light, mobile GPU cost
- [[Digest - Roblox-Obsidian-Vault (Filhao2019)]] — HUD zones, UI motion timings, fidelity tiers
- [[Digest - Roblox Dev Vault (zawarudoovaheaven)]] — frame budgeting, profiling, bandwidth, UI engineering

## Use this for

**Night road lighting**
- Recipe and mood keyframes: [[Digest - LihFolk Vault V2]] items 1–7 → [[23 - External Vaults/LihFolk Vault V2/07 Lighting VFX and Audio/Lighting Mood and Time of Day|Lighting Mood and Time of Day]], [[23 - External Vaults/LihFolk Vault V2/07 Lighting VFX and Audio/Light Sources and Shadows|Light Sources and Shadows]], [[23 - External Vaults/LihFolk Vault V2/07 Lighting VFX and Audio/Rain - Camera-Local Particles, Splashes and Wet Surfaces|Rain and Wet Surfaces]].
- Why night must "feel dark, not be dark"; four lighting passes; motivated lights: [[Digest - The Level Design Book]] items 1–7.
- Light colours and temperatures (sodium, LED, halogen, moon): [[Digest - Physically Based]] items 11–16; [[Digest - Filament PBR Docs]] item 11.
- Tonemapping, bloom, fog, fake bounce, light popping: [[Digest - Godot Engine Docs]] items 3–8; full text [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/3d/environment_and_post_processing|Environment and post-processing]].
- Our own recipes: [[02 - Outdoor Night Scene Recipe]], [[07 - Local Lights and Shadow Budget]], [[09 - Wet Roads and Reflections]].

**Building facades and window grids**
- Trim sheets and tinted rows: [[23 - External Vaults/LihFolk Vault V2/14 3D Modeling/Trim Sheets Atlases and Vertex Colors|Trim Sheets Atlases and Vertex Colors]], [[23 - External Vaults/LihFolk Vault V2/44 Materials and Surfaces/Tiling Trim Sheets and Decal Tricks|Tiling Trim Sheets and Decal Tricks]].
- Modular kits: [[23 - External Vaults/LihFolk Vault V2/14 3D Modeling/Modular Environment Kits|Modular Environment Kits]]; [[23 - External Vaults/Polycount Wiki/Modular environments|Polycount: Modular environments]], [[23 - External Vaults/Polycount Wiki/Texture atlas|Texture atlas]], [[23 - External Vaults/Polycount Wiki/Decal|Decal]]; kit stress tests in [[Digest - The Level Design Book]] item 14.
- Instancing (one mesh, many tints) beats unique unions: [[Digest - Roblox Dev Vault (zawarudoovaheaven)]] item 3; Array modifier for window rows in [[Digest - Blender Manual]] item 4.
- Silhouettes that survive distance (250/500 studs): [[23 - External Vaults/LihFolk Vault V2/55 Modelling Nuance and Readability/Spending Triangles Where the Camera Looks|Spending Triangles Where the Camera Looks]].
- Ours: [[13 - Modular Building Kits and Skylines]].

**UI and HUD design**
- Race HUD and safe areas: [[23 - External Vaults/LihFolk Vault V2/05 UI and UX/Race HUD - Position, Laps, Splits, Speedometer and Minimap|Race HUD]], [[23 - External Vaults/LihFolk Vault V2/05 UI and UX/Safe Areas and Insets|Safe Areas and Insets]], [[23 - External Vaults/LihFolk Vault V2/21 LihFolk UI Design System/LihFolk UI Design System|LihFolk UI Design System]].
- What top Roblox games do (zones, motion timings, sizes): [[Digest - Roblox-Obsidian-Vault (Filhao2019)]] items 1–8.
- Engineering (update on change, springs, responsive): [[Digest - Roblox Dev Vault (zawarudoovaheaven)]] items 12–14.
- Small UI rules: [[23 - External Vaults/Kaffeins Dev Vault/06 - UI UX and Game Feel/R-mobile-safe-areas|mobile safe areas]], [[23 - External Vaults/Kaffeins Dev Vault/06 - UI UX and Game Feel/R-responsive-matrix|responsive matrix]], [[23 - External Vaults/Kaffeins Dev Vault/06 - UI UX and Game Feel/R-ui-style-guide-tokens|UI tokens]], [[23 - External Vaults/Kaffeins Dev Vault/06 - UI UX and Game Feel/R-text-scaling-overflow|text scaling]].
- Engine-neutral checklist: [[23 - External Vaults/Gamedev Agent Skills (gamedev-skills)/skills/disciplines/game-ui-ux/SKILL|game-ui-ux]]; readability and photosensitivity: [[Local-only - Xbox Accessibility Guidelines]]; HUD types and neon/glass styles: [[Local-only - All-in-One Vault]].
- Ours: [[24 - Driving HUD Visual Design]].

**Vehicle modelling in Blender**
- Settings for every step (bevel, weighted normals, UVs, bake, export): [[Digest - Blender Manual]].
- Why (hard edges = UV splits, cages, padding, vertex count, LOD by UV layout): [[Digest - Polycount Wiki]] items 1–10.
- Roblox import rules (scale change, Reimport by name, 20k triangles, one material per mesh): [[Digest - Roblox Dev Mastery Vault (Blender for Roblox)]].
- Roblox-side guides: [[23 - External Vaults/LihFolk Vault V2/14 3D Modeling/Hard-Surface Modeling|Hard-Surface Modeling]], [[23 - External Vaults/LihFolk Vault V2/14 3D Modeling/Exporting and Validating Models for Roblox|Exporting and Validating Models for Roblox]], [[23 - External Vaults/Roblox Dev Skills Guide (MintCodes)/guide/part-4-art/21-blender|MintCodes: Blender]]; add-on hunting: [[23 - External Vaults/awesome-blender/README|awesome-blender]].
- Ours: [[22 - Blender to Roblox Mesh Pipeline and LOD]], [[17 - Vehicle Exterior Art Direction]].

**PBR texturing**
- Value ranges: [[Digest - Filament PBR Docs]] items 1–8; measured values: [[Digest - Physically Based]].
- Map-by-map explanations: [[23 - External Vaults/Polycount Wiki/PBR|PBR]], [[23 - External Vaults/Polycount Wiki/Albedo map|Albedo]], [[23 - External Vaults/Polycount Wiki/Roughness map|Roughness]], [[23 - External Vaults/Polycount Wiki/Metallic map|Metallic]], [[23 - External Vaults/Polycount Wiki/Edge padding|Edge padding]].
- Roblox: [[23 - External Vaults/LihFolk Vault V2/44 Materials and Surfaces/SurfaceAppearance PBR Workflow|SurfaceAppearance PBR Workflow]], [[23 - External Vaults/LihFolk Vault V2/06 World Building and Art/Materials MaterialVariants and SurfaceAppearance|Materials, MaterialVariants and SurfaceAppearance]]; ours: [[10 - Materials and MaterialVariants]], [[11 - PBR SurfaceAppearance Workflow]].

**Terrain and map edges**
- Natural landforms, path types (ledges, cuttings): [[Digest - The Level Design Book]] items 12–13.
- Boundaries and out-of-bounds: [[23 - External Vaults/LihFolk Vault V2/33 Level Design/Kill Planes, Map Boundaries and Out-of-Bounds Recovery|Kill Planes, Map Boundaries and Out-of-Bounds Recovery]]; terrain paint: [[23 - External Vaults/LihFolk Vault V2/44 Materials and Surfaces/Terrain Materials and Painting|Terrain Materials and Painting]]; scatter: [[23 - External Vaults/LihFolk Vault V2/06 World Building and Art/Foliage Props and Scatter|Foliage Props and Scatter]].
- Hide the edge with fog/aerial perspective: [[Digest - Godot Engine Docs]] item 5, [[23 - External Vaults/Polycount Wiki/Fog|Polycount: Fog]]; ours: [[04 - Atmosphere and Fog]], [[15 - Vegetation and Roadside Dressing]].
- District identity and landmarks: [[Digest - Roblox-Obsidian-Vault (Filhao2019)]] item 14, [[Digest - The Level Design Book]] items 8–10.

**Performance on phones**
- Budgets: [[Digest - LihFolk Vault V2]] items 8–9 and 20; [[Digest - Roblox-Obsidian-Vault (Filhao2019)]] items 9–11; draw calls per device class in [[Digest - The Level Design Book]] item 16.
- Why phones differ (tile-based GPUs, overdraw, dense small geometry): [[Digest - Godot Engine Docs]] items 11–14.
- Engineering and profiling: [[Digest - Roblox Dev Vault (zawarudoovaheaven)]] items 1–8; [[23 - External Vaults/LihFolk Vault V2/12 Performance Testing and Debugging/Mobile and Low-End Optimization|Mobile and Low-End Optimization]]; Luau speed: [[23 - External Vaults/Luau Language Site (luau-lang)/docs/guides/performance|Luau performance guide]].
- Ours: [[26 - Performance Budgets for Good-Looking Scenes]], [[27 - Streaming, LOD and SLIM for Skylines]].

**Vehicle physics, steering and streaming** (bonus)
- [[Digest - LihFolk Vault V2]] items 14–17 → [[23 - External Vaults/LihFolk Vault V2/25 Physics and Vehicles/Physics and Vehicles Start Here|Physics and Vehicles Start Here]]; chase camera: [[23 - External Vaults/LihFolk Vault V2/09 Gameplay Systems/Chase Cameras and Speed Effects for Vehicles|Chase Cameras and Speed Effects]]; police gameplay: [[23 - External Vaults/LihFolk Vault V2/09 Gameplay Systems/Police Chases and Wanted Levels|Police Chases and Wanted Levels]].

## What could not be obtained, or was left out

- **GitHub API and codeload** (`api.github.com`, `codeload.github.com`) were refused by this environment's network policy (HTTP 403); repositories were cloned with plain `git clone` over github.com instead. No refusal was worked around.
- **Roblox/lua-style-guide**: git asked for credentials (not publicly reachable) → skipped. **blender/blender-manual** is not on GitHub; taken from projects.blender.org.
- **adamdoesroblox/adam-does-roblox-vault**: notes are CC BY-NC and the relevant ones are short teasers for a paid product → skipped.
- **Game Accessibility Guidelines** (gameaccessibilityguidelines.com): no licence stated → not copied; Xbox guidelines kept local-only for the same reason.
- **No licence, thin, or off-topic** → skipped: nightsite/asta-vault-share, jaibeer72/ObsidianVaul-GameDevMath, gamersuji/GameDevelopment_Vault, IntoFlameZ/game-ui-design, Hjklvfr/vehicle, RayhanMaiMai/Modular-Vehicle-Physics (no licence found); shawngraham/obsidian-game-design-vault (empty template); 0CE4NS/claude-roblox-gamedev-kit (small, overlaps); krazydarky-code/Multi-Script (GPL-3.0 software project, mostly scripts); KhronosGroup/glTF-Blender-IO docs (duplicate of the Blender manual chapter).
- **Partial copies**: LihFolk 839 of about 1,400 notes (off-topic sections out); Polycount 73 of about 400 pages, no PDF/ZIP attachments (linked online), 7 images failed or over 1.5 MB; Filhao without its 9 MP4 clips (about 50 MB); Level Design Book missing 8 images on an external WordPress host (HTTP 403); Xbox guideline 119 (chat) not fetched; all images downscaled.
- **Honest gap**: we found no substantial, human-written Obsidian vault about non-Roblox game art, Blender or night-city environment design. The Roblox vaults that exist are recent and mostly AI-assisted. We filled the gap with official manuals (Blender, Godot, Filament, Luau) and expert wikis (Polycount, Level Design Book).
