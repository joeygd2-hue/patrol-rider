# Visual upgrade plan

Version 1 · 2026-12-21 · built from `vault/PATROLRIDER/22 - Graphics Library/` (30 notes, reference
targets, verified asset catalogue). Every engine identifier below is checked against
`tools/types/globalTypes.d.luau` / `research/05-roblox-platform-docs.md`; **UNVERIFIED** marks what must
be confirmed in Studio. Values are starting points for tuning in Studio.

## Where we are and where we are going

**Today** (from the code): one fixed grey lighting setup for day and night (`Ambient (40,44,54)`,
`OutdoorAmbient (96,100,112)`), white clouds at night, Bloom threshold 1.6 always, continuous lane lines,
barriers and guardrails as flat walls, towers as boxes wrapped in neon ribbons, full neon sign boxes,
no trees, ~1,000 street-light SpotLights switched on together at dusk, box-shaped vehicles, rain made of
star sprites.

**Target** (`Reference Targets.md`): Night Rider's blue foggy night with hot sodium pinpoints and crisp
markings; Ghost Driver's golden hour, textured city and detailed cars. The game's signature image is
emergency light on wet asphalt at night (GAME_DESIGN §4).

**Honest limit.** Track A (code only) can make the *scene* — light, atmosphere, road, rhythm, city
silhouettes, night emitters, weather, camera — look deliberate and atmospheric, roughly Night Rider's
level. It **cannot** reach Ghost Driver's level for three things that need uploaded assets: the custom
sunset **skybox**, **detailed car meshes**, and **textured facades/asphalt** (EditableImage is a partial,
toggle-gated substitute). Track B supplies those.

Who does what: the cloud session implements track A in `src/` with offline tests; the local session
(`docs/LOCAL_SESSION.md`) verifies each step in Studio, tunes values (allowed files: `WorldConfig.luau`,
`Environment.luau`, streaming radii), and executes track B with the owner's approval for every upload.

---

## Track A — code-only, possible now (ordered by visual impact per effort)

Effort: S ≤ 1 day, M 2–4 days, L ≥ 1 week (one engineer, including tests).

### A1. Time-of-day lighting presets, night-first (impact ★★★★★, effort S–M) — notes 01–06

- `src/shared/World/Environment.luau`: add `KEYS` (clock keyframes 0.0, 5.2, 6.6, 9.0, 13.0, 16.8, 18.2,
  19.2, 20.5 → table in note 03) and `Environment.lightingFor(clock, weather): LightingPreset` (pure;
  smoothstep between keys; weather modifiers: overcast Brightness ×0.6 / Clouds Cover 0.9 / Sat −0.1;
  rain +Density 0.08, +Haze 0.6, Sat −0.15; fog Density 0.6, Offset 0, StartDistance 0).
  Night key: Brightness 1.0, Ambient (18,22,32), OutdoorAmbient (52,62,88), ColorShift_Top
  (110,130,175), EnvironmentDiffuseScale 0.35, EnvironmentSpecularScale 1, ExposureCompensation 0.35,
  Atmosphere Density 0.36 / Offset 0.05 / Color (78,90,120) / Decay (34,40,58) / Glare 0 / Haze 1.8 /
  StartDistance 60, Clouds Cover 0.55 / Density 0.35 / Color (70,78,100), Bloom 1.0 / 30 / 0.95, CC
  Brightness 0.02 / Contrast 0.14 / Saturation −0.05 / Tint (222,232,255), SunRays 0.
  Golden key (16.8): Brightness 2.8, OutdoorAmbient (150,124,116), Ambient (52,44,54), ShiftTop
  (255,186,120), Diffuse 1, Atmosphere 0.30 / 0.25 / (255,196,150) / (120,92,128) / Glare 0.6 / Haze 1.5,
  Clouds 0.65 / 0.6 / (255,224,196), Bloom 0.5 / 26 / 1.7, SunRays 0.1 / 0.18.
- `Environment.clockAt`: apply the clock warp (note 03) so night ≈ 10.8 min and 16.5–20 h ≈ 6.7 min
  of the 24-min day; keep `isNight` thresholds.
- `src/client/Controllers/EnvironmentController.luau` `updateWeather()`: apply **every** preset field at
  10 Hz (today only Density, Haze, CC Brightness/Saturation, Clouds Cover, specular are blended).
- `src/server/Services/WorldService.luau` `configureLighting()`: create objects with the night values,
  add `ColorGradingEffect` (`TonemapperPreset = Default`), `atmosphere.StartDistance = 60`,
  `EnvironmentSpecularScale = 1`, `Sky.SunAngularSize = 12`, `MoonAngularSize = 11`,
  `StarCount = 2000`; set `workspace.GlobalWind = Vector3.new(6, 0, 3)` (per weather later).
