---
tags: [graphics, repositories, assets, licences]
---
# Repositories and asset sources (verified 2026-12-21)

How each entry was verified: **cloned** = shallow read-only clone into a scratch folder and licence file
read; **ls-remote** = repository existence checked with `git ls-remote`, licence read from the raw
licence file; **site** = licence page fetched; **search** = seen only in web-search results (not
opened) — treat as unconfirmed. No code from any repository was executed. Nothing from these sources is
copied into the project except the Roblox creator-docs pages in `Sources/` (CC BY 4.0).

Licence reminder for use in a Roblox game: CC0 and MIT/Apache assets/code may be used commercially;
MIT/Apache require keeping the licence notice with copied code; CC BY requires attribution; GPL/LGPL
tools are fine to *use* (Blender add-ons, converters) but don't paste their code into `src/`.

## A. Roblox-specific tools and code

| Repository | Licence | Verified | What it offers | How PATROLRIDER uses it |
|---|---|---|---|---|
| https://github.com/Roblox/creator-docs | prose CC BY 4.0, code MIT | cloned (commit `ee698cc`) | All official engine docs incl. lighting, materials, VFX, meshes, streaming, showcases, API reference YAML | Ground truth; 54 pages copied to `Sources/` with attribution |
| https://github.com/Roblox/roblox-blender-plugin | MIT | cloned | Blender add-on (Blender ≥ 3.2) uploading selected objects/collections as packages via Open Cloud OAuth; re-upload updates the package | Local session: fast iteration of road-kit/vehicle meshes (owner approves uploads); alternative to manual 3D Importer |
| https://github.com/jackTabsCode/asphalt | MIT | cloned | CLI that syncs images/audio/models to Roblox via Open Cloud, lockfile, Luau codegen, alpha bleed, `--dry-run` | Local session: texture & skybox upload pipeline → ids into `AssetRegistry.luau` (note 23) |
| https://github.com/rojo-rbx/tarmac | MIT | cloned | Older asset-sync tool (Tarmac); Asphalt describes itself as its modern alternative | Not needed; listed for completeness |
| https://github.com/rojo-rbx/rojo | MPL-2.0 | ls-remote + raw licence | Rojo (already used) | Place file authoring of `MaterialService` variants, Lighting properties |
| https://github.com/UpliftGames/wally | MPL-2.0 | ls-remote + raw licence | Package manager | Optional, if vendoring libraries |
| https://github.com/Roblox/studio-rust-mcp-server | MIT | cloned | Roblox Studio MCP server | Local session can drive Studio for lighting tuning/screenshots |
| https://github.com/Roblox/luau | MIT | ls-remote + raw licence | Luau language | — |
| https://github.com/buildthomas/Rain | Apache-2.0 | cloned | Camera-following rain module with splash collisions, occlusion, tweened intensity | Reference design for our rain/splash emitters (note 16); may be vendored with licence if wanted |
| https://github.com/Sleitnick/RbxCameraShaker | MIT | cloned (licence) | Camera shake presets | Speed/impact shake (note 28) |
| https://github.com/MaximumADHD/Roblox-Plugins | MIT | ls-remote + raw licence | Collection of Studio plugins | Optional Studio utilities |
| https://github.com/MaximumADHD/Roblox-Client-Tracker | none found | ls-remote | Tracks API dump / client file changes over versions | Check for new rendering properties (e.g. undocumented `Lighting.AmbientOcclusionIntensity`) |
| https://github.com/awesome-roblox/awesome-roblox | CC0 | cloned | Curated list of Roblox OSS (tooling, libraries, plugins) — little on graphics | Discovery |
| https://github.com/Loominagit/useful-roblox-resources | no licence file | cloned | Community list incl. Rain, Immersive Environments (lighting/audio control), Atmos (paid sky/lighting presets), building plugins | Discovery only; respect each linked resource's own licence |

Searched but **not found / not public** (ls-remote asked for credentials): `elevenpassin/awesome-roblox`
(appears on aggregator sites), `Roblox/open-cloud`, `Roblox/foundation-images`, `Roblox/studio-mcp`.
No open-source lighting/atmosphere *preset collection* repository and no open-source Roblox showcase
place repository were found; Roblox's showcase places (Beyond the Dark, Duvall Drive, "Lighting
Outdoors — Start/Complete", "Environment Art Asset Library", "City People Cars SLIM Template") are
distributed as Roblox places/Creator Store items linked from the docs, not as Git repositories.

## B. Converters and Blender add-ons

| Repository | Licence | Verified | Offers | Use |
|---|---|---|---|---|
| https://github.com/matheowis/HDRI-to-CubeMap | MIT | cloned | Web tool (also hosted at matheowis.github.io/HDRI-to-CubeMap) converting equirectangular HDRI to six cube faces | Skybox pipeline (note 05) |
| https://github.com/jaxry/panorama-to-cubemap | LGPL-3.0 | cloned (licence) | Same conversion, web tool | Alternative |
| https://github.com/ranjian0/building_tools | MIT | ls-remote + raw licence/README | Blender add-on for fast modular building modelling (floors, windows, doors, balconies, roofs) | Track B building kit pieces (export modules, not whole buildings) |
| https://github.com/domlysz/BlenderGIS | GPL-3.0 | ls-remote + raw licence | GIS/terrain import into Blender | Optional terrain shaping reference |
| https://github.com/prochitecture/blosm | GPL-3.0 | ls-remote + raw licence | Imports OpenStreetMap/real-world cities into Blender | **Not recommended**: real-place geometry conflicts with the fictional city, and map data carries its own licence (OpenStreetMap ODbL — attribution) |
| Blender built-in "Sapling Tree Gen" extension | GPL (Blender) | not checked here | Parametric trees | Track B tree meshes (decimate to budget) |

