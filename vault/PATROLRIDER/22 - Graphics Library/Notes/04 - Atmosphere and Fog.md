---
tags: [graphics, atmosphere, fog]
source-types: [official-docs, own-analysis]
licence: own words; property semantics from Roblox Creator Docs (CC BY 4.0)
---
# 04 — Atmosphere and fog

> **Takeaway:** `Atmosphere` is the single cheapest "beauty" control in Roblox: it hides the world's
> edge and streaming pop-in, adds depth layering, and sets mood. Match `Atmosphere.Color` to the sky,
> keep `Offset` low for an endless highway, use `Haze` (not just `Density`) for visible mist, and use
> the new `StartDistance` to keep the car and the near lanes crisp.

## Sources

- Roblox Creator Docs, *Atmospheric effects* — `../Sources/Lighting/environment_atmosphere.md` (CC BY 4.0).
- API reference `Atmosphere.StartDistance` (clamped ≥ 0; ≥ 100000 same as 100000; no effect when
  `Density` is 0; doesn't change cloud rendering).
- *Customize global lighting* tutorial (Density 0.375, Offset 0.17) and *Enhance outdoor environments*
  (Density 0.272, Haze 1, Color (85,78,54)).

## Properties (all verified in `tools/types/globalTypes.d.luau`)

| Property | Effect | Useful range |
|---|---|---|
| `Density` | Amount of particles; how fast geometry fades with distance. Also hides the skybox seen *through* geometry. | 0.25–0.4 clear, 0.45 rain, 0.55–0.7 fog |
| `Offset` | Light transmission camera→sky. **Low = distant geometry melts into the sky; high = crisp horizon silhouette.** | 0–0.1 endless highway; 0.2–0.3 skyline silhouettes at dusk |
| `Color` | Hue of the atmosphere; strongest with high `Haze`. | Sample from the sky near the horizon |
| `Decay` | Hue away from the sun (needs Haze > 0 and Glare > 0). | Darker, more saturated version of Color |
| `Glare` | Glow around the sun (needs Haze > 0). | 0 at night; 0.3–0.9 sunrise/sunset |
| `Haze` | Visible haziness above the horizon and in the distance; affects strong-fresnel surfaces (metal). | 0.8–1.2 clear day; 1.5–2.5 dusk/night/rain |
| `StartDistance` | Studs from camera before fog starts accumulating. | 40–80 for a chase camera; 0 for fog weather |

`Lighting.FogStart/FogEnd/FogColor` are ignored once an `Atmosphere` exists.

## Principles

1. **Fog = depth cue + performance tool.** With `StreamingTargetRadius 3072` and 16k parts,
   Density ≥ 0.3 makes the streaming edge invisible.
2. **Aerial perspective:** distant objects shift toward `Color` and lose contrast. Our buildings
   need *value* differences (dark towers vs. lighter low-rise) so the layering reads.
3. **Silhouettes need offset.** For the golden-hour skyline shot raise `Offset` to ~0.25; for night
   driving drop to ≤ 0.05 so the motorway dissolves into blue.
4. **Weather is mostly atmosphere.** Rain/fog states change Density/Haze/Color more than anything else.

## Luau — speed-aware fog (optional polish)

At 200 mph the camera covers ~320 studs/s (`Units`: 1 mph = 1.597 studs/s); shortening the clear zone slightly at speed hides pop-in
and increases the sense of speed.

```lua
--!strict
local Lighting = game:GetService("Lighting")
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")

local function applySpeedFog(baseStart: number, speedStudsPerSec: number)
	if not atmosphere then return end
	local t = math.clamp(speedStudsPerSec / 320, 0, 1)
	atmosphere.StartDistance = baseStart * (1 - 0.5 * t) -- 60 → 30 studs at top speed
end
```

## Procedure

1. Pick the sky first (note 05), then sample its horizon colour → `Atmosphere.Color`.
2. Density: raise until the far end of the longest straight (6,200–9,500 studs) is fully hidden and
   the streaming edge never shows while driving at max speed.
3. Haze: raise until there is a soft band of colour above the horizon.
4. Offset: lower until distant buildings blend with the sky, then raise back slightly to keep the tallest
   towers readable as silhouettes.
5. Glare/Decay only for sunrise/sunset presets.

## Common mistakes

- Atmosphere colour far from the sky → visible horizon band (the most common "cheap" tell).
- Offset 1: crisp but the end of the world and streaming holes become visible.
- Using Density alone (no Haze) → grey wash with no colour depth.
- Night with Haze 0: black void instead of blue mist.
- Expecting `StartDistance` to affect clouds (it doesn't).

## Apply to PATROLRIDER

- [ ] `src/server/Services/WorldService.luau` `configureLighting()`: Offset 0.1 → per-preset (0.05 night),
  add `atmosphere.StartDistance = 60`.
- [ ] `src/shared/World/Environment.luau` `LOOKS`: add `color`, `decay`, `offset`, `glare`,
  `startDistance` per weather × time (note 03 table). Fog weather: Density 0.62 → keep, Offset 0,
  StartDistance 0, Color (150,158,170) by day / (70,78,96) by night.
- [ ] `src/client/Controllers/EnvironmentController.luau`: blend the new fields; optionally
  `applySpeedFog` from the local vehicle speed.
