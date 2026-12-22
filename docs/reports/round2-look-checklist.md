# Round 2: what to look at in Studio, and which value to turn

Covers six merged streams (2026-12-22): vehicle lights and camera (V), night lighting and roads (L), world
dressing (D), buildings and headquarters (S), UI (U), sound (A). All of it is tested offline only. For each line: look, take the screenshot, change the named
config value if the symptom is there, and report the value you ended with in `coordination/from-local.md`.
Use `DebugClock`, `DebugWeather` and `DebugFreeCamera` (Workspace attributes, Studio only).

Do the **bold** ones first: they decide whether the game reads like the owner's recording.

## Vehicle (`src/shared/Config/VehicleLooks.luau`)

| # | Look at | Value |
|---|---|---|
| 1 | **Seated driver in the Sentinel and the Apex: hair under the roof** | `Occupant.headTop` (4.9), `maxRoofLift` (0.8); posture: `hips`, `thighs` |
| 2 | **Night, chase view: red pool behind the car, about two car lengths, the strongest colour on screen** | `Lights.tail.brightness` (4), `reach` (2), `angle` (105) |
| 3 | **White pool ahead, clear over the warm wash** | `Lights.head.low.brightness` (5), `pitch` (6), `angle` (62) |
| 4 | Brake clearly brighter than the tail pool | `Lights.brake.brightness` (9) |
| 5 | Code 3: red and blue on the car and its neighbours, not across the road | `Spill.groundRadius` (6), `Spill.brightness` (2) |
| 6 | Car about 35 % of the view width parked, 14 % at 55 mph, 9.5 % at 150 mph; horizon a third from the top | `Camera.chase[*].distance` / `height` / `pitch` |
| 7 | Camera under overpasses and in tunnels (it can rise to 12.8 studs and has no occlusion handling) | report only |
| 8 | Getting in and out of low cars (the seat part now sits at road level) | report only |
| 9 | Frame rate with two shadowed headlights | `counts["local"].shadows` |

## Night, rain, roads (`WorldConfig.luau`)

| # | Look at | Value |
|---|---|---|
| 10 | **21:00, highway: road and verge readable in a warm wash, no black gaps, not glowing** | `NightLook.outdoorAmbient`, `exposure` |
| 11 | **Sky dark navy, horizon only slightly lighter, no bright band** | `NightLook.hazeColor`, `haze`, `skyDecay` |
| 12 | Warmth of the picture | `NightLook.gradeTint` |
| 13 | Lamp pools soft, weaker than the car's own lights | `Lights.kinds.*.brightness`, `maxActive` |
| 14 | Asphalt grain visible at speed and inside the headlight pool | `RoadGrain.layers[*].transparency`, `studsPerTile` |
| 15 | Rain in the headlight pool and under lamps; glitter instead of streaks? | `LitRain.head.*`, `LitRain.lamp.*` |
| 16 | Rain around the camera at 0 and 75 mph | `Rain.size`, `squash`, `transparency` |
| 17 | Wet road reflects lights | `Wet.streakStrength` |
| 18 | Tunnel at night: teal air, warm strip | `NightLook.tunnelAmbient` |
| 19 | Trees read as trees, not black blobs; none close to the road | `Vegetation.clearZone` |
| 20 | Server frames while the world builds (B-013) | `BootBudget.frameBudget`, `terrainJobVoxels` |

## Dressing (`src/shared/Config/DressingConfig.luau`)

Landmarks (x, z): arena (1140, 5709), radio tower (7150, -1900), wind farm (7150, 2300), refinery
(-7150, -2100), river wheel (-2870, 4120), water tower (1100, -5460), container ship (-3245, -3700), motel sign
(-6720, 3500).

