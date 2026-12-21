---
tags: [graphics, vehicles, lights, night]
source-types: [reference-frames, official-docs, own-analysis]
licence: own words
---
# 20 — Headlight and tail-light rendering

> **Takeaway:** At night, traffic is read entirely through its lights. Tail lights must be **bright red
> LED shapes with bloom**, brake lights **visibly brighter**, headlights **white-hot with a flare** and a
> real light pool on the road for the player's car. Use Neon for lamp shapes, `SpotLight`s only where they
> matter (own car + a few nearest), and cheap tricks (glow sprites, beams, streaks) for the rest.

## Sources

- Reference: Ghost Driver `trailer_sheet1.jpg` (white C-shaped LED tail graphics on a blue car, bloom),
  `trailer_sheet4.jpg` (orange-red LED tail clusters), `trailer_sheet2.jpg` last frame (night, red tail
  lamps reflecting); Night Rider `trailer_sheet1.jpg` (traffic headlights flaring, red tails in fog).
- Roblox Creator Docs: *Light sources* (SpotLight face/angle/range; brightness limited to range).
- research/05 §11.8 (headlights with shadows only on the local player's car).

## Spec

| Lamp | Visible part (Neon) | Light | Night value |
|---|---|---|---|
| Low beam (own car) | `HeadL/HeadR` white (255,250,240) | 2 × `SpotLight` Face Front, Angle 50, Range 80, Brightness 3, Color (255,246,230), **Shadows true** | aim 2° down: attachment rotated |
| High beam (own car) | brighter | Angle 32, Range 150, Brightness 4.5 | toggle |
| Traffic headlights (nearest 8) | Neon (255,248,235) | 1 `SpotLight` centred, Angle 60, Range 45, Brightness 1.4, no shadows | others: Neon only + glow sprite |
| DRL | thin Neon strip (240,244,255) | none | on day and night |
| Tail (running) | `TailL/TailR` Neon dimmed (200,20,15) | none (or `SurfaceLight` Back, Range 6, Brightness 0.6, own car) | |
| Brake | `BrakeL/BrakeR` Neon (255,40,30) + third brake light | own car: `SurfaceLight` Back Range 12 Brightness 2 | colour value jump 200 → 255 + size of lit area makes it read |
| Indicator | amber (255,150,20) blinking 1.5 Hz | none | |
| Reverse | white | `SpotLight` Back Range 20 | |

"Off" state of every lamp: dark tinted lens colour with `SmoothPlastic`/`Glass`, never grey.

## Glow sprite for distant lights (cheap)

```lua
local function addGlow(lamp: BasePart, color: Color3, size: number)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(size, size)     -- studs
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false
	bb.MaxDistance = 1500
	local img = Instance.new("ImageLabel")
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.Image = "rbxasset://textures/glow.png" -- built-in (file manifest); look UNVERIFIED
	img.ImageColor3 = color
	img.ImageTransparency = 0.35
	img.Parent = bb
	bb.Parent = lamp
	return bb
end
```

Enable sprites only at night; size 2.5 for headlights, 1.6 for tail lights. Each BillboardGui is a draw
call — use for traffic cars within ~1,500 studs, pooled with the traffic models.

## Headlight beam in fog

See [[16 - Particles, Beams and Trails]] (volumetric `Beam` cones) — only when Atmosphere density ≥ 0.4.

## Procedure

1. Model lamp interiors as separate meshes per contract (`HeadL`… `IndicatorRR`) so each can switch
   Material/Color independently.
2. Neon for "on", dark lens for "off" — switch on the client.
3. Tune at night with Bloom threshold 0.95: tail lights should bloom slightly, brake lights clearly.
4. Profile: count enabled SpotLights in a 12-car traffic jam at night; cap at 8 traffic lights.

## Common mistakes

- Big red neon blocks as tail lights (no graphic) — use strips/C-shapes/segments.
- Brake = same brightness as tail (unreadable for chase gameplay).
- Headlight SpotLights on all traffic (cost), or with shadows (cost ×).
- Lamps without housings (glow floats on the body).

## Apply to PATROLRIDER

- [ ] Client traffic visuals (owner: traffic client code / `CivilianBuilder.luau`): Neon lamp parts with
  on/off states; brake state from traffic simulation; glow sprites at night.
- [ ] Local car: 2 shadowed SpotLights on attachments (`HeadL`/`HeadR`); high-beam toggle bound in
  `InputController`.
- [ ] Reflection streak sources (note 09) from tail/brake lamps of the nearest 8 cars.
