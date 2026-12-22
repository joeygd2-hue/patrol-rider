---
tags: [graphics, index]
created: 2026-12-21
---
# 22 — Graphics Library (index)

**What this is.** A reference library for making PATROLRIDER look like the reference games (Ghost
Driver, Night Rider) on Roblox: 30 practical notes with exact property names, values, Luau snippets,
procedures, mistakes and an "Apply to PATROLRIDER" checklist each; verbatim copies of the most useful
openly licensed Roblox documentation; a verified catalogue of repositories and CC0 asset sources; and
measured look targets from the reference frames on disk. The prioritised action plan built from it is
`docs/VISUAL_UPGRADE_PLAN.md`.

**Why the first build "looks horrible" (diagnosis in one paragraph).** The world is plain Parts with
built-in materials (fine) lit by one fixed, flat grey ambient (bad), with white clouds at night,
continuous lane lines, wall-like rails and barriers, buildings as boxes wrapped in neon ribbons, no
trees, every street light switched on at once, and box cars. None of that needs uploaded assets to fix
except the sky, the cars and textured facades — see the plan's track A vs. track B.

## How to use it

1. Start with [[Reference Targets]] (what "good" means, measurably) and `docs/VISUAL_UPGRADE_PLAN.md`.
2. Before changing a system, read its note; the **Apply to PATROLRIDER** checklist names the files.
3. Engine identifiers: everything was checked against `tools/types/globalTypes.d.luau` and
   `research/05-roblox-platform-docs.md`; quick lookup in [[29 - Verified Engine Identifiers Cheat Sheet]].
   **UNVERIFIED** marks anything not confirmed — test it in Studio first.
4. Values are **starting points** for Studio tuning (the local session may tune numbers in
   `WorldConfig.luau`/`Environment.luau` per `docs/LOCAL_SESSION.md` §B). Change numbers, keep structure.
5. Licences: own-words notes are project documentation; `Sources/` files are © Roblox Corporation,
   CC BY 4.0 (prose) / MIT (code samples) — keep their headers. Don't paste DevForum or other
   third-party text into this vault; summarise and link.
6. Outside reference shelf: downloaded expert knowledge bases (Roblox vaults, Polycount, Blender and
   Godot manuals, PBR value tables) with licences and ten digests are in `23 - External Vaults`,
   starting at [[00 Index]].

## Notes

