# World report — Meridian City

Every number here comes from the offline harness (Lune), not from Roblox Studio. Regenerate with:

```
tools/check.sh build && lune run tools/world/report.luau     # stats on stdout + docs/reports/world-map.svg
tools/check.sh test world                                    # the world specs
```

![Meridian City overview](world-map.svg)

## Layout

- **Meridian Beltway**: a divided loop, 4 lanes per direction (14-stud lanes), 16-stud median with a concrete
  barrier, 8-stud right shoulder. It is a rounded rectangle 12,800 × 9,600 studs with corner radii of
  2,000–2,200 studs (1,600–1,800 until 2026-12-22; widened for cars above 240 mph). The clockwise (inner) carriageway exits to the city side.
  - Centre-line length is **41,238 studs** (11.5 km), from the config geometry. Measured lane-1 chains are
    41,145 studs (inner) and 41,334 studs (outer).
  - Straights are 5,400–8,700 studs long. Limits: 75 mph on straights, 70 mph in the sweepers, 65 mph in the
    tunnels.
  - **Bridges**: Meridian River Bridge (north) and Harbor Bridge (south). Each rises 24 studs over 700-stud
    ramps (3.4 %) and is elevated across the river.
  - **Tunnels**: Eastridge (NE sweeper) and Hollow Hill (SE sweeper). Each is 1,000 studs long, with one closed
    tube per carriageway since 2026-12-22: dark green ribbed walls on both sides, a nearly black ceiling, a dashed line of cream
    lamps along each wall (owner's video at 2:12; `WorldConfig.Tunnel`). Before: with warm
    lamps every 60 studs and a rock mass on top.
  - **Crests**: two gentle crests of 7.5 and 9 studs on the east side.
- **Roadside city** (2026-12-22, `World/Build/Corridor`, `World/Dressing/CorridorKit`): 544 buildings in rows on
  both sides of the Beltway and five raised roads (`CorridorConfig`). Built on each client near the camera, never
  replicated. See "Roadside city" below.
- **Outfitting bay** (2026-12-22): the server builds the shell (`World/Build/Hub`: floor, walls, roof, lamps with three
  SurfaceLights that are always on, ring, lift posts), each client the fittings (`World/Dressing/Workshop`: 239 pieces that
  shape the room, 257 more that graphicsLow leaves out). Both read `WorldConfig.Hub.bay`.
- **Six diamond interchanges** (Exits 1–6: Meridian Ave north/south, Lakeshore Ave north/south, Central Blvd
  east/west):
  - The cross road passes over the Beltway on a 22-stud **overpass**. Its terminals sit 520 studs inside and
    outside the loop.
  - Deceleration lanes leave lane 4 (350 studs, 150-stud taper). Acceleration lanes merge back into it
    (350 studs, 200-stud taper).
  - Ramps are class `Ramp` with a 45 mph limit. Exit ramps yield at the terminal.
- **Two rest areas** (Northwest on the inner carriageway, Southwest on the outer). Each is a 2,800-stud
  aux / slow-lane loop with a parking lot and fuel. Two more gas stations are in the city.
- **City** (grid, north = −Z):
  - **Downtown**: 4 arterials × 3 arterials with 2 lanes per direction, 30 mph, **12 fixed-time signals**
    (18/3.5/1.5 s, two groups, green-wave offsets plus seeded jitter).
  - **Northgate** and **Eastgate** commercial strips.
  - **Old Town** and **Southside** residential streets: 25 mph, all-way stops.
  - **Harborside**: industry, with port lots and cranes along the river.
  - **Civic Center**: MHP Headquarters (apron, 6 garage bays, 2 `GarageTerminal` kiosks with ProximityPrompts,
    garage bay; the start is the staging area, see below) and City Hall.
  - **Eastgate Substation** (its own spawn).
  - **Proving Grounds**: closed one-way 2-lane circuit with 1,400-stud straights and a 150 mph limit, a
    300-stud skidpad, a slalom pad and a `TestTrack` spawn.
- **River**: 300 studs wide, Terrain water over a mud bed. Central Boulevard crosses it on a 12-stud hump
  bridge.

## Statistics (seed 20261221, offline harness)

| Item | Value |
|---|---|
| `RoadGraph.validate(plan)` | `{}` (0 problems) |
| `CityPlan.generate` | 0.119 s median of 5 runs (first call 0.18 s); test limit 0.5 s |
| `RoadGraph.new` | 0.026 s |
| Lanes | **1,362** (Highway 296, Ramp 90, Arterial 555, Street 421; connectors 686; 14,470 points) |
| Turn connectors | straight 286, left 210, right 190 |
| Controlled approaches | signal 90, stop 106, yield 12 |
| Roads / intersections / signals | 213 / 73 / 12 |
| Districts / blocks / POIs / spawns | 12 / 1,429 / 17 / 12 (6 HQ, 4 Highway, 1 Substation, 1 TestTrack) |
| Closest opposite-direction lanes | 14.00 studs (= one lane width), 97,857 samples |
| Road surface vs lane height | worst error 0.038 studs over 26,896 lane samples; no lane sample without a surface under it |
| `WorldBuilder.buildAll` | **28,947 replicated parts** in 1.06 s (budget `WorldConfig.Build.partBudget` = 30,000; was 16,117 in 0.51 s) |
| Server boot build | 300 parts per Heartbeat; ready after 72 frames in the harness (was 45); Ready fires once |
| Client decor (`World/Build/Decor`, never replicated) | 16,956 items generated in 0.31 s; built only within 720 studs of the camera: mean 546, worst 788 parts over 808 Beltway samples |

Replicated parts by category, **before → after** track A (`tools/world/report.luau`):

| Category | Before | After | What changed |
|---|---|---|---|
| Markings | 4,711 | 10,016 | Beltway separators dashed 11/33 (6,309 `LaneDash`), shoulder slab |
| Buildings | 4,152 | 8,435 | towers: podium, spandrels, fins, setback, parapet, crown, mast, beacon, 8–16 window cells; shop sign tubes |
| StreetLights | 3,177 | 4,218 | dark housing over every lens; Beltway: one 36-stud double-arm median pole per 180 studs (221 poles) |
| Roads | 1,543 | 1,543 | unchanged geometry; tagged `RoadSurface` |
| Barriers | 485 | 970 | F-shape approximation: grime base + stem, 2.9 tall |
| Guardrails | 388 | 781 | W-beam rail + lower lip (posts are client decor), 5 noise walls |
| Bridges | 484 | 653 | fascia, hammerhead caps, two landmark arches with hangers and up-lights |
| TunnelLights | 66 | 728 | two dashed lines of cream lamps, every 12 studs (6 in the entrance zones) |
| Signs | 304 | 513 | gantry border plates, exit tabs, floods; 155 chevrons |
| Tunnels | 144 | 318 | walls on both sides, chamfer, dark `TunnelRoof`; the ribs are client decor |
| Skyline | — | 187 | persistent: 60 tallest towers' massing + beacons, cranes, 16 hills |
| TrafficLights / Sidewalks / Sites / Ground | 276 / 220 / 97 / 70 | same | — |
| **Total** | **16,117** | **28,947** | SurfaceGuis (not parts): 146 → 313 |

Client decor items (built near the camera from a pool, `DecorController`): CatsEye 3,974 · GuardrailPost
4,436 · TreeTrunk 1,957 (1,957 trees) · Canopy 3,312 · CanopyFar 501 · Conifer 1,168 · ConiferFar 204 ·
Delineator 702 · DelineatorCap 702.

Block kinds: House 934, Commercial 180, Tower 156 (146 above 120 studs carry a beacon), Warehouse 85,
Civic 37, Port 26, special sites 12.

The table above is from the first build. On 2026-12-22 the builder makes 29,847 replicated parts (budget
30,000), so everything new goes into the client's dressing.

## Roadside city

Measured offline (`tests/specs/world/Corridor.spec.luau`); not yet seen in Studio.

| Item | Value |
|---|---|
| Buildings | 544: tower 72, stepped tower 48, old flats 108, office 90, car park 18, second row 208 |
| Raised roads | 5: two cross the Beltway on the north and west straight, one on the south, two run beside it |
| Beltway samples with a building within 330 studs on the right | 96 % |
| Parts in range (radius 2,400) | worst 962, mean 441; `graphicsLow` (radius 1,150) worst 557 |
| Window panels drawn by `FacadeController` | 1,506 |
| Walls and pillars a car can hit | 1,197 |
| Layout / all dressing, once per client | about 0.1 s / 1.0 s in the harness, in steps |

- To change what stands where: `CorridorConfig.zones` (stretches of the loop, `s` = studs clockwise from the west end
  of the north straight) and `CorridorConfig.kinds`. Raised roads: `CorridorConfig.decks`.
- To look at it without Studio: `lune run tools/world/scene.luau scene.csv night x,z ...`, then
  `tools/world/look.py scene.csv out.jpg --eye=x,y,z --at=x,y,z --car` (Blender's Python; `--mesh` adds a car).

| Look for in Studio | If wrong, adjust |
|---|---|
| Buildings pop in while driving at 200 mph | `DressingConfig.radius.skyline` |
| Frame time beside the towers | `DressingConfig.radius.skyline`, then `CorridorConfig.setback` / `gap` |
| Windows too bright, or all of one colour | `NightLooks`, `Facades.dimTransparency` in `WorldConfig` |
| Light flickers on far windows | `Facades.styles.strips` and `flats`: fewer rows |
| Car catches on a raised road's pillar base | `CorridorConfig.Deck` pillar size |

## Visual systems (track A of `docs/VISUAL_UPGRADE_PLAN.md`)

| Step | Where | Numbers to tune |
|---|---|---|
| A1 lighting presets, warped clock | `World/Environment.luau` `KEYS`, `WEATHER`; `WorldConfig.Time.Warp` | every key value; night 20.5–5 h = 648 s, 16.5–20 h = 403 s of the 1,440-s day |
| A2 street lights | `WorldConfig.Lights` (`maxActive` 48, `maxDistance` 600, `kinds`) | SpotLight angle/range/brightness per lamp kind |
| A3 markings, cat's eyes | `WorldConfig.Markings`, `CatsEyes`, `Decor` | dash/gap, marker spacing, decor radius |
| A4 buildings, windows | `WorldConfig.Buildings`, `Windows` | band floors, cells per tower, lit fraction by clock |
| A5 wet roads, rain | `WorldConfig.Wet`, `Rain` | road/marking factors, streak count/strength, rain rate |
| A6 barriers, rails, poles, gantries | `WorldConfig.Furniture` | barrier/rail sizes, pole height, chevron spacing |
| A8 tunnels, bridges, water | `WorldConfig.Tunnel`, `Bridge`, `Water` | lamp spacing, light cap, exposure boost |
| Road kit near the camera | `RoadKitConfig`, `World/Build/RoadKit`, client `CarMesh/RoadPieces` | piece colours, heights, tunnel kerb, pillar sizes |
| A7 vegetation, verge | `WorldConfig.Vegetation`; modelled trees `RoadKitConfig.trees` | clump spacing/bands, tree heights, leaf colours; tints, shapes, bushes |
| A11 skyline, streaming | `WorldConfig.Skyline`; `default.project.json` | towers, hills; `PredictiveStreamingMode` |

**Road kit.** The server builds slim plain blocks (colliders, far view, fallback without meshes). Once the pack
`kit_road` is built, the client stands modelled pieces over them within the decor radius: median barrier with
anti-glare blades, W-beam rail, parapet rail, noise wall with a glass top, lamp poles, sign gantries, tunnel kerbs
and cladding. Raised roads change to box spans on flared pillars as a whole (`Dressing/CorridorKit`). A block that
shows through a piece is a bug: `tests/specs/world/RoadKit.spec.luau` measures the pieces against the blocks.

**Trees.** The pack `kit_trees` (`assets/blender/treekit/trees.py`: plain numpy, no Blender needed; run it again after a
change) replaces the trunk-and-ball trees at the same places and heights: oak, lime, elm, spruce, pine, plus bushes.
A tree is two pieces: the crown at every distance, its leaves only within the near radius. Each clone gets a tint
(`RoadKitConfig.trees`). Both packs appear together, once both are built.

Offline, worst Beltway camera with both packs: 581 decor parts and 197,000 kit triangles (156,000 in trees); on
`graphicsLow` 353 and 126,000. Before the trees: 932 parts and 57,000 triangles. The frame rate has not been measured.
`tests/specs/world/RoadKit.spec.luau` holds both limits, `Trees.spec.luau` the placement.

Client cost controls: street SpotLights ≤ 48 (none on `graphicsLow`), tunnel PointLights ≤ 16 (4 low),
wet streaks ≤ 32 (12 low, 10 Hz), decor radius 720 (420 low), rain 600/s (150 low, no splashes), window
restyle every 2 s, wet restyle 400 parts per frame. No street light or tunnel light casts shadows.

## Contract notes for other systems

- Lane classes:
  - `Highway`: the Beltway main lanes.
  - `Ramp`: aux lanes, ramps and rest-area lanes.
  - `Arterial`: includes the Proving Grounds circuit (district `Proving Grounds`).
  - Traffic spawning should exclude that district and lanes whose `roadName` contains `Rest Area`.
- Each lane's `next[1]` is the "keep going" choice, so `graph:advance` without a chooser stays on the Beltway.
- On interchange approaches, `describe()` names the cross road. Example: Beltway at Exit 1 gives cross
  `Meridian Avenue`.
- Players start on the staging area beside the northern Beltway (`WorldConfig.Staging`, `World/Build/Staging`): 16 angled bays,
  `plan.spawns[1]` is the first. The character's SpawnLocation `StagingSpawn` stands behind them. The headquarters no longer has one.
- Workspace attributes: `ClockTime` (0–24), `Weather` (`clear`/`overcast`/`rain`/`fog`), `Wetness` (0–1).
  The clock is `Environment.clockAt(serverTime)`; one day lasts 24 real minutes but is **warped**
  (night 20.5–5 h takes 10.8 min, golden/blue hour 16.5–20 h 6.7 min); `Environment.serverTimeFor(clock)`
  inverts it. Do not assume a linear hour.
- Tags:
  - `TrafficLight`: a Model with attributes `SignalId` and `SignalGroup`, and child parts `Red`, `Yellow`,
    `Green`.
  - `StreetLight`: the lamp lens with a SpotLight, built switched off; attributes `Lamp` (`sodium`/`led`)
    and `RoadY` (road height under it).
  - `BuildingWindow` (`WorldConfig.Tags.Window`), `AviationBeacon`, `CatsEye`, `SignFlood`, `TunnelLight`,
    `RoadSurface`, `RoadMarking` (WorldConfig.Tags).
  - **`WetReflect` (opt-in for the vehicle/art owners):** tag any Neon lamp part (tail/brake lamps,
    lightbar segments) and, while its Material is Neon, it gets a reflection streak on wet roads in its
    colour (`WetRoadController`).
  - `GarageTerminal`: a part with a ProximityPrompt named `GaragePrompt`.
- Client-only folders: `Workspace.LocalDecor` (decor pool) and streak parts under the camera; neither
  exists on the server.
- Collision groups are registered on `workspace`:
  - Vehicle collides with Default, Vehicle, Traffic and Character.
  - Traffic collides with Default and Character, but not with Traffic.
  - VehicleDetail and Sensor collide with nothing.

## In-engine checklist (untested in engine)

1. Boot a server and check the log: the world build reports progress and then "world ready". Look for frame
   hitches during the build (300 parts per Heartbeat). Confirm that players spawn on the HQ SpawnLocation
   before the build finishes.
2. Drive the Beltway at 200+ mph:
   - Seams between road slabs. Curves are chords with a tolerance of 0.6 studs or less, with 1–3-stud
     overlaps; check that no wheel catches on them.
   - Bridge-ramp vertical curves.
   - Tunnel lighting and the portals.
   - Guardrail gaps at ramps.
   - That streaming keeps up. `StreamingTargetRadius` is set by the lead.
3. Take every exit and entrance: decel and accel tapers, ramp curvature at 45 mph, terminal intersections, and
   overpass clearance (19 studs under the deck).
4. Check that traffic lights cycle in sync for two clients, with no conflicting greens. Check lamp
   brightness and Bloom at night.
5. Day/night: lenses, cat's eyes and flood lights switch at 18.6 h and 6.2 h; windows light a 25–55 %
   subset. Confirm `EnvironmentController.activeStreetLights()` never exceeds 48 and the `graphicsLow` path.
6. Weather: rain particles follow the camera, the fog blend, wet streaks. Check the Atmosphere and Clouds
   look.
7. Check window cells, spandrels and fins for z-fighting (cells sit 0.15 proud, bands 0.2).
8. Terrain water: confirm that the FillBlock river renders and that cars falling in are recovered (vehicle
   owner).
9. Read back `Lighting.LightingStyle = Realistic`, `PrioritizeLightingQuality`, and
   `Workspace.PredictiveStreamingMode = Enabled` after `rojo build`.
10. Profile draw calls: 313 SurfaceGuis with `MaxDistance` 900 (155 chevrons), about 10,000 marking
    parts, client decor ≤ ~800 parts near the camera. Budgets: note 26 (≤ 1,000 draw calls, ≤ 1 M tris on
    a mid phone); MicroProfiler `computeLightingPerform` / `ShadowMapSystem` before/after.

## Before/after visual checklist (local session)

Screenshot each view **before** (checkout `be390ab`) and **after** at clock 0, 6.6, 16.8, 19.2 and in rain
(`Environment.serverTimeFor(clock)` gives a server time; or set `Lighting.ClockTime` in the command bar
and pause the controller). Views: (1) open highway, north straight, chase camera; (2) under an overpass
(Exit 1); (3) inside Eastridge Tunnel; (4) downtown street (Union St × Grand Ave); (5) Meridian River
Bridge from the west bank; (6) HQ apron at blue hour.

| View / change | What it should look like after | If wrong, adjust |
|---|---|---|
| (1) Night sky + fog (A1) | slate-blue fog ≈ (78,90,120) blending into the sky, no horizon band, lane lines readable ≥ 300 studs | band at horizon → `KEYS` night `atmoColor` toward the sky / lower `atmoOffset`; too dark → night `exposure` +0.1 steps (≤ 0.7) |
| (1) Bloom discipline (A1) | only lamps, signals, windows, cat's eyes bloom; concrete never blooms by day | paint blooms at night → night `bloomThreshold` +0.05; by day → day thresholds ≥ 2.0 |
| (1) Golden hour (A1) | warm key, purple shadows, orange clouds for ~4+ real minutes | too short → `Time.Warp` second-last row; too orange → golden `shiftTop`/`ccTint` |
| (1) Lamps (A2, A6) | sodium pinpoints on 36-stud median poles every 180, pools overlapping ~10 % | dark gaps → `Lights.kinds.sodium.range`/`angle`; washed road → `brightness` |
| (1) Markings (A3) | dashes strobe ~7/s at 200 mph, cat's eyes converge as dotted lines at night | strobing → `Markings.gap`; eyes too bright → `CatsEyes.white.night` (≤ 160) |
| (1) Barrier/rail (A6) | sloped grey median with darker foot, steel rail with posts and delineators | posts popping in → `Decor.radius`; hitch while posts build → `Decor.partsPerFrame` |
| (1) Trees/verge (A7) | dark clumps framing the road, bluer far away, animated grass near | too sparse → `Vegetation.clumpSpacing`/`denseChance`; too green → `leavesNear`/`grassColor` |
| (1) Rain + wet (A5) | streaks lit by lamps, darker road, orange streaks under lamps pointing at the camera | streaks too faint → `Wet.streakStrength`; road too dark → `Wet.roadFactor`; rain stars/blobs → `Rain.texture` fallback `rbxasset://textures/particles/SquareParticle.png` |
| (2) Under overpass | darker (Ambient), no lamp pole through the deck | pole inside deck → report (overpass exclusion radius in `StreetFurniture.overpassCells`) |
| (3) Tunnel (A8) | dark green ribbed walls, black ceiling, two dashed cream lamp lines, +0.3 exposure fades in/out | walls black → `Tunnel.tileColor` / `ribColor` up; too dim → `Tunnel.lightBrightness` / `maxLights`; ribs flicker → `ribEvery` up |
| (4) Downtown (A4) | towers with floor rhythm, lit window grids 25–55 % at 21 h, red beacons blinking 1 Hz, shop neon tubes on dark boards | too few lit → `Windows.lit`; bands too busy → `Buildings.bandFloors` |
| (5) Bridge (A8) | fascia line, hammerhead piers, blue/orange arch lit from below at night, dark water | water too bright → `Water.night`; arch too heavy → `Bridge.archHeight` |
| (6) Blue hour (A1) | violet sky, warm windows, lenses already lit | lamps late → `Time.DuskClock` |
| Far horizon | skyline towers + hills visible beyond the streaming radius | holes when streamed out → `Skyline.towers` |

Not done (offline): A12 procedural facades (toggle-gated, UNVERIFIED), A9 camera and A10 vehicle lights
(other owners), km markers.
