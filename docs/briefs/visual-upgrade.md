# Brief — World visual upgrade engineer (track A)

The owner opened the first build and said it looks horrible next to the reference games. Your job is
track A of `docs/VISUAL_UPGRADE_PLAN.md`: every visual improvement that needs no uploaded asset. Follow
`docs/briefs/README.md`.

**Read:** `docs/VISUAL_UPGRADE_PLAN.md` (all), `vault/PATROLRIDER/22 - Graphics Library/Reference Targets.md`,
and for each step the notes it cites (in `vault/PATROLRIDER/22 - Graphics Library/Notes/`), note 29
(verified identifiers), `docs/reports/world.md`, ARCHITECTURE §2 and §9, `research/05` §11.8, §12, §14,
§17 A–B.

**You own** (the world engineer has finished; you inherit their files): `src/shared/Config/WorldConfig.luau`,
`src/shared/World/CityPlan.luau` and `World/Plan/*` (only if a visual step truly needs plan data),
`World/WorldBuilder.luau`, `World/Build/*`, `World/Props/*`, `World/Environment.luau`,
`src/server/Services/WorldService.luau`, `src/client/Controllers/EnvironmentController.luau`,
`tests/specs/world/*` (except `RoadGraph.spec.luau`), `tests/harness/ext/world.luau`, `tools/world/*`,
`docs/reports/world.md`, and the `Workspace`, `Lighting` and `StarterPlayer` property blocks of
`default.project.json` (for example `FrustumStreaming`, if the docs confirm it can be set there — list any
such edit in your report).

Not yours: A9 (camera) and A10 (vehicle bodies and lights) belong to the vehicle and art engineers — skip
them. Do not change the road network: lanes, connectivity and spawn poses must stay identical (the existing
CityPlan and RoadGraph specs must keep passing unchanged).

## Build order

Implement A1 → A2 → A3 → A4 → A5 → A6 → A8 → A7 → A11 (A12 only if the plan shows a fallback when the
"Enable Mesh / Image APIs" toggle is off, and it must default to off). Commit after each step with its
tests. For every step:

- Make the values data in `WorldConfig` / `Environment` (the local session tunes numbers there by eye).
- Keep everything client-cheap: lights culled by distance with a hard cap; particles near the camera only;
  no per-frame allocation; a `graphicsLow` path that keeps the look but drops cost.
- Add offline tests for what can be checked: lighting preset interpolation across the clock (continuity,
  night-first ranges), street-light cap never exceeded and nearest-first, dashed marking pattern lengths,
  building floor bands / lit-cell ratios within the configured range, beacon timing, wetness-driven values,
  part counts by category, every new part anchored with correct collision/query flags, road surfaces still
  at lane height, no collidable part blocking a lane.

**Part budget:** stay at or below **30,000** world parts (the plan estimates about 36,000 for everything);
use its listed cuts and cheaper techniques (fewer, longer parts; client-side-only decoration where it does
not need to collide; culling) to get there, and report the real count by category before and after.

Update `docs/reports/world.md` with the new statistics and an in-engine **before/after checklist** for the
local session: which views to screenshot, what each change should look like, and which `WorldConfig` value
to adjust for which symptom.
