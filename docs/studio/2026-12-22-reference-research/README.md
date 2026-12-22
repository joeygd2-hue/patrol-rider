# Reference research: No Hesi, the Shutoko map, Ghost Driver (2026-12-22, local session)

Asked for by the owner. Sources: public web pages (listed at the end), and the owner's own two recordings of
Ghost Driver measured frame by frame. Nothing from another game is copied into this repository; the frames here
are ours. Scale used throughout: 1 stud = 0.28 m.

## What the references are

| Thing | What it is |
|---|---|
| No Hesi | The biggest Assetto Corsa traffic community: high-speed driving through dense AI traffic, with scoring, leaderboards and a cops and robbers mode. It runs on a third-party server program because the stock one has no traffic |
| Its main map | Shutoko Revival Project: a fan recreation of Tokyo's real Shuto Expressway, built by hand over years. Mod sites list 165 to 190 km of road |
| Ghost Driver | Roblox game by Tilted Vehicles, the same idea: near misses in traffic earn cash and a combo, 14 cars, 15 players a server, top car about 215 mph. Public pages say almost nothing about its map, so the owner's recordings are the only real source |

## The real road behind the No Hesi map

| Route | Length | Speed limit | Character |
|---|---|---|---|
| Whole network | 280 km | 60 km/h on most routes | elevated, sharp curves, multi-lane merges |
| C1 Inner Circular | 14.8 km | 50 km/h | tight city loop, 2 lanes each way, one tunnel section with 3.25 m lanes and a 106 m curve (single source, not opened) |
| Bayshore (Wangan) | 62.1 km | 80 km/h | wide and straight, up to 4 lanes each way, undersea tunnels |
| C2 Central Circular | 46.9 km | not found | half of it underground, Yamate Tunnel over 18 km |

## Scale: the references against our Beltway

| Measure | Reference | In studs | Beltway now | Verdict |
|---|---|---|---|---|
| Loop length | C1: 14.8 km | 52,860 | about 41,200 (11.5 km) | right size: 78 % of the C1 loop, a lap is 129 s at 200 mph |
| Lane width | Shutoko 3.25 m, US interstate 3.66 m | 11.6, 13.1 | 14 (3.92 m) | too wide: 7 % over a real US lane, 21 % over the reference's road. 12 reads right in the engine |
| Tightest curve | C1: about 106 m | 380 | 2,000 to 2,200 (560 to 616 m) | all corners are gentle. The reference mixes long sweepers with tighter bends |
| Lanes each way | recording: 3 to 4 | | 4 | fine |
| Top speed | Ghost Driver: about 215 mph | | 131 to 260 stock | fine |
| Players a server | Ghost Driver: 15 | | not set here | |

## What the owner's recording shows, measured

| Subject | In the recording | In ours today |
|---|---|---|
| Road at night | every lit surface is olive yellow, the sky and anything unlit is black | the yellow came from the ambient light, so unlit things were yellow too and white paint glowed |
| Where the yellow comes from | tall lamps with overlapping pools, no dark gap on the main road | Beltway lamps reach 55 studs: bright spot, then dark |
| Median | concrete barrier at about the car's waist, dark green anti-glare blades on top | separate blocks |
| Raised roads | cross overhead often, undersides lit the same yellow | present, flat boxes |
| Tunnel | flat ceiling, dark teal ribbed walls, two dashed rows of cream ceiling lamps, orange road | present; car and lines turn green |
| City | towers 15 to 40 m from the wall, cool white window grids, most windows lit | present on the north straight |
| Camera at speed | far and high: the car is about 6 % of the screen width at 170 mph | ours is about 14 % at 67 mph |
| Tail lights | a large red pool on the road behind the car | present |
| HUD while driving | a thin rank bar, one score pill, a column of small icons, a thin speed bar: a few percent of the screen | seven boxed panels, roughly a fifth of the screen |
| Garage | dark room, white ceiling line grid, cyan ring on the floor, menu is one column of slanted dark buttons | workshop bay exists; not compared yet |

## Night look that matched the recording on the test road

Overridden on the client in Studio and looked at (`01`, `02` in this folder). This replaces the lamp colour I sent at 13:00.

| Value | Shipped | Matches the recording |
|---|---|---|
| Lamp `SpotLight` | (255, 190, 120), 1.10, range 55 | (255, 222, 96), 2.1, range 118, angle 158, every 100 studs |
| `Ambient` / `OutdoorAmbient` | (120, 104, 64) / (165, 140, 80) | (40, 40, 46) / (52, 52, 60) |
| `ExposureCompensation` | 0.60 | 0.30 |
| Bloom intensity / size / threshold | 0.90 / 28 / 0.95 | 0.50 / 24 / 1.45 |
| Saturation | 0.10 | -0.08 |

Tried and rejected: lamp (255, 196, 64) at 2.2 turns the road orange; (255, 222, 96) at 1.7 has the right hue but is dim.

## How these things are built

- The Shutoko map is modelled by hand from the real road, piece by piece; that is why it holds up.
- A road that reads as real is a cross-section swept along a centre line: barrier profile, kerb, drain, rail, then repeated
  hand-modelled pieces (lamp, sign truss, pier) at real spacing. `assets/blender/roadkit/` works this way.
- Cars: measured photos first, then the outline, then details (the cloud session's `assets/blender/carkit/`).
- What separates the reference from a generated look is restraint: few colours, one light source, a small HUD.

## Sources

- https://en.wikipedia.org/wiki/Shuto_Expressway , https://en.wikipedia.org/wiki/Inner_Circular_Route ,
  https://en.wikipedia.org/wiki/Bayshore_Route , https://en.wikipedia.org/wiki/Central_Circular_Route
- https://shutokorevivalproject.com , https://nohesi.gg , https://github.com/christian-kth/AssettoServer
- https://www.modland.net/assetto-corsa-mods/tracks/shutoko-revival-project-092-shibaura-pa-traffic.html (length figure)
- https://www.roblox.com/games/137228775845999/Ghost-Driver (official), and fan sites ghostdriver.net,
  ghost-driver.site, ghostdriver.best, ghostdriver-roblox.wiki (unverified; they disagree with each other on visits and prices)
- Not opened: the tunnel study behind the 3.25 m lane and 106 m curve figures (the site refused the request).