- Tests: continuity of `lightingFor` at every key; 0 h == 24 h; colours in range.

### A2. Street-light culling and lamp look (★★★★, S) — notes 07, 08, 12

- `EnvironmentController`: replace "enable every StreetLight SpotLight at night" with nearest-48 within
  600 studs at 4 Hz (snippet in note 07); off on `graphicsLow`.
- `src/shared/World/Props/StreetFurniture.luau` `streetLight()`: SpotLight Angle 110, Range 55,
  Brightness 1.6, Color (255,190,120); lamp head lit colour (255,176,92) (sodium), off (70,70,72); add a
  dark housing part over the lens.
- `src/shared/Config/WorldConfig.luau` `Colors.StreetLight` → (255,176,92); add `SodiumLight`
  (255,190,120), `LedLamp` (236,242,255).

### A3. Dashed lane lines, cat's eyes, shoulder (★★★★, S) — note 12

- `src/shared/World/Build/Roads.luau` `highwayRoad()`: lane separators dashed 11 on / 33 off (edge lines
  stay solid); `WorldConfig.Markings = { dash = 11, gap = 33, catsEyeEvery = 88 }`.
- Cat's eyes 0.5 × 0.12 × 0.35 on lane lines every 88 studs: Neon white (150,150,140) at night /
  SmoothPlastic by day (tag `CatsEye`, switched by `EnvironmentController`); amber (160,110,30) on the
  median edge.
