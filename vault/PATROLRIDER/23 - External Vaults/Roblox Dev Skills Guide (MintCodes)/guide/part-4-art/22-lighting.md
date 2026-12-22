# 22 Materials and lighting

Two decisions set how a place looks, and neither is a texture: the lighting style and the base exposure. Get those wrong and the best PBR set in the project reads as grey plastic.

## The setting that decides the ceiling

`Lighting.LightingStyle` has two values, `Realistic` and `Soft`, per the Lighting page. `Realistic` is the most advanced lighting and shadows the engine delivers. `Soft` is a flat, retro look with softer lights and shadows.

Older tutorials call this `Lighting.Technology`, with `Future`, `ShadowMap` and `Voxel`; it is non-scriptable now, so set `LightingStyle`.

| Choose | Worth the cost when | What you pay |
|---|---|---|
| `Realistic` | Night or interior scenes where local lights must cast shadows, and the device floor holds it | Shadow maps per light, heavier shading, lower frame rate on weak phones |
| `Soft` | Broad device support, a stylised or flat look, daylight that does not need interior shadow | Local lights cast no shadows; less depth to sell |

`ShadowSoftness` only applies under `Realistic`. `PrioritizeLightingQuality` decides what degrades first when quality drops: true when lighting carries the mood, false when view distance matters more. Test on the weakest device.

## Base exposure before any effect

`ClockTime` (0 to 24) and `GeographicLatitude` place the sun. Low sun angles, morning or late afternoon, give long shadows and rim light for free. Noon is flat: light from directly overhead. Midnight needs local lights or the map is unreadable.

`Brightness` sets overall intensity. `Ambient` colours shadowed indoor surfaces and `OutdoorAmbient` the outdoor ones; keep both above black so shadows read as colour, not holes. `EnvironmentDiffuseScale` and `EnvironmentSpecularScale` decide how much the sky lights surfaces and reflects off them, near 1 for realism, lower for a flat stylised look. The `Sky` object should agree with `ClockTime`: noon sun under a sunset skybox reads wrong before a player can say why.

Fix exposure here; post effects cannot rescue a blown base.

## Atmosphere is depth

`Atmosphere` under Lighting is the cheapest way to make a map feel large. `Density` controls how fast distance fades, `Offset` where the haze sits against the horizon, `Color` and `Decay` tint it near and far from the sun, `Haze` adds a horizon layer, and `Glare` adds a sun halo that needs haze present.

Start gentle: Density around 0.3, Offset around 0.25, low Haze, low Glare, tinted toward the mood. Then check your longest gameplay sightline. If a player cannot see the thing they must shoot, the density is art that costs you a game.

The Atmosphere page is explicit that fog properties are hidden when an Atmosphere exists. Pick one as your depth tool; running both is a wasted afternoon.

## Colour grading

Post effects are children of Lighting. Add one at a time, screenshot before and after.

| Effect | Job | Discipline |
|---|---|---|
| `ColorCorrectionEffect` | Brightness, contrast, saturation, tint | Contrast is punch, saturation is mood, both go wrong fast |
| `BloomEffect` | Glow on genuinely bright things | Raise Threshold so only highlights bloom |
| `SunRaysEffect` | Shafts from the sun | Subtle; needs a visible sun angle |
| `DepthOfFieldEffect` | Focus blur | Menus and cutscenes; risky in gameplay |
| `BlurEffect` | Full screen blur | Transitions only |

A milky frame is almost always a bloom threshold set too low, haze too high, or Ambient washing the shadows. Fix them in that order.

## What shadows cost

`GlobalShadows` is the sun and moon shadow. Keep it on; it is the cheapest depth you get.

Shadows from `PointLight`, `SpotLight` and `SurfaceLight` are the `Realistic` payoff and the bill. Every shadow-casting light is another shadow map in the frame. Enable `Shadows` on hero fixtures only: the torch the player carries, the lamp that defines a room. Fill lights stay shadowless. Count shadow-casting lights in view at once and write the number down; interiors fail on that count, not on polygons.

Neon parts glow and bloom but do not light a room. Pair neon with a real light where illumination is expected.

## Materials decide what the light has to work with

`Material` sets roughness and reflectance before any texture arrives. Smooth plastic and metal pick up `EnvironmentSpecularScale` and bloom; wood and concrete stay matte however bright the sun is. For a custom set, `MaterialVariant` under `MaterialService` replaces a built-in material by name, or one part through `BasePart.MaterialVariant`. Keep the set small: each variant is another texture set every player downloads.

## Common looks, and how to build them

| Look | ClockTime | Atmosphere | Grade | Notes |
|---|---|---|---|---|
| Bright simulator day | 13 to 15 | Low Density, low Haze | Saturation up slightly | Keep shadows visible, avoid noon flatness |
| Golden hour | 16.5 to 17.5 | Warm Color and Decay, low Glare | Contrast up, warm tint | Long shadows do most of the work |
| Horror night | 0 | Higher Density, cold tint | Saturation down, contrast up | Exit and enemy reads must survive |
| Foggy morning | 6.5 to 8 | Mid Density, Haze up | Saturation down | Keep the sightline gameplay needs |
| Cave | Ignored indoors | High Density, dark tint | Desaturated, warm lamp pools | Local lights are the scene |
| Underwater | Any | Blue-green tint, high Density | Cool tint, lower contrast | Visibility fairness still applies |

Starting points only. Tune against the map's own colours, not the table.

## Change states without snapping

Day and night, weather and zones crossfade. Tween the numbers on the client so the transition costs no replication.

```lua
-- StarterPlayerScripts, LocalScript: crossfade to night over four seconds
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local atmosphere = Lighting:WaitForChild("Atmosphere")
local grade = Lighting:WaitForChild("ColorCorrection")

local function toNight(seconds: number)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine)
	TweenService:Create(Lighting, info, { ClockTime = 0, Brightness = 0.6 }):Play()
	TweenService:Create(atmosphere, info, { Density = 0.42 }):Play()
	TweenService:Create(grade, info, { Saturation = -0.25, Contrast = 0.12 }):Play()
end

toNight(4)
```

If time of day is shared, compute it from server time per client, not by replicating every frame.

## Do this now

Open a map you built and change three things: `ClockTime` to 16.5, `LightingStyle` to `Realistic`, and add an `Atmosphere` at Density 0.3. Look from the gameplay camera. Ten minutes tells you which was missing.

## Failure modes

- Noon plus maximum Ambient: flat, shadowless, cheap.
- Bloom threshold near zero, so the whole frame glows and the UI fights the world.
- Atmosphere density high enough to hide gameplay, not just distance.
- Neon signs with no real light, so the sign glows in a dark room.
- Every lamp casting shadows, so the interior frame rate collapses.
- A skybox that disagrees with `ClockTime`.
- Lighting states that snap on zone entry or jump during a cycle.
- `ShadowSoftness` changed under `Soft` and nothing happening.

## Handoff

`SurfaceAppearance` maps and texture budgets from Blender: chapter 21. Effects that must read inside this lighting: chapter 23. HUD contrast at the brightest and darkest states: chapter 20. The full sheet and rubric: `skills/roblox-lighting-atmosphere`.
