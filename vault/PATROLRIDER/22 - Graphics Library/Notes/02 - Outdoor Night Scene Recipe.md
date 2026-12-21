---
tags: [graphics, lighting, night, recipe]
source-types: [official-docs, reference-frames, own-analysis]
licence: own words
---
# 02 — Outdoor night scene recipe (the PATROLRIDER signature look)

> **Takeaway:** Night is the look that carries this game (GAME_DESIGN §4). A good Roblox night is
> *not dark*: it is a **blue-grey, foggy, low-contrast sky** against which **warm point sources bloom**
> and **white road markings stay crisp**. Use a cool `OutdoorAmbient` around (50,60,85), dark `Ambient`,
> moonlight `Brightness` ≈ 1, a blue Atmosphere with `Haze` 1.5–2.5, Bloom threshold ≈ 1, and many small
> warm emitters. Night Rider's frames are exactly this.

## Sources

- Reference frames: `research/media/nightrider/trailer_sheet1.jpg`, `trailer_sheet3.jpg`,
  `trailer_t0175.jpg`, `gamepage.jpg`; `research/media/ghostdriver/trailer_sheet1.jpg` (row 2–3, night
  interior) — measured in `../Reference Targets.md`.
- Roblox Creator Docs: *Global lighting*, *Atmospheric effects*, *Post-processing effects*
  (`../Sources/Lighting/`, CC BY 4.0).
- DevForum community threads on lighting (own-words summary; links in [[06 - Post-Processing Stack]]).

## What makes the reference night work (measured from frames)

- Sky and fog are the **same colour family**: desaturated slate blue (≈ RGB 70–95, 80–105, 110–140).
  Distant trees/buildings dissolve into it by ~600–900 studs; silhouettes stay readable.
- The road is **mid-dark grey with visible grain** (texture), never black; lane paint is near-white and
  the left edge line strong yellow — the brightest non-emissive things on screen.
- Lamps are **small and hot** (pinpoints with halos), not big lit areas. Tunnel lamps are orange sodium
  dashes with strong bloom streaks; the tunnel interior picks up a strong orange cast.
- Vehicle lights: white headlights with a bloom flare, red tail lights glowing.
- Light rain streaks, mild motion blur at speed.

## Exact starting values (clock 0.0–4.5 and 20.5–24)

| Object | Property | Value | Why |
|---|---|---|---|
| Lighting | `ClockTime` | 0.5 (or follow the day clock) | Moon up. |
| | `Brightness` | 1.0 | Moonlight key; enough for silhouettes and soft shadows. |
| | `Ambient` | (18, 22, 32) | Tunnels/underpasses go properly dark. |
| | `OutdoorAmbient` | (52, 62, 88) | Cool sky fill — the "blue night". |
| | `ColorShift_Top` | (110, 130, 175) | Moonlit tops read cool. |
| | `ColorShift_Bottom` | (0, 0, 0) | |
| | `EnvironmentDiffuseScale` | 0.35 | Night sky probe is dark; higher crushes detail. |
| | `EnvironmentSpecularScale` | 1 | Glossy paint / wet road must reflect. |
| | `ExposureCompensation` | +0.35 | Lift the whole frame instead of raising ambient. |
| | `ShadowSoftness` | 0.3 | Moon shadows softer than sun. |
| Atmosphere | `Density` | 0.36 (clear) / 0.45 (rain) / 0.6 (fog) | |
| | `Offset` | 0.05 | Low offset blends far geometry into the sky (endless-highway feel). |
| | `Color` | (78, 90, 120) | Must match the sky tone. |
| | `Decay` | (34, 40, 58) | Darker away from the moon. |
| | `Glare` | 0 | No sun. |
| | `Haze` | 1.8 (clear) / 2.4 (rain) | Gives the visible blue mist. |
| | `StartDistance` | 60 | Keeps the car and the first lanes crisp (property verified in type defs and API reference). |
| Sky | `StarCount` | 2000 | Visible through thin cloud. |
| | `MoonAngularSize` | 11 | Default-ish; a large moon reads "stylised". |
| | `CelestialBodiesShown` | true | |
| Clouds (under `Terrain`) | `Cover` | 0.55 | Broken cloud catches city glow. |
| | `Density` | 0.35 | |
| | `Color` | (70, 78, 100) | Dark blue-grey; avoids white clouds at night. |
| BloomEffect | `Intensity` | 1.0 | |
| | `Size` | 30 | |
| | `Threshold` | 0.95 | Only emissives and lit lamps exceed it at night. |
| ColorCorrectionEffect | `Brightness` | 0.02 | |
| | `Contrast` | 0.14 | |
| | `Saturation` | −0.05 | Night desaturates; emissives still pop. |
| | `TintColor` | (222, 232, 255) | Cool grade. |
| SunRaysEffect | `Intensity` | 0 | Off at night. |

Emitters (see [[07 - Local Lights and Shadow Budget]], [[08 - Emissive Surfaces, Neon and Glow]]):

