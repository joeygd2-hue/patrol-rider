# Brief — Traffic AI and radar engineer

Dense, believable same-direction highway traffic at 55–85 mph is the game's content; players weave
through it at 140–220 mph. Follow `docs/briefs/README.md`.

**Read:** ARCHITECTURE (all), GAME_DESIGN §2, `src/shared/World/RoadGraph.luau`, `PlanTypes.luau`,
`FixturePlans.luau`, `src/shared/Traffic/TrafficTypes.luau`, `Types.luau`, `Config/RemoteDefs.luau`,
`docs/reports/world.md` (what the real plan contains; note `next[1]` is the "keep going" lane, skip the
`Proving Grounds` district and "Rest Area" lanes when spawning), `research/02-gta-police-mods.md` §4.1
and §4.7, `research/05` §1.4, §4, §5, §14.

**You own:** `src/shared/Config/TrafficConfig.luau`, `RadarConfig.luau`,
`src/shared/Traffic/TrafficModel.luau`, `TrafficCodec.luau` (+ helpers in `Traffic/`, not TrafficTypes),
`src/shared/Radar/RadarMath.luau`, `src/server/Services/TrafficService.luau`, `RadarService.luau`,
`src/client/Controllers/TrafficController.luau`, `RadarController.luau`, `tests/specs/traffic/*`,
`tests/specs/radar/*`, `tests/harness/ext/traffic.luau`, `docs/reports/traffic.md`.

The dispatch & pursuit engineer codes against the stub `TrafficService` API and `TrafficTypes` exactly as
declared: keep every existing function and field (you may add).

## Build order

1. **`TrafficModel`** — pure lane-agent simulation over a `RoadGraph` (flat arrays, no per-step
   allocation). Cars are `(laneId, s, lateral, speed)` agents, never physics bodies.
   - Longitudinal: Intelligent-Driver-Model style following (desired speed, time headway, minimum gap,
     comfortable accel/decel), collision-free by construction including across lane boundaries and
     connectors; stops for red/yellow and stop control; yields at merges and ramps; treats player vehicles
     as obstacles (projected onto lanes by the service).
   - Lateral: lane changes with a safety criterion and cooldown, executed smoothly through `lateral`;
     keep-right on the highway, overtaking, lane choice ahead of exits; plausible routing with a bias that
     keeps highway traffic on the highway.
   - Six personalities with measurably different parameters: normal, cautious, impatient, distracted,
     speeder (10–25 mph over), aggressive.
   - Emergency response: a player vehicle at Code 2/3 approaching from behind makes cars move right and
     slow (highway) or pull to the kerb and stop (streets), then resume; cars near a fleeing suspect brake
     and hold their lane.
   - `TrafficTypes.DrivingOverride`, fleeing behaviour (threading through traffic, escape routes,
     `setSpeedFactor`), `pullOver` (indicator, shoulder, stop, hazards), `crashed`.
2. **`TrafficService`** (replace the stub; keep its API): 20 Hz fixed-step accumulator; population kept
   dense around players and along their heading (spawn out of sight in a ring, despawn far away; total cap
   ~70; ids from a 16-bit pool); `setDensityScale(center, radius, factor)` for thinning near pursuits;
   bodies/colours/plates via `CivilianBuilder.bodyCount/colorCount`; reliable `TrafficInit`/`Spawn`/
   `Despawn`/`Flags`; **`TrafficSnapshot`** over the unreliable remote at 10 Hz, relevancy-filtered per
   player, ≤ 900 bytes per packet, encoded by `TrafficCodec` (`buffer`). Handle `ReportContact` kind
   `"traffic"` (re-validate by proximity to `VehicleService.getPose`; mark crashed;
   `ProgressService.event(player, "civilian_hit")`). Spatial index for `getCarsNear`.
3. **Client `TrafficController`:** pooled `CivilianBuilder` models in a local `Workspace.Traffic` folder;
   dead reckoning along the lane with smooth correction, tolerant of loss and reordering; smooth
   orientation through lane changes and connectors; lamps only if the model has the named parts; anchored
   bodies moved in bulk and given `AssemblyLinearVelocity` so the local car collides plausibly; contact
   detection with the local vehicle → `ReportContact`; publishes `Types.TrafficCarView` (§6.3 API);
   distance culling and a low-graphics cap.
4. **Radar** (research/02 §4.1, GAME_DESIGN §2.1): `RadarMath` (pure): beam cone and range per antenna,
   closing-speed correction, target = nearest in beam, fast = fastest in beam, strength, direction,
   over-limit from the lane limit, auto-lock rule, lock hold/clear. `RadarController`: display state at
   ≤ 10 Hz from `TrafficController` + `VehicleController.getState()`, the §6.4 API, plate read of the
   vehicle ahead; `initiateStop()` calls the `InitiateStop` remote (handled by `IncidentService`).
   `RadarService`: handles `RadarLock` by recomputing from **server** state and rejecting out-of-beam
   cars; exposes `RadarService.verify(player, carId, antenna): (boolean, number?, number?)`.
5. **Tests:** 10 simulated minutes with 40+ cars and zero overlaps on the ring fixture and on the real
   city plan (`WorldData.get()`); signal obedience; flow recovery; lane-change safety; personality
   differences; emergency yielding; pull-over; overrides; codec round-trip and packet size; relevancy and
   split packets; population bounds; `ReportContact` validation; radar math edges; `RadarLock` rejection.
   Measure the server step cost for 70 cars in the test runner (a hint, not engine truth).
6. `docs/reports/traffic.md`: model, parameter table per personality, measured results, in-engine
   checklist.
