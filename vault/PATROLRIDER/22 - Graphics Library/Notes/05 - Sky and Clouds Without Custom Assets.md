---
tags: [graphics, sky, clouds]
source-types: [official-docs, community, own-analysis]
licence: own words; property list from Roblox Creator Docs (CC BY 4.0); DevForum linked only
---
# 05 — Sky and clouds (code-only now, custom skybox later)

> **Takeaway:** Without uploads, the sky is the built-in skybox (`rbxasset://textures/sky/sky512_*`) +
> sun/moon/stars + **dynamic `Clouds` under `Terrain`** + Atmosphere. That can look good if clouds are
> coloured per time of day and moved with `Workspace.GlobalWind`. Ghost Driver's dramatic sunset sky is
> a **custom cubemap** — that part needs uploaded images (track B).

## Sources

- Roblox Creator Docs: *Skyboxes*, *Dynamic clouds*, *Global wind* — `../Sources/Lighting/` (CC BY 4.0).
- *Enhance outdoor environments*: skybox lower hemisphere should be darker than the upper and close to
  the terrain colour; a skybox doesn't need clouds if dynamic clouds are used.
- DevForum, "[Tutorial] How To Convert HDRI To Roblox Skybox" —
  https://devforum.roblox.com/t/converting-hdri-into-skybox-revamp/1057869 (community; own-words summary
  below).
- Tool: matheowis/HDRI-to-CubeMap (MIT) — https://github.com/matheowis/HDRI-to-CubeMap.

## Built-in pieces (verified in type defs)

- `Sky`: `SkyboxBk/Dn/Ft/Lf/Rt/Up` (ContentId) and `Skybox*Content` (Content), `SkyboxOrientation`
  (Vector3 degrees, applied Y then X then Z), `SunTextureId`, `MoonTextureId`, `SunAngularSize`,
  `MoonAngularSize`, `StarCount`, `CelestialBodiesShown`. Set Sun/MoonAngularSize to 0 to hide one body
  but keep stars.
- `Clouds` (renders **only** when parented to `Workspace.Terrain`): `Cover` 0–1, `Density` 0–1,
  `Color`, `Enabled`. Colour is also influenced by Lighting and Atmosphere.
- `Workspace.GlobalWind` (studs/s) moves clouds, grass and wind-affected particles.
- `SkyboxOrientation` is cheap and works on all quality levels, but does not rotate the sky seen in
  reflections, does not affect celestial bodies or dynamic clouds.

## Code-only sky recipe

| Time | Clouds Cover / Density / Color | GlobalWind | Sky |
|---|---|---|---|
| Night | 0.55 / 0.35 / (70,78,100) | (6, 0, 3) | StarCount 2000, MoonAngularSize 11 |
| Golden hour | 0.65 / 0.6 / (255,224,196) | (8, 0, 4) | SunAngularSize 12 |
| Sunset | 0.7 / 0.6 / (255,170,150) | (8, 0, 4) | |
| Overcast | 0.9 / 0.75 / (190,194,204) | (12, 0, 6) | |
| Rain | 0.95 / 0.85 / (120,126,140) day, (55,60,76) night | (18, 0, 9) | StarCount 0 |

```lua
--!strict
local Lighting = game:GetService("Lighting")
local terrain = workspace.Terrain

local sky = Instance.new("Sky")
sky.Name = "Sky"
sky.StarCount = 2000
sky.SunAngularSize = 12
sky.MoonAngularSize = 11
sky.CelestialBodiesShown = true
sky.Parent = Lighting

local clouds = Instance.new("Clouds")
clouds.Cover = 0.55
clouds.Density = 0.35
clouds.Color = Color3.fromRGB(70, 78, 100)
clouds.Enabled = true
clouds.Parent = terrain -- not Lighting: clouds only render under Terrain

workspace.GlobalWind = Vector3.new(6, 0, 3)
```

## Custom skybox pipeline (track B)

1. Choose a CC0 HDRI from Poly Haven (verified ids, see `../Repositories and Assets.md`): night/urban
   `modern_buildings_night`, `rooftop_night`, `night_bridge`, `dresden_station_night`; dusk
   `highway_bridge_sunset`, `industrial_sunset_puresky`, `belfast_sunset_puresky`,
   `qwantani_dusk_2`; "pure sky" variants (no ground objects) are best for skyboxes.
2. Convert equirectangular → six faces with HDRI-to-CubeMap (adjust exposure; export separate faces).
   Community mapping used in the DevForum tutorial: `nx→Bk`, `ny→Dn`, `px→Ft`, `nz→Lf`, `pz→Rt`,
   `py→Up` (verify orientation in Studio once; rotate with `SkyboxOrientation` if needed).
3. Face size: export 1024² (the tutorial's commenters report 1024 as the practical limit; the
   creator-docs texture spec allows up to 4096² for images, so 2048² is worth one test — UNVERIFIED for
   skyboxes).
4. Make the **lower half darker** than the upper and close to ground colour (official guidance) — the
   sky feeds `EnvironmentDiffuseScale`/`EnvironmentSpecularScale`, so a bright ground half washes the
   whole scene and every reflection.
5. Remove the sun from the HDRI if the engine sun is shown (double suns). Keep stars off a city sky or
   use `StarCount` instead.
6. Upload the six images (owner approval), record ids in `src/shared/Config/AssetRegistry.luau`
   `Sky.night = { Bk = …, … }`; switch skies by time of day (two skies: dusk and night). Swap only at
   moments when the sky is dark/foggy to hide the change.

## Common mistakes

- `Clouds` parented to Lighting (never renders).
- White clouds at night.
- A bright daytime skybox kept at night (all glossy surfaces reflect daylight).
- HDRI with a visible ground plane/buildings at the horizon → floating city in the sky.
- `SkyboxOrientation` animated quickly — reflections don't follow.

## Apply to PATROLRIDER

- [x] `WorldService.configureLighting()` already parents `Clouds` to `workspace.Terrain`.
- [ ] Clouds `Color` and `Density` per preset (now fixed (230,232,236) / 0.5 → white clouds at night).
- [ ] Set `workspace.GlobalWind` per weather (currently not set).
- [ ] `src/shared/Config/AssetRegistry.luau` already has `Sky` slots; add a `SkyController` path in
  `EnvironmentController` that applies `AssetRegistry.get("Sky", …)` faces when present.
