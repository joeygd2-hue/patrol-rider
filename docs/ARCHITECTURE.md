# PATROLRIDER — Shared Architecture Specification

Binding for every contributor (human or agent). If something here is wrong or missing, fix this file
first, then the code. Companion documents: `docs/GAME_DESIGN.md` (what the game is),
`research/05-roblox-platform-docs.md` (**API ground truth** — exact property / method names),
`tests/README.md` (how to test).

## 0. Reality check

- The code is written **without Roblox Studio**. Nothing has been executed in the engine. What we can do
  here: build the place with Rojo, type-check with `luau-lsp` against current Roblox type definitions, and
  execute the real modules in an offline harness (`tests/harness`, Lune) that validates Instance property
  names/types on write and drives time deterministically. It has **no physics, rendering or automatic
  engine events**.
- Therefore: (1) every identifier must come from `research/05` or `tools/types/globalTypes.d.luau`, never
  from memory of an old tutorial; (2) logic lives in pure modules that the harness can execute; (3)
  engine-bound code stays thin; (4) "done" means `tools/check.sh` is green **and** the feature has tests
  that exercise its behaviour — not "the file exists".
- Never claim something was tested in Studio. Say "offline-tested" or "untested in engine".

## 1. Repository layout (Rojo mapping)

```
default.project.json
src/shared/   -> ReplicatedStorage.Shared      (ModuleScripts used by both sides)
  Core/         Signal, Trove, Log, Rng, Check, Net, Spring, Units, Loader      [lead]
  Types.luau    cross-system data contracts                                     [lead]
  Config/       GameConfig, RemoteDefs [lead] + one config module per system    [owners]
  World/        PlanTypes, RoadGraph, FixturePlans (specs only) [lead]; Map/, WorldData, WorldBuilder, Build/ [world]
  Vehicle/      chassis simulation, vehicle builders, lightbars                 [vehicle / art]
  Traffic/ Radar/ Dispatch/ Pursuit/ Activity/   pure gameplay logic            [gameplay]
  Progression/  rank curve, economy formulas, profile template                  [backend]
src/server/   -> ServerScriptService.Server
  Main.server.luau        boots Services through Loader                          [lead]
  Services/*.luau         one singleton module per service
  Vendor/                 third-party code (ProfileStore), with its LICENSE
src/client/   -> StarterPlayer.StarterPlayerScripts.Client
  Main.client.luau        boots Controllers through Loader                       [lead]
  Controllers/*.luau      one singleton module per controller
  UI/                     UI kit and screens (required by UI controllers)        [ui]
tests/        Lune harness + specs (tests/specs/<area>/*.spec.luau)
tools/        check.sh, audio synthesis, asset pipeline, types
assets/       generated audio, Blender sources, store art
docs/ research/ vault/
```

Use plain files and folders only. **No `init.luau` modules** (their `./` semantics differ between Roblox
and other Luau runtimes).

## 2. Coding rules

1. `--!strict` at the top of every file. Fix type errors; where the checker is wrong, cast locally
   (`:: any`) with a short comment. Known solver quirks: annotate lambda parameters passed to
   `table.sort`; give record-table literals that contain `Vector3` fields an explicit type; write
   `local t: { number } = {}` instead of `table.create(n)`.
2. `require` by instance path only: `require(script.Parent.Foo)` /
   `require(ReplicatedStorage.Shared.Core.Net)`. No string requires, no `require(assetId)`.
3. Modules **never yield at require time** and never touch other services at require time beyond
   `game:GetService`. Services and controllers follow the Loader lifecycle:
   `Init(self)` (own state, connect remotes; do not call other services) then `Start(self)` (may call
   others, may yield). Optional `Priority` (lower runs first; default 100).
4. **Simulation logic lives in `step(dt)` / `update(now)` functions** driven from `RunService`
   (`PreSimulation` for forces, `Heartbeat` for game logic, `PreRender` for camera/visuals). Never
   `while true do task.wait() end` loops for gameplay — they cannot be tested deterministically.
   One-off delays use `task.delay`.
5. **Time:** game logic uses `workspace:GetServerTimeNow()` (shared clock) or the `dt` it is given.
   `os.clock()` only for measuring durations / rate limits. Never `tick()`, `wait()`, `spawn()`, `delay()`.