| # | Note | One-line takeaway | Source type | Licence |
|---|---|---|---|---|
| 01 | [[01 - Lighting Model and LightingStyle]] | `Realistic` + sky-derived ambient; low `Ambient`, `EnvironmentSpecularScale` 1; tune in a fixed order. | official docs, own analysis | own words (facts from CC BY 4.0 docs) |
| 02 | [[02 - Outdoor Night Scene Recipe]] | Blue-grey foggy night (OutdoorAmbient (52,62,88), Atmosphere (78,90,120), Haze 1.8) + small hot warm emitters + Bloom threshold 0.95. | reference frames, docs | own words |
| 03 | [[03 - Day, Golden Hour and Dusk Recipes]] | Full keyframe table over `ClockTime` + smoothstep blending + clock warp for long golden/blue hours. | docs, frames | own words |
| 04 | [[04 - Atmosphere and Fog]] | Match fog to sky, low `Offset` for endless road, `Haze` for mist, `StartDistance` 60 keeps the car crisp. | official docs | own words |
| 05 | [[05 - Sky and Clouds Without Custom Assets]] | Built-in sky + per-time cloud colours + `GlobalWind` now; CC0 HDRI → cubemap later. | docs, community | own words |
| 06 | [[06 - Post-Processing Stack]] | Bloom threshold is the key value (0.95 night / 2.0 day); grade subtly; camera-parented effects per player; no motion blur exists. | docs, community | own words |
| 07 | [[07 - Local Lights and Shadow Budget]] | Many small unshadowed lights, nearest-48 culling on the client, shadows only on own headlights. | official docs | own words |
| 08 | [[08 - Emissive Surfaces, Neon and Glow]] | Neon/emissive masks/self-lit SurfaceGuis don't light anything; thin hot cores in dark housings. | docs | own words |
| 09 | [[09 - Wet Roads and Reflections]] | No real road reflections: fake streak pool (code), darker road, wet MaterialVariant override (assets). | docs, community | own words |
| 10 | [[10 - Materials and MaterialVariants]] | Built-in material palette now; MaterialVariant overrides restyle the whole city later (maps settable only in place file). | official docs | own words |
| 11 | [[11 - PBR SurfaceAppearance Workflow]] | Shared trim sheets + Overlay tint masks; 1024² max; OpenGL normals; maps not script-writable. | official docs | own words |
| 12 | [[12 - Highway Construction Detail]] | Dashed lines 11/33, F-shape barrier, W-beam on posts, cat's eyes, gantries with borders, median poles. | own analysis, community, frames | own words |
| 13 | [[13 - Modular Building Kits and Skylines]] | Floor rhythm, crowns, lit window cells; facade atlas + invisible shell trick; persistent skyline. | docs, frames | own words |
| 14 | [[14 - Tunnels and Bridges]] | Orange tunnel switch with 12-stud lamp spacing; bridge landmarks, fascia, hammerhead piers. | frames, own analysis | own words |
| 15 | [[15 - Vegetation and Roadside Dressing]] | Part-built tree clumps, terrain verge with `Decoration`, delineators, noise walls. | docs, frames | own words |
| 16 | [[16 - Particles, Beams and Trails]] | Camera-led rain, splashes, tyre spray, volumetric headlight beams, tail-light trails, all pooled client-side. | official docs | own words |
| 17 | [[17 - Vehicle Exterior Art Direction]] | Stance and proportions table; signature lamps instead of logos; realistic traffic colour mix. | frames, community | own words |
| 18 | [[18 - Vehicle Interiors and Dashboards]] | Dark cabin, self-lit SurfaceGui cluster (≤ 10 Hz), neon ambient strips, starlight headliner. | frames, docs | own words |
| 19 | [[19 - Emergency Lights at Night]] | Neon + spill lights + glow sprites + road streaks, deterministic time-based patterns on the client. | community, docs | own words |
| 20 | [[20 - Headlights and Tail Lights]] | Lamp spec table; brake visibly brighter; SpotLights only for own car + 8 nearest; glow sprites. | frames, docs | own words |
| 21 | [[21 - EditableImage and EditableMesh Procedural Assets]] | Procedural textures/meshes without uploads — needs the "Enable Mesh / Image APIs" toggle; 1024² max; nil-check. | official API reference | own words (reference copied in Sources) |
| 22 | [[22 - Blender to Roblox Mesh Pipeline and LOD]] | Unit System None, glTF or FBX Unit Scale, importer settings, `RenderFidelity.Automatic`, triangle budgets. | official docs + repo | own words |
| 23 | [[23 - Textures, Budgets and Upload Workflow]] | ~60 unique maps for launch; Asphalt CLI + lockfile; ids into `AssetRegistry`. | docs, tool READMEs | own words |
| 24 | [[24 - Driving HUD Visual Design]] | Sparse dark translucent panels, one accent, built-in display fonts, UIScale; clear centre. | docs, frames | own words |
| 25 | [[25 - Colour Script and Palette]] | "Sodium & neon on blue": desaturated world, saturated emitters; palette and per-moment script. | frames, own analysis | own words |
| 26 | [[26 - Performance Budgets for Good-Looking Scenes]] | ≤ 1,000 draw calls / 1 M tris on phones; measure with `Stats`; `graphicsLow` gates. | official docs | own words |
| 27 | [[27 - Streaming, LOD and SLIM for Skylines]] | SLIM ignores runtime-built models; use a persistent skyline + frustum streaming now, bake later. | official docs | own words |
| 28 | [[28 - Camera, FOV and Speed Feel]] | Low close chase cam, FOV 70→88 with speed, damped lag, speed-scaled shake. | frames | own words |
| 29 | [[29 - Verified Engine Identifiers Cheat Sheet]] | Every graphics identifier used, with script-write security and UNVERIFIED flags. | type defs, API reference | own compilation |
| 30 | [[30 - Lessons from Roblox Showcases and the Environment-Art Curriculum]] | Grid + small kit + trim sheets + overrides + packages + strong lighting — the official recipe. | official docs | own words (texts in Sources) |

## Other pages

- [[Reference Targets]] — frame-by-frame look analysis and ten measurable targets.
- [[Repositories and Assets]] — verified repositories, tools and CC0 asset sources with licences.
- `Sources/README.md` — 54 verbatim Roblox creator-docs pages (CC BY 4.0), origin commit and file list.
- `docs/VISUAL_UPGRADE_PLAN.md` — the prioritised plan (track A code-only, track B asset-dependent).

## What was and wasn't accessible (2026-12-21)

- Accessible: Roblox/creator-docs (cloned), DevForum pages, ambientCG and Poly Haven licence pages and
  public APIs, Quaternius FAQ, GitHub repositories listed in [[Repositories and Assets]].
- Refused/blocked: kenney.nl (HTTP 403), poly.pizza (403); cgbookcase licence page 404. Several
  repositories named on aggregator sites are not publicly reachable.
- No YouTube video could be watched; the reference look comes from still frames already on disk.
