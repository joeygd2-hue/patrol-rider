---
tags: [graphics, wet, reflections, rain, night]
source-types: [official-docs, community, own-analysis]
licence: own words; DevForum techniques summarised and linked, not copied
---
# 09 — Wet roads and reflections

> **Takeaway:** Roblox has no ray-traced or screen-space road reflections. Surfaces reflect the
> **sky/environment probe** (scaled by `EnvironmentSpecularScale`) and show **specular highlights from
> local lights** in `Realistic` lighting — strongly only on low-roughness materials. "Emergency light on
> wet asphalt" is therefore built from: (1) a darker, glossier road (MaterialVariant swap — needs
> uploaded maps), (2) **fake reflection streaks** under lamps and vehicle lights (code-only, cheap, the
> biggest win), (3) a night sky/probe that is dark so the road doesn't mirror daylight, (4) rain, spray
> and splash particles.

## Sources

- Roblox Creator Docs: *Global lighting* (`EnvironmentSpecularScale`: "smooth objects better reflect the
  environment"), *Materials → Material overrides*, *The Mystery of Duvall Drive → Materialize the world*
  (wet `Concrete_Wet_MV` override, wet/puddle variants of ~10 base materials) — `../Sources/` (CC BY 4.0).
- API: `MaterialService:SetBaseMaterialOverride(material, variantName)` / `GetBaseMaterialOverride`
  have security **None** (scriptable); the per-material `AsphaltName`… properties are not scriptable;
  `MaterialVariant` map properties (`ColorMap`, `RoughnessMap`…) are **PluginSecurity** → author
  variants in the place file (Rojo JSON or Studio), not at runtime.
- `BasePart.Reflectance` reference: reflects the sky; "may or may not be ignored depending on the
  Material"; not rendered on fully transparent parts.
- Community (own words, links only):
  - "How to make surfaces appear wet (Material Pack Incl.)" — MaterialVariant with colour + mild normal +
    *low roughness* map; too-detailed normals scatter light and look dry; author later suggests a
    near-zero roughness map; disputed in replies — https://devforum.roblox.com/t/how-to-make-surfaces-appear-wet-material-pack-incl/2476461
  - Thin glass layer / reflectance tricks and puddle overlays; skybox choice drives the wet look —
    https://devforum.roblox.com/t/how-to-make-roads-wet/718771 ,
    https://devforum.roblox.com/t/how-to-make-shiny-wet-asphalt/1898779 ,
    https://devforum.roblox.com/t/wet-surface-reflection-effect/477356

## What real wet asphalt looks like (targets)

- Albedo drops ~30–40 % and saturation drops (water fills micro-pores): road (46,48,52) → (28,30,34).
- Roughness drops from ~0.85 to ~0.3 overall, ~0.05 in puddles and wheel tracks; normals flatten.
- Each light source becomes a **vertical streak** on the road, elongated toward the viewer
  (anisotropic smear), 5–15× longer than wide, broken up by texture.
- Lane paint stays brighter than the road but loses some contrast.
- Spray: cars throw mist behind them (note 16).

## Technique 1 — reflection streak pool (code-only, client)

A pool of ~32 flat, partly transparent Neon parts lying on the road under the nearest lamps, tail
lights and emergency lights, each stretched along the line from the light's ground point toward the
camera. Cheap (32 parts, updated at 20–30 Hz), works on every quality level, looks like games' wet roads.

```lua
--!strict
local POOL = 32
local pool: { Part } = {}
for i = 1, POOL do
	local p = Instance.new("Part")
	p.Name = "WetStreak"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Size = Vector3.new(2, 0.05, 20)
	p.Transparency = 1
	p.Parent = workspace.CurrentCamera -- local only, never replicated
	pool[i] = p
end

-- sources: { pos: Vector3 (light), color: Color3, strength: number 0..1, roadY: number }
local function updateStreaks(cameraPos: Vector3, sources: { any }, wetness: number)
	for i, p in pool do
		local s = sources[i]
		if s == nil or wetness < 0.05 then
			p.Transparency = 1
			continue
		end
		local foot = Vector3.new(s.pos.X, s.roadY + 0.03, s.pos.Z)
		local toCam = Vector3.new(cameraPos.X - foot.X, 0, cameraPos.Z - foot.Z)
		local dist = toCam.Magnitude
		if dist < 1 then p.Transparency = 1 continue end
		local dir = toCam / dist
		local height = math.max(s.pos.Y - s.roadY, 1)
		local length = math.clamp(height * 1.6 + dist * 0.05, 6, 60)  -- taller lights → longer streaks
		local width = math.clamp(height * 0.12, 0.8, 3)
		p.Size = Vector3.new(width, 0.05, length)
		p.CFrame = CFrame.lookAt(foot + dir * (length * 0.5), foot + dir * length)
		p.Color = s.color
		p.Transparency = 1 - (0.45 * wetness * s.strength) -- 0.55 at full wetness
	end
end
```

Source selection (client): nearest lamps ahead of the camera within 250 studs (from the
`StreetLight` tag set), tail/brake lights of the 8 nearest traffic cars, the player's lightbar
(alternating red/blue colours each flash). Sort by distance; fill the pool.

## Technique 2 — darken the road with wetness (code-only)

Tag road surface parts (`RoadSurface`) at build time; on the client lerp `Color` from dry to wet in
5 steps (0, .25, .5, .75, 1) when `Wetness` crosses a step (avoid per-frame writes on ~1,500 parts).
Markings: (226,226,220) → (200,200,196).

## Technique 3 — glossy wet asphalt MaterialVariant (asset route, best quality)

1. From ambientCG (CC0) take an asphalt set (e.g. `Asphalt031`, `Road007`; ids verified via the
   ambientCG API) at 1K. Make `AsphaltDry` (Color + Normal + Roughness, roughness ~0.8) and
   `AsphaltWet`: colour ×0.65, normal strength ×0.5, roughness remapped to 0.15–0.4 with darker
   (glossier) blotches for puddles/wheel tracks.
2. Upload maps (owner approval), create `MaterialVariant`s under `MaterialService` in the place file:
   `BaseMaterial = Asphalt`, `StudsPerTile = 24`, `MaterialPattern = Organic` (reduces visible tiling).
3. At runtime: `MaterialService:SetBaseMaterialOverride(Enum.Material.Asphalt, wet and "AsphaltWet" or
   "AsphaltDry")` when Wetness crosses 0.5. Call on the server (affects everyone); whether a client-side
   call changes only that client is **UNVERIFIED**.
4. Experiment worth 10 minutes in Studio (UNVERIFIED): a `MaterialVariant` with **no maps at all** —
   how it renders (flat colour, unknown roughness). If it renders glossy, it is a no-upload wet road.

## Technique 4 — sky and probe discipline

Wet roads reflect the environment. At night the sky must be dark blue (note 02), otherwise wet asphalt
looks silver. `EnvironmentSpecularScale = 1`, `EnvironmentDiffuseScale` low at night.

## Common mistakes

- A full-length transparent `Glass` overlay on every road slab: huge overdraw on the most-seen surface;
  use glass only for small puddles if at all.
- Detailed, high-contrast normal maps on "wet" asphalt — read as dry gravel.
- Streaks that don't point at the camera (static streaks look like paint).
- Server-side streak parts (replication + latency). Keep under `workspace.CurrentCamera`.
- Raising `Reflectance` on Asphalt parts and expecting reflections (material-dependent; usually ignored).

## Apply to PATROLRIDER

- [ ] New client module `src/client/Controllers/WetRoadController.luau` (or inside
  `EnvironmentController`): streak pool (Technique 1), driven by `workspace:GetAttribute("Wetness")`.
- [ ] `src/shared/World/Build/Roads.luau`: `part:AddTag("RoadSurface")` on `kit:slab("Roads", …)` results;
  Markings get `"RoadMarking"`; client darkens with wetness (Technique 2).
- [ ] `src/shared/World/Environment.luau`: wetness already exists (rises 1/60 per s in rain) — good.
- [ ] Track B: `AsphaltDry`/`AsphaltWet` MaterialVariants in `default.project.json` under
  `MaterialService` once map ids exist in `AssetRegistry.Images`.
