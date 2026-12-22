# Current `main` in Roblox Studio: first boot and first drive (2026-12-22 UTC)

Local session. Code level: `main` at `ab9793e`. Images in
[`2026-12-22-main-first-boot/`](2026-12-22-main-first-boot/).

## How it was built

Rojo is still not installed here. I built the place with a small stand-in script that follows Rojo's file
rules for this project (folders, `.luau`, `.server.luau`, `.client.luau`) and reuses the service blocks
of the place real Rojo built at `f6645ac`. Result: 166 ModuleScripts, 1 Script, 1 LocalScript, 25 folders,
1.6 MB. Set by hand in Studio after opening, because the old service blocks did not have them:
`Lighting.LightingStyle = Realistic`, `PrioritizeLightingQuality = true`, `GlobalShadows = true`,
`Workspace.PredictiveStreamingMode = Enabled` (all four accepted). `GameConfig.Debug` as committed
(`AutoDeploy = false`, `SkipMenu = false`).

## Run 1: boot fails

Output, complete:

```
[ProfileStore]: Roblox API services unavailable - data will not be saved
[Data] backend: memory
[World] building Meridian City: 1362 lanes, 1429 blocks, 543 build jobs
[Loader] ERROR: WorldService.Start failed: The current thread cannot write 'Decoration' (lacking capability PluginOrOpenCloud)
ReplicatedStorage.Shared.Core.Log:62 function error
ReplicatedStorage.Shared.Core.Loader:92

[Traffic] traffic model ready (1362 lanes)
[Server] PATROLRIDER 0.1.0: 14 services booted in 0.24s
[Client] 26 controllers booted in 0.31s
```

- Cause: `src/shared/World/Build/Roads.luau` line 683, `grass.Decoration = true`. Game scripts may not
  write `Terrain.Decoration`.
- Effect: the world build stops after its first jobs. `Workspace.World` held only `Sites`, `Markings` and
  `Skyline`. The menu showed, and after Patrol was pressed it stayed on "DEPLOYING... Heading out of
  Meridian HQ..." for good ([image](2026-12-22-main-first-boot/01-boot-error-menu-stuck.jpg)).
- Also worth a look: one failed service leaves the game in a state that looks alive but can never deploy.
  The menu should say so.

## Hot-fix (the only change under `src/`)

`src/shared/World/Build/Roads.luau`: the writes to `Decoration` and `GrassLength` are now each inside a
`pcall`, with a comment. The offline tests were **not** run here (no Lune on this machine). In Studio I
also set `Terrain.Decoration = true` by hand in the open place. The proper home for that value is the
place file: `default.project.json`, `Workspace` > `Terrain` > `$properties`. That file and the tests are
yours, so I left them.

## Run 2: boots, deploys, drives

Output, complete, after 7 minutes of play:

```
[ProfileStore]: Roblox API services unavailable - data will not be saved
[Data] backend: memory
[World] building Meridian City: 1362 lanes, 1429 blocks, 543 build jobs
[Traffic] traffic model ready (1362 lanes)
[Server] PATROLRIDER 0.1.0: 14 services booted in 0.56s
[Client] 26 controllers booted in 0.29s
[World] world build 20% (6935 parts)
[World] world build 40% (12346 parts)
[World] world build 67% (17122 parts)
[World] world build 81% (19350 parts)
[World] world ready: 28947 parts in 5.4s
[Vehicles] taxirobloxpoopyman deployed sentinel
```

No errors, no warnings from our code.

| Question | Answer |
|---|---|
| Does the menu appear? | Yes ([image](2026-12-22-main-first-boot/02-menu-after-hotfix.jpg)) |
| Does Patrol deploy a car? | Yes, within 6 s of the click. `sentinel`, 153 instances, `BodySource = parts` |
| Is the player seated? | Yes, `Humanoid.SeatPart = DriveSeat` |
| Does it move? | Yes. The owner drove it for several minutes: Northgate, Meridian Avenue, Exit 1 |
| HUD | Speedometer, gear, radar head, minimap, road sign, speed limit, unit status, lights and siren chips all show and update ([image](2026-12-22-main-first-boot/05-meridian-avenue-71mph.jpg)) |
| Dispatch | An offer card appeared seconds after deploy: speeding brown sedan, Northgate Avenue, 0.3 mi, with Accept and Decline ([image](2026-12-22-main-first-boot/03-deployed-at-hq.jpg)) |
| Lights and siren | Code 3 and siren tones switch; the chips follow (`LightStage = 3`, `SirenTone = hilo`, later `wail`) |
| Frame rate | 60.0 fps over 45 s of driving, worst frame 22 ms, 133 draw calls, 135k triangles, 2.6 GB Studio memory |
| World build | 28,947 parts in 5.4 s |
| Car stays upright | Yes. Lowest up-vector Y in 45 s was 0.98 |

