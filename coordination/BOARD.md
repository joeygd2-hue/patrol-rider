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
| Phases 10–12: polish, monetization ids, QA, release prep | todo | waits on in-engine reports |

## Local session (Studio, Blender, assets)

| Item | Status | Notes |
|---|---|---|
| First run in Studio: Output, screenshots, triage | todo | `docs/LOCAL_SESSION.md` → First session |
| World in-engine checklist | todo | `docs/reports/world.md` |
| Visual baseline and top-ten problems | todo | |
| Lighting / atmosphere / post-processing tuning by eye | todo | after the visual plan lands |
| Blender: `sentinel` | todo | mesh contract v1 |
| Blender: `outrider`, `warden`, `vantor` | todo | |
| Blender: wheels, lightbars, push bar | todo | |
| Blender: civilian traffic set | todo | |
| Blender: road kit, building kit | todo | |
| Import, upload (owner approval), `.rbxm` export, asset registry | todo | 64 sound files waiting in `assets/audio/` |
