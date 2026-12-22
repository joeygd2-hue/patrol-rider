---
aliases: [Lighting, Future Lighting, ShadowMap, Atmosphere, Post Processing]
tags:
  - roblox-dev
  - engine/rendering
  - engine/lighting
type: concept
last_updated: 2026-12-12
status: complete
---
# Lighting Technologies
> The `Lighting` service sets the global look through a lighting technology (Voxel, ShadowMap, Future, Compatibility), sky and atmosphere, and post-processing effects.

Up: [[MOC_Engine_DataModel]]

## Overview
`Lighting.Technology` selects how light and shadows are computed. It is a place-level setting chosen at edit time; the engine may fall back on weaker devices. Every choice trades visual quality against GPU cost ([[Rendering_Pipeline]], [[Rendering_and_Mobile_Performance]]).

## How it works
- **Voxel**: the oldest and cheapest model, coarse shadows, mostly legacy.
- **Compatibility**: a low-spec fallback mode; check current docs for behavior.
- **ShadowMap**: sun and moon cast crisp shadows from shadow maps, but local light sources have limited effect.
- **Future**: per-pixel lighting with shadows for local lights (PointLight, SpotLight, SurfaceLight), highest quality and cost.
- **Time of day**: `ClockTime` or `TimeOfDay`, `GeographicLatitude`, `Brightness`, `Ambient`, `OutdoorAmbient`, `ColorShift_Top`, `EnvironmentDiffuseScale`, `EnvironmentSpecularScale`.
- **Sky and atmosphere**: `Sky` (skybox, sun, moon, stars), `Atmosphere` (`Density`, `Offset`, `Color`, `Haze`, `Glare`), `Clouds` under Terrain.
- **Post-processing** children of `Lighting` or the camera: `BloomEffect`, `ColorCorrectionEffect`, `DepthOfFieldEffect`, `SunRaysEffect`, `BlurEffect`.

## Example
```lua
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

Lighting.Technology = Enum.Technology.Future -- may only apply at edit time; verify in your Studio

local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
atmo.Density = 0.3
atmo.Haze = 1
atmo.Parent = Lighting

local bloom = Instance.new("BloomEffect")
bloom.Intensity = 0.4
bloom.Size = 24
bloom.Threshold = 1.5
bloom.Parent = Lighting

TweenService:Create(Lighting, TweenInfo.new(60, Enum.EasingStyle.Linear), { ClockTime = 18 }):Play()
```

## Gotchas and best practices
- Set the technology in Studio; changing it at runtime is not reliably supported. Test on a phone because Future can drop mobile frame rate.
- Future's point and spot lights are costly: limit count, range and `Shadows`. Prefer baked-looking emissive materials and sparse lights ([[Materials_and_SurfaceAppearance]]).
- Turn off `CastShadow` for small parts to cut shadow work.
- Post-processing stacks cost fill rate; use sparingly and consider disabling by quality level.
- Lighting is global per server for most properties, but you can change local visuals on the client only; replicated changes from the server alter everyone's view ([[Replication_Engine]]).
- Cycling `ClockTime` each frame is wasteful; tween slowly or step every few seconds ([[TweenService]]).
- Respect [[Accessibility_and_Localization]] for flashing or high-contrast effects.

## Related
- [[Rendering_Pipeline]] — where lighting runs.
- [[Rendering_and_Mobile_Performance]] — mobile cost.
- [[Materials_and_SurfaceAppearance]] — how surfaces respond to light.
- [[Terrain]] — water and clouds interplay.
- [[TweenService]] — day-night transitions.
- [[Accessibility_and_Localization]] — flashing and contrast.
- [[Replication_Engine]] — global vs local changes.
