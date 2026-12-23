# World report — the expressway

The map was rebuilt from the ground up on 2026-12-22/23: highway only, laid out after the real Tokyo
expressways (the roads the reference game's best-known map also shows), at true scale. Every number here comes
from the offline harness (Lune), not from Roblox Studio. Regenerate with:

```
tools/check.sh build && lune run tools/world/report.luau     # stats on stdout + docs/reports/world-map.svg
tools/check.sh test map && tools/check.sh test world         # the specs
lune run tools/vehicle/roadscan.luau part=1/4                # every step and kink a wheel would meet
```

![Overview map](world-map.svg)

## Roads

| Road | Length | Lanes each way | Limits | What it is |
|---|---|---|---|---|
| Inner Loop | 48,948 studs (13.7 km) | 2, 11.6 studs wide | 40–60 mph | closed loop through the city: bends of 320 to 710 studs radius, four tunnels |
| Bay Route | 63,671 studs (17.8 km) | 3, 12.5 studs wide | up to 75 mph | from the loop to the bay, the long straight along the water, a 4,400-stud tunnel, back to the loop |
| Harbor Link | 9,486 studs (2.7 km) | 2, 12.5 studs wide | 65 mph | the suspension bridge over the harbour |

- 1 stud = 0.28 m, nothing scaled down. Traffic keeps right (the real roads keep left), so directions are reversed
  and the map keeps its shape. Our own names, signs and buildings.
- Four interchanges join the roads (19 ramps). No streets, no city grid: the city stands beside the road.
- **Start lot** "Patrol Yard" beside the bay straight: a dealership, a workshop, 16 start bays, nothing else.
- The road data is from OpenStreetMap and stays under the ODbL: `tools/map/README.md`.

## Where things are made

| Part | Code | Notes |
|---|---|---|
| Shape of the network | `tools/map/build_map.py` → `World/Map/MapData` | lanes, ramps, walls, tunnels, lot |
| Geometry questions | `World/Map/Layout` (positions along a road), `Decks`, `Land`, `Noses`, `Signs`, `NoiseWalls` | pure, shared by server and client |
| Lane graph, districts, spawns | `World/Map/MapPlan` → `WorldData` | traffic, dispatch and modes read this |
| Server parts | `World/Build/Expressway`, `Props/StreetLights`, `Props/StreetFurniture`, `Build/Staging` | plain blocks: collision, far view |
| Pieces near the camera | `World/Build/RoadKit` + `Config/RoadKitConfig`, packs `kit_road`, `kit_highway`, `kit_spawn` | clones within `WorldConfig.Decor.radius`; the blocks hide inside them |
| Buildings beside the road | `World/Dressing/Cityscape` + `Config/CityscapeConfig` | on each client only, never replicated; the second row has modelled towers (`kit_skyline`, chosen parts copied by `tools/world/pick_pack.py`) |

## Numbers

| Item | Value |
|---|---|
| Problems in the lane graph | 0; every lane reaches every other |
| Lanes | 295 main (614,777 studs), 37 ramp (44,296 studs) |
| Surface under the wheels | 657,138 studs of lane: no hole, worst step 0.027 studs, worst slope change 1.1 % (`specs/map/Smooth`) |
| Clear height over every lane | 15 studs and more; tunnels 18.5 |
| Server parts | 24,074 (budget 30,000) |
| Modelled pieces near the camera | worst 1,150 parts and 151,000 triangles; `graphicsLow` 625 and 84,000 |
| Modelled towers | 185 on the map, four pieces each; worst 7,140 triangles in range |
| Lamps | no spot on a lane more than 150 studs from one |
| Noise walls | 26 % of both sides of the Inner Loop, 27 % of the Bay Route |
| Building the plan and lane graph | 0.2 s; server geometry 1.3 s of work, spread over frames |

## Contract notes for other systems

- Lane classes: `Highway` (main lanes) and `Ramp` (exit and entry lanes, ramps, the way across the lot). `lane.private`
  marks the lot: traffic never goes there.
- Each lane's `next[1]` is the "keep going" choice, so `graph:advance` without a chooser stays on the road.
- `plan.spawns[1]` is the start lot's front bay; the character's SpawnLocation stands in front of the dealership.
- Workspace attributes: `ClockTime` (0–24), `Weather` (`clear`/`overcast`/`rain`/`fog`), `Wetness` (0–1). The clock is
  warped: use `Environment.clockAt` / `serverTimeFor`, never a linear hour.
- Tags: `StreetLight` (lamp lens, attributes `Lamp`, `RoadY`, `Arm`), `CatsEye`, `SignFlood`, `TunnelLight`,
  `RoadSurface`, `RoadMarking`, `WetReflect` (any neon lamp that should leave a streak on a wet road), `GarageTerminal`.
- Client-only folder: `Workspace.LocalDecor`. Collision groups: `Core` spec and `WorldService`.

## In-engine checklist (nothing of the whole map has been seen in Studio yet)

1. Boot: the Output shows build progress, then "world ready". Which frame time does the server show while it builds?
2. Start lot by day, at sunset and at night: only the dealership and the workshop, both lit, nothing in the way out.
3. Drive the Bay Route both ways at 150 mph and more: seams, streaming, walls and pieces that appear late.
4. One full lap of the Inner Loop at 60 to 100 mph: the bends, the tunnels, the crash barrels at every exit.
5. All four interchanges, every ramp. The Harbor Link in both directions.
6. Tunnel: tiles, lamp lines, brightness. Plain grey showing through a piece is a bug: say where.
7. Night: road readable between the lamps, lamp lenses lit, signs readable, windows not too bright.
8. Traffic keeps to its lanes on the ramps and in the bends; a pursuit crosses from one road to another.
9. Chase camera, near and far, against the recordings: car 27–31 % of the width (near), 10 % from 65 mph up (far).
10. Frame rate (Shift+F5) at `inner` 22,500 (the interchange at the loop's north-east side), and memory after a lap.

| Looks wrong | Adjust |
|---|---|
| Pieces appear late | `WorldConfig.Decor.radius`, `partsPerFrame` |
| Frame rate low beside the city | `DressingConfig.radius.skyline`, then `CityscapeConfig` |
| Concrete looks sandy or blue | `CONCRETE` in `RoadKitConfig`, `X.wallColor` in `WorldConfig.Expressway` |
| Tunnel too dark or washed out | `WorldConfig.Tunnel.lightBrightness` (0.85 to 0.9 tested on one piece) |
| Black between the lamps | `WorldConfig.Lights.kinds`: range first, then brightness |
| Windows too bright | `NightLooks`, `Facades.dimTransparency` |
