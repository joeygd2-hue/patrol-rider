---
tags: [graphics, lighting, day-night, recipe]
source-types: [official-docs, reference-frames, own-analysis]
licence: own words; Roblox tutorial values cited from CC BY 4.0 docs
---
# 03 — Day, golden-hour and dusk recipes + the full day-cycle keyframes

> **Takeaway:** Ghost Driver's most beautiful frames are **golden hour**: sun 5–10° above the horizon,
> warm key, purple-blue shadow fill, dramatic clouds. Midday is the weakest time of day in any engine —
> keep it short. Drive every lighting value from a keyframe table over `ClockTime` and interpolate;
> never hard-switch.

## Sources

- Roblox Creator Docs, *Enhance outdoor environments with realistic lighting* (values: `ClockTime 17`,
  `OutdoorAmbient`/`Ambient (156,136,176)`, Atmosphere `Density 0.272`, `Haze 1`, `Color (85,78,54)`,
  `EnvironmentDiffuseScale`/`EnvironmentSpecularScale` 1) — `../Sources/Lighting/`.
- Roblox Creator Docs, *Customize global lighting* (cool day: `Ambient (16,16,16)`,
  `ColorShift_Top (196,222,255)`, `OutdoorAmbient (134,158,190)`, `ShadowSoftness 0`, `ClockTime 9`,
  `GeographicLatitude 78`; Atmosphere `Density 0.375`, `Offset 0.17`).
- Reference frames `research/media/ghostdriver/trailer_sheet1.jpg`, `trailer_sheet3.jpg`,
  `trailer_sheet4.jpg` (golden hour and overcast day).
- DevForum tip (community, own words): one game lerps three pairs of Atmosphere `Color`/`Decay` for
  morning/afternoon/night — https://devforum.roblox.com/t/tips-tricks-for-improving-your-game-using-lighting/1062421

## Keyframes (starting values — tune in Studio, change numbers not structure)

| clock | name | Bright. | OutdoorAmbient | Ambient | ShiftTop | Diffuse | Expo | Atmo Density / Offset / Haze / Glare | Atmo Color / Decay | Clouds Cover / Density / Color | Bloom I/S/T | CC Contrast / Sat / Tint | SunRays I/Spread |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 0.0 | night | 1.0 | (52,62,88) | (18,22,32) | (110,130,175) | 0.35 | 0.35 | 0.36 / 0.05 / 1.8 / 0 | (78,90,120) / (34,40,58) | 0.55 / 0.35 / (70,78,100) | 1.0/30/0.95 | 0.14 / −0.05 / (222,232,255) | 0 / 0 |
| 5.2 | pre-dawn | 1.0 | (70,72,104) | (24,24,36) | (150,140,190) | 0.45 | 0.3 | 0.40 / 0.08 / 2.2 / 0.2 | (120,110,150) / (60,52,90) | 0.5 / 0.4 / (150,140,170) | 0.9/28/1.1 | 0.12 / 0 / (240,232,255) | 0.02 / 0.2 |
| 6.6 | sunrise | 2.2 | (150,128,130) | (50,42,52) | (255,196,150) | 0.8 | 0.05 | 0.33 / 0.2 / 1.6 / 0.7 | (255,190,160) / (110,96,140) | 0.55 / 0.55 / (255,220,205) | 0.6/24/1.6 | 0.1 / 0.08 / (255,238,226) | 0.09 / 0.2 |
| 9.0 | morning | 3.0 | (138,150,170) | (40,42,50) | (230,236,255) | 1.0 | 0 | 0.28 / 0.25 / 0.9 / 0.3 | (200,212,230) / (120,140,170) | 0.4 / 0.5 / (240,242,246) | 0.4/24/2.0 | 0.08 / 0.05 / (255,252,246) | 0.05 / 0.12 |
| 13.0 | midday | 3.2 | (140,146,158) | (44,46,52) | (255,250,240) | 1.0 | −0.1 | 0.26 / 0.25 / 0.8 / 0.2 | (205,215,232) / (130,146,170) | 0.35 / 0.5 / (245,246,250) | 0.35/24/2.2 | 0.1 / 0.05 / (255,253,250) | 0.04 / 0.1 |
| 16.8 | golden | 2.8 | (150,124,116) | (52,44,54) | (255,186,120) | 1.0 | −0.05 | 0.30 / 0.25 / 1.5 / 0.6 | (255,196,150) / (120,92,128) | 0.65 / 0.6 / (255,224,196) | 0.5/26/1.7 | 0.12 / 0.12 / (255,238,220) | 0.1 / 0.18 |
| 18.2 | sunset | 2.0 | (140,104,118) | (46,36,52) | (255,140,90) | 0.9 | 0.1 | 0.34 / 0.15 / 2.0 / 0.9 | (255,150,120) / (90,70,120) | 0.7 / 0.6 / (255,170,150) | 0.7/28/1.4 | 0.14 / 0.12 / (255,226,214) | 0.12 / 0.25 |
| 19.2 | blue hour | 1.2 | (72,78,118) | (24,24,40) | (140,140,210) | 0.5 | 0.3 | 0.38 / 0.06 / 2.2 / 0.1 | (100,104,150) / (44,44,76) | 0.6 / 0.4 / (110,108,150) | 0.9/30/1.05 | 0.14 / 0 / (230,230,255) | 0 / 0 |
| 20.5 | night | = 0.0 row | | | | | | | | | | | |

