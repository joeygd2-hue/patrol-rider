# Board

Status words: todo · doing · ready-for-test · verified · blocked.

## Cloud session (code, tests, docs)

| Item | Status | Notes |
|---|---|---|
| Core, networking, road graph, offline test harness | verified offline | never run in engine |
| City generator, world builder, lighting, day/night, weather | ready-for-test | first build in `build/`; owner reports it looks poor — see visual plan |
| Graphics library and visual upgrade plan | done | `vault/PATROLRIDER/22 - Graphics Library/`, `docs/VISUAL_UPGRADE_PLAN.md` |
| Visual upgrade track A (code-only world visuals) | ready-for-test | merged; before/after checklist in `docs/reports/world.md` |
| Vehicle chassis, 14-car catalog, input, camera, vehicle service | ready-for-test | merged; first drivable build — see from-cloud.md |
| Dispatch, incidents, pursuit | verified offline | merged; 226 tests on main; needs vehicles + traffic before it can be played. Checklist in `docs/reports/pursuit.md` |
| Data, economy, garage, monetization, analytics | ready-for-test | merged; checks in `docs/TESTING.md` §4 |
| Traffic AI and radar | ready-for-test | merged; checklist in `docs/reports/traffic.md` |
| Vehicle builder (part-built fallback + loader for `.rbxm` mesh vehicles), lights, customization, audio synthesis | ready-for-test | follows the mesh contract in `docs/LOCAL_SESSION.md` |
| UI, HUD, menus, runtime audio | ready-for-test | merged; full loop test requested |
| Game modes, squads, tutorial | ready-for-test | merged; 946 offline tests; checklist in `docs/reports/modes.md` |
| In-engine feedback round 1: boot fixes (B-010, B-012), debug clock/weather, capability lint | done | on main |
| Round 2 (owner-recording targets): vehicle lights, camera, seat | ready-for-test | `docs/reports/round2-look-checklist.md` 1–9 |
| Round 2: world night lighting, roads, trees, boot hitch | ready-for-test | same checklist, 10–20 |
| Round 2: world structures (HQ hub, facades, roofs, tunnels, map edge) | ready-for-test | same checklist, 29–38 |
| UI overhaul (owner: 1000x better) | ready-for-test | same checklist, 39–46 |
| World dressing and landmarks | ready-for-test | same checklist, 21–28 |
| Audio overhaul (engine model, mix, menu and hub sound) | done | replaced by round 3 below |
| Round 3: car meshes without uploads (`sentinel`, `stratos`, `vantor`, `monarch`, `outrider`, `patrolman`, `warden`, `mustero`, `fury_interceptor`, `warden_srx`, `sentinel_pi`, `bastion`, `dart`, `fury`, `outrider_hp`), police equipment, distance switching | ready-for-test | 16 more cars in work; `assets/blender/carkit/README.md` |
| Round 3: working cockpit (dials, odometer, wheel, shifter, pedals) | ready-for-test | see from-cloud.md, "round 3 is ready to look at" |
| Round 3: high-speed physics, faster cars | ready-for-test | 131 to 260 mph stock, 317 mph fully tuned, offline only |
| Suspects that fight back (moves, driver styles, HUD call-outs) | ready-for-test | offline only; see from-cloud.md, "suspects fight back" |
| Round 3: garage bay (workshop interior, car on the lift), dealership, tuning stages, saved builds | ready-for-test | offline only; see from-cloud.md, "the garage bay is a real workshop now" |
| Round 3: engines from licensed recordings, change with tuning | ready-for-upload | 132 files, 60 first; `docs/AUDIO_PIPELINE.md` |
| Map closer to the owner's video: roadside city, raised roads, wider corners | ready-for-test | `docs/reports/world.md` "Roadside city"; offline only |
| Mesh cars in traffic, as suspects and parked | ready-for-test | twelve body types; see from-cloud.md, "real cars in traffic" |
| ONE MAP: the Beltway with the look of the hand-laid expressway (lanes, lamps, road colour, road kit pieces) | ready-for-test | lanes, lamps, night look and the road kit pieces are in; offline only, see from-cloud.md, "the Beltway in modelled pieces" and "modelled trees" |
| First minute: loading screen, staging area beside the Beltway, menu scene, spawn | ready-for-test | offline only; see the last entry in from-cloud.md |
| UI without the "vibe coded" look, smaller HUD, camera at speed | ready-for-test | offline only; see from-cloud.md, "plain HUD and menus" and "the jolt of speed" |
| **NEW MAP from the ground up**: highway only, after the real Tokyo expressways at true scale; start lot with dealership and workshop; replaces every older map row above | ready-for-test | `docs/reports/world.md`, checklist at its end |
| Chase cameras at the references' scale (near 27–31 % of the width, far 10 % from 65 mph up) | ready-for-test | `VehicleLooks.Camera` |
| Pursuit AI harder and more fun | done | see "suspects fight back" |
| Phases 10–12: polish, monetization ids, QA, release prep | todo | waits on in-engine reports |

## Local session (Studio, Blender, assets)

| Item | Status | Notes |
|---|---|---|
| First run in Studio: Output, screenshots, triage | verified | 2026-12-21, code level `f6645ac`: 0 errors, 0 warnings. `docs/studio/2026-12-21-first-run.md` |
| World in-engine checklist | doing | on-foot items done; driving items blocked until there is a car; rain fails visually |
| Visual baseline and top-ten problems | verified | report section 6; repeat the same views after track A |
| Lighting / atmosphere / post-processing tuning by eye | todo | after track A1 lands |
| Build current `main` locally | verified | Rojo 7.8.1 in `tools\bin\`; first boot on a Rojo build clean at `2dfb736`. `docs/studio/2026-12-22-rojo-first-boot.md` |
| Blender: `sentinel` | doing | v1 merged (11,688 triangles, not uploaded); v2 asked for: paint panels (contract v1.1) and sharper bodywork |
| Texture set 1 (facades day/night, asphalt, concrete) | uploaded | 21 ids in `AssetRegistry.Images`; Studio test in `docs/studio/2026-12-22-texture-test/` |
| Blender: `outrider`, `warden`, `vantor` | todo | |
| Blender: wheels, lightbars, push bar | todo | |
| Blender: civilian traffic set | dropped | done by the cloud session (`civ.py`, `big.py`); do not start on it |
| Blender: road kit | done | 19 pieces, in the game since 2026-12-22 (`kit_road`) |
| Blender: highway pieces (`kit_highway`), start lot buildings (`kit_spawn`) | done | in the game on the new map |
| Blender: background buildings (`kit_skyline`) | done | middle versions stand in the second row |
| Blender: tunnel portal for both tubes, one-panel sign bridge, far versions | todo | see from-cloud.md, "the new map can be driven" |
| Import, upload (owner approval), `.rbxm` export, asset registry | todo | 64 sound files waiting in `assets/audio/` |
| Real-car quality: models, working interiors, physics at speed, real engine sound, garage | doing | `coordination/LOCAL_DIRECTIVE.md` |
