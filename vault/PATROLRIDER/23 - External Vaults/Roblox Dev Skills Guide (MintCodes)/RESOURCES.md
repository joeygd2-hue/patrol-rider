# Curated resources

Every link here was fetched with a real HTTP request on **2026-12-16** (GET,
redirects followed), and the result is recorded. Links that returned 403 or
429 to a bot are listed separately at the bottom rather than silently dropped:
they work in a browser and they are too useful to omit, but the label stays
honest.

Licence rules for this file:

- A link is not a licence. "Free to download" is not "free to ship".
- CC0 is safe. CC BY needs visible credit. CC BY-SA and GPL are a poor fit
  for a closed experience. Non-commercial and editorial licences are not
  usable in a monetised game.
- Record the source and licence of every asset you ship in
  `vault/04 Art/Asset Tracker.md`.

## Roblox docs, the agent way

The documentation ships a machine-readable layer. Use it instead of guessing
URLs or trusting training data.

- [LLM index of all 2,341 pages](https://create.roblox.com/docs/llms.txt): exact paths, plus the rules for agents.
- [Semantic search](https://create.roblox.com/docs/api/search?q=particle%20emitter): returns Markdown URLs for a plain-language question.
- [Current API guidance JSON](https://create.roblox.com/docs/best-practices.json): status stable, beta or deprecated, updated as features ship.
- [Deprecated engine API inventory](https://create.roblox.com/docs/reference/engine/deprecated.md): 595 members, each with its replacement.
- [Engine API index](https://create.roblox.com/docs/reference/engine/llms.txt): for Luau inside an experience.
- [Open Cloud API index](https://create.roblox.com/docs/cloud/llms.txt): for HTTP from outside Roblox.
- Any doc page as Markdown: append `.md`.

Never fetch `llms-full.txt`: tens of megabytes, and it answers nothing.


## Official docs by job

- [Roblox Creator Docs (hub)](https://create.roblox.com/docs): Hub. Start here when a path is unknown.
- [Engine API Reference](https://create.roblox.com/docs/reference/engine): Full class, datatype and enum index.
- [Luau overview (Roblox docs)](https://create.roblox.com/docs/luau): Luau on Roblox: syntax, types, performance.
- [Roblox UI documentation](https://create.roblox.com/docs/ui): UI guide: ScreenGui, layouts, scaling.
- [UI animation and tweens](https://create.roblox.com/docs/ui/animation): UI tweens and animation patterns.
- [Animation](https://create.roblox.com/docs/animation): Animation Editor, rigs, events, IK.
- [Roblox ParticleEmitter docs (incl. flipbooks)](https://create.roblox.com/docs/effects/particle-emitters): Emitters, flipbooks, shapes, VFX cost.
- [Audio](https://create.roblox.com/docs/audio): Audio objects, effects, voice, TTS.
- [Roblox audio assets documentation](https://create.roblox.com/docs/audio/assets): Audio upload rules: under 20 MB, under 7 minutes.
- [Physics](https://create.roblox.com/docs/physics): Assemblies, network ownership, sleep.
- [Data stores](https://create.roblox.com/docs/cloud-services/data-stores): DataStores: sessions, versioning, limits.
- [Data store best practices](https://create.roblox.com/docs/cloud-services/data-stores/best-practices): Retries, session locking, data shape.
- [Data store error codes and limits](https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits): Exact budgets and error meanings.
- [Memory stores](https://create.roblox.com/docs/cloud-services/memory-stores): Ephemeral maps, queues, cross-server state.
- [Performance optimization](https://create.roblox.com/docs/performance-optimization): Design, identify, improve, monitor.
- [Improve performance](https://create.roblox.com/docs/performance-optimization/improve): Rendering, physics, memory, GC fixes.
- [MicroProfiler](https://create.roblox.com/docs/performance-optimization/microprofiler): Frame-by-frame profiler and tags.
- [Open Cloud](https://create.roblox.com/docs/cloud): Open Cloud REST APIs.
- [Roblox general mesh specifications](https://create.roblox.com/docs/art/modeling/specifications): Mesh limits: 20,000 triangles, watertight, no n-gons.
- [Texture specifications](https://create.roblox.com/docs/art/modeling/texture-specifications): Texture resolution, format, colour space.
- [Publishing games and places](https://create.roblox.com/docs/production/publishing/publish-games-and-places): Publishing, versions, permissions.
- [Monetization](https://create.roblox.com/docs/production/monetization): Passes, products, subscriptions, payouts.
- [Paid random items policy](https://create.roblox.com/docs/production/monetization/paid-random-items): Loot box rules and odds disclosure.
- [Content ratings and age guidelines](https://create.roblox.com/docs/production/promotion/content-ratings): Age and maturity questionnaire.
- [Marketplace policy](https://create.roblox.com/docs/marketplace/marketplace-policy): Selling assets, plugins and models.
- [PolicyService](https://create.roblox.com/docs/reference/engine/classes/PolicyService): Runtime policy per player and region.
- [Security and cheat mitigation](https://create.roblox.com/docs/scripting/security/security-tactics): Server authority and remote hardening.
- [Remote events and callbacks](https://create.roblox.com/docs/scripting/events/remote): RemoteEvent, RemoteFunction, unreliable remotes.
- [Instance streaming](https://create.roblox.com/docs/workspace/streaming): StreamingEnabled and client memory.
- [Roblox Studio built-in MCP server](https://create.roblox.com/docs/studio/mcp): Official Studio MCP server setup.
- [AI coding harness](https://create.roblox.com/docs/ai/coding-harness): Roblox guidance for agent harnesses.
- [Creator Store](https://create.roblox.com/docs/production/creator-store): Creator Store buying, selling, licensing.
- [Roblox Developer Forum](https://devforum.roblox.com): Announcements, bug reports, staff answers.

## Toolchain

- [Rojo](https://github.com/rojo-rbx/rojo): Filesystem to Studio sync and place builds. Licence: MPL-2.0.
- [Rojo documentation](https://rojo.space/docs/): Rojo documentation.
- [Rokit](https://github.com/rojo-rbx/rokit): Pins tool versions per project.
- [Wally](https://github.com/UpliftGames/wally): Package manager. Licence: MPL-2.0.
- [Wally registry](https://wally.run): Wally registry.
- [Pesde](https://github.com/pesde-pkg/pesde): Newer package manager with lockfiles. Licence: MIT.
- [Pesde registry](https://pesde.dev): Pesde registry.
- [Selene](https://github.com/Kampfkarren/selene): Luau linter. Licence: MPL-2.0.
- [StyLua](https://github.com/JohnnyMorganz/StyLua): Luau formatter. Licence: MPL-2.0.
- [Luau Language Server](https://github.com/JohnnyMorganz/luau-lsp): Type checking in the editor. Licence: MIT.
- [Lune](https://github.com/lune-org/lune): Standalone Luau runtime for scripts and CI. Licence: MPL-2.0.
- [roblox-ts](https://github.com/roblox-ts/roblox-ts): TypeScript to Luau. Licence: MIT.
- [roblox-ts docs](https://roblox-ts.com): roblox-ts documentation.
- [TestEZ](https://github.com/Roblox/testez): Test framework that runs in Studio. Licence: Apache-2.0.
- [jest-roblox](https://github.com/Roblox/jest-roblox): Jest-style runner for Roblox. Licence: MIT.
- [moonwave](https://github.com/evaera/moonwave): Documentation generator for Luau. Licence: MPL-2.0.
- [rbx-dom](https://github.com/rojo-rbx/rbx-dom): Library for reading and writing Roblox files. Licence: MIT.
- [Remodel](https://github.com/rojo-rbx/remodel): Scriptable place editing. Licence: MIT.
- [run-in-roblox](https://github.com/rojo-rbx/run-in-roblox): Runs tests in a real Studio client. Licence: MIT.
- [rbx-merge](https://github.com/kennethloeffler/rbx-merge): Git-friendly place file merging. Licence: No licence declared.
- [darklua](https://github.com/seaofvoices/darklua): Luau code transformer and bundler. Licence: MIT.
- [Aftman](https://github.com/LPGhatguy/aftman): Older toolchain manager, superseded by Rokit. Licence: MIT.
- [rbxmk](https://github.com/Anaminus/rbxmk): Scriptable Roblox file toolkit. Licence: MIT.
- [Tarmac](https://github.com/Roblox/tarmac): Bundles assets into a Luau module. Licence: MIT.
- [Foreman](https://github.com/Roblox/foreman): Older tool manager from Roblox. Licence: MIT.
- [rbxlx-to-rojo](https://github.com/rojo-rbx/rbxlx-to-rojo): Converts an existing place into a Rojo project. Licence: MPL-2.0.

## Libraries

- [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore): Session-locked player data. The current choice. Licence: Apache-2.0.
- [ProfileService](https://github.com/MadStudioRoblox/ProfileService): Older library, still shipped in many games. Licence: Apache-2.0.
- [RbxUtil](https://github.com/Sleitnick/RbxUtil): Umbrella repo for Trove, Signal, Comm, Component. Licence: MIT.
- [Trove](https://sleitnick.github.io/RbxUtil/api/Trove/): Cleanup container: nothing leaks.
- [Signal](https://sleitnick.github.io/RbxUtil/api/Signal/): Lightweight event objects.
- [Comm](https://sleitnick.github.io/RbxUtil/api/Comm/): Typed client-server communication.
- [Component](https://sleitnick.github.io/RbxUtil/api/Component/): Instance-bound component pattern.
- [Promise](https://github.com/evaera/roblox-lua-promise): Promises for async flows. Licence: MIT.
- [Fusion](https://github.com/dphfox/Fusion): Reactive UI and state. Licence: MIT.
- [React-Lua](https://github.com/jsdotlua/react-lua): React for Roblox, actively developed. Licence: MIT.
- [Roact](https://github.com/Roblox/roact): Original React port. Legacy. Licence: Apache-2.0.
- [Rodux](https://github.com/Roblox/rodux): Redux-style state. Legacy but stable. Licence: Apache-2.0.
- [Knit](https://github.com/Sleitnick/Knit): Framework. Archived, do not start new work on it. Licence: MIT.
- [Flamework](https://github.com/rbxts-flamework/core): Framework for roblox-ts only. Licence: MIT.
- [Zap](https://github.com/red-blox/zap): Typed, buffered remotes. Licence: MIT.
- [ByteNet](https://github.com/ffrostfall/ByteNet): Binary remote serialisation. Licence: MIT.
- [BridgeNet2](https://github.com/ffrostfall/BridgeNet2): Older networking layer, superseded by ByteNet. Licence: MIT.
- [Warp](https://github.com/imezx/Warp): Networking and replication library. Licence: MIT.
- [Nevermore](https://github.com/Quenty/NevermoreEngine): Large suite of production modules. Licence: MIT.
- [Matter](https://github.com/matter-ecs/matter): Entity component system. Licence: MIT.
- [Vide](https://github.com/centau/vide): Reactive UI without a virtual DOM. Licence: MIT.
- [Charm](https://github.com/littensy/charm): Atomic state management. Licence: MIT.
- [Ripple](https://github.com/littensy/ripple): Spring-based motion library. Licence: MIT.
- [Reflex](https://github.com/littensy/reflex): State container with producers and selectors. Licence: MIT.
- [Iris](https://github.com/Michael-48/Iris): Immediate-mode GUI for debug panels. Licence: MIT.
- [GoodSignal](https://github.com/stravant/goodsignal): Signal with RBXScriptSignal parity. Licence: MIT.
- [Otter](https://github.com/jsdotlua/otter): Declarative animation library. Licence: MIT.
- [TweenPlus](https://github.com/ItsAltus/TweenPlus): Chainable TweenService wrapper. Licence: MIT.
- [RbxCameraShaker](https://github.com/Sleitnick/RbxCameraShaker): Camera shake for impacts. Licence: MIT.
- [RbxObservers](https://github.com/Sleitnick/RbxObservers): Property and instance observers. Licence: MIT.
- [rbxcloud](https://github.com/sleitnick/rbxcloud): Open Cloud CLI and Luau library. Licence: MIT.

## Skill libraries and other Roblox agent repos

Reading these is fair. Copying them is not, unless the licence says so.

- [Agent Skills specification](https://agentskills.io/specification): The SKILL.md spec: name <=64 chars, description <=1024, body under 500 lines. Licence: Spec text Apache-2.0.
- [agentskills/agentskills](https://github.com/agentskills/agentskills): Reference validator, skills-ref. Licence: Apache-2.0.
- [Claude Code skills documentation](https://code.claude.com/docs/en/skills): Claude Code skill loading and frontmatter. Licence: Docs.
- [Claude Code plugins documentation](https://code.claude.com/docs/en/plugins): Plugin packaging and marketplaces. Licence: Docs.
- [AGENTS.md open format](https://agents.md): AGENTS.md convention read by Codex and others. Licence: Docs.
- [anthropics/skills](https://github.com/anthropics/skills): Anthropic's reference skills, including skill-creator. Licence: Per-skill notices.
- [obra/superpowers](https://github.com/obra/superpowers): Methodology skills: planning, TDD, review. Licence: MIT.
- [addyosmani/agent-skills](https://github.com/addyosmani/agent-skills): Production-grade engineering skills. Licence: MIT.
- [ComposioHQ/awesome-claude-skills](https://github.com/ComposioHQ/awesome-claude-skills): Large discovery list. Licence: No licence declared.
- [skills.sh - The Agent Skills Directory](https://skills.sh): Skill registry with install counts. Licence: Service.
- [EL4CTEO/roblox-skills](https://github.com/EL4CTEO/roblox-skills): 23 Roblox skills with CI type-checking. Closest engineering peer. Licence: MIT.
- [SyphoDev-yt/roblox-ai-skills](https://github.com/SyphoDev-yt/roblox-ai-skills): 18 Roblox skills, idea to launch. Custom licence. Licence: Custom, not reusable.
- [MSayib/roblox-dev-skill](https://github.com/MSayib/roblox-dev-skill): Router skill driving Studio MCP and its built-in rbx-* skills. Licence: MIT.
- [brockmartin/roblox-game-skill](https://github.com/brockmartin/roblox-game-skill): 121-line router with 16 lazy references. No licence. Licence: No licence declared.
- [gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills): 82 gamedev skills across 12 engines. Licence: Apache-2.0.
- [nonlooped/roblox-suite](https://github.com/nonlooped/roblox-suite): 17 defect-oriented Roblox skills. Licence: MIT.
- [WojciechJelen/roblox-dev-kit](https://github.com/WojciechJelen/roblox-dev-kit): Toolchain plus Blender and Open Cloud workflows. Licence: MIT.
- [m4bwav/roblox-agent](https://github.com/m4bwav/roblox-agent): Five evergreen skills with dated, re-verified claims. Licence: See repo.

## MCP servers

Only connect servers you would let edit your place or read your files.

- [Roblox Studio built-in MCP server](https://create.roblox.com/docs/studio/mcp): Official Studio MCP server, built into Studio. Licence: Docs.
- [Roblox/roblox-studio-agent-plugin](https://github.com/Roblox/roblox-studio-agent-plugin): Official Claude and Codex plugin. Licence: MIT.
- [Roblox/studio-rust-mcp-server](https://github.com/Roblox/studio-rust-mcp-server): Archived standalone MCP server. Do not start here. Licence: MIT.
- [Chrrxs/robloxstudio-mcp](https://github.com/Chrrxs/robloxstudio-mcp): Community Studio MCP. Licence: MIT.
- [boshyxd/robloxstudio-mcp](https://github.com/boshyxd/robloxstudio-mcp): Another community Studio MCP. Licence: MIT.
- [ahujasid/blender-mcp](https://github.com/ahujasid/blender-mcp): Blender control from an agent. Licence: GPL-3.0.
- [Roblox/roblox-blender-plugin](https://github.com/Roblox/roblox-blender-plugin): Official Blender upload add-on. Needs an Open Cloud key. Licence: MIT.
- [GLips/Figma-Context-MCP](https://github.com/GLips/Figma-Context-MCP): Figma layout data for an agent. Licence: MIT.
- [MarkusPfundstein/mcp-obsidian](https://github.com/MarkusPfundstein/mcp-obsidian): Read and search an Obsidian vault. Licence: MIT.
- [coddingtonbear/obsidian-local-rest-api](https://github.com/coddingtonbear/obsidian-local-rest-api): Local REST API and MCP for Obsidian. Licence: MIT.
- [upstash/context7](https://github.com/upstash/context7): Up-to-date library docs in context. Licence: MIT.
- [modelcontextprotocol/registry](https://github.com/modelcontextprotocol/registry): Official MCP server registry. Licence: See repo.
- [frrazer/roblox-analytics-mcp](https://github.com/frrazer/roblox-analytics-mcp): Open Cloud analytics through MCP. Very early. Licence: MIT.
- [lClayk/Rojo-Manager](https://github.com/lClayk/Rojo-Manager): Runs Rojo sync and exposes it over MCP. Licence: GPL-3.0.

## 3D models and textures

Every source above needs a decimation and cleanup pass before import: the
MeshPart ceiling is 20,000 triangles per mesh, and most free 3D art is 10 to
100 times that.

- [Poly Haven](https://polyhaven.com/models): Curated CC0 models, HDRIs and textures. Check the triangle count per model. Licence: CC0.
- [Kenney (3D category)](https://kenney.nl/assets/category:3D): Stylised low-poly kits, characters and props. Licence: CC0.
- [Quaternius](https://quaternius.com/): Low-poly packs with animation libraries. Some packs are QAL, not CC0. Licence: CC0 or QAL.
- [Poly Pizza](https://poly.pizza/): 10,800+ low-poly models including the rescued Google Poly archive. Licence: CC0 or CC BY.
- [ambientCG](https://ambientcg.com/): PBR materials and HDRIs. Split packed ORM maps for SurfaceAppearance. Licence: CC0.
- [Sketchfab - CC0 downloadable filter](https://sketchfab.com/3d-models?features=downloadable&licenses=7c23a1ba438d4306920229c12afcb5f9): Downloadable CC0 filter. The licence id matters: many copied links are CC BY. Licence: CC0 filter.
- [OpenGameArt - CC0 3D filter](https://opengameart.org/art-search-advanced?field_art_licenses_tid%5B%5D=4&field_art_type_tid%5B%5D=10): CC0 3D filter. Quality varies; check every asset page. Licence: Mixed.
- [Smithsonian 3D (Open Access)](https://3d.si.edu/): Smithsonian scans. Photogrammetry grade, far over the 20k limit. Licence: Per object, many CC0.
- [NASA 3D Resources](https://science.nasa.gov/3d-resources/): NASA models. Real-world scale and high poly. Licence: NASA media guidelines.
- [Icosa Gallery](https://icosa.gallery/): Archive for Google Poly and Open Brush creations. Licence: Per model.
- [Khronos glTF Sample Assets](https://github.com/KhronosGroup/glTF-Sample-Assets): Test models for the glTF import path. Licence: Mixed.
- [Blendkit (formerly BlenderKit)](https://www.blendkit.com/): Blender asset library. Free tier is a subset; Royalty Free bans resale. Licence: Mixed.
- [Blender Studio (characters, props, training files)](https://studio.blender.org/): Blender Studio production assets. Film-grade, needs decimation. Licence: CC BY 4.0.

## VFX

Roblox has no custom shaders and no fluid volumes. The target format is a
square sprite sheet, uploaded as a PNG, played with `FlipbookLayout` on a
`ParticleEmitter`.

- [Kenney Particle Pack](https://kenney.nl/assets/particle-pack): 80 particle sprites at 512x512. Licence: CC0.
- [thumbera pixel particle textures](https://thumbera.com/particle-textures-for-roblox): 266 pixel-art particle textures sized for Roblox. Licence: MIT.
- [ParticleFX Studio - free Roblox VFX packs](https://particlefx.studio/roblox): Free exported Roblox VFX packs. Licence: Proprietary, free use.
- [DevForum: Free to use cartoon particle effects (RedDuck765)](https://devforum.roblox.com/t/free-to-use-cartoon-particle-effects/244195): Cartoon particle pack from the DevForum. Licence: Author permission.
- [DevForum: MrObsil's Atmospheric Particle Kit](https://devforum.roblox.com/t/mrobsils-atmospheric-particle-kit/1184001): Atmospheric particle kit. Licence: Author permission.
- [?](https://devforum.roblox.com/t/over-600-free-particle-with-cix-library-a-particle-library-plugin/2864815): Large particle library with disputed provenance. Read the thread before use. Licence: Unclear.
- [EmberGen (JangaFX)](https://jangafx.com/software/embergen): VFX simulation. Paid, 30-day trial, no free tier. Licence: Commercial.
- [Riot Games - Art Education: Visual Effects](https://www.riotgames.com/en/artedu/visual-effects): Riot's VFX style guidance. Reference, not assets. Licence: Reference only.
- [Blender Mantaflow smoke/fire simulation](https://docs.blender.org/manual/en/latest/physics/fluid/index.html): Mantaflow smoke and fire to bake into flipbook sheets. Licence: GPL tool.
- [VFX Apprentice - LoL VFX design tips](https://www.vfxapprentice.com/blog/10-league-of-legends-vfx-design-tips): Readable breakdown of layered VFX design. Licence: Reference only.

## UI references

There is no dedicated Roblox UI gallery. Copy structure, never art.

- [Game UI Database](https://www.gameuidatabase.com/): Screenshots of shipped game UI, filterable by screen type. Licence: Reference only.
- [Interface In Game](https://interfaceingame.com/): Game UI and HUD screenshots. Licence: Reference only.
- [ScreensDesign (formerly UI Sources)](https://screensdesign.com/): UI pattern library, subscription. Licence: Paid.
- [Mobbin](https://mobbin.com/): App and game screen references. Licence: Paid.
- [Dribbble - game UI tag](https://dribbble.com/tags/game_ui): Concept shots. Rarely production-ready. Licence: Reference only.
- [Roblox DevForum - UI Design tag](https://devforum.roblox.com/tag/ui-design): Roblox-specific UI threads and showcases. Licence: Mixed.
- [Roblox UI documentation](https://create.roblox.com/docs/ui): The rules you are translating into. Licence: Docs.

## Icons and fonts

Roblox does not support uploading custom fonts to a published experience.
Use the built-in `Enum.Font` / `FontFace`, Creator Store fonts, or bake text
into images.

- [Lucide](https://lucide.dev/): Clean line icons. Licence: ISC.
- [Phosphor Icons](https://phosphoricons.com/): Six weights, large set. Licence: MIT.
- [Material Symbols (Google)](https://fonts.google.com/icons): Material Symbols. Licence: Apache-2.0.
- [game-icons.net](https://game-icons.net/): Game-specific icons: weapons, spells, status. Licence: CC BY 3.0.
- [Iconoir](https://iconoir.com/): Minimal icon set. Licence: MIT.
- [Tabler Icons](https://tabler.io/icons): Large consistent set. Licence: MIT.
- [Google Fonts](https://fonts.google.com/): Fonts. Check each family's licence before uploading. Licence: Mixed, mostly OFL.
- [Fontshare (Indian Type Foundry)](https://www.fontshare.com/): Quality display and text faces. Licence: ITF licence.
- [The League of Moveable Type](https://www.theleagueofmoveabletype.com/): Small, excellent OFL library. Licence: OFL.
- [Roblox Font enum (built-in fonts)](https://create.roblox.com/docs/reference/engine/enums/Font): Built-in font enum. The only guaranteed-safe option. Licence: Engine.

## Audio

Upload limits: under 20 MB, under 7 minutes. Import quotas are 2,000 per 30
days for ID-verified accounts and 100 for unverified (Roblox audio docs).

- [Roblox Creator Store audio (free SFX and music)](https://create.roblox.com/store/audio): Roblox audio library, including free tracks. Licence: Platform licence.
- [APM Music (Roblox partner library)](https://create.roblox.com/store/audio?creatorName=APMOfficial): APM Music on Roblox. Cannot be exported to other engines. Licence: Roblox-only.
- [Freesound](https://freesound.org/): Huge SFX library. Licence per sound, and many are CC BY-NC. Licence: Mixed.
- [Kenney Audio packs](https://kenney.nl/assets/category:Audio): Clean game audio packs. Licence: CC0.
- [OpenGameArt - CC0 audio filter](https://opengameart.org/art-search-advanced?field_art_licenses_tid%5B%5D=4&field_art_type_tid%5B%5D=12&field_art_type_tid%5B%5D=13): CC0 music and SFX filter. Licence: CC0 filter.
- [BBC Sound Effects (RemArc)](https://sound-effects.bbcrewind.co.uk/): BBC effects archive. Non-commercial only, so not for a monetised game. Licence: Non-commercial.
- [Pixabay (sound effects and music)](https://pixabay.com/sound-effects/): Wide SFX library under the Pixabay licence. Licence: Pixabay licence.
- [ZapSplat](https://www.zapsplat.com/): Free tier requires attribution, MP3 only. Licence: Attribution.
- [Sonniss GDC Game Audio Bundles](https://sonniss.com/gameaudiogdc): Huge royalty-free GDC bundles. Licence: Sonniss licence.

## Obsidian

The Roblox-specific vault ecosystem is thin. Borrow structure from TTRPG and
worldbuilding vaults, then rename the folders to game terms.

- [obsidian-game-design-vault (shawngraham)](https://github.com/shawngraham/obsidian-game-design-vault): University course vault with a GDD template. Licence: No licence declared.
- [Roblox-Obsidian-Vault (Filhao2019)](https://github.com/Filhao2019/Roblox-Obsidian-Vault): The only Roblox-specific vault found, built to feed an AI references. Licence: MIT.
- [claude-roblox-gamedev-kit (0CE4NS)](https://github.com/0ce4ns/claude-roblox-gamedev-kit): Vault plus Claude skills for Roblox asset review. Licence: No licence declared.
- [Obsidian-Table-Top-Templates (mProjectsCode)](https://github.com/mProjectsCode/Obsidian-Table-Top-Templates): Mature worldbuilding template set. Licence: See repo.
- [gdd-template (MaxyBlack)](https://github.com/MaxyBlack/gdd-template): Plain GDD skeleton, Obsidian compatible. Licence: See repo.
- [Dataview](https://github.com/blacksmithgu/obsidian-dataview): Query notes as tables. Slowing maintenance. Licence: MIT.
- [Templater](https://github.com/SilentVoid13/Templater): Templates with prompts and dates. Licence: MIT.
- [Excalidraw](https://github.com/zsviczian/obsidian-excalidraw-plugin): Hand-drawn diagrams inside notes. Licence: MIT.
- [QuickAdd](https://github.com/chhoumann/quickadd): Fast capture during playtests. Licence: MIT.
- [Canvas (core plugin)](https://help.obsidian.md/plugins/canvas): Core infinite canvas, no plugin needed. Licence: Docs.
- [Bases (core plugin)](https://help.obsidian.md/plugins/bases): Core database views. Licence: Docs.
- [spiralverse-game (published vault)](https://publish.obsidian.md/spiralverse-game/design/under-the-hood): A real published game design vault. Licence: Public site.
- [Indie Game Design Using Obsidian (Queen of Squiggles)](https://queenofsquiggles.github.io/guides/game-design-using-obsidian/): The closest thing to a canonical gamedev-in-Obsidian guide. Licence: Free article.

## Learning

- [Roblox tutorials hub](https://create.roblox.com/docs/tutorials): Official tutorial index. Licence: Docs.
- [Core curriculum (Roblox)](https://create.roblox.com/docs/tutorials/curriculums/core): Guided course that builds a 3D platformer end to end. Licence: Docs.
- [First experience path](https://create.roblox.com/docs/tutorials/first-experience): The documented first-experience path. Licence: Docs.
- [Build It, Play It challenges](https://create.roblox.com/docs/education/landing-pages/build-it-play-it): Under-an-hour official workshops. Licence: Docs.
- [Core loops (Roblox game design docs)](https://create.roblox.com/docs/production/game-design/core-loops): Official core loop explanation. Licence: Docs.
- [Get started creating (Roblox)](https://create.roblox.com/docs/get-started/creating): Account, Studio, templates, publishing basics. Licence: Docs.
- [Luau getting started](https://luau.org/getting-started): Luau from zero. Licence: Docs.
- [Luau syntax reference](https://luau.org/syntax): Luau syntax reference. Licence: Docs.
- [Luau type checking](https://luau.org/types): Type checking and inference. Licence: Docs.
- [Luau lints](https://luau.org/lint): Every Luau lint rule, explained. Licence: Docs.
- [Roblox Lua style guide](https://roblox.github.io/lua-style-guide/): Roblox's Lua style guide. Licence: Docs.
- [Scripting Resources Mega List](https://devforum.roblox.com/t/scripting-resources-mega-list/664453): Community index of scripting resources. Licence: Forum.
- [AlvinBlox (YouTube)](https://www.youtube.com/@AlvinBlox): Long-running Roblox scripting channel. Licence: Video.
- [TheDevKing (YouTube)](https://www.youtube.com/@TheDevKing): Beginner-to-intermediate scripting series. Licence: Video.
- [GnomeCode (YouTube)](https://www.youtube.com/@GnomeCode): Project-based Roblox development. Licence: Video.
- [RoBuilder (YouTube)](https://www.youtube.com/@RoBuilder): Scripting and game systems. Licence: Video.
- [Codecademy Luau reference](https://www.codecademy.com/resources/docs/luau): Luau reference in course format. Licence: Free docs.

## Community

- [DevForum Resources category](https://devforum.roblox.com/c/resources/71): Resources hub. Licence: Forum.
- [DevForum Community Tutorials](https://devforum.roblox.com/c/resources/community-tutorials/46): Community tutorials. Licence: Forum.
- [DevForum Community Resources](https://devforum.roblox.com/c/resources/community-resources/74): Community resources. Licence: Forum.
- [DevForum Scripting Support](https://devforum.roblox.com/c/help-and-feedback/scripting-support/55): Scripting support. Search before posting. Licence: Forum.
- [DevForum Announcements](https://devforum.roblox.com/c/updates/announcements/36): Platform announcements, where API changes land first. Licence: Forum.
- [awesome-roblox](https://github.com/awesome-roblox/awesome-roblox): Curated Roblox code and resources. Licence: See repo.
- [Roblox OSS Discord (code of conduct)](https://quenty.org/oss/conduct): Roblox OSS community code of conduct and entry point. Licence: Community.
- [roblox-template (tomglenn)](https://github.com/tomglenn/roblox-template): Minimal Rojo project template. Licence: MIT.
- [Rojo project template (Bura-Games)](https://github.com/Bura-Games/rojo-template): Batteries-included Rojo template. Licence: MIT.
- [Roblox Developer Challenge 2025](https://devforum.roblox.com/t/roblox-developer-challenge-2025/3389448): Official challenge, useful deadline for a first finished game. Licence: Forum.
- [?](https://devforum.roblox.com/t/list-of-all-major-third-party-roblox-asset-marketplaces/4843057): Third-party marketplaces, with the usual provenance warnings. Licence: Forum.
- [Roblox Creator Store](https://create.roblox.com/store): Creator Store. Inspect scripts in free models before using them. Licence: Platform.

## Discovery and analytics

Roblox publishes no fixed retention targets. Benchmarks are percentile
comparisons, so "good D1" depends on your genre and your cohort.

- [Roblox Discovery guide](https://create.roblox.com/docs/discovery): How discovery actually works. Licence: Docs.
- [Discovery FAQ](https://create.roblox.com/docs/discovery-faq): Discovery questions answered directly. Licence: Docs.
- [Retention analytics](https://create.roblox.com/docs/production/analytics/retention): Retention charts and what they mean. Licence: Docs.
- [Engagement analytics](https://create.roblox.com/docs/production/analytics/engagement): Session and engagement metrics. Licence: Docs.
- [Acquisition analytics](https://create.roblox.com/docs/production/analytics/acquisition): Where players came from. Licence: Docs.
- [Experiments (A/B testing)](https://create.roblox.com/docs/production/experiments): Built-in A/B experiments. Licence: Docs.
- [Thumbnails (publishing docs)](https://create.roblox.com/docs/production/publishing/thumbnails): Thumbnail rules and personalisation. Licence: Docs.
- [Benchmarks API](https://create.roblox.com/docs/cloud/guides/analytics/benchmarks): Benchmarks API. Percentile comparisons, experimental. Licence: Docs.
- [Thumbnail personalisation tips (staff)](https://devforum.roblox.com/t/5-tips-from-roblox-staff-to-get-the-most-out-of-thumbnail-personalization/3471689): Staff advice on thumbnail testing. Licence: Forum.
- [Recommended for You algorithm Q&A (video page)](https://create.roblox.com/docs/videos/recommended-for-you-algorithm-q-a): Staff Q&A on the recommendation system. Licence: Docs.
- [?](https://devforum.roblox.com/t/my-research-on-the-roblox-algorithm-discovery-for-experiencesgames/2707618): Community research. Treat as hypothesis, not contract. Licence: Forum.

## Licence traps and dead ends

Read this before you download anything.

- **Google Poly is dead.** `poly.google.com` returned 502. Use Poly Pizza or
  Icosa Gallery; archived Poly models are mostly CC BY, so credit is required.
- **EmberGen has no free tier.** 30-day trial, then paid.
- **Human Generator is paid.** There is no free model on subscription.
- **Unity VFX Graph and the Unity Asset Store** are licensed for Unity
  projects only. Usable as design reference, nothing more.
- **BBC Sound Effects** is non-commercial and formal-education only. Not for a
  monetised Roblox experience.
- **Blend Swap's General Asset License** has no readable commercial summary.
  Skip GAL assets entirely.
- **Sketchfab CC0 filter**: the widely copied licence id `322a749b...` is
  CC Attribution, not CC0. The CC0 id is `7c23a1ba...`.
- **Mixamo** grants use in games but forbids redistributing the animations as
  an animation library.
- **Creator Store audio** is licensed for Roblox only. It cannot be exported.
- **Custom fonts cannot be uploaded** to a published experience.
- **DevForum "free to use" particle packs** frequently carry no licence text,
  and at least one large pack has admitted stolen assets. Screenshot the
  permission post and record it.
- **Anything GPL or AGPL** in a closed experience is a legal conversation you
  do not want. Read the licence before you paste the module.

## Bot-walled links, verified in a browser

These returned 403 or 429 to an automated request. They work for a human.

- [Poly Pizza](https://poly.pizza/): low-poly models, 403 to bots.
- [Blend Swap](https://blendswap.com/): .blend files, 403 to bots.
- [Smithsonian 3D](https://3d.si.edu/): open access scans, 403 to bots.
- [Game UI Database](https://www.gameuidatabase.com/): UI screenshots, 403.
- [Behance game UI search](https://www.behance.net/search/projects?search=game%20ui): 403.
- [Pixabay sound effects](https://pixabay.com/sound-effects/): 403.
- [ZapSplat](https://www.zapsplat.com/): 403.
- [Sonniss GDC bundles](https://sonniss.com/gameaudiogdc): 403.
- [ActionVFX free collections](https://www.actionvfx.com/collections/free-vfx): 429.
- [Font Squirrel](https://www.fontsquirrel.com/): 403.
- [cursor.directory](https://cursor.directory): 429, Cursor rules registry.

## Niche but gold

- **Rojo sourcemaps**: regenerate after adding files, or `luau-lsp` types go
  stale silently.
- **Studio device emulator**: the phone pass is not optional. Most players are
  on phones.
- **Open Cloud Assets API**: upload meshes and decals in a loop instead of
  clicking Import 3D fifty times.
- **PolicyService**: check paid-random-item and regional restrictions per
  player before showing a crate.
- **BindToClose plus session locking**: the two things between you and a
  "my data got wiped" review.
- **`/docs/api/search`**: ask a whole question, not keywords. It matches on
  meaning and returns the exact Markdown URL.
- **`best-practices.json`**: if a feature is `beta`, the player may need to
  enable it; if it is `deprecated`, do not write it.
- **Do not fetch `llms-full.txt`**: it will eat your context and answer less
  than one page would.

