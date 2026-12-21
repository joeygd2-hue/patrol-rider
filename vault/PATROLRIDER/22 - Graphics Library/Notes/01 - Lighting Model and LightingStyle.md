---
tags: [graphics, lighting, engine]
source-types: [official-docs, own-analysis]
licence: own words; quoted property names from Roblox Creator Docs (CC BY 4.0)
---
# 01 — Lighting model and LightingStyle

> **Takeaway:** Roblox has one lighting pipeline now. `Lighting.LightingStyle = Realistic` +
> `PrioritizeLightingQuality = true` is the only setting that gives per-pixel local lights, specular and
> local-light shadows; everything else in this library assumes it. Set it in the place file, then light
> the scene with *sky-derived* ambient (`EnvironmentDiffuseScale`/`EnvironmentSpecularScale`) instead of
> flat `Ambient`.

## Sources

- Roblox Creator Docs, *Global lighting* — copy in `../Sources/Lighting/environment_lighting.md` (CC BY 4.0).
- Roblox Creator Docs, *Enhance outdoor environments with realistic lighting* — `../Sources/Lighting/tutorials_use-case-tutorials_lighting_enhance-outdoor-environments.md`.
- `research/05-roblox-platform-docs.md` §12.1, §17 item 48 (project ground truth).
- DevForum, "Let There Be (Unified) Light! Unified Lighting is Fully Live" (2025-01-21), topic 3401512 — linked from research/05; not copied.

## How the pipeline works (what each knob really does)

| Property | Range | What it controls | Notes |
|---|---|---|---|
| `LightingStyle` | `Realistic` / `Soft` | Artistic intent. `Realistic` = pixel-accurate local light, sharp shadows from local lights, specular highlights. `Soft` = flatter, retro look. | Docs say the Properties window is the place to set it; the API reference lists write security `None`, but `research/05` treats it as NotScriptable → **set in `default.project.json`** (already done). |
| `PrioritizeLightingQuality` | bool | On weak devices, drop view distance first (`true`) or shading quality first (`false`). | `true` for a game whose look is light on wet asphalt. |
| `GlobalShadows` | bool | Sun/moon shadows. Engine default **false** in a Rojo build. | Set `true`. |
| `Brightness` | 0–10 typical | Direct sun/moon intensity. | Day 2.5–3.5, night 0.5–1.5. |
| `Ambient` | Color3 | Light in *occluded* areas (under bridges, inside tunnels, car interiors). | Keep dark (≤ 40) so tunnels and interiors read as enclosed. |
| `OutdoorAmbient` | Color3 | Light where the sky is visible. | The main "fill" colour of the whole outdoor scene. |
| `ColorShift_Top` / `ColorShift_Bottom` | Color3 | Tint on surfaces facing toward / away from the sun or moon. | Warm top at sunset, cool top at night. |
| `EnvironmentDiffuseScale` | 0–1 | How much ambient comes from the sky/environment probe instead of the flat colours. | 1 by day for natural fill; 0.3–0.5 at night (the night sky is dark, high values crush the image). |
| `EnvironmentSpecularScale` | 0–1 | How much the environment reflects in smooth/metal surfaces. | **1 always** for PBR, glossy paint, wet roads. |
| `ExposureCompensation` | −3…3 | Whole-image exposure. | Use to balance night instead of raising `Ambient`. |
| `ShadowSoftness` | 0–1 | Penumbra width (Realistic only). | 0.1–0.25 for crisp highway shadows. |
| `ClockTime` / `TimeOfDay` | 0–24 / "HH:MM:SS" | Sun/moon position. | Linked; set one. |
| `GeographicLatitude` | degrees | Sun path tilt. | 30–45 gives long evening shadows across a mid-latitude city. |
| `FogStart`/`FogEnd`/`FogColor` | — | Legacy fog. | **Ignored when an `Atmosphere` exists** — do not tune them. |

