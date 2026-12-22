# Roblox-Obsidian-Vault

An [Obsidian](https://obsidian.md) vault of references for building Roblox games with AI. It studies what the most-played Roblox games do — game design, 3D assets, UI/GUI, animation and cutscenes, SFX, VFX and code — and links every claim back to its source.

## How to use it

1. Clone the repo and open the folder as a vault in Obsidian (*Open folder as vault*).
2. Start at `00 Home.md`.
3. Point your AI agent (Claude Code, Codex, Cursor…) at the folder. `AGENTS.md` / `CLAUDE.md` tell it how to read and extend the vault.

## Install as Claude Code plugins

Each topic ships as its own plugin with one skill, so Claude loads only the notes for that topic. Asking for "cartoony UI" uses the `cartoony-ui` skill instead of searching the whole vault.

```
/plugin marketplace add VentuZAB1/Roblox-Obsidian-Vault
/plugin install cartoony-ui@roblox-obsidian-vault
```

Plugins: `cartoony-ui`, `horror-ui`, `roblox-ui`, `roblox-top-games`, `roblox-game-design`, `roblox-3d-models`, `roblox-animation`, `roblox-audio`, `roblox-vfx`, `roblox-coding`, `voxel-models`.

The plugins live in the hidden `.plugins/` folder and are generated from the notes. After editing notes, run `python _tools/build_plugins.py` and commit the result. CI fails if they are out of date. To add a plugin, add an entry to `PLUGINS` in that script. Me myself would recommend having both the obsidian vault and the plugin so that Claude can see the reference images and videos too.

## What's inside

| Folder | Contents |
|---|---|
| `01 Games/` | Profiles of the top 20 "Top Playing Now" games + 7 chart staples, and a dated chart snapshot |
| `02 Game Design/` | Virality, gameplay loops, retention, monetization, thumbnails, discovery, launch checklist |
| `03 3D Assets and Models/` | Low → high fidelity tiers, art styles, when to use each, Blender → Studio, budgets, sources |
| `04 UI and GUI/` | UI breakdown of every top game, principles, patterns, Luau UI components |
| `05 Animation and Cutscenes/` | Locomotion, idle/breathing, jump, crouch, combat, emotes, Moon Animator, cameras |
| `06 SFX and Audio/` | Game sounds, satisfying-sound design, tools, libraries, audio code |
| `07 VFX/` | Effects of top games, particles/beams/trails, VFX packs, textures, VFX code |
| `08 Coding/` | Architecture, data, networking, security, genre systems, open-source libraries |

## Development planning and review

The workflow folder includes four original guides with matching blank worksheets: feature build contracts, third-party asset intake, device/multiplayer test records, and release/rollback planning. Start at `10 Reference Workflows/Reference Workflows MOC.md`. Copy completed records into the relevant private project; keep this public library free of credentials and private logs.

These additions are passive Markdown. They add no scripts, dependencies, hooks, remote embeds, automatic GitHub actions or changes to agent configuration. They do not install the upstream skill pack or establish that a game or outside asset is safe. Each guide credits the pinned [AshExplained/roblox-skills](https://github.com/AshExplained/roblox-skills/tree/a3a7b940f0899d4a69c1a7df625996bdfc917388) planning inspiration; the text is independently written.

## Data

Game stats come from Roblox's public APIs (`explore-api` chart sorts and `games.roblox.com`), snapshot **2026-11-02**. Raw data lives in `_Data/`.

## Effects and sounds

Start with [VFX and Audio Brief](10%20Reference%20Workflows/VFX%20and%20Audio%20Brief.md) for a shared cue timeline and verification plan. [VFXmith Reference Library](07%20VFX/VFXmith%20Reference%20Library.md) provides offline search across 1,188 effect records and links to the pinned upstream layer cards. [LihFolk SFX Guide](06%20SFX%20and%20Audio/LihFolk%20SFX%20Guide.md) routes sound design, playback, mixing and accessibility work to the credited original chapters. The generated `roblox-vfx` and `roblox-audio` skills both include the brief.

VFXmith metadata is MIT-licensed by Frxctured. Its downloadable models, media and Roblox assets keep their individual terms. See [VFXmith Source and Security Review](07%20VFX/VFXmith%20Source%20and%20Security%20Review.md) and the [bundled license](https://github.com/Filhao2019/Roblox-Obsidian-Vault/blob/d8d1a62c33034ceacf6b03ed7e1b25dce7e7e320/_Data/vfxmith/LICENSE.txt).

## Notes

- References are links to their original sources; text is paraphrased. Game names and assets belong to their owners — study patterns, don't copy content.
- Luau code marked `status: untested` hasn't been run in Studio yet.

MIT License.

## Visual reference library — v1.1.0

Open `09 Visual References/Visual References MOC.md` for five study boards containing 21 local images and 9 local MP4 clips (50.4 MB). Examples cover environment art, PBR materials, UI, animation, particles, beams and spatial audio. Each includes a source link and study prompt. Obsidian plays local videos inline; other Markdown viewers may require opening the file.

Roblox documentation media is **CC BY 4.0**, separately from the vault text's MIT license. See `09 Visual References/Media Attribution and Reuse.md`, `_Media/ROBLOX-CC-BY-4.0.txt` and `_Data/visual-media-2026-11-02.json` for attribution and checksums. Use `_Templates/Visual Reference Template.md` to add your own references.

## Reference workflows — v1.2.0

Start at `10 Reference Workflows/Reference Workflows MOC.md` for five original build briefs, a selection worksheet, and a workflow for converting inspected references into Roblox tasks. `Roblox AI External Library.md` credits [izzyfrm/roblox-ai](https://github.com/izzyfrm/roblox-ai) and links its 12 categories at a reviewed revision. External images remain online and are not included or relicensed here. The reviewed upstream repository contains no plugin package; this update adds reference workflows, not a software installation.

## Local tools and evidence — v1.3.0

Run `python _tools/vault.py search "mobile UI"` to find notes with their status, `python _tools/vault.py read "Note Title" --heading "Heading"` for a section, and `python _tools/vault.py check` for note/link/embed/media integrity checks. Python 3.10+, standard library only; no model, key, installation or network required. See `_tools/README.md` and `10 Reference Workflows/Vault Tools and Evidence.md`.

New troubleshooting, evidence-review and evidence-record notes connect symptoms and project acceptance criteria to the library. GitHub Actions runs the checker and regression tests. These are structural checks, not verification of Roblox APIs or runtime behavior. Existing code stubs remain stubs.

Inspired by the tooling ideas in [LihFolk Vault V2](https://github.com/lihfolk-cy/v2-vault/tree/43ba05dbad93e9ff4e4b06633d10260ca59f0602); the implementation is original to this repository. No upstream hooks, plugin, gameplay modules or asset pack is bundled.

## Research expansion — v1.4.0

Seven former stubs now contain sourced guidance; Pressure is an additional game reference. See `10 Reference Workflows/Research Coverage and Next Additions.md` for exact coverage and remaining gaps. New illustrations reuse the existing offline documentation library; horror profiles also link online official thumbnails that may change or expire. No game media was downloaded or relicensed.

## v2 — LihFolk V2 import and visual boards

`11 LihFolk V2/` holds an unchanged, credited copy of the notes from [LihFolk Vault V2](https://github.com/lihfolk-cy/v2-vault) (CC BY 4.0, see that folder's `LICENSE.md` and `ABOUT THIS IMPORT.md`). Start with its `00 Start Here.md`, `SYMPTOMS.md` or `ROUTER.md`; avoid loading its 340 KB `INDEX.md` into an AI session.

`09 Visual References/` adds boards for game UI, high-fidelity Roblox models, game thumbnails, VFX packs and animation videos. Their images load from the original hosts and need internet access.
