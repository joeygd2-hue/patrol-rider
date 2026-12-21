---
tags: [graphics, performance, mobile, budgets]
source-types: [official-docs, own-analysis]
licence: own words; official facts from Roblox Creator Docs (CC BY 4.0)
---
# 26 — Performance budgets for good-looking scenes on mobile

> **Takeaway:** Beauty on Roblox is a budget game. Draw calls dominate; identical meshes/materials
> instance into one call; decals, textures, SurfaceGuis, particles, transparent parts and shadowed
> lights each add calls. Target (our baseline, from the docs' own example): **≤ 1,000 scene draw calls
> and ≤ 1,000,000 triangles** on a mid Android phone, **≤ ~1 GB client memory**, 30 fps floor on
> phones / 60 on PC. Measure with Shift+F2 and the MicroProfiler before and after every visual change.

## Sources

- Roblox Creator Docs: *Design for performance* (baseline device; the 1,000 draw calls / 1,000,000
  triangles example; min draw distance 500 studs at the lowest quality; avoid partial transparency;
  built-in materials over custom textures; don't key visuals on `SavedQualityLevel`), *Improve
  performance → Rendering* (instancing rules, decals/particles don't batch, ParticleEmitter property
  changes are expensive, shadows disabled below quality 4, scopes), *Test on hardware*, *Scene analysis* —
  `../Sources/Performance/` (CC BY 4.0).
- research/05 §14 (hardware mix; `Stats` service fields; `SceneDrawcallCount`, `ShadowsDrawcallCount`,
  `UI2DDrawcallCount`, `GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTexture)` etc.).

## Budget table (PATROLRIDER targets)

| Item | Phone (mid) | PC | How to stay inside |
|---|---|---|---|
| Scene draw calls | ≤ 1,000 | ≤ 3,000 | reuse identical meshes (same `MeshContent` + appearance → one call, per docs), keep the colour/material palette small, few unique textures, decals and SurfaceGuis |
| Shadow draw calls | ≤ 300 | ≤ 800 | `CastShadow` off on small parts; only local headlights shadowed |
| Triangles | ≤ 1 M | ≤ 4 M | `RenderFidelity.Automatic`, LOD1 for traffic |
| Active local lights near camera | ≤ 48 + vehicles | ≤ 96 | client culling (note 07) |
| SurfaceGuis visible | ≤ 30 | ≤ 80 | `MaxDistance` 300–900; signs only |
| BillboardGuis (glow sprites) | ≤ 40 | ≤ 120 | pool, night only |
| Particle emitters active | ≤ 12 | ≤ 30 | pool nearest cars, quantised Rate updates |
| Texture memory | ≤ 150 MB | — | ~60 unique maps (note 23) |
| Parts in world (server) | ≤ 32,000 | | streaming keeps client share ~1/4 |

(Whether *Parts* with identical material/colour batch like MeshParts is not stated in the docs read —
UNVERIFIED; assume parts are cheap but not free, and measure.)

## Quality-scaling rules

- Don't branch visuals on `UserGameSettings.SavedQualityLevel` (official advice — breaks auto scaling);
  our explicit `graphicsLow` setting is a user choice and is fine.
- `graphicsLow` turns off: street-light SpotLights, headlight shadows, spray, beams, speed lines, wet
  streaks (keep 8), glow sprites beyond 400 studs, rain rate 150.
- `PrioritizeLightingQuality = true` → engine sacrifices distance first; our fog hides that.

## Measuring

```lua
-- Client debug overlay (dev builds only): sample once per second
local Stats = game:GetService("Stats")
local function sample()
	return {
		draw = Stats.SceneDrawcallCount,
		shadowDraw = Stats.ShadowsDrawcallCount,
		tris = Stats.SceneTriangleCount,
		gpuMs = Stats.RenderGPUFrameTime,
		cpuMs = Stats.RenderCPUFrameTime,
		texMb = Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTexture),
		totalMb = Stats:GetTotalMemoryUsageMb(),
	}
end
```

(Field names from research/05 §14; units of the frame-time fields: read once in Studio — UNVERIFIED.)

Test route: HQ apron at night with 6 units' lightbars → downtown grid → Beltway at 200 mph in rain →
tunnel → river bridge. Record the five worst numbers per release in the development log.

## Common mistakes

- Adding beauty features without measuring on a phone (Studio runs server + client; memory is inflated).
- Thousands of tiny unique-colour parts (palette explosion) — quantise colours.
- Partial transparency on large surfaces (glass overlays, fog cards).
- Server-replicated cosmetic churn (flashing lights, wet colour lerps on the server).

## Apply to PATROLRIDER

- [ ] Client debug overlay module (dev only) printing the sample above.
- [ ] `docs/reports/world.md`: keep the part budget table current after notes 12–15 land
  (current 16,117 / soft budget 25,000 → proposed 32,000).
- [ ] `src/client/Controllers/ProfileController.luau` `graphicsLow` gates listed above.