Blue hour (19.2) is the second-best look for this game: lamps already on (dusk switch 18.6), sky still
coloured. Make it last: see the clock-warp below.

## Luau — keyframe interpolation (pure, testable offline)

```lua
--!strict
-- Environment.lightingFor(clock): blends the two keyframes around `clock`.
type Key = { t: number, p: { [string]: number | Color3 } }

local function lerpValue(a: number | Color3, b: number | Color3, alpha: number): number | Color3
	if typeof(a) == "Color3" then
		return (a :: Color3):Lerp(b :: Color3, alpha)
	end
	return (a :: number) + ((b :: number) - (a :: number)) * alpha
end

local function smooth(x: number): number -- smoothstep, avoids visible "kinks" at keyframes
	return x * x * (3 - 2 * x)
end

local function sample(keys: { Key }, clock: number): { [string]: number | Color3 }
	-- keys sorted by t, first key at 0, last key duplicates first at 24
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if clock >= a.t and clock <= b.t then
			local alpha = smooth((clock - a.t) / math.max(b.t - a.t, 1e-6))
			local out = {}
			for name, value in a.p do
				out[name] = lerpValue(value, b.p[name], alpha)
			end
			return out
		end
	end
	return keys[1].p
end
```

Apply on the client at 10 Hz (`EnvironmentController.update` already throttles weather to 0.1 s);
assigning Lighting properties every frame is unnecessary.

### Clock warp: more golden and blue hour, less noon

```lua
-- Maps linear day progress u (0..1) to clock so that 16.5–20 h and 5–7 h get more real time.
-- Clock values are unwrapped (monotonic) and reduced mod 24 at the end.
local WARP = { {0.00, 20.5}, {0.45, 29.0}, {0.52, 31.0}, {0.64, 40.5}, {0.92, 44.0}, {1.00, 44.5} }
local function warpedClock(u: number): number
	for i = 1, #WARP - 1 do
		local a, b = WARP[i], WARP[i + 1]
		if u <= b[1] then
			return (a[2] + (b[2] - a[2]) * (u - a[1]) / (b[1] - a[1])) % 24
		end
	end
	return 20.5
end
```

With `DayLength = 1440 s` this gives ~10.8 min of night (20.5→5 h), ~1.7 min of dawn (5→7 h),
~2.9 min of day (7→16.5 h), ~6.7 min of golden hour/sunset/blue hour (16.5→20 h) and ~1.9 min for
20→20.5 h.

## Procedure

1. Put the table in `Environment.luau` as data; unit-test `lightingFor` (continuity at every key,
   colours in range, 0 h = 24 h).
2. In Studio, scrub `ClockTime` with the command bar loop below and screenshot every 0.5 h from the
   same camera; fix any frame that jumps.

```lua
for h = 0, 24, 0.5 do game.Lighting.ClockTime = h task.wait(0.5) end
```

3. Weather multiplies on top: overcast → Brightness ×0.6, Diffuse 1, Clouds Cover 0.9, Saturation −0.1;
   rain → as overcast plus Atmosphere Density +0.08, Haze +0.6; fog → Density 0.6, Offset 0.0.

## Common mistakes

- Sun higher than ~60° for long periods: flat lighting and short shadows; Roblox's best looks are low sun.
- `GeographicLatitude` 0 (equator): sun goes straight overhead; 30–45 gives slanted light all day.
- Day `OutdoorAmbient` close to white: no shadows visible; keep it ≤ 160 per channel.
- Different hues for `Atmosphere.Color` and the visible sky: a band appears at the horizon.
- Switching presets instantly at dusk — pops on screen; always blend (8 s is the current blend).

## Apply to PATROLRIDER

- [ ] `src/shared/World/Environment.luau`: add `KEYS` table + `lightingFor(clock, weather)`;
  `clockAt()` → use `warpedClock(u)` (keep `isNight` thresholds 18.6/6.2).
- [ ] `tests/specs/…`: continuity test for `lightingFor`.
- [ ] `src/client/Controllers/EnvironmentController.luau`: apply every field (see note 02 preset type).
- [ ] `src/server/Services/WorldService.luau`: `Lighting.GeographicLatitude = 38` is fine; keep.
