---
tags: [graphics, lights, shadows, performance]
source-types: [official-docs, own-analysis]
licence: own words; property semantics from Roblox Creator Docs (CC BY 4.0)
---
# 07 — Local lights and the shadow budget

> **Takeaway:** In `Realistic` lighting every `PointLight`/`SpotLight`/`SurfaceLight` is lit per pixel
> and can cast shadows — beautiful and expensive. Rule: **many small, unshadowed lights near the camera;
> shadows only on the player's own headlights; cull by distance on the client.** Neon parts glow but do
> not light anything — pair each important emitter with a real light.

## Sources

- Roblox Creator Docs, *Light sources* and *Improve performance → Rendering* —
  `../Sources/Lighting/effects_light-sources.md`, `../Sources/Performance/performance-optimization_improve.md`
  (CC BY 4.0). Key official facts: `SpotLight.Angle` max 180; `SurfaceLight` emits from the whole face;
  `Brightness` doesn't extend `Range`; engine degrades shadows with quality and **disables shadows below
  quality level 4**; advice: `CastShadow = false` on small parts, `Light.Shadows = false` where not needed,
  limit Range/Angle, fewer lights, disable lights outside a range.
- MicroProfiler scopes for lighting cost: `Perform/Scene/computeLightingPerform`, `ShadowMapSystem`.

## Light types for a highway game

| Use | Class | Face/Angle | Range | Brightness | Shadows |
|---|---|---|---|---|---|
| Highway/street lamp | `SpotLight` on the lamp head | `Bottom`, 100–120° | 50–60 | 1.4–2 | false |
| Tunnel strip | `PointLight` on every 2nd strip | — | 30–40 | 1.6–2 | false |
| Player headlights (low beam) | 2 × `SpotLight` on attachments | `Front`, 45–60° | 70–90 | 2.5–4 | **true** (local car only) |
| Player high beam | same, Angle 30°, Range 140 | | | 3–5 | true |
| AI/other cars' headlights | 1 × `SpotLight` per car centred | `Front`, 60° | 45 | 1.5 | false |
| Tail/brake glow on road | `SurfaceLight` on the rear lamp part or `PointLight` | `Back`, 90° | 8–12 | 1 (brake 2.5) | false |
| Lightbar flash spill | 2 × `PointLight` (red/blue) toggled | — | 18–28 | 2–4 | false |
| Sign gantry floods | `SpotLight` upward onto the sign face | `Top`, 70° | 14 | 1 | false |
| Gas-station canopy | `SurfaceLight` under the canopy | `Bottom`, 120° | 18 | 1.5 | false |

## Budget (targets for a mid mobile device; our numbers, not Roblox's)

- ≤ 48 active street-lamp lights within 600 studs of the camera; everything farther = Neon head only.
- ≤ 1 shadowed light per player (own headlights), ≤ 4 in a garage scene.
- ≤ 12 traffic headlight lights (nearest cars), others Neon only.
- `CastShadow = false` on every part smaller than ~2 studs in all dimensions, all markings, signs,
  lamp heads, guardrail posts; keep `true` for buildings, bridges, barriers, cars.

## Luau — client-side nearest-N light culling (fits EnvironmentController)

```lua
--!strict
-- Enables only the MAX_ACTIVE closest street-light SpotLights to the camera, at night.
local MAX_ACTIVE = 48
local MAX_DIST = 600

type Lamp = { head: BasePart, light: SpotLight }
local lamps: { Lamp } = {} -- filled from CollectionService tag "StreetLight"
local scratch: { { d: number, lamp: Lamp } } = {}

local function cullLights(cameraPos: Vector3, night: boolean, low: boolean)
	table.clear(scratch)
	if night and not low then
		for _, lamp in lamps do
			local d = (lamp.head.Position - cameraPos).Magnitude
			if d < MAX_DIST then
				table.insert(scratch, { d = d, lamp = lamp })
			else
				lamp.light.Enabled = false
			end
		end
		table.sort(scratch, function(a, b) return a.d < b.d end)
	end
	for i, entry in scratch do
		entry.lamp.light.Enabled = i <= MAX_ACTIVE
	end
	if not night or low then
		for _, lamp in lamps do lamp.light.Enabled = false end
	end
end
-- call at 4 Hz, not every frame; only write Enabled when it changes in production code
```

## Procedure

1. Studio ⟩ Settings ⟩ Studio ⟩ "Show Light Guides" on to see cones.
2. Place one lamp; tune Angle/Range so pools on the road **overlap by ~10 %** at the chosen spacing
   (spacing 180 studs needs Range ≥ 55 at 30-stud mount height, otherwise dark gaps).
3. Measure with Shift+F2 (Render Stats) and the MicroProfiler (`computeLightingPerform`,
   `ShadowMapSystem`) while driving downtown at night.
4. Toggle `graphicsLow`: lights off except headlights; neon heads stay.

## Common mistakes

- Shadows on every lamp → frame-rate collapse; also shadows vanish below quality 4 anyway.
- Huge Range (> 120) on many lights: overlapping light volumes cost more and wash out contrast.
- Neon lamp heads with no light → the road under them stays dark (Neon doesn't illuminate).
- Toggling `Enabled` for hundreds of lights every frame (property churn + replication if done on server).
- Server-side flashing of lightbar lights (replicates every flash) — always flash on clients.

## Apply to PATROLRIDER

- [ ] `src/client/Controllers/EnvironmentController.luau` `applyStreetLight()`: currently enables
  every `StreetLight` SpotLight at night (~1,000 lights) → replace with `cullLights` at 4 Hz.
- [ ] `src/shared/World/Props/StreetFurniture.luau` `streetLight()`: Angle 120 → 110, Range 60 → 55,
  Brightness 2 → 1.6, Color → (255,190,120); head part Neon colour set by the controller.
- [ ] `src/shared/World/Build/Roads.luau` tunnel lamps: PointLight Range 42 / Brightness 1.6 is good;
  colour (255,160,70) for sodium; keep every-2nd placement.
- [ ] Vehicle lights per [[20 - Headlights and Tail Lights]]; only the local car's headlights get
  `Shadows = true`.
- [ ] `src/shared/World/Build/Kit.luau`: default `shadow = false` is already correct; ensure barriers,
  bridges, buildings > 6 studs pass `shadow = true` (Buildings does; Barriers/Guardrails don't — set
  true for the median barrier only).