6. **Poses:** read and write `CFrame` (`part.CFrame`, `:GetPivot()`, `:PivotTo()`). Do not read
   `.Position` / `.Orientation` / `WorldCFrame` / `WorldPosition` (the harness cannot derive them; and
   CFrame is the idiom anyway). `CFrame.lookAt(from, to)`, not `CFrame.new(from, to)`.
7. Randomness that must agree across machines uses `Core/Rng` with an explicit seed. Local cosmetic
   randomness may use `Random.new()`.
8. In-process events use `Core/Signal`; ownership/cleanup uses `Core/Trove`. Every controller that
   creates instances or connections for a vehicle/incident/screen cleans them through a Trove.
9. Logging through `Core/Log` (`Log.scope("Traffic")`). No bare `print` in shipped code.
10. Units: studs, studs/second, seconds, radians internally. 1 stud = 0.28 m. Convert only at the UI
    boundary with `Core/Units`. Config files may state mph via `Units.fromMph(65)`.
11. No deprecated API (`BodyVelocity`, `Instance.new(class, parent)`, `:connect`, `LoadAnimation` on
    Humanoid, `SetPrimaryPartCFrame`, …). Create instances, set properties, **parent last**.
12. Performance: no per-frame allocation in hot loops, no `FindFirstChild` chains per frame (cache
    references), no `Instance` creation in steady state (pool). Budget targets in §9.