Also present in `tools/types/globalTypes.d.luau` but **not documented in the creator-docs commit we
cloned**: `Lighting.AmbientOcclusionIntensity`, `Lighting.LightAttenuationMode` (`Enum.LightAttenuationMode`
`Legacy`/`Realistic`), `ColorCorrectionEffect.ColorLutContent` / `ColorLutIntensity`. Treat as
**UNVERIFIED**: read them back in Studio before relying on them.

## Principles

1. **Light comes from three places: sun/moon, sky probe, local lights.** Good scenes keep `Ambient`
   low and let the sky probe (`EnvironmentDiffuseScale`) and local lights do the fill. Flat bright
   ambient is the #1 cause of the "plastic Roblox" look.
2. **Colour temperature contrast sells depth.** Cool ambient + warm local light (sodium lamps, tail
   lights) at night; warm key + cool shadow by day. Never let ambient and key share a hue.
3. **Specular is what makes surfaces look real.** Built-in 2022 materials are PBR; they only show it if
   `EnvironmentSpecularScale` is high and there is something bright to reflect (sky, lights).
4. **Tune with post-processing last.** Get exposure and colour right in `Lighting` first; use
   `ColorCorrectionEffect` for grade, not to fix exposure.

## Snippet — baseline every recipe starts from

```lua
--!strict
local Lighting = game:GetService("Lighting")

local function baseline()
	Lighting.GlobalShadows = true
	Lighting.EnvironmentSpecularScale = 1
	Lighting.ShadowSoftness = 0.18
	Lighting.GeographicLatitude = 38
	-- LightingStyle / PrioritizeLightingQuality live in default.project.json, not here.
end
```

`default.project.json` (already present in this repo):

```json
"Lighting": { "$className": "Lighting", "$properties": {
  "LightingStyle": "Realistic", "PrioritizeLightingQuality": true, "GlobalShadows": true } }
```

## Procedure

1. Confirm `LightingStyle = Realistic` in Studio's Properties window after `rojo build` (read it back).
2. Studio ⟩ Settings ⟩ Rendering ⟩ Editor Quality Level = highest while tuning; then check the lowest
   level too (docs: some post effects disappear at low levels).
3. Set the baseline above, then apply one of the recipes ([[02 - Outdoor Night Scene Recipe]],
   [[03 - Day, Golden Hour and Dusk Recipes]]).
4. Tune order: `ClockTime` → `Brightness` → `OutdoorAmbient` → `Ambient` → `EnvironmentDiffuseScale` →
   `ExposureCompensation` → Atmosphere → post effects.
5. Check four test views: open highway, under an overpass, tunnel interior, downtown street.

## Common mistakes

- Writing `Lighting.Technology = Enum.Technology.Future` from old tutorials: deprecated and
  script-inaccessible (research/05 §12.1).
- Raising `Ambient` to brighten night: kills tunnel/underpass contrast; raise `ExposureCompensation`
  or add local lights.
- Tuning `FogEnd` while an `Atmosphere` exists (no effect).
- Tuning in Studio at a low Editor Quality Level and wondering why bloom/shadows differ in game.
- Leaving `GlobalShadows` at the engine default (false) in a Rojo-built place.

## Apply to PATROLRIDER

- [x] `default.project.json` already sets `LightingStyle: Realistic`, `PrioritizeLightingQuality`,
  `GlobalShadows`.
- [ ] `src/server/Services/WorldService.luau` `configureLighting()`: `Ambient (40,44,54)` and
  `OutdoorAmbient (96,100,112)` are flat grey and identical day and night → move all lighting values
  into a per-time-of-day table (`Environment.lookFor` / new `Environment.lightingFor(clock)`), keep
  `EnvironmentSpecularScale = 1` (currently 0.8).
- [ ] `src/client/Controllers/EnvironmentController.luau` `updateWeather()`: it already blends
  Atmosphere/grade/clouds; extend it to blend `Ambient`, `OutdoorAmbient`, `Brightness`,
  `ColorShift_Top`, `EnvironmentDiffuseScale`, `ExposureCompensation` by clock (see note 02/03 tables).
- [ ] Read back `LightingStyle` and the UNVERIFIED properties above on first Studio run (local session).
