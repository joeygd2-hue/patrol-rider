# First boot on a real Rojo build (2026-12-22 UTC)

Local session. Code level: `main` at `2dfb736`. Images in
[`2026-12-22-rojo-first-boot/`](2026-12-22-rojo-first-boot/).

## Rojo install

| Step | Result |
|---|---|
| Download | `rojo-7.8.1-windows-x86_64.zip`, 4,889,294 bytes, from the official release URL |
| Checksum | SHA-256 `24E97B03...F146EE4`. Matches your message and the digest GitHub's own API reports for the asset |
| Location | `tools\bin\rojo.exe` (git-ignored). PATH not changed |
| Version | `Rojo 7.8.1` |
| Studio plugin | **Not installed.** Not needed for a build |
| Build | `tools\bin\rojo.exe build -o build\PATROLRIDER.rbxlx`: 189 ModuleScripts, 1 Script, 1 LocalScript, 1.86 MB |

## Finding: Studio throws away `LightingStyle` from a Rojo-built place

The Rojo file contains exactly what the project file asks for:

```
<bool name="GlobalShadows">true</bool>
<token name="LightingStyle">0</token>            (0 = Realistic)
<bool name="PrioritizeLightingQuality">true</bool>
```

Studio opens it as `LightingStyle = Soft`, `PrioritizeLightingQuality = false`. The cause is a one-time
migration Studio runs on load when the place has no migration marker. It derives both values from the
legacy `Technology` property, overwrites what the file says, then stamps the attributes
`RBX_LightingTechnologyUnifiedMigration = true` and `RBX_OriginalTechnologyOnFileLoad = <n>` on Lighting.
So every build so far, including the first one the owner saw, ran with Soft lighting unless it was set by
hand.

Four variants, each built and opened in Studio:

| Variant | Opens as |
|---|---|
| Project file as it is on `main` | Soft, false |
| Same file plus `Technology = Voxel` (1) | Soft, false |
| **Project file plus `"Technology": "Future"` in Lighting `$properties`** | **Realistic, true** |
| Project file plus `"$attributes": { "RBX_LightingTechnologyUnifiedMigration": true }` on Lighting | Realistic, true |

Recommended fix (your file): add `"Technology": "Future"` to the Lighting `$properties` in
`default.project.json`. It is a normal property and Rojo 7.8.1 writes it (`<token name="Technology">4</token>`).

The other project values load correctly: `Terrain.Decoration = true`, `GrassLength = 0.7`,
`PredictiveStreamingMode = Enabled`, the streaming radii, `GlobalShadows = true`.

For this run I set the two values by hand in Studio and saved the place, so `build\PATROLRIDER.rbxlx` on
this computer is the Rojo build plus that one correction. An untouched copy is beside it as
`PATROLRIDER-rojo-pure.rbxlx`.

## Boot

Output, complete (player name replaced):

```
[ProfileStore]: Roblox API services unavailable - data will not be saved
[Data] backend: memory
[World] building Meridian City: 1362 lanes, 1429 blocks, 543 build jobs
[Traffic] traffic model ready (1362 lanes)
[Server] PATROLRIDER 0.1.0: 17 services booted in 0.57s
[Client] 32 controllers booted in 0.32s
[World] world build 20% (6935 parts)
[World] world build 40% (12346 parts)
[World] world build 67% (17122 parts)
[World] world build 81% (19350 parts)
[World] world ready: 28947 parts in 6.2s
[Vehicles] <owner> deployed sentinel
[Activity] <owner> started training/academy
```

No errors, no warnings from our code. `ReplicatedStorage.BootError` absent.

| Check | Result |
|---|---|
| Menu | Shows, Patrol button present |
| Patrol | Car in `Workspace.Vehicles` within a few seconds of the click, player seated in `DriveSeat` |
| Tutorial | Starts by itself: "Step 1 / 6, Drive to the marker", blue gate ahead, Skip Training button |
| **Traffic (B-011)** | **Fixed.** 27 cars on the client at the first sample after deploy, 25 to 35 over the next 40 s |
| `getStats()` from the command bar | Not usable: it returned all zeros while 35 cars were on screen. The command bar gets its own copy of the module, not the running one. If you need live numbers, publish them as attributes |
| Frame rate | 60.0 fps, worst frame 22 ms (parked at the headquarters, night, rain) |
| Scene cost at the headquarters | 64 draw calls, 28,675 triangles |
| Studio memory | 2,986 MB. Earlier runs today: 1,890 MB (first build), 2,590 MB (stand-in build). Worth watching |
| Street lights | 296 SpotLights streamed, 13 enabled at the headquarters |

## `DebugClock` and `DebugWeather`

Both work. Set on the server, the client followed within the 6 to 9 seconds I waited. `DebugWeather = rain`
gave `Wetness = 1` at once. Removing the attributes returned to the normal cycle.

| View from the chase camera at the headquarters | Image |
|---|---|
| Real night (clock 0.8), clear | [image](2026-12-22-rojo-first-boot/01-deployed-real-night.jpg) |
| `DebugClock = 13`, clear | [image](2026-12-22-rojo-first-boot/02-debugclock-13-clear.jpg) |
| `DebugClock = 16.8`, clear | [image](2026-12-22-rojo-first-boot/03-debugclock-16.8-golden.jpg) |
| `DebugClock = 21`, rain | [image](2026-12-22-rojo-first-boot/04-debugclock-21-rain.jpg) |

What these show

| # | Observation | Owner |
|---|---|---|
| 1 | Golden hour is the best-looking state so far: warm walls, long light, a traffic car ahead | keep |
| 2 | **Rain still cannot be seen** from the chase camera at night, and the road does not look wet in this view | code |
| 3 | **HUD panels wash out in daylight.** The speedometer dial, gear and radar digits are hard to read against bright ground at 13:00. The panels need a darker, less transparent backing by day | code |
| 4 | The driver's head still sticks out through the roof (known, in your current work) | code |
| 5 | At night the headquarters street is still dark apart from one light strip and the tutorial gate | code, then tuning |
| 6 | I cannot move the camera for screenshots while seated: the chase camera rewrites it every frame, so the capture tool's camera position is ignored. A Studio-only attribute that releases the camera (for example `DebugFreeCamera`) would let me repeat the first-run views | code, request |

## Not done in this pass

Driving, the full patrol loop, tunnels, downtown, highway views at each clock time, device checks, audio
upload. I sent no input other than the Patrol click.
