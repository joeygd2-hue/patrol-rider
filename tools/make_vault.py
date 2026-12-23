#!/usr/bin/env python3
"""Generates the Obsidian-compatible knowledge base under vault/PATROLRIDER.

Open the REPOSITORY ROOT as an Obsidian vault: wikilinks such as
[[GAME_DESIGN]] then resolve to docs/ and research/ files as well.

Notes are regenerated from the STATUS table below; edit the table (or the
long-form docs they point to), not the generated notes. Hand-written notes
(Development Logs, Bugs) are never overwritten.
"""
import os, textwrap, datetime

ROOT = os.path.join(os.path.dirname(__file__), "..", "vault", "PATROLRIDER")

# feature: (folder, purpose, design, architecture, dependencies, status, testing, known issues)
FEATURES = {
    "Vehicle Chassis": ("04 - Vehicle Engineering",
        "Make driving the reason people join: responsive, stable, distinct per vehicle.",
        "Original raycast, single-rigid-body chassis. Pure `ChassisSim.step` (suspension by frequency/damping ratio, combined-slip tyres, torque curve, auto/manual gearbox, RWD/FWD/AWD, ABS/TCS/stability, aero, governed top speed, Focus boost). See [[GAME_DESIGN]] §3.",
        "`Shared/Vehicle/ChassisSim` (pure) · client `VehicleController` (PreSimulation forces, wheel visuals) · `InputController` · `CameraController` · server `VehicleService` (spawn, ownership, motion validation). Classic network ownership; Server Authority is a later adapter. [[ARCHITECTURE]] §3, §6.2.",
        "VehicleBuilder (art), GarageService (backend), WorldService (world), RoadGraph (lead).",
        "{vehicle}",
        "Offline numeric rig (`tests/sim`): rest stability at 20–240 FPS, 0–60, top speed, braking, skidpad, lane change, slope hold, gearbox behaviour — for every catalog vehicle. In-engine feel: manual checklist in `docs/reports/vehicle-dynamics.md`.",
        "Never run in the Roblox engine. Handling of the two reference games is unmeasured ([[01-reference-games]] §E.1)."),
    "Vehicle Catalog and Progression": ("05 - Vehicle Progression",
        "Retention through a collection that feels different car to car.",
        "14 vehicles, 5 tiers, invented marques, two free starters, rank gate + credit price. [[GAME_DESIGN]] §3.",
        "`Shared/Config/VehicleCatalog` (VehicleDef = summary + chassis spec + BodySpec + audio profile + slots).",
        "Chassis (vehicle), Ranks/Economy (backend), VehicleBuilder (art).",
        "{vehicle}",
        "Tier ordering and garage-card numbers asserted against the sim; pacing checked by the economy simulator.",
        "Prices and gates need live data to tune."),
    "Vehicle Customization": ("06 - Vehicle Customization",
        "Self-expression and a credit sink that never sells power.",
        "Exterior, lighting, sirens, interior and balanced setup trade-offs; persisted per vehicle. [[GAME_DESIGN]] §3.",
        "`Shared/Config/Customization` (slots, items, sanitize) · `VehicleBuilder.applyLoadout` · server `GarageService` (purchase, apply, plate filtering).",
        "VehicleCatalog, DataService, MonetizationService (cosmetic pass items), TextService filtering.",
        "{art} / {backend}",
        "Every item applies without error; sanitize rejects unknown/unowned/foreign-slot items; plate text filtered.",
        "Part-built visuals only until meshes are imported."),
    "City and Roads": ("07 - Map and Environment",
        "A highway-first world built for 140–220 mph pursuit through traffic.",
        "Meridian City: divided 4+4-lane highway loop (≥ 40k studs) with interchanges, tunnels, bridges; downtown grid, commercial, residential, industrial, civic HQ, test track. [[GAME_DESIGN]] §4.",
        "`Shared/World/Map/MapPlan` (pure, from `tools/map`) → `PlanTypes.Plan` → `RoadGraph` (lead) and `WorldBuilder` (geometry). `WorldService` builds at boot; day/night and weather as Workspace attributes; `EnvironmentController` renders signals/lights/weather locally.",
        "RoadGraph, GameConfig.",
        "{world}",
        "Plan validity (strong connectivity, signals, neighbours), determinism, reachability of every POI, part budget, build runs in the harness.",
        "Visual quality unverified until seen in Studio; streaming radii need in-engine tuning."),
    "Dispatch and Radio": ("08 - Dispatch and Radio",
        "Make every call feel like a call.",
        "Grammar: tone · addressee · incident · vehicle · location · response code; updates and Code 4; three dispatcher personalities; text always, voice through platform text-to-speech with a radio filter. [[02-gta-police-mods]] §4.2–4.3.",
        "`Shared/Dispatch/DispatchComposer` + `Config/DispatchLexicon` (pure) · server `DispatchService` (priority queue, unit status) · client `DispatchController` · `RadioController` (voice/tones).",
        "IncidentService, RoadGraph.describe, AudioTextToSpeech (rate limited: 1 + 6×CCU per minute).",
        "{pursuit} (logic) / {ui} (voice + panel)",
        "Composer: grammar order, ≤ 280 chars, no immediate repeats, every incident renders every form.",
        "Voice quality and rate limits can only be judged in a live server."),
    "Radar": ("09 - Radar Systems",
        "The patrol loop's trigger: find the violator yourself.",
        "Front/rear antennas; TARGET (nearest in beam) / LOCK / PATROL windows; auto-lock at limit + threshold; plate reader; server-verified readings. [[02-gta-police-mods]] §4.1.",
        "`Shared/Radar/RadarMath` (pure) · client `RadarController` (display state) · server `RadarService` (`RadarLock` verification).",
        "TrafficController views, VehicleController state, TrafficService/VehicleService poses.",
        "{traffic}",
        "Cone/range edges, nearest vs fastest, closing-speed correction, auto-lock, server rejection of out-of-beam locks.",
        "—"),
    "Traffic AI": ("10 - AI Traffic",
        "Dense, believable traffic is the content.",
        "Server lane agents (IDM car following, safe lane changes, signals, six personalities, emergency yielding, suspect overrides); clients render pooled local models with dead reckoning. [[GAME_DESIGN]] §2.",
        "`Shared/Traffic/TrafficModel` (pure) · `TrafficCodec` (buffer snapshots, unreliable 10 Hz) · server `TrafficService` (population around players, relevancy) · client `TrafficController`.",
        "RoadGraph, CivilianBuilder, VehicleService poses.",
        "{traffic}",
        "10-minute sim with zero overlaps, signal obedience, personality differences, codec size ≤ 900 bytes, contact-report validation.",
        "Collision feel between a client-simulated car and anchored local traffic is unverified in engine."),
    "Multiplayer": ("11 - Multiplayer",
        "Company on patrol; coordination pays.",
        "16-player servers; shared incidents with contribution-based credit; squads (+5% per squadmate to +20%). [[GAME_DESIGN]] §2.3.",
        "Server-authoritative incidents and traffic; client-owned vehicles with server motion validation; `Core/Net` validated, rate-limited remotes.",
        "All services.",
        "{pursuit} (shared incidents) / wave 2 (squads)",
        "Multi-unit pursuit tests with fake players; remote spam and malformed input dropped.",
        "No real multi-client test has been possible."),
    "Pursuit": ("12 - Game Modes",
        "The main event.",
        "Resolve + Arrest Progress, pressure zone, levels L1–L5 with dispatch assets, gadgets, Precision combo, Focus, visual-lost/search/escape. Non-contact by design. [[GAME_DESIGN]] §2.3.",
        "`Shared/Pursuit/PursuitLogic` (pure reducer) · server `IncidentService` · client `PursuitController`.",
        "TrafficService suspect API, VehicleService poses, EconomyService, ProgressService.",
        "{pursuit}",
        "Scenario tests: clean tail wins, hanging back never wins, contact never helps, escape path, level timing, co-op scaling, payout sums.",
        "Tuning needs real play."),
    "Game Modes": ("12 - Game Modes",
        "Distinct ways to play, each a finished slice.",
        "Free Patrol, Training, Highway Enforcement, Time Attack, Pursuit Challenge, Elite Pursuit, squads. [[GAME_DESIGN]] §5.",
        "`ActivityService` / `ActivityController` running as activities inside the same server.",
        "IncidentService.createScripted, LeaderboardService.",
        "not started — next wave",
        "Per-mode state machine tests.",
        "—"),
    "UI and HUD": ("13 - UI and UX",
        "A driving-game interface that never hides the road.",
        "HUD cluster, radar head, lights strip, minimap, dispatch transcript, pursuit HUD, garage with stat deltas and cart, career file, settings; touch and controller first-class. [[GAME_DESIGN]] §8.",
        "`Client/UI/*` kit + UI controllers that read gameplay controllers' state and Signals ([[ARCHITECTURE]] §5–6).",
        "Every client gameplay controller.",
        "wave 2",
        "Construction smoke tests in the harness; layout must be checked on device.",
        "No rendering available offline."),
    "Audio": ("14 - Audio",
        "Engines, sirens and radio carry half the feeling.",
        "Per-vehicle engine profiles, sirens (wail/yelp/phaser/hi-lo), radio chain, mix buses with user volumes. [[GAME_DESIGN]] §9.",
        "`Config/AudioManifest` (ids) · synthesised originals in `assets/audio` (`tools/audio`) · client `AudioController`, `VehicleAudioController`, `RadioController` on the Audio API (AudioPlayer/Wire/AudioEmitter).",
        "Uploads to Roblox (ids are 0 until then); platform text-to-speech.",
        "{art} (assets) / {ui} (runtime)",
        "Loop seams, levels, durations, manifest ↔ file consistency.",
        "No engine/siren audio exists first-party on Roblox; the game is silent for those until the generated files are uploaded."),
    "Monetization": ("15 - Monetization",
        "Sustainable without selling power or loss-recovery.",
        "Cosmetic and convenience passes, cosmetic bundles; no pay-to-win. [[GAME_DESIGN]] §7, `docs/MONETIZATION.md`.",
        "`MonetizationService` (pass ownership, idempotent ProcessReceipt) · `Config/Monetization` (ids 0 until created).",
        "DataService, PolicyService.",
        "{backend}",
        "Receipt replay grants once; failed save never grants.",
        "Product and pass ids must be created in Creator Dashboard."),
    "Data and Progression": ("16 - Technical Architecture",
        "Persistent career that survives failures.",
        "12 ranks, credits, conduct, career stats, dailies, achievements. [[GAME_DESIGN]] §6.",
        "`DataService` (session-locked profiles, in-memory backend for Studio/tests) · `EconomyService` · `ProgressService` · `GarageService` · `LeaderboardService`.",
        "DataStoreService.",
        "{backend}",
        "Load/save/rejoin, shutdown flush, failure injection, corrupt-data recovery against mocks.",
        "Never run against real DataStores."),
}

