---
tags: [graphics, camera, fov, speed, presentation]
source-types: [reference-frames, own-analysis]
licence: own words
---
# 28 — Camera, FOV and the feeling of speed

> **Takeaway:** Half of "looks amazing" in the reference trailers is camera work: a **low, close chase
> camera**, **FOV widening with speed** (~70° → ~90°), slight **lag and roll** in turns, **high-frequency
> shake** at top speed, and the world's **rhythm** (dashes, lamps, barrier joints) flashing past. Roblox
> has no motion blur; these cues replace it.

## Sources

- Reference frames: Ghost Driver `trailer_sheet1.jpg` row 1, `trailer_sheet3.jpg` (chase cam: car
  occupies ~25–30 % of frame width, camera ~1.2 car-heights above road, horizon in the upper third,
  wide FOV evident from converging lane lines); Night Rider `trailer_t0175.jpg` (first-person, very wide
  FOV, low).
- research/05 §10.9 (Camera), §11.4 (`TweenService:SmoothDamp` 2026), `src/shared/Core/Spring.luau`
  (FOV spring already exists).
- Open source: Sleitnick/RbxCameraShaker (MIT) — https://github.com/Sleitnick/RbxCameraShaker (shake
  presets; can be vendored with licence).

## Camera spec (starting values)

| Parameter | Value |
|---|---|
| Chase distance behind car centre | 15 studs at rest → 17.5 at top speed (pull back as FOV widens so car size stays constant) |
| Height above road | 5.5 studs (≈ 1.1 × car height) |
| Look-at point | 6 studs ahead of the car, 2.4 studs up |
| Vertical FOV (`Camera.FieldOfView`) | 70 at 0 mph → 88 at 200 mph, curve `t^1.5`; boost/Focus +6 for 0.4 s |
| Position lag | critically damped, smooth time 0.08 s (lateral 0.12) |
| Yaw lag in turns | camera trails heading by ≤ 6° |
| Roll | car roll × 0.25, max 3° |
| Shake | noise 0.03–0.08 studs at 14–22 Hz scaled by speed above 150 mph; impact: 0.4 studs, 0.25 s decay |
| Cockpit FOV | 75 → 85 |
| Garage/showroom | FOV 40, DepthOfField (note 06), slow orbit |

```lua
-- FOV from speed (studs/s); 319 studs/s ≈ 200 mph
local function fovFor(speed: number): number
	local t = math.clamp(speed / 319, 0, 1)
	return 70 + 18 * t ^ 1.5
end
```

## Other speed cues

- Dash period 44 studs (note 12) → ~7 flicks/s at 200 mph.
- Lamp poles every 180 studs and barrier joints every 20 studs provide two more rhythm layers.
- Speed lines / wind particles near the camera above 150 mph (note 16).
- Subtle contrast/saturation lift at speed (note 06); audio wind and tyre roar (audio team).
- Near-miss: brief FOV punch (+3°) and a whoosh — rewards the precision combo visually.

## Common mistakes

- High, distant camera (Roblox default vehicle cam) — speed and car detail both lost.
- FOV > 100 (fish-eye distortion at screen edges on wide monitors).
- Shake at all speeds (nausea) or no shake at all (feels slow).
- Frame-rate-dependent lerps (`x += (t-x)*0.1` per frame) — use dt-based damping (research/05 §17
  item 24).

## Apply to PATROLRIDER

- [ ] Vehicle camera (owner: `src/client/Controllers/VehicleController.luau`; spring in
  `src/shared/Core/Spring.luau`): values above; FOV from `fovFor`; pull-back with speed.
- [ ] Record final camera constants in `docs/reports/vehicle-dynamics.md` (local session may tune).