| Emitter | Visible part | Light |
|---|---|---|
| Highway lamp (high-pressure sodium look) | Neon, Color (255, 176, 92), 1.6 × 0.4 × 3.2 head | `SpotLight` Face Bottom, Angle 110, Range 55, Brightness 1.6, Color (255, 190, 120), Shadows false |
| LED lamp (downtown) | Neon (235, 240, 255) | `SpotLight` Range 45, Brightness 1.4, Color (225, 235, 255) |
| Tunnel strip | Neon (255, 160, 70), 0.4 × 0.3 × 8 | `PointLight` every 2nd strip, Range 36, Brightness 1.8 |
| Window (lit) | Neon, mixed (255, 214, 150) / (205, 225, 255) / (255, 240, 220) at 25–55 % of windows | none |
| Aviation beacon (tower roof) | Neon (255, 40, 30), blinking 1 s on / 1 s off client-side | none |

## Luau — a night preset (client, blended by EnvironmentController)

```lua
--!strict
export type LightingPreset = {
	brightness: number, ambient: Color3, outdoor: Color3, shiftTop: Color3,
	diffuse: number, exposure: number, softness: number,
	atmoDensity: number, atmoOffset: number, atmoColor: Color3, atmoDecay: Color3,
	atmoGlare: number, atmoHaze: number,
	cloudCover: number, cloudDensity: number, cloudColor: Color3,
	bloomIntensity: number, bloomSize: number, bloomThreshold: number,
	ccBrightness: number, ccContrast: number, ccSaturation: number, ccTint: Color3,
	sunRays: number,
}

local NIGHT: LightingPreset = {
	brightness = 1.0,
	ambient = Color3.fromRGB(18, 22, 32),
	outdoor = Color3.fromRGB(52, 62, 88),
	shiftTop = Color3.fromRGB(110, 130, 175),
	diffuse = 0.35, exposure = 0.35, softness = 0.3,
	atmoDensity = 0.36, atmoOffset = 0.05,
	atmoColor = Color3.fromRGB(78, 90, 120), atmoDecay = Color3.fromRGB(34, 40, 58),
	atmoGlare = 0, atmoHaze = 1.8,
	cloudCover = 0.55, cloudDensity = 0.35, cloudColor = Color3.fromRGB(70, 78, 100),
	bloomIntensity = 1.0, bloomSize = 30, bloomThreshold = 0.95,
	ccBrightness = 0.02, ccContrast = 0.14, ccSaturation = -0.05,
	ccTint = Color3.fromRGB(222, 232, 255),
	sunRays = 0,
}
```

The full day cycle (keyframes + interpolation function) is in [[03 - Day, Golden Hour and Dusk Recipes]].

## Procedure (Studio, 20 minutes)

1. Apply NIGHT. Stand on the Beltway at a straight, camera behind a car.
2. Check the **sky/fog match**: the horizon should show no hard line between fog and sky. If a band
   shows, move `Atmosphere.Color` toward the sky colour or lower `Offset`.
3. Check **road readability**: lane lines visible ≥ 300 studs ahead without headlights. If not, raise
   `ExposureCompensation` by 0.1 steps (max ~0.7) before touching ambient.
4. Check **bloom discipline**: only lamps, signals, tail/headlights and lit windows should bloom. If
   white lane paint or concrete blooms, raise `Threshold` by 0.05.
5. Drive into a tunnel: interior must turn orange and darker than outside; if it stays blue,
   `Ambient` is too bright.
6. Rain state: Atmosphere Density +0.09, Haze +0.6, CC Saturation −0.1, wet-road effects on
   ([[09 - Wet Roads and Reflections]]).

## Common mistakes

- Pure black or navy night (`OutdoorAmbient` < 25): players cannot see traffic; looks broken on phones.
- Bright white clouds at night (Clouds `Color` left at day value).
- Bloom threshold ≤ 0.8: the whole scene smears, text becomes unreadable.
- Big `PointLight`s everywhere instead of small hot sources: flat, expensive, no contrast.
- Turning on `Shadows` for street lights (cost; see note 07).

## Apply to PATROLRIDER

- [ ] `src/shared/World/Environment.luau`: replace `LOOKS` (weather only) with weather × time presets;
  add `Environment.lightingFor(clock, weather): LightingPreset` (pure, testable offline).
- [ ] `src/client/Controllers/EnvironmentController.luau` `updateWeather()`: blend every field of the
  preset (currently only Density, Haze, CC Brightness/Saturation, Clouds Cover, specular).
- [ ] `src/server/Services/WorldService.luau` `configureLighting()`: create the objects once with the
  NIGHT values (night-first boot); `Sky.SunAngularSize` 14 → 12; Clouds `Color` per preset.
- [ ] `src/shared/Config/WorldConfig.luau` `Time.StartClock = 21` is good (night-first); consider
  holding night longer: e.g. a non-linear clock where 18.5–5.5 takes 60 % of the real day.
- [ ] `src/shared/Config/WorldConfig.luau` `Colors.StreetLight` (255,205,140) → (255,176,92) for the
  sodium head, light colour (255,190,120).
- [ ] `src/shared/World/Build/Buildings.luau`: add aviation beacons on towers > 120 studs (note 13).