STATUS = {
    "vehicle": "merged on main, offline-tested (chassis, 14 cars, input, camera, motion validation); awaiting in-engine test",
    "world": "merged on main, offline-tested (city, roads, lighting, weather, visual upgrade track A); awaiting in-engine test",
    "traffic": "merged on main, offline-tested (lane-agent traffic, six personalities, radar); awaiting in-engine test",
    "pursuit": "merged on main, offline-tested (dispatch, incidents, pursuit, rewards); awaiting in-engine test",
    "art": "merged on main, offline-tested (part-built cars, mesh loader, lights, 138 items, 64 original sounds not yet uploaded)",
    "backend": "merged on main, offline-tested (session-locked data, economy, garage, monetization plumbing, leaderboards)",
    "ui": "merged on main, offline-tested (HUD, dispatch, pursuit, radar, minimap, menus, garage, settings, touch, runtime audio)",
}

FOLDERS = [
    "00 - Project Overview", "01 - Research", "02 - Reference Games", "03 - GTA Police Mod Research",
    "04 - Vehicle Engineering", "05 - Vehicle Progression", "06 - Vehicle Customization",
    "07 - Map and Environment", "08 - Dispatch and Radio", "09 - Radar Systems", "10 - AI Traffic",
    "11 - Multiplayer", "12 - Game Modes", "13 - UI and UX", "14 - Audio", "15 - Monetization",
    "16 - Technical Architecture", "17 - MCP and Skills", "18 - Testing", "19 - Bugs",
    "20 - Release Planning", "21 - Development Logs", "22 - Graphics Library",
    "23 - External Vaults",
]

