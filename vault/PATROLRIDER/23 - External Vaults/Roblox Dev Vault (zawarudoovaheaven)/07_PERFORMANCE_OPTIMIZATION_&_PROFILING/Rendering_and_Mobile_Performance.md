---
aliases: [Rendering and Mobile Performance, Mobile Optimization, Low-end Devices]
tags:
  - roblox-dev
  - performance/rendering
type: concept
last_updated: 2026-12-12
status: complete
---
# Rendering and Mobile Performance
> A large share of Roblox players use low-end phones, so design budgets for the weakest device you intend to support, not your dev PC.

Up: [[MOC_Performance]]

## Overview
Mobile devices have weaker GPUs, less memory and thermal limits that cut performance during long sessions. The device emulator in Studio helps with UI and aspect ratios but does not reproduce real GPU or memory limits; test on real hardware. Treat all numbers below as guidance and check current docs for platform targets.

## How it works
- **Quality levels**: the engine lowers render features by graphics level; your content should look acceptable at low settings, since many players are on automatic mode.
- **Shadows and lighting**: Future lighting and many shadow-casting lights are expensive; see [[Lighting_Technologies]]. Turn off `CastShadow` on small or hidden parts and avoid many dynamic lights.
- **Transparency and overdraw**: large overlapping transparent parts, particles and UI layers cost fill-rate. Fewer, smaller particles with short lifetimes; avoid screen-filling effects.
- **Texture memory**: cost depends on resolution, so use the smallest texture that looks right and reuse assets. See [[Memory_Categories]].
- **Draw calls**: share meshes and materials; see [[Instancing_and_Draw_Calls]]. Use [[Level_of_Detail]] and [[StreamingEnabled]] to bound visible content.
- **Post-processing**: Bloom, DepthOfField, SunRays and ColorCorrection add per-frame cost; offer a quality toggle.
- **UI**: heavy [[ViewportFrames]], [[CanvasGroup]] and large nested layouts cost both CPU and GPU; see [[Responsive_and_Mobile_UI]].

## Example
Scale effects by a user-selected quality tier:
```lua
--!strict
local Lighting = game:GetService("Lighting")

local function applyQuality(level: number) -- 1 low .. 3 high
	for _, e in Lighting:GetChildren() do
		if e:IsA("BloomEffect") or e:IsA("DepthOfFieldEffect") or e:IsA("SunRaysEffect") then
			e.Enabled = level >= 3
		end
	end
	for _, em in workspace:GetDescendants() do
		if em:IsA("ParticleEmitter") then
			em.Rate = em:GetAttribute("BaseRate") * (level / 3)
		end
	end
end
```
Store base values as [[Attributes]] before scaling, otherwise repeated calls compound.

## Gotchas and best practices
- Test thermals: five minutes of play on an old phone reveals throttling that a quick test misses.
- Set a memory ceiling for the weakest device and watch client [[Memory_Categories]] to stay under it.
- Touch UI needs larger targets and fewer simultaneous elements; see [[Input_Handling]].
- Reduce network and physics load too; mobile CPU is shared across everything. See [[Physics_Performance]] and [[Network_Performance]].
- Reproduce reports with the [[MicroProfiler]] on-device where possible.

## Related
- [[Rendering_Pipeline]] — what is being budgeted
- [[Instancing_and_Draw_Calls]] — CPU-side render cost
- [[Level_of_Detail]] — distance savings
- [[Responsive_and_Mobile_UI]] — the UI side of mobile
