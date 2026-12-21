# Brief — Art and audio engineer

Vehicle exteriors and interiors, emergency lighting, customization content and original audio assets.
A separate UI engineer builds screens. Follow `docs/briefs/README.md`.

**Read:** ARCHITECTURE (all), GAME_DESIGN §3 and §9, `src/shared/Types.luau` (`BodySpec`),
`Config/GameConfig.luau`, the stub `src/shared/Vehicle/VehicleBuilder.luau` (wheel `Hub`/`Mount`
contract), `research/02-gta-police-mods.md` §2.7 and §4.4, `research/01-reference-games.md` §B.1–B.2,
`research/05` §9, §11.8, §11.9, §12, §17 A–B.

No Studio, no Blender, no uploads from the build machine: vehicles are built **procedurally from Parts**
at runtime (no mesh or image asset ids; text only through `SurfaceGui` + `TextLabel`); audio is delivered
as original files plus a manifest whose asset ids stay `0` until uploaded.

**You own:** `src/shared/Vehicle/VehicleBuilder.luau`, `CivilianBuilder.luau`, `Lightbar.luau`
(+ `Vehicle/Parts/*`, `Vehicle/Styles/*`), `src/shared/Config/Customization.luau`,
`CivilianVehicles.luau`, `LightPatterns.luau`, `Sirens.luau`, `AudioManifest.luau`,
`src/client/Controllers/EmergencyLightsController.luau`, `tools/audio/*`, `assets/audio/*`,
`assets/blender/*`, `tests/specs/art/*`, `tests/harness/ext/art.luau`, `docs/AUDIO_PIPELINE.md`,
`docs/ASSET_PIPELINE.md`.

## Build order

1. **`VehicleBuilder`** (replace the stub; keep `build`, `applyLoadout`, `wheelAnchors` and the model
   contract of ARCHITECTURE §6.2): a part-based body generator driven by `Types.BodySpec` with seven
   visibly different silhouettes (sedan, compact, suv, muscle, sport, gt, super): hood, cabin with pillars
   and glass, roof, trunk/hatch, bumpers, grille, fenders, mirrors, wheel arches, exhausts; interior:
   dashboard, instrument cluster, steering wheel, seats, centre console with a terminal screen, door
   panels, mirror. Named parts other systems use: `ClusterScreen`, `DashScreen`, `PlateFront`/`PlateRear`
   (SurfaceGui text), `UnitNumber`, lamps in the `Lamps` model (`HeadL`, `HeadR`, `TailL`, `TailR`,
   `BrakeL`, `BrakeR`, `ReverseL`, `ReverseR`, `IndicatorFL/FR/RL/RR`). `Chassis` is the only collidable,
   mass-bearing part (invisible, `RootPriority` set); everything else non-colliding, massless, welded
   (wheels via the `Hub` + `Mount` Weld contract). ≤ 120 instances per drivable car. The driver seat must
   suit a default Roblox character.
1b. **Mesh vehicles from the local session.** Read `docs/LOCAL_SESSION.md` → "Vehicle mesh contract v1".
   A teammate with Blender and Studio will commit `.rbxm` models to `assets/models/vehicles/<vehicleId>.rbxm`
   (Rojo maps them to `ReplicatedStorage.Assets.vehicles`). `VehicleBuilder.build` must prefer such a
   model when it exists: clone it, keep the game's own invisible `Chassis` collider, seat and wheel
   `Hub`/`Mount` rig (place hubs at the model's `WheelFL/FR/RL/RR` empties, instance the `Wheel` mesh four
   times, mirroring the left side), weld every mesh part as non-colliding and massless, map the named lamp,
   plate and screen parts to the same names your part-built cars expose, recolour `Body` for paint, and
   fall back to the part-built body when the model is missing or invalid (log a warning naming what
   failed). Test it with a small synthetic `.rbxm`-shaped Model built in the spec (the harness cannot load
   real meshes) covering the happy path and each validation failure. Civilian traffic gets the same
   treatment from `assets/models/props/civ_<body>.rbxm` when present.
2. **`CivilianBuilder` + `CivilianVehicles`** (replace the stub; keep its API): 9–10 body types (sedan,
   compact, hatchback, SUV, pickup, van, sports coupe, box truck, bus, semi) × a 12-colour palette, each
   ≤ 16 parts, anchored, `PrimaryPart` `Body` (collision box), pivot on the road surface at the footprint
   centre, lamp parts `Head`, `BrakeL`, `BrakeR`, `IndicatorL`, `IndicatorR`, plate text; `describe()` for
   dispatch and collision; an AI police variant for backup units.
3. **`Lightbar` + `LightPatterns` + `EmergencyLightsController`:** lightbar models (classic, low-profile
   LED, interior visor) plus grille/mirror/push-bar/rear-deck modules and a rear amber advisor; light
   modules carry attributes (`Group`, `Side`, `Color`). Patterns as data per stage (1 Caution, 2 Code 2,
   3 Code 3) with several pattern sets and colour schemes, millisecond timing, and a reduced-flashing
   variant (≤ 3 flashes per second). The client controller animates every `PlayerVehicle` from the
   `LightStage` attribute (materials/colours plus ≤ 2 dynamic lights per vehicle, distance-culled), phases
   from server time, streaming-safe, and drives brake/reverse/head lamps from velocity. Pattern evaluation
   is a pure, tested function.
4. **`Customization`** (replace the stub; keep its API): 120+ items across the slot ids `paint, finish,
   rims, tires, tint, livery, spoiler, pushbar, lightbar, pattern, lightcolor, aux, siren, horn, interior,
   dash, seats, wheel, plate, setup` with prices, rank gates, rarity and optional `passKey` (`vip`,
   `lighting_lab`, `siren_pack`); `applyLoadout` applies every visual one; `setup` items are balanced
   trade-offs exposed through `Customization.getSetup(itemId)` and never pass-gated; `sanitize` safe
   against any client input.
5. **Original audio:** `tools/audio/` (Python + numpy; ffmpeg for OGG) deterministically synthesising into
   `assets/audio/` (total well under 40 MB): four siren loops, air horn, horns, engine loops for six
   profiles (`i4_compact`, `v6_sedan`, `v8_sedan`, `v8_muscle`, `v6_turbo`, `v12_exotic`) in three RPM
   bands each, exhaust pops, transmission whine, tyre squeal/skid, road and wind loops, suspension thumps,
   impacts, radio static/squelch/click/alert tones, radar beeps and lock tone, rain and city loops, UI
   cues. Verify seams, levels and Roblox import rules programmatically. `Config/AudioManifest.luau` (every
   id with `asset = 0`, or the verified Roblox-account UI ids of research/05 §9.7; bus, loop flag,
   reference RPM, base volume), `Config/Sirens.luau`, `docs/AUDIO_PIPELINE.md`,
   `tools/audio/apply_ids.py`.
6. **Blender pipeline (stretch):** `assets/blender/` scripts for higher-fidelity meshes of the four
   priority vehicles and `docs/ASSET_PIPELINE.md`; mark scripts that were not executed.
7. **Tests:** every style × representative BodySpecs satisfies the model contract (names, single
   collidable massful part, hubs at `wheelAnchors`, instance budget, symmetry); every item applies and
   changes the model; `sanitize` rejections; civilian contract and budget; pattern properties; manifest ↔
   file consistency.