STATIC = {
"00 - Project Overview/PATROLRIDER.md": """
# PATROLRIDER

**The trooper's seat in a no-hesi highway** — a multiplayer Roblox police highway-pursuit driving game.
Working title PATROLRIDER (first-page Roblox search found no experience with this name; not a trademark search).

- Design: [[GAME_DESIGN]]
- Architecture (binding contracts): [[ARCHITECTURE]]
- Research: [[01-reference-games]] · [[02-gta-police-mods]] · [[03-video-research]] · [[04-repository-audit]] · [[05-roblox-platform-docs]]
- Testing: `docs/TESTING.md`, `tests/README.md`
- Graphics library (30 expert notes on high-end Roblox visuals): [[00 - Index]] in `22 - Graphics Library`, plan in `docs/VISUAL_UPGRADE_PLAN.md`
- External vaults (downloaded expert knowledge bases: Roblox vaults, Polycount, Blender and Godot manuals, PBR references; licences and digests): [[00 Index]] in `23 - External Vaults`
- Status board: [[Feature Status]]
- Log: [[Development Log]]

## How this vault works
Open the **repository root** as the Obsidian vault so links reach `docs/` and `research/`. Feature notes in
the numbered folders are generated by `tools/make_vault.py` from one status table; long-form truth lives
in `docs/`. The development log and bug notes are hand-written and never overwritten.

## Alternative names considered (all end in RIDER)
PATROLRIDER (kept) · PURSUITRIDER · CODERIDER (as in "Code 3") · INTERCEPTRIDER · HIGHWAYRIDER · SIRENRIDER.
""",
"01 - Research/Research Index.md": """
# Research index

| Report | What it is | Access achieved |
|---|---|---|
| [[01-reference-games]] | The two mandatory references resolved to **Ghost Driver** and **Night Rider**; 24 games surveyed | Public APIs, pages, official trailers frame-by-frame. Nobody played either game; no YouTube footage. |
| [[02-gta-police-mods]] | LSPDFR ecosystem, radar, dispatch, lighting, takedown abstractions | Source/README-level for open projects; lcpdfr.com blocked (captcha) |
| [[03-video-research]] | 51-video database | **Metadata only** — YouTube refused every per-video request from this machine |
| [[04-repository-audit]] | Every candidate repository verified; chassis architectures read from source | Clone-level; GitHub API unavailable |
| [[05-roblox-platform-docs]] | Current Roblox API ground truth, 55 gotchas | creator-docs at 2026-12-19, API dump v0.751 |

Open items that need a person: 30–60 minutes of hands-on play in each reference with recording
(handling numbers, camera lag, collision response); re-running the video pass from a connection YouTube serves.
""",
"02 - Reference Games/Reference Games.md": """
# Reference games

Full report: [[01-reference-games]].

- **Ghost Driver** (Tilted Vehicles) — highway traffic-cutting in cars; near-miss combo economy; 15-player servers; AI police with a 5-star wanted scale; weekly limited cars. 97% liked, but 96% of joiners never reach level 10.
- **Night Rider** (Night Rider Official) — the same on motorcycles; night/rain look; best-in-class garage (live stat deltas, cart); opt-in police chases with stars, bounty, heat and "EVADING %".
- **Patrol Sim** — not a reference but the main competitor: on-foot first-person policing, 12-player servers, rank ladder, highway division gated late.

What we take: dense same-direction traffic, 140–220 mph, near-miss scoring (as the Precision combo), deep garage, night look, small servers, weekly drops.
What we change: the player is the officer; progression is a rank ladder; takedowns are skill and non-contact; nothing sold that recovers a loss.
""",
"03 - GTA Police Mod Research/Police Mod Findings.md": """
# Police mod findings

Full report: [[02-gta-police-mods]] (34-row translation table, 12 original example calls).

Adopted: three-window radar with nearest-in-beam target and auto-lock; clip-order dispatch grammar; four lighting stages on one control; pursuit levels with timed dispatch assets; Resolve + Arrest Progress instead of contact; MDT-lite (calls / vehicle / log).
Name checks: Prowler Radar is real; "Dual Strike Radar" and "Dynamic Dispatch" were not found (closest: Stalker Dual SL Radar, Seeker Dual DSR, Dynamic Callouts).
Guardrails: nothing copied, no real product identities, no real-technique simulation, all audio original.
""",
"17 - MCP and Skills/Environment Audit.md": """
# Development environment audit (2026-12-21)

The build session runs in a **cloud Linux container**, not on the owner's computer.

| Item | Found |
|---|---|
| Claude Code | 2.1.353 |
| Roblox Studio | **not available** (Windows/macOS only) |
| Roblox Studio MCP | not available here. Studio now ships a built-in MCP server (run code, edit scripts, playtest, console, screenshots) — usable once a Windows/macOS machine with Studio is attached. See [[04-repository-audit]] §3 |
| Blender / Blender MCP | not installed |
| Obsidian vault / Obsidian MCP | none found on this machine; this folder is the vault |
| Git | 2.43 (local repository; no remote yet) |
| Node / Python | 22 / 3.13 |
| Rojo, Lune, StyLua | built from source here (7.8.1, 0.11.2, 2.7.0) |
| luau-lsp | 1.71.0 built from source, with current Roblox type definitions |
| Attached computers | none |

## Consequences
- Everything is built as a Rojo project and verified offline: place build, strict type check, and an emulated-Roblox test harness ([[ARCHITECTURE]] §0, `tests/README.md`).
- Nothing has run in the engine. Driving feel, visuals, audio and multi-client behaviour are unverified.

## Smallest manual actions that unlock in-engine work
1. **Open the built place** (`build/PATROLRIDER.rbxlx`) in Studio, press Play, and send back the Output log — fastest first signal.
2. **Attach a computer with Studio** to the session (Claude desktop app → Settings → Claude Code → Remote Control) so the Studio MCP server can be driven directly.
3. **Open Cloud API key** for a test universe: allows publishing the place and running headless Luau / test servers from here, and uploading the generated audio. See [[05-roblox-platform-docs]] §16.
""",
"18 - Testing/Testing Overview.md": """
# Testing overview

- Strategy and feature × test matrix: `docs/TESTING.md`
- Harness guide: `tests/README.md`
- One command: `tools/check.sh` (Rojo build → strict type check → Lune test suite)

Offline tests execute the real modules in an emulated Roblox (property names and types validated, virtual clock, fake players and remotes). They do **not** cover physics, rendering, audio, layout or real networking; those are listed as in-engine manual checks.
""",
"19 - Bugs/Bug Tracker.md": """
# Bug tracker

The live tracker is `docs/BUGS.md` (severity definitions and open defects). Add notes here for investigations that need more room; link them from the tracker.
""",
"20 - Release Planning/Release Planning.md": """
# Release planning

- Checklist: `docs/RELEASE_CHECKLIST.md`
- Monetization catalogue: `docs/MONETIZATION.md`
- Live operations: `docs/LIVE_OPS.md`

Platform facts to plan around ([[05-roblox-platform-docs]] §15): a new experience reaches only age-checked 16+ users until the owner completes verification, 2FA, the maturity questionnaire, the Plus/Premium-or-fee requirement and a 100-engaged-plays evaluation. Target maturity: Minimal. Publishing, purchases and account changes always need the owner's approval.
""",
}