12b. Tags: write `instance:AddTag(tag)`, `instance:HasTag(tag)`, `instance:RemoveTag(tag)`; use
    `CollectionService` only for `GetTagged`, `GetInstanceAddedSignal`, `GetInstanceRemovedSignal`. (Both forms
    are valid in Roblox, but the offline harness cannot emulate `CollectionService:AddTag/HasTag/RemoveTag`:
    Lune's built-in `Instance:AddTag` shadows them.)
12c. Engine capabilities: some properties and methods need a capability game scripts lack (for example
    `Terrain.Decoration`, `Terrain.GrassLength`, `Lighting.LightingStyle` need PluginOrOpenCloud) and throw
    at run time. Set such values in `default.project.json`. `tools/check.sh analyze` runs
    `tools/lint/restricted_writes.py`, which fails on any such write or call.
13. Format with `stylua` (tabs, `stylua.toml`; the binary needs the `luau` feature). Keep files under ~500 lines; split by responsibility.
14. Every public function of a shared/service/controller module has a one-line comment stating what it
    does, units, and whether it yields.

## 3. Networking and trust

- All remotes are declared in `Shared/Config/RemoteDefs` and used only through `Core/Net`. Client-fired
  remotes are rate-limited and argument-validated before any handler runs. Add a remote = add a def
  (with validators) + document the payload type in `Shared/Types`.
- **Never trust the client.** The server recomputes every gameplay fact from server-side state:
  radar readings, speeds, pursuit pressure, arrest progress, rewards, purchases, unlocks, checkpoints.
  Client reports (`ReportContact`, `TutorialStep`, `ActivityCheckpoint`) are hints that the server
  re-validates against positions it observes itself; a client report may only ever *cost* its sender or
  have a capped, validated effect.
- Send **data, not Instance references**, for anything in `Workspace` (streaming can make references nil).
- High-rate state uses `UnreliableRemoteEvent` with `buffer` payloads (≤ 900 bytes). Per-player state uses
  full-snapshot sync (`ProfileSync`) throttled to ≤ 4 Hz — simple and impossible to desync.
- Player vehicles: **classic network ownership**. The driver's client owns its car
  (`SetNetworkOwner(player)` assigned explicitly by the server) and simulates it; the server validates
  motion (speed/acceleration/teleport/NaN, leaky bucket) and resets on violation. The chassis is a pure
  step function so a later move to Server Authority is an adapter, not a rewrite (`research/04` §9.2,
  `research/05` §3.3).
- Traffic and suspects are **server-simulated lane agents** (no physics). The server replicates compact
  state; each client renders local, anchored, collidable models and extrapolates between snapshots.
  Suspects therefore cannot be manipulated by any client.
- Input uses `UserInputService` + our own touch controls behind `InputController` (a deliberate
  low-risk choice for blind development; the Input Action System is the documented successor and can be
  swapped in behind the same interface).

## 4. World scale and place settings

- 1 stud = 0.28 m. Lane width 14 studs. Sedan ≈ 17.5 × 6.6 × 5 studs. Gravity is the Roblox default
  (196.2 studs/s²); all vehicle tuning is expressed as frequencies, ratios and g-multiples so it is
  gravity-consistent.
- Speeds: 100 mph = 159.7 studs/s; 220 mph = 351 studs/s.
- Place file settings (in `default.project.json`): `StreamingEnabled = true`, large streaming radii for
  high speed, `StreamingIntegrityMode = PauseOutsideLoadedArea`, `ModelStreamingBehavior = Improved`,
  `PhysicsSteppingMethod = Fixed`, `SoundService.DefaultListenerLocation = Camera`,
  `SoundService.RespectFilteringEnabled = true`.
- Player vehicles are one `Model` with `ModelStreamingMode = Atomic`; keep instance counts in the tens.

## 5. System map and ownership

Owners: **lead**, **vehicle**, **world**, **gameplay**, **art**, **ui**, **backend** (QA/monetization).
Only the owner edits a file. Cross-owner needs go through the interfaces in §6.

| System | Shared (pure / config) | Server | Client |
|---|---|---|---|
| Core, Net, Types, RoadGraph | `Core/*`, `Types`, `Config/GameConfig`, `Config/RemoteDefs`, `World/PlanTypes`, `World/RoadGraph`, `World/FixturePlans` — **lead** | `Main.server` | `Main.client` |
| World — **world** | `Config/WorldConfig`, `World/Map/*` (roads, from `tools/map`), `World/WorldData`, `World/WorldBuilder`, `World/Build/*`, `World/Props/*` | `WorldService` (build, lighting, time, weather) | `EnvironmentController` (signals, street lights, local sky/weather) |
| Vehicle dynamics — **vehicle** | `Config/VehicleCatalog`, `Vehicle/ChassisSim`, `Vehicle/Drivetrain`, `Vehicle/Tires`, `Vehicle/ChassisTypes` | `VehicleService` (spawn, ownership, seat, emergency state, motion validation) | `InputController`, `VehicleController`, `CameraController`, `RemoteVehicleController`, `CockpitController` |
| Vehicle art — **art** | `Vehicle/VehicleBuilder`, `Vehicle/CivilianBuilder`, `Vehicle/Lightbar`, `Config/Customization`, `Config/CivilianVehicles`, `Config/LightPatterns`, `Config/Sirens`, `Config/AudioManifest` | — | `EmergencyLightsController`, `CarMeshController` |
| Traffic — **gameplay** | `Config/TrafficConfig`, `Traffic/TrafficModel`, `Traffic/TrafficCodec` | `TrafficService` | `TrafficController` |
| Radar — **gameplay** | `Config/RadarConfig`, `Radar/RadarMath` | `RadarService` | `RadarController` |
| Dispatch & incidents — **gameplay** | `Config/Incidents`, `Config/DispatchLexicon`, `Config/SuspectConfig`, `Dispatch/DispatchComposer`, `Pursuit/PursuitLogic`, `Pursuit/SuspectDriver` | `IncidentService`, `DispatchService` | `DispatchController`, `PursuitController`, `SuspectEffectsController` |
| Modes, squads, tutorial — **gameplay** | `Config/Activities`, `Activity/*` | `ActivityService`, `SquadService`, `TutorialService` | `ActivityController`, `SquadController`, `TutorialController` |
| Data & economy — **backend** | `Config/Economy`, `Config/Ranks`, `Config/Achievements`, `Config/DailyChallenges`, `Config/Monetization`, `Progression/*` | `DataService`, `EconomyService`, `GarageService`, `SettingsService`, `ProgressService`, `MonetizationService`, `AnalyticsService`, `LeaderboardService` | `ProfileController` |
| UI & audio — **ui** | — | — | `UI/*`, `HudController`, `MenuController`, `GarageUiController`, `RadarUiController`, `DispatchUiController`, `PursuitUiController`, `MinimapController`, `NotificationController`, `SettingsUiController`, `TouchControlsController`, `AudioController`, `VehicleAudioController`, `RadioController` |

Dependency direction on the client: UI controllers **read** gameplay controllers (state getters +
Signals) and **call** their action functions. Gameplay controllers never require UI modules.

## 6. Interfaces (the contracts)

Types named `Types.X` are in `Shared/Types`. Signatures are binding; internals are the owner's business.

### 6.1 World — `Shared/World`

```lua
-- WorldData (memoised; identical on server and every client)
WorldData.get(): { plan: PlanTypes.Plan, graph: RoadGraph.RoadGraph }

-- Map/Layout (pure): the expressway's geometry; see the module header (at, line, pose, half, station)
-- Map/MapPlan (pure): the lane plan made from it   -- must pass RoadGraph.validate(plan) == {}

-- RoadGraph: see the module header (sample, sampleCFrame, nearest, advance, mapToNeighbour, route,
-- routeLength, signalState, laneSignal, districtAt, describe, randomLane, validate)

-- Server/Services/WorldService
WorldService.isReady(): boolean
WorldService.Ready: Signal<>                          -- fired once geometry exists
WorldService.getSpawn(id: string?): PlanTypes.SpawnPoint   -- default: the start lot
WorldService.getSpawns(): { PlanTypes.SpawnPoint }
WorldService.getClockTime(): number                   -- 0..24, server-driven day/night
```

The road surface is at the lane point's Y. Geometry lives under `Workspace.World`. Traffic lights are
tagged `TrafficLight` with attributes `SignalId`, `SignalGroup`; lamps are children named `Red`,
`Yellow`, `Green`. Street lights are tagged `StreetLight`.

### 6.2 Vehicles

```lua
-- Shared/Config/VehicleCatalog
export type VehicleDef = Types.VehicleSummary & {
    chassis: ChassisTypes.ChassisSpec,     -- dynamics tuning (owner: vehicle)
    body: Types.BodySpec,                  -- dimensions + style the builder needs
    audio: string,                         -- AudioManifest engine profile id
    slots: { string },                     -- customization slots this vehicle supports
    power: number, drivetrain: string, zeroToSixty: number,   -- garage card
}
VehicleCatalog.get(id: string): VehicleDef?
VehicleCatalog.all(): { VehicleDef }        -- ordered by tier, then price
VehicleCatalog.starterIds: { string }       -- the free starters

-- Shared/Vehicle/VehicleBuilder (art)
VehicleBuilder.build(def: VehicleDef, loadout: Types.Loadout, options: { plate: string?, unit: string?, display: boolean? }?): Model
    -- Unparented Model, PrimaryPart "Chassis" (the only collidable, mass-bearing part; see
    -- GameConfig.VehicleParts), ModelStreamingMode Atomic, pivot at the chassis part centre with
    -- LookVector = vehicle forward. Children: DriveSeat (VehicleSeat), Body, Wheels (FL FR RL RR
    -- models whose pivot is the wheel centre), Lightbar, Lamps. `display = true` builds a static
    -- preview (anchored, no seat).
VehicleBuilder.applyLoadout(model: Model, def: VehicleDef, loadout: Types.Loadout)
VehicleBuilder.wheelAnchors(def: VehicleDef): { FL: Vector3, FR: Vector3, RL: Vector3, RR: Vector3 }
    -- wheel centre positions in chassis-part space at static ride height

-- Shared/Vehicle/CivilianBuilder (art)
CivilianBuilder.build(bodyIndex: number, colorIndex: number, plate: string?): Model   -- anchored, ~10-16 parts, PrimaryPart "Body"
CivilianBuilder.bodyCount: number; CivilianBuilder.colorCount: number
CivilianBuilder.describe(bodyIndex, colorIndex): { class: string, color: string, length: number, width: number }

-- Shared/Config/Customization (art; prices reviewed by backend)
Customization.slots: { SlotDef }                          -- id, name, category
Customization.getItem(itemId: string): ItemDef?           -- { id, slot, name, price, unlockRank, passKey?, rarity }
Customization.itemsForSlot(slotId: string, def: VehicleDef): { ItemDef }
Customization.defaultLoadout(def: VehicleDef): Types.Loadout
Customization.sanitize(def: VehicleDef, loadout: Types.Loadout, owns: (itemId: string) -> boolean): Types.Loadout
    -- drops unknown slots/options and anything not owned, fills defaults; never errors

-- Server/Services/VehicleService (vehicle)
VehicleService.getVehicle(player: Player): Model?
VehicleService.getPose(player: Player): (CFrame?, Vector3?)   -- server-observed pose and velocity of the driven car
VehicleService.getVehicleId(player: Player): string?
VehicleService.getEmergency(player: Player): (number, string)  -- light stage, siren tone
VehicleService.deploy(player: Player, vehicleId: string, spawnId: string?): (boolean, string?)
VehicleService.despawn(player: Player)
VehicleService.Deployed: Signal<Player, Model, string>        -- player, model, vehicleId
VehicleService.Removed: Signal<Player>
VehicleService.Violation: Signal<Player, string>              -- motion validation tripped

-- Client/Controllers/VehicleController (vehicle)
VehicleController.getState(): Types.DriveState?               -- nil when not driving
VehicleController.Entered: Signal<Model, string>              -- model, vehicleId
VehicleController.Exited: Signal<>
VehicleController.Impact: Signal<number, Vector3>             -- relative speed (studs/s), world position
VehicleController.setBoost(active: boolean)                   -- Focus boost (pursuit)
VehicleController.getModel(): Model?

-- Client/Controllers/InputController (vehicle)
InputController.getDrive(): { throttle: number, brake: number, steer: number, handbrake: boolean }
InputController.Action: Signal<string, boolean>   -- action id, pressed. Ids: "LightsUp" "LightsDown" "SirenCycle" "Horn"
    -- "SignalLeft" "SignalRight" "Hazard"
    -- "RadarLock" "RadarAntenna" "Respond" "Decline" "Gadget1" "Gadget2" "Boost" "CameraCycle" "LookBack"
    -- "ShiftUp" "ShiftDown" "ExitVehicle" "Recover" "Menu" "Map" "Secure"
InputController.press(actionId: string, pressed: boolean)     -- called by touch UI buttons
InputController.setTouchDrive(throttle: number?, brake: number?, steer: number?, handbrake: boolean?)
InputController.getDevice(): "keyboard" | "gamepad" | "touch"
InputController.DeviceChanged: Signal<string>
InputController.getBindingText(actionId: string): string      -- "Q", "RB", "" for touch

-- Client/Controllers/CameraController (vehicle)
CameraController.setMode(mode: string); CameraController.getMode(): string   -- "chase" "hood" "cockpit" "cinematic"
CameraController.shake(amount: number)

-- Client/Controllers/CarMeshController (art): dresses built cars in their mesh pack
CarMeshController.get(model: Model): CarRig?                  -- nil while the car is part-built

-- Client/Controllers/CockpitController (vehicle): gauges, console, moving parts, hands
CockpitController.getReading(): Instruments.Reading?          -- what the own gauges show
```

Vehicle model contract (server writes, everyone reads): attributes from
`GameConfig.VehicleAttributes`; tag `PlayerVehicle`. Emergency lighting and sirens on **every** vehicle
are rendered client-side from those attributes.

Every model from `VehicleBuilder` (deployed, garage, menu) also has the tag `VehicleModel` and the
attributes `CarId` (catalog id) and `Loadout` (`Looks.encode`, written last, so its change means "the
loadout is complete").

**Car bodies.** Three sources, best first; the lower ones stay as fallback:

1. An uploaded template `Assets.vehicles.<id>` (`Parts/MeshBody`, built by the server).
2. A mesh pack `Shared/CarMeshes/<id>` (written by `tools/vehicle/meshpack.py`). `CarMeshController` builds
   EditableMesh parts from it on each client and hides the part-built parts locally: they are renamed
   `Built_<name>` and lose their lamp attributes, so other client code finds the mesh part by the normal
   name. **Look car parts up by name when you need them; do not cache them across a loadout change.**
   Traffic uses packs named `civ_<bodyId>`. Needs the experience setting "Allow Mesh / Image APIs".
3. The part-built car.

`Mesh/PartRoles` lists the part names, skins and groups for 1 and 2; `Styles/Colouring` colours all three.

**Moving parts.** `SteeringWheel`, `Shifter`, `PedalThrottle`, `PedalBrake`, `NeedleRpm` and `NeedleSpeed` hang
on the Chassis by a Weld named `Motion` whose X axis is the axis they turn about (`Parts/Motion`). Only
`CockpitController` writes those welds, locally on each client. Tuning: `Config/CockpitConfig`. The odometer
starts at the model attribute `OdometerMiles` (number, written by the server) and counts on locally.

### 6.3 Traffic

```lua
-- Server/Services/TrafficService (gameplay)
TrafficService.getCar(id: number): ServerCar?     -- { id, info: Types.TrafficCarInfo, laneId, s, lateral, speed, flags, ... }
TrafficService.getPose(id: number): (CFrame?, Vector3?)
TrafficService.getCarsNear(position: Vector3, radius: number): { ServerCar }
TrafficService.spawnSuspect(params: SuspectParams): number?     -- returns car id
TrafficService.setFleeing(id: number, fleeing: boolean, profile: FleeProfile?)
TrafficService.setTopSpeed(id: number, maxSpeed: number)         -- pursuit: resolve steps, moves, pulse, strip; keeps route and move
TrafficService.maneuver(id: number, spec: TrafficTypes.Maneuver): boolean -- one move of a suspect (brake, cut, juke, swipe, exit, run, slip)
TrafficService.getRoad(id: number): Road?                        -- what the suspect can do from here (free sides, exit ahead)
TrafficService.setSpeedFactor(id: number, factor: number)       -- scales any car's own top speed (pursuits do not use it)
TrafficService.pullOver(id: number)                              -- signal, move to shoulder, stop
TrafficService.release(id: number)                               -- back to normal traffic or despawn
TrafficService.CarRemoved: Signal<number>

-- Client/Controllers/TrafficController (gameplay)
TrafficController.getCar(id: number): Types.TrafficCarView?
TrafficController.getCars(): { Types.TrafficCarView }            -- do not mutate
TrafficController.CarAdded: Signal<Types.TrafficCarView>; TrafficController.CarRemoved: Signal<number>
```

### 6.4 Radar, dispatch, pursuit (gameplay)

```lua
-- Client/Controllers/RadarController
RadarController.getState(): { front: Types.RadarAntennaState, rear: Types.RadarAntennaState, patrolSpeed: number, plate: PlateRead? }
RadarController.Changed: Signal<>            -- at most 10 Hz
RadarController.Alert: Signal<Types.RadarContact, string>   -- contact, antenna (threshold exceeded / auto-lock)
RadarController.lock(antenna: string); RadarController.clearLock(antenna: string)
RadarController.initiateStop()               -- on the current lock; yields; returns ok, errorCode?
RadarController.setAntennaEnabled(antenna: string, enabled: boolean)

-- Client/Controllers/DispatchController
DispatchController.getIncidents(): { Types.IncidentPublic }
DispatchController.getActive(): Types.IncidentPublic?         -- the incident this player is attached to
DispatchController.getOffer(): { incident: Types.IncidentPublic, expiresAt: number }?
DispatchController.IncidentChanged: Signal<Types.IncidentPublic>
DispatchController.IncidentClosed: Signal<number, Types.IncidentOutcome>
DispatchController.OfferChanged: Signal<>
DispatchController.Line: Signal<Types.DispatchLine>
DispatchController.UnitStatusChanged: Signal<string>          -- "Available" "EnRoute" "OnScene" "Busy"
DispatchController.respond(accept: boolean); DispatchController.leave(); DispatchController.requestCall()
DispatchController.getRoute(): { Vector3 }?                   -- polyline to the active incident

-- Client/Controllers/PursuitController
PursuitController.getHud(): Types.PursuitHud?
PursuitController.Changed: Signal<>
PursuitController.Toast: Signal<string, number, number>       -- label, credits, xp (precision passes etc.)
PursuitController.useGadget(slot: number); PursuitController.secure()
PursuitController.Ended: Signal<Types.RewardSummary>
```

### 6.5 Data, economy, progress (backend)

```lua
-- Server/Services/DataService
DataService.getProfile(player: Player): Profile?          -- nil until loaded; treat as read-only
DataService.waitForProfile(player: Player, timeout: number?): Profile?   -- yields
DataService.update(player: Player, mutate: (profile: Profile) -> ()): boolean   -- marks dirty, schedules ProfileSync
DataService.ProfileLoaded: Signal<Player, Profile>
DataService.ProfileReleasing: Signal<Player, Profile>
-- Profile = Progression/ProfileTemplate shape: { xp, credits, prestige, conduct, vehicles: { [id]: Types.OwnedVehicle },
--   activeVehicle, items, settings: Types.Settings, stats: Types.CareerStats, achievements, daily, tutorial, ... }

-- Server/Services/EconomyService
EconomyService.grant(player: Player, grant: { credits: number?, xp: number?, reason: string,
    summary: Types.RewardSummary? }): Types.RewardSummary?    -- applies bonuses, rank-ups, analytics; sends RewardSummary when given
EconomyService.spend(player: Player, credits: number, reason: string): boolean
EconomyService.getRank(player: Player): number
EconomyService.RankChanged: Signal<Player, number, number>   -- player, old, new

-- Server/Services/ProgressService — the single entry point for gameplay events
ProgressService.event(player: Player, name: string, amount: number?, context: { [string]: any }?)
    -- names: "arrest" "clean_arrest" "stop" "speeder_verified" "stolen_recovered" "assist" "escape"
    --        "distance" "top_speed" "close_pass" "call_closed" "activity_finished" "time_on_duty" "civilian_hit"
    -- feeds career stats, daily challenges, achievements, conduct and analytics.

-- Server/Services/GarageService: handles PurchaseVehicle / SelectVehicle / PurchaseItem / ApplyLoadout / SetPlateText
GarageService.ownsVehicle(player: Player, vehicleId: string): boolean
GarageService.getLoadout(player: Player, vehicleId: string): (Types.Loadout, string)   -- sanitized loadout, plate

-- Server/Services/MonetizationService
MonetizationService.hasPass(player: Player, passKey: string): boolean

-- Server/Services/AnalyticsService
AnalyticsService.funnel(player: Player, funnelName: string, step: number, stepName: string)
AnalyticsService.custom(player: Player, eventName: string, value: number?, fields: { [string]: string }?)

-- Client/Controllers/ProfileController
ProfileController.get(): Types.PublicProfile?
ProfileController.Changed: Signal<Types.PublicProfile>
ProfileController.getSetting(key: string): any
ProfileController.setSetting(key: string, value: any)     -- optimistic local update + UpdateSettings remote
```

### 6.6 Audio (ui)

```lua
-- Client/Controllers/AudioController
AudioController.playUi(soundId: string)                    -- AudioManifest ui ids: "click" "confirm" "error" "toast" ...
AudioController.setBusVolume(bus: string, volume: number)  -- "master" "engine" "siren" "radio" "ambient" "ui"
AudioController.attachLoop(part: BasePart, soundId: string, bus: string): LoopHandle   -- 3D emitter on a part
    -- LoopHandle: { setVolume(n), setPitch(n), play(), stop(), destroy() }
AudioController.playAt(part: BasePart, soundId: string, bus: string)
```

`Config/AudioManifest` maps sound ids to asset ids. Ids of `0` mean "not uploaded yet": the audio layer
must skip them silently. Synthesised source files live in `assets/audio` (see `tools/audio`).

## 7. Boot and data flow

Server: `Net.setup()` → Loader runs `Init` in priority order (`DataService` 10, `WorldService` 20,
`VehicleService` 30, `TrafficService` 40, then the rest at 100) → `Start`. Players may join before the
world finishes building; `VehicleService.deploy` waits for `WorldService.Ready`.

Client: controllers `Init` (connect remotes) → `Start` → `Net.fire("ClientReady")` → server sends
`ProfileSync`, `TrafficInit`, `IncidentSync`, `ActivityState`, `SquadState`.

Per frame on a driving client: `InputController` (PreRender) → `VehicleController` (PreSimulation:
raycasts → `ChassisSim.step` → forces) → engine physics → `VehicleController` (PostSimulation: read back,
DriveState) → `CameraController`, `TrafficController` render, UI (PreRender, next frame).

Server tick (Heartbeat): `TrafficService.step(dt)` at a fixed 20 Hz accumulator → snapshots at 10 Hz →
`RadarService`/`IncidentService` at 4–10 Hz → `VehicleService` validation at 10 Hz.

## 8. Testing rules

- Pure logic: unit specs with the fixtures in `World/FixturePlans` or hand-built inputs.
- Services: boot them in the harness (`env.require` + `Init`/`Start`, or `env.boot()`), add fake players,
  fire remotes, advance the virtual clock, assert on state and on `env.sent`.
- Every bug fixed gets a regression test. Never weaken or delete a test to make it pass.
- Numeric claims (0–60 times, top speeds, economy pacing) come from a test or script output committed in
  `docs/reports/`, not from estimation.
- Record what is *not* covered offline in `docs/TESTING.md` (in-engine checklist).

## 9. Performance budgets (to verify in engine)

| Item | Budget |
|---|---|
| Server traffic step (70 cars) | < 1.0 ms average at 20 Hz |
| Client local chassis step | < 0.3 ms |
| Client traffic render (40 visible cars) | < 0.8 ms |
| Player vehicle instances | ≤ 224 per car with every option fitted (welds included) |
| Traffic car instances | ≤ 16 per car, pooled |
| World parts | ≤ 30k anchored server parts, streamed (plus client-only decor near the camera, ≤ ~800) |
| Remote traffic | ≤ 12 KB/s per client steady state |
| UI | no layout thrash: update text/positions only when values change |