| # | Look at | Value |
|---|---|---|
| 21 | **Boot: no `DressingController` errors, `workspace.LocalDressing` fills** | `instancesPerFrame` |
| 22 | **Each landmark from the Beltway, day and night** | `Landmarks[].at` / `scale`, `landmarkFar` |
| 23 | Wedges face the right way (arena seats, ship's bow: the orientation is an assumption) | report only |
| 24 | Wheel, rotors, searchlights move | `Wheel.rpm`, `WindFarm.rpm`, `Arena.searchlightRpm` |
| 25 | Billboards readable at highway speed | `billboards.toe`, `guiBrightnessNight` |
| 26 | Work zone, breakdown with police unit: blinking and positions | `Blinks.*`, `roadside.coneInset` |
| 27 | Downtown, commercial, residential and industrial lots at night | `kits.*`, `parked.*` |
| 28 | Pop-in and frame rate on the phone emulator | `radius.*`, `budget.lights` |

## Buildings and headquarters (`WorldConfig.luau`)

Headquarters is now on both sides of Meridian Avenue, z -4170 to -3690.

| # | Look at | Value |
|---|---|---|
| 29 | **Deploy: the car faces the gateway arch and the on-ramp; the next player stands beside you, not inside you (B-015)** | `Hub.spawnZ`, `Hub.gatewayZ` |
| 30 | **Hub at night: glass lobby, drive-in bay with the cyan ring, turntable, times board** | `Hub.glassTransparency`, `floodBrightness`, `NightLooks.hubBlue` / `hubWhite` |
| 31 | **Downtown towers at night from the Beltway: grids of lit windows, varied tops** | `Facades.overlayRadius`, `farRadius`, `styles.*.darkBlocks`, `NightLooks.facade*` |
| 32 | Streets around headquarters and Patrol Drive: shopfronts, doors, name boards, no blank walls | `Frontage.*`; name boards too bright by day? |
| 33 | Signs plain by day, lit at night | `NightLooks.sign*` |
| 34 | House roofs | `Houses.roofPitch`, `overhang` |
| 35 | Tunnels: earth over them, portals, teal walls with a warm strip; earth poking into the road? | `TunnelCover.*`, `Tunnel.*` |
| 36 | Map edge from the Beltway: hills, no visible end of the world | `Horizon.*` |
| 37 | "world ready: N parts in X s" in the Output (was 6.2 s) | `TunnelCover` sizes, `BootBudget.*` |
| 38 | Window grids and frame rate on the phone emulator | `Facades.lowScale`, `maxFrames` |

## UI (`src/client/UI/`)

| # | Look at | Value |
|---|---|---|
| 39 | **Loading screen, then the menu over the live scene with your car at headquarters, day and night** | `STAGES`, `TIPS`; `MenuScene.RADIUS` / `HEIGHT` / `PERIOD` |
| 40 | **HUD at 13:00 and 01:00: everything readable, the car's rear and plate not covered** | `Theme.Transparency.Hud`; `HudLayout.CLEAR_X0` / `CLEAR_X1` / `CLEAR_Y` |
| 41 | The logo and the lime button come out heavy italic, everything else upright | `HEADING_FAMILY` |
| 42 | Garage: car view, stat bars, card thumbnails, frame time while scrolling | `GaragePreview.THUMB_VIEW`, `GarageViews.CARD_HEIGHT` |
| 43 | Minimap at night; full map (M): hitch on first open? | `Theme.Map`, `MapViews.RIGHT_RESERVE` |
| 44 | Settings, daily orders (claim one) | `SettingsRows.ROW_HEIGHT` |
| 45 | **Phone emulator 844 x 390: is the small text readable?** (about 7 pt by calculation, a known weak spot) | report with a screenshot |
| 46 | Gamepad through menu, settings, garage | report only |

## Sound (after the uploads)

Listening checklist with a value per symptom: `docs/AUDIO_PIPELINE.md`. First three: cars and sirens in 3D are
audible at all (otherwise set `AudioMix.OWN_LISTENER = false`), no clicks in the loops, the engine follows the
rev counter. Upload order: the 42 priority-1 files in `assets/audio/upload_list.csv` first; an account without ID
verification can upload about 100 sounds per 30 days and there are 114.