def write(path, text, overwrite=True):
    full = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    if not overwrite and os.path.exists(full):
        return
    with open(full, "w") as handle:
        handle.write(textwrap.dedent(text).strip() + "\n")

def main():
    for folder in FOLDERS:
        os.makedirs(os.path.join(ROOT, folder), exist_ok=True)
    for path, text in STATIC.items():
        write(path, text)
    rows = []
    for name, (folder, purpose, design, arch, deps, status, testing, issues) in FEATURES.items():
        status_text = status.format(**STATUS)
        rows.append(f"| [[{name}]] | {status_text} |")
        write(f"{folder}/{name}.md", f"""
# {name}

## Purpose
{purpose}

## Design specification
{design}

## Technical architecture
{arch}

## Dependencies
{deps}

## Implementation status
{status_text}

## Testing criteria
{testing}

## Known issues
{issues}
""")
    write("00 - Project Overview/Feature Status.md", "# Feature status\n\nGenerated " + datetime.date.today().isoformat()
          + " by `tools/make_vault.py`. \"Complete\" is only used for features whose tests pass; nothing is verified in engine yet.\n\n| Feature | Status |\n|---|---|\n"
          + "\n".join(rows) + "\n")
    write("21 - Development Logs/Development Log.md", """
# Development log

## 2026-12-21 — Phase 1 (research) and Phase 2 (foundation)
- Audited the environment: cloud Linux container, no Studio/Blender/Obsidian, no attached computer. Decided to build as a Rojo project verified offline. See [[Environment Audit]].
- Five research passes. The two reference links resolved to Ghost Driver and Night Rider (traffic-cutting games where the player is the runner) → positioning: *the trooper's seat in a no-hesi highway*. Video pass is metadata-only (YouTube refused per-video requests; an attempt to work around it was blocked by the session's permission system and not pursued).
- Toolchain built from source: Rojo, Lune, StyLua, luau-lsp. Selene dropped (cannot fetch its Roblox standard library through the session proxy).
- Lead wrote: core modules (Signal, Trove, Log, Rng, Check, Net, Spring, Units, Loader), shared types, remote declarations, PlanTypes + RoadGraph + fixture plan, the offline test harness, design and architecture documents, and interface stubs so the game boots end to end. 46 offline tests passing.
- Decisions: raycast single-rigid-body chassis with classic network ownership (Server Authority later as an adapter); server-simulated lane-agent traffic rendered client-side; non-contact pursuit (Resolve + Arrest Progress); UserInputService behind an InputController interface (Input Action System swappable later); ProfileStore to be vendored for persistence; 16-player servers.
- Launched six engineers in isolated worktrees: vehicle, world, traffic & radar, dispatch & pursuit, art & audio, backend.
""", overwrite=False)

if __name__ == "__main__":
    main()