## C. Asset libraries (textures, HDRIs, models)

| Source | Licence | Verified | Offers | Use in PATROLRIDER |
|---|---|---|---|---|
| ambientCG — https://ambientcg.com | **CC0 1.0** (license page: commercial use, no attribution required; suggested credit line offered) | site + public API queries | PBR materials (Color/Normal/Roughness/AO/Displacement, 1K–8K). Verified ids: asphalt/road `Asphalt025C`, `Asphalt031`, `Asphalt033`, `Road007`, `Road008A/B`, `Road009C`, `Road012A/B`, `Road013A`, `Road015C` (road surfaces, some with markings); concrete `Concrete030`–`Concrete049`; metal `Metal032`, `Metal046B`, `Metal048A/C`, `PaintedMetal004/006/009/012/013/016`, `CorrugatedSteel005/009`, `DiamondPlate009`; facades `Facade007`–`Facade025B`; grass `Grass001`–`Grass008`; `Ground050` (puddles); signs `Sign031A/B`, `Sign032A/B` | Asphalt dry/wet MaterialVariants, concrete/metal overrides, facade atlas source, road-kit trim (resize to 512–1024) |
| Poly Haven — https://polyhaven.com | **CC0** (license page: any purpose, no credit needed, redistribution allowed; non-CC0 site content excluded; ToS forbids scraping without permission) | site + a few public API calls | HDRIs (verified ids: night `modern_buildings_night`, `rooftop_night`, `night_bridge`, `dresden_station_night`, `cobblestone_street_night`, `solitude_night`, `moonless_golf`; dusk/sunset `highway_bridge_sunset`, `industrial_sunset_puresky`, `industrial_sunset_02_puresky`, `belfast_sunset_puresky`, `qwantani_dusk_1/2(_puresky)`, `evening_road_01_puresky`, `twilight_sunset`); textures; models (verified: `concrete_road_barrier`, `concrete_road_barrier_02`, `street_lamp_01/02`, `fire_hydrant`, `modular_street_seating`, trees `jacaranda_tree`, `island_tree_01–03`, `pine_tree_01`, `fir_tree_01`) | Skyboxes (cubemap from pure-sky HDRIs), texture sources, prop references. Photogrammetry models are high-poly — decimate to note 22 budgets |
| Kenney — https://kenney.nl | **CC0** (stated in Kenney's GitHub Starter-Kit-City-Builder README: "Assets included in this package … are CC0 licensed"; search results show City Kit (Roads), City Kit (Commercial/Suburban/Industrial), Car Kit as CC0) | kenney.nl returned **HTTP 403** to our fetches; https://github.com/KenneyNL/Starter-Kit-City-Builder cloned (code MIT, assets CC0, 15 `.glb` road/building models) | Low-poly roads, highway pieces with barriers and lamp posts, city buildings, cars (FBX/OBJ/GLB) | Low-poly traffic cars and road-kit blockouts; style is toy-like — use as blockout/base, restyle for our look |
| Quaternius — https://quaternius.com | **CC0 or QAL per kit** (FAQ: each kit lists its licence; QAL forbids direct reselling; commercial use allowed; attribution not required) | site (FAQ) | Low-poly kits; "LowPoly Cars" pack listed as CC0 on itch.io/OpenGameArt (**search only**; the itch page notes one police SUV is Patreon-only) | Traffic car bases (check each kit's licence .txt before use) |
| OpenGameArt — https://opengameart.org | per-asset (CC0/CC-BY/GPL…) | search only | e.g. "Low Poly Vehicles Pack" (Daniel Quevedo, CC0 per listing) | Filter to CC0 only |
| Roblox Creator Store | Roblox terms; per-asset | not fetched | Models, MaterialVariant packs ("Materials" category), plugins | Use only owner-approved, original-looking assets; many contain scripts — inspect before inserting; never real-brand cars |
| Poly Pizza — https://poly.pizza | mixed CC0/CC-BY | **HTTP 403** to our fetch | Low-poly model aggregator | Not verified |
| cgbookcase | claimed CC0 | licence page **404** | Textures | Not verified — skip unless confirmed |

## D. Knowledge bases (community)

- **Public Obsidian vaults about Roblox development:** a first search found none; a deeper search on
  2026-12-22 found several (mostly recent and AI-assisted) plus expert wikis and manuals. They are
  downloaded, with licences and digests, in `23 - External Vaults` (see [[00 Index]]).
- DevForum tutorials used in the notes (own-words summaries; read on the forum):
  lighting tips 1062421, realistic lighting 1261456 / 915802 / 3144291, wet surfaces 2476461 / 718771 /
  1898779 / 477356, HDRI→skybox 1057869, highway signs 495722, road realism 1504274 / 2080970, low-poly
  mistakes 525676, Blender export 254394 / 761498, police strobes 363834, AMELS 2965217 (all under
  https://devforum.roblox.com/t/<slug>/<id>; full URLs in the notes).