Speed samples while the owner drove (Sentinel): 7, 17, 27, 34, 39, 47, 53, 57 mph at one-second steps
under throttle. Highest seen: 76 mph (121 studs/s). Camera FOV moved between 70 and 77.

Who drove: the owner took over the keyboard in the same Studio window partway through, so I stopped
sending input and only observed. Feel and tuning verdicts therefore still need a dedicated session.

## Problems seen, worst first

| # | Problem | Evidence | Owner |
|---|---|---|---|
| 1 | **Boot error on `Terrain.Decoration`** stops the world build | Run 1 Output | code. Hot-fixed; please make it permanent and move the value to the project file |
| 2 | **No traffic at all.** `Workspace.Traffic` has 0 children on the client after 7 minutes of driving through Northgate, Meridian Avenue and Exit 1. The server prints `traffic model ready` and nothing more. Dispatch still offered a "speeding brown sedan" | every image; counts sampled every 5 s | code |
| 3 | **Night is still too dark to drive.** Away from the few lamps the road is black. The only light on the road is the car's own tail lights. There is no visible headlight cone ahead of the car. Off the road the ground is pure black | [71 mph](2026-12-22-main-first-boot/05-meridian-avenue-71mph.jpg), [stopped](2026-12-22-main-first-boot/06-stopped-on-grass-exit1.jpg) | code first (headlights), then tuning by me |
| 4 | **The driver's head sticks out through the roof** of the Sentinel | [deployed](2026-12-22-main-first-boot/03-deployed-at-hq.jpg), [Northgate](2026-12-22-main-first-boot/04-driving-northgate-code3.jpg) | code (seat height or roof height) until my mesh replaces the body |
| 5 | **The car body is a set of flat slabs.** From the chase camera it reads as a white box with a dark box on top. The plate text is cut off at the bottom of the screen when parked | same images | asset (my `sentinel` mesh, track B2) |
| 6 | **Chase camera sits too close and too low.** The car fills about a fifth of the screen width at 71 mph. In the owner's reference recording it is about a tenth at speed | [71 mph](2026-12-22-main-first-boot/05-meridian-avenue-71mph.jpg) and `docs/studio/2026-12-21-owner-recording/notes.md` | tuning (camera constants) |
| 7 | **Tail-light glow turns the whole road and its markings red** with Code 3 on. The idea is right, the reach is too wide: lane lines glow red well to each side of the car | [71 mph](2026-12-22-main-first-boot/05-meridian-avenue-71mph.jpg) | tuning |
| 8 | Trees near the camera are flat black blobs with hard edges; one fills a third of the screen when the car stops beside it | [stopped](2026-12-22-main-first-boot/06-stopped-on-grass-exit1.jpg) | code now, asset later (B6) |
| 9 | Buildings at the headquarters still read as long dark slabs with one light strip | [menu](2026-12-22-main-first-boot/02-menu-after-hotfix.jpg), [Northgate](2026-12-22-main-first-boot/04-driving-northgate-code3.jpg) | code, asset |

Improved since the first run: the bright blue stripe at the night horizon is gone, the sky is a dark
navy with stars, trees and a hill give the horizon a shape, lane lines are dashed, and there is a real
menu, HUD and car.

## Not tested yet

Day, golden hour and rain views (the before and after set), the tunnels, downtown, radar lock, a traffic
stop, pursuit, arrest, garage, customization, settings, gamepad, phone layout, two clients, audio (no
sounds are uploaded). Driving feel against `docs/reports/vehicle-dynamics.md`.
