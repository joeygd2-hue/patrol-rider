---
tags: [graphics, post-processing, bloom, color-grading]
source-types: [official-docs, community, own-analysis]
licence: own words; property list from Roblox Creator Docs (CC BY 4.0)
---
# 06 — Post-processing stack (Bloom, ColorCorrection, ColorGrading, SunRays, DepthOfField, Blur)

> **Takeaway:** The stack is small: **Bloom** for light glow, **ColorCorrection** for grade,
> **ColorGrading** for the tonemapper (keep `Default`), **SunRays** for dusk, **DepthOfField/Blur** only
> for menus, garage and cinematic moments. Put world effects under `Lighting`; put per-player effects
> (speed blur, damage tint, menu blur) under `workspace.CurrentCamera`.

## Sources

- Roblox Creator Docs, *Post-processing effects* — `../Sources/Lighting/environment_post-processing-effects.md`.
- API (verified in type defs): `BloomEffect{Intensity, Size, Threshold}`,
  `ColorCorrectionEffect{Brightness, Contrast, Saturation, TintColor}` (+ undocumented
  `ColorLutContent`, `ColorLutIntensity` — UNVERIFIED), `ColorGradingEffect{TonemapperPreset}` with
  `Enum.TonemapperPreset.Default|Retro`, `SunRaysEffect{Intensity, Spread}`,
  `DepthOfFieldEffect{FarIntensity, FocusDistance, InFocusRadius, NearIntensity}`, `BlurEffect{Size}`;
  all inherit `Enabled`.
- DevForum (community, own words): several threads note that some post effects don't show at low
  graphics levels and that DepthOfField/SunRays/ColorCorrection are the usual "realism" additions —
  https://devforum.roblox.com/t/tips-on-realistic-lighting/1261456 ,
  https://devforum.roblox.com/t/hyper-realistic-lighting-settings/915802

## Value ranges that work

| Effect | Property | Day | Golden/sunset | Night | Notes |
|---|---|---|---|---|---|
| Bloom | Intensity | 0.3–0.5 | 0.5–0.8 | 0.9–1.2 | |
| | Size | 24 | 26–28 | 28–34 | Larger = wider halo; > 40 looks smeary. |
| | Threshold | 1.8–2.2 | 1.4–1.7 | 0.9–1.1 | **The key value.** Only pixels brighter than it bloom. Day needs high threshold or sunlit concrete glows. |
| ColorCorrection | Brightness | 0 | 0 | 0–0.03 | Use exposure instead where possible. |
| | Contrast | 0.06–0.1 | 0.1–0.14 | 0.12–0.16 | |
| | Saturation | 0–0.08 | 0.08–0.15 | −0.1–0 | Rain: −0.15. |
| | TintColor | (255,252,246) | (255,236,220) | (220,232,255) | Subtle — values below 215 in any channel look filtered. |
| ColorGrading | TonemapperPreset | Default | Default | Default | `Retro` imitates pre-2019 Roblox (less contrast) — wrong for us. |
| SunRays | Intensity | 0.03–0.06 | 0.08–0.14 | 0 | |
| | Spread | 0.1–0.2 | 0.2–0.3 | — | |
| DepthOfField | FarIntensity / FocusDistance / InFocusRadius / NearIntensity | off while driving | — | — | Garage: 0.35 / 18 / 10 / 0.6. Photo mode: user-controlled. |
| Blur | Size | 0 | | | Pause/menu: tween 0 → 12 in 0.2 s on a Camera-parented effect. |

## Speed and impact effects (client, under the camera)

```lua
--!strict
local camera = workspace.CurrentCamera
local speedGrade = Instance.new("ColorCorrectionEffect")
speedGrade.Name = "SpeedGrade"
speedGrade.Parent = camera

local blur = Instance.new("BlurEffect")
blur.Name = "SpeedBlur"
blur.Size = 0
blur.Parent = camera

-- every frame: speed in studs/s (Units: 1 mph = 1.597 studs/s, so 200 mph ≈ 319 studs/s)
local function speedFx(speed: number, dt: number)
	local t = math.clamp((speed - 180) / 170, 0, 1) -- starts ~113 mph, full at ~219 mph
	speedGrade.Contrast = 0.06 * t
	speedGrade.Saturation = 0.08 * t
	-- full-screen blur destroys readability; keep it tiny or use it only on boost/impact
	blur.Size = 0
end
```

Roblox has no camera motion-blur effect. The reference games' streaking comes from video capture
and camera FOV/shake. Simulate speed with FOV widening, camera shake, wind/speed-line particles near
the camera and a small contrast/saturation lift (note 28). A full-screen `BlurEffect` at speed makes the
road unreadable — use it only for a 0.15 s impact pulse (Size 6 → 0).

## Procedure

1. Create one of each world effect at boot under `Lighting` (named, so client code can find them).
2. Tune Bloom **threshold first** at night, then intensity, then size.
3. Grade last, small steps (0.02 contrast / 0.02 saturation).
4. Test at the lowest Editor Quality Level: the image must still read without bloom.

## Common mistakes

- Low bloom threshold by day → white concrete and sky glow, image looks foggy/soft.
- Using ColorCorrection Brightness to fix a too-dark night (lifts blacks, kills contrast).
- Strong TintColor (e.g. (180,200,255)) — looks like a filter, not a grade.
- Multiple ColorCorrection effects stacked from different systems fighting each other — give each a
  name and owner.
- DepthOfField while driving: blurs the traffic you need to read.

## Apply to PATROLRIDER

- [ ] `WorldService.configureLighting()`: Bloom Threshold 1.6 fixed → preset (0.95 night / 2.0 day);
  add `ColorGradingEffect` with `TonemapperPreset = Default` explicitly; SunRays 0.04 → preset.
- [ ] `EnvironmentController`: blend Bloom Intensity/Size/Threshold and CC Contrast/Tint (now only
  Brightness/Saturation are blended).
- [ ] New client effect module (owned by the camera/vehicle controller): `SpeedGrade`, impact blur
  pulse, garage DepthOfField. Keep all camera effects under `workspace.CurrentCamera`.