- Shoulder slab colour (66,66,68); markings white (222,222,214), yellow (226,180,40).
- Part cost: ≈ +4,400 (dashes) +3,000 (cat's eyes).

### A4. Buildings: floor rhythm, crowns, lit cells, beacons (★★★★, M) — notes 08, 13, 25

- `src/shared/World/Build/Buildings.luau` `tower()`: spandrel band per floor (12-stud floors; every
  2nd floor above 20), 4 corner fins, setback, crown (mechanical box + parapet), 0.6 × 30 mast with red
  Neon beacon on towers > 120 studs; 8–24 inset lit window cells per tower tagged `BuildingWindow`
  (retire continuous `windowBand` on towers).
- `commercial()`: dark backboard + 2–4 neon tubes instead of the full neon `SignBand`; podium shopfront
  glass.
- Palettes (`TOWER_COLORS`, `COMMERCIAL_COLORS`, `HOUSE_COLORS`) desaturated ~20 %; alternate dark
  glass (60,78,96) and light concrete (170,166,156) neighbours.
- `EnvironmentController.applyWindow()`: deterministic lit subset by position hash and clock (25–55 % at
  21 h, 10–20 % at 3 h), colour mix 70 % warm (255,214,150) / 25 % cool (205,225,255) / 5 % TV blue;
  beacon blink 1 Hz.
- Height bias: tallest towers along highway sightlines; downtown 180–420 studs (`src/shared/World/Plan/*`).
- Part cost: ≈ +3,600.

### A5. Wet road and weather VFX (★★★★, M) — notes 09, 16

- New client module (e.g. `src/client/Controllers/WetRoadController.luau`): 32-part reflection streak
  pool under `workspace.CurrentCamera` (snippet in note 09), sources = nearest lamps ahead, tail/brake
  lights of 8 nearest cars, lightbars; transparency 1 − 0.45 × wetness.
- `Roads.luau`: tag road slabs `RoadSurface`, markings `RoadMarking`; client darkens road (52,54,58) →
  (30,32,36) and markings → (200,200,196) in 5 wetness steps.
- `EnvironmentController.ensureRain()`: texture `rbxasset://textures/whiteCircle.png` (look UNVERIFIED;
  fallback `particles/SquareParticle.png`), Squash 6, Size 0.06, Speed 140–170, Lifetime 0.45–0.6,
  `LightInfluence 1`, Rate 600 (150 low), emitter led forward by velocity × 0.35 s; add a road-splash
  emitter (Rate 200 × wetness).
- Vehicle FX (vehicle owner): tyre spray (Rate = speed/320 × wetness × 60), exhaust, tyre smoke, sparks,
  tail-light `Trail`s above 120 mph, volumetric headlight `Beam`s in fog/rain (note 16).

### A6. Barriers, guardrails, median lamp poles, gantries (★★★, M) — note 12

- Median barrier F-shape approximation (foot 2.2 × 0.25, slope 1.5 × 0.9, stem 0.6 × 1.75, total 2.9 tall)
  + grime strip (128,126,122); optional green glare panel (40,110,70) on straights.
- Guardrail: rail 0.3 × 1.1 at 3.0 + lower lip 0.35 × 0.2 at 2.45; posts 0.5 × 2.6 × 0.5 every 13.6 studs
  on curves and bridges only (~2,000 parts).
- `StreetFurniture.lightJobs()`: highway poles moved to the median, height 24 → 36, double arm reach 9
  (halves pole count).
- `signJobs()`: panels 25 × 13 green (0,105,62) with a white 0.4 border inset, exit tab; flood
  SpotLights at night.
- `src/shared/World/Build/Kit.luau` `Kit.text()`: `label.FontFace = Font.fromName("HighwayGothic")`
  (no Gotham family ships), `Brightness` 2.5.
- Chevron signs on the four corner sweepers (SurfaceGui "›", yellow on black).

### A7. Vegetation and verge (★★★, M) — note 15

- New `src/shared/World/Build/Vegetation.luau` (jobs, seeded): 4-part broadleaf trees and 3-part
  conifers in Poisson clumps 30–150 studs from the rail, sparse silhouettes to 600; colours darker and
  bluer with distance; canopy `CastShadow` only near roads. Budget ~1,200–2,000 trees (5–8k parts).
- `Roads.groundJobs()`: Terrain grass verge band (60 studs) with `Terrain.Decoration = true`,
  `GrassLength 0.7`, `Terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(70,96,56))`.
- `StreetFurniture`: delineators every 100 studs on rural shoulders, km markers, noise walls near city
  districts.

### A8. Tunnels and bridges (★★★, S–M) — note 14

- Tunnel: chamfered upper corners, tile band `CeramicTiles` (210,206,196) 6 studs high, dark ceiling;
  two lamp lines every 12 studs, Neon (255,160,70), PointLight every 5th (Range 34, Brightness 1.8);
  50-stud entrance light ramp; roof parts named `TunnelRoof`.
- Client exposure adaptation: +0.3 `ExposureCompensation` inside, 1.5 s blend.
- Bridges: fascia girders, hammerhead pier caps, one landmark arch or cable-stay pylon pair per river
  bridge with up-lights; Terrain water `WaterColor` (26,52,64) night / (40,78,102) day,
  `WaterReflectance 0.6`, `WaterTransparency 0.3`, `WaterWaveSize 0.15`, `WaterWaveSpeed 6`.

### A9. Camera and speed feel (★★★, S; vehicle owner) — note 28

- FOV 70 → 88 with speed (`70 + 18 × (speed/319)^1.5`), distance 15 → 17.5, height 5.5, look-ahead 6,
  critically damped lag 0.08 s, roll × 0.25 (≤ 3°), speed-scaled shake above 150 mph, near-miss FOV punch +3.

### A10. Vehicle interim bodies and lights (★★★, M; vehicle/traffic owners) — notes 17, 19, 20

- `VehicleBuilder.luau` (STUB): ~18-part interim body with correct proportions (note 17 table), dark
  `Glass` greenhouse, Neon lamp strips with on/off colours, lightbar segments `L1..`, `R1..`, `W1..`.
- `CivilianBuilder.luau`: ≤ 8 parts, realistic colour mix (25 % white, 20 % black, 18 % grey, 15 % silver,
  10 % blue, 8 % red, 4 % other), tail/brake Neon strips.
- Emergency lights on the client: deterministic `frameAt(pattern, serverTime, phase)`, 2 spill
  PointLights (Range 24, Brightness 3), 2 road SpotLights, glow BillboardGuis, wet-streak sources; a
  "Reduce flashing" setting.
- Headlights: own car 2 shadowed SpotLights (Angle 50, Range 80, Brightness 3); traffic 1 unshadowed
  SpotLight for the 8 nearest; glow sprites at night.

### A11. Skyline and streaming (★★, S) — note 27

- Server: `player.FrustumStreaming = Enum.FrustumStreamingMode.Automatic` on join (designed for
  high-velocity forward motion).
- `default.project.json`: try `PredictiveStreamingMode = Enabled` (explicit enum if Rojo needs it).
- `WorldService`: a `Skyline` model (≤ 300 parts: simplified tallest towers, bridge landmarks, crane
  silhouettes, hill cards) with `ModelStreamingMode = Persistent`, built first.

### A12. Procedural textures via EditableImage (★★★, M; needs an owner toggle) — note 21

- Requires the owner to enable **Creator Dashboard ⟩ Configure ⟩ Settings ⟩ "Enable Mesh / Image APIs"**
  (Studio: Experience Settings ⟩ Security ⟩ "Allow Mesh / Image APIs") — EditableImage/Mesh fail in
  published games otherwise. Client memory budgets apply (creation may return nil → fallback to A4).
- New client `ProceduralTextureController`: 2–4 facade atlases (256–512², transparent window cells) on
  invisible `FacadeShell` parts around tower cores (`Texture`, `StudsPerTileU 32`, `StudsPerTileV 96`,
  random offsets); optional asphalt grain tile on near highway slabs; plate textures.
- UNVERIFIED: transparent texture pixels revealing the neon core; `CreateDataModelContentAsync`
  conversion in live games.

### Part budget after track A

| | Parts |
|---|---|
| Today (`docs/reports/world.md`) | 16,117 |
| A3 dashes + cat's eyes | +7,400 |
| A4 buildings | +3,600 |
| A6 barriers/rails/poles/gantries (net; poles halve) | +2,000 |
| A7 vegetation | +6,000 |
| A8 tunnels/bridges | +900 |
| **Total** | **≈ 36,000** (raise the soft budget from 25,000; streaming keeps the client share local; measure boot time at 300 parts/Heartbeat ≈ 2 s more) |

If boot time or memory is a problem: drop cat's eyes to the two outer lines, posts to bridges only, and
build vegetation client-side.

### Verification for every A step (local session)

Screenshots at the four test views (open highway, under an overpass, tunnel, downtown) at clock 0, 6.6,
16.8, 19.2 and in rain; Shift+F2 draw calls/triangles and MicroProfiler `computeLightingPerform` /
`ShadowMapSystem` before/after; budgets in note 26 (≤ 1,000 draw calls, ≤ 1 M tris on a mid phone).

---

## Track B — asset-dependent (ordered by visual impact per effort)

All uploads: owner approval per batch; ids recorded in `src/shared/Config/AssetRegistry.luau`; code keeps
working when an id is missing (`AssetRegistry.get` returns nil → track-A fallback). Machine column:
**S** = needs Roblox Studio, **B** = needs Blender, **C** = can be done by the cloud session.

### B1. Custom skyboxes — dusk and night (★★★★★, S effort) — note 05

1. (C or any machine) Pick CC0 Poly Haven HDRIs: dusk `industrial_sunset_puresky` /
   `belfast_sunset_puresky` / `qwantani_dusk_2_puresky`; night `moonless_golf` or a city night HDRI
   (`modern_buildings_night`, `night_bridge`) with the ground half darkened.
2. Convert with matheowis/HDRI-to-CubeMap (MIT, web tool) → six 1024² PNGs per sky; darken the lower
   hemisphere; remove the HDRI sun if the engine sun is shown.
3. (S) Upload (Asphalt CLI or Studio Asset Manager bulk import) → `AssetRegistry.Sky.dusk/night =
   { Bk, Dn, Ft, Lf, Rt, Up }` (community mapping nx→Bk, ny→Dn, px→Ft, nz→Lf, pz→Rt, py→Up — verify
   orientation once; correct with `Sky.SkyboxOrientation`).
4. (C) `EnvironmentController` swaps sky faces at the dark/foggy moments of the cycle.

### B2. Hero vehicle meshes (★★★★★, L; B + S) — notes 11, 17, 20, 22

Follow the vehicle mesh contract in `docs/LOCAL_SESSION.md` §C exactly (names, −Z forward, studs,
budgets): `sentinel`, `outrider`, `warden`, `vantor` first, then wheels (3–4), lightbars, push bar.
Blender: Unit System None; bevel hard edges; body ≤ 12k tris + LOD1 ~40 %; UV; bake greyscale colour +
paint mask in alpha; roughness 0.18 paint; OpenGL normals; export glTF (or FBX with Apply Scalings = FBX
Unit Scale, Forward Z, Up Y). Studio: 3D Importer (Scale Unit Stud, World Forward Front, World Up Top),
delete auto `TextureID`s, one `SurfaceAppearance` per body with `AlphaMode = Overlay` (paint via
`SurfaceAppearance.Color`), save `.rbxm` to `assets/models/vehicles/<id>.rbxm`. Base meshes may start from
CC0 kits (Kenney Car Kit, Quaternius LowPoly Cars — check each kit's licence file) but designs must be
original (no real makes, grilles or badges).

### B3. Road MaterialVariants: asphalt dry/wet, concrete, metal, pavement (★★★★, S–M; S) — notes 09, 10

1. ambientCG CC0 sets (verified ids): asphalt `Asphalt031`/`Road007`, concrete `Concrete034`/
   `Concrete042A`, metal `Metal032`/`PaintedMetal009`, pavement from the concrete list; resize to 1024
   normal / 512 colour+roughness. Make `AsphaltWet`: colour ×0.65, normal ×0.5, roughness 0.15–0.4 with
   glossy puddle blotches (`Ground050` as puddle reference).
2. Upload; declare `MaterialVariant`s under `MaterialService` in `default.project.json` (maps are
   PluginSecurity — cannot be created by game scripts): `BaseMaterial`, `ColorMap`, `NormalMap`,
   `RoughnessMap`, `StudsPerTile` 24 (asphalt) / 16 (concrete), `MaterialPattern = Organic`.
3. Override base materials (Asphalt, Concrete, Pavement, Metal) so every existing builder part restyles
   with no code change; at runtime `MaterialService:SetBaseMaterialOverride(Enum.Material.Asphalt,
   "AsphaltWet")` when Wetness > 0.5 (server; client-side effect UNVERIFIED).
4. Before uploading anything, run the 10-minute Studio experiment from note 09: a MaterialVariant with no
   maps — if it renders glossy, it is a free wet road.

### B4. Facade atlas images (★★★★, S; any machine + S) — note 13

Four 512² RGBA atlases (window grid, transparent cells, 30 % blinds; office, residential, warehouse,
shopfront). Upload as `Image` → `AssetRegistry.Images.facade_a..d`; the A12 code uses them instead of
EditableImage (no toggle needed, no memory budget).

### B5. Road-kit meshes with one trim sheet (★★★, M; B + S) — notes 11, 12, 22

Concrete median barrier module (20 studs, ≤ 300 tris), W-beam guardrail module with posts, double-arm
light pole, gantry truss, traffic signal head with visors, delineator; one 1024 trim sheet shared by all;
upload once each, then the builder places instances (identical mesh ids → instanced draw calls).
`CollisionFidelity = Box` on decor; barriers keep a part collider.

### B6. Tree and vegetation meshes (★★★, M; B + S) — note 15

3 species × 2 LODs ≤ 1.5k / 300 tris from Kenney/Quaternius CC0 nature kits or Blender Sapling, opaque
leaves (avoid alpha-card overdraw), one shared texture.

### B7. Decals and sign atlas (★★, S–M) — notes 12, 17

MHP livery decals (doors, bonnet, roof unit numbers), gantry text/arrow atlas, road patch/crack decals
(subtle, sparse), plate atlas. All original artwork.

### B8. Bake the static city into the place for SLIM (★★★, M; S) — note 27

Run the generator at edit time (command bar/plugin/`ProceduralModel`), save static districts in the place
(or `.rbxm`), set chunk models `LevelOfDetail = SLIM`, publish with Team Create on. SLIM does **not**
work on runtime-generated models. Decide with the lead: place-file size vs. boot time vs. distant detail.

### B9. Creator Store packs (★★, S; caution)

Only owner-approved items; inspect for scripts; prefer `MaterialVariant` packs (Materials category);
never real-brand vehicles; record licence/author in `assets/` NOTES.

---

## The five highest-impact steps in each track

| Track A (code-only) | Value |
|---|---|
| 1. Time-of-day presets + night-first | night OutdoorAmbient (52,62,88), Ambient (18,22,32), Atmosphere (78,90,120) Density 0.36 Haze 1.8 Offset 0.05 StartDistance 60, Bloom 1.0/30/0.95, clouds (70,78,100) |
| 2. Street lights: nearest-48 culling + sodium look | SpotLight 110° / 55 / 1.6 / (255,190,120); head (255,176,92) |
| 3. Dashed lane lines + cat's eyes | 11 on / 33 off; markers every 88 studs, Neon (150,150,140) |
| 4. Buildings with floor rhythm, crowns, lit cells, beacons | 12-stud floors, 25–55 % lit cells, red beacon 1 Hz |
| 5. Wet-road streak pool + rain rework | 32 streaks, transparency 1 − 0.45 × wetness; rain Squash 6, Rate 600 |

| Track B (assets) | |
|---|---|
| 1. Dusk + night skyboxes from CC0 HDRIs | 6 × 1024² per sky |
| 2. Hero police car meshes per contract | ≤ 12k tris, Overlay paint SurfaceAppearance |
| 3. Asphalt dry/wet + concrete/metal MaterialVariant overrides | ambientCG CC0, 1024/512 |
| 4. Facade atlases | 4 × 512² |
| 5. Road-kit meshes on one trim sheet | barrier, rail, pole, gantry, signal |
