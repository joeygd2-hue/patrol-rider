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
  1,600–1,800 studs. The clockwise (inner) carriageway exits to the city side.
  - Centre-line length is **41,924 studs** (11.7 km), from the config geometry. Measured lane-1 chains are
    41,832 studs (inner) and 42,021 studs (outer).
  - Straights are 6,200–9,500 studs long. Limits: 75 mph on straights, 70 mph in the sweepers, 65 mph in the
    tunnels.
  - **Bridges**: Meridian River Bridge (north) and Harbor Bridge (south). Each rises 24 studs over 700-stud
    ramps (3.4 %) and is elevated across the river.
  - **Tunnels**: Eastridge (NE sweeper) and Hollow Hill (SE sweeper). Each is 1,000 studs long, with warm
    lamps every 60 studs and a rock mass on top.
  - **Crests**: two gentle crests of 8 and 10 studs on the east side.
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
    character SpawnLocation, HQ spawn row on Patrol Drive eastbound) and City Hall.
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
| `WorldBuilder.buildAll` | **16,117 parts** in 0.51 s (budget 25,000) |
| Server boot build | 300 parts per Heartbeat; about 44 frames in the harness; Ready fires once |

Parts by category: Markings 4,711 · Buildings 4,152 · StreetLights 3,177 · Roads 1,543 · Barriers 485 ·
Bridges 484 · Guardrails 388 · Signs 304 · TrafficLights 276 · Sidewalks 220 · Tunnels 144 · Sites 97 ·
Ground 70 · TunnelLights 66. There are also 146 SurfaceGuis, which are not parts.

Block kinds: House 934, Commercial 180, Tower 156, Warehouse 85, Civic 37, Port 26, special sites 12.

## Contract notes for other systems

- Lane classes:
  - `Highway`: the Beltway main lanes.
  - `Ramp`: aux lanes, ramps and rest-area lanes.
  - `Arterial`: includes the Proving Grounds circuit (district `Proving Grounds`).
  - Traffic spawning should exclude that district and lanes whose `roadName` contains `Rest Area`.
- Each lane's `next[1]` is the "keep going" choice, so `graph:advance` without a chooser stays on the Beltway.
- On interchange approaches, `describe()` names the cross road. Example: Beltway at Exit 1 gives cross
  `Meridian Avenue`.
- HQ spawns `hq`, `hq_2`…`hq_6` sit on Patrol Drive eastbound in front of the headquarters. `plan.spawns[1]`
  is `hq`.
- Workspace attributes: `ClockTime` (0–24), `Weather` (`clear`/`overcast`/`rain`/`fog`), `Wetness` (0–1).
  The clock is `Environment.clockAt(serverTime)`; one day lasts 24 real minutes.
- Tags:
  - `TrafficLight`: a Model with attributes `SignalId` and `SignalGroup`, and child parts `Red`, `Yellow`,
    `Green`.
  - `StreetLight`: the lamp-head part with a SpotLight, built switched off.
  - `BuildingWindow` (`WorldConfig.Tags.Window`).
  - `GarageTerminal`: a part with a ProximityPrompt named `GaragePrompt`.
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
5. Day/night: street lights and windows switch at 18.6 h and 6.2 h. Check the SpotLight cost with about 3,000
   street-light parts streamed, and the `graphicsLow` path.
6. Weather: rain particles follow the camera, the fog blend, wet specular. Check the Atmosphere and Clouds
   look.
7. Check that the WedgePart-free building kit renders acceptably and that window-band z-fighting is not
   visible.
8. Terrain water: confirm that the FillBlock river renders and that cars falling in are recovered (vehicle
   owner).
9. Set `Lighting.LightingStyle = Realistic` and `PrioritizeLightingQuality` in `default.project.json`
   (lead-owned; these properties cannot be set from scripts).
10. Profile draw calls: 146 SurfaceGuis with `MaxDistance` 900, and about 4,700 marking strips (consider
    merging or using textures once assets can be uploaded).
