---
tags: [graphics, emergency-lights, lightbar, night, vfx]
source-types: [community, official-docs, own-analysis]
licence: own words; community frameworks linked only
---
# 19 — Emergency-light visuals at night

> **Takeaway:** "Emergency light on wet asphalt" is the game's hero image. It needs four layers flashing
> in sync on the **client**: (1) Neon lamp segments on the lightbar, (2) real `PointLight`s spilling red/
> blue onto the car and road, (3) bloom halos/glow sprites, (4) reflection streaks on the wet road
> (note 09). Patterns are time-based functions of a shared clock so every client shows the same flash
> without replication.

## Sources

- research/05 §11.8 ("flashing light bars: toggle `Enabled`/`Brightness` on the client, never replicate
  each flash"; Highlight limit 255).
- DevForum (community, own words): neon parts with transparency tweens for strobes; AMELS pattern
  framework (patterns per light/group, timing, intensity, sync) —
  https://devforum.roblox.com/t/police-strobe-lights-questions/363834 ,
  https://devforum.roblox.com/t/amels-framework-beta-01/2965217
- `GAME_DESIGN.md` §3 (lightbar model, flash pattern, colours, auxiliary, grille and rear lighting —
  customisable and sold in "Lighting Lab").

## Visual spec

| Layer | Build | Values |
|---|---|---|
| Lightbar segments | 6–12 Neon segments per bar under a 0.1-thick `Glass` lens (Transparency 0.5) in a black housing | on: red (255,30,30), blue (40,90,255), white (255,255,255); off: lens colour dark red (70,10,10)/dark blue (10,20,70) `SmoothPlastic` |
| Spill lights | 2 `PointLight`s on the bar (left red, right blue), Range 24, Brightness 3 when on, 0 off; +1 `SpotLight` forward "takedown" white optional | toggled with segments |
| Ground/road spill | 1 `SpotLight` per side angled down 45°, Range 30, Angle 90, Brightness 2 | gives the coloured pools on the road |
| Glow sprites | `BillboardGui` (Size `UDim2.fromScale(3, 3)`, `LightInfluence = 0`, `AlwaysOnTop = false`) with an `ImageLabel` `rbxasset://textures/glow.png`, `ImageColor3` = lamp colour, toggled per flash | visible from 500+ studs; bloom does the rest |
| Grille/rear/side lights | small Neon parts on the contract lamp positions; wig-wag of headlights (alternate HeadL/HeadR white Neon) | |
| Wet road | reflection streak pool sources: lightbar position, colour = current flash colour | note 09 |

## Patterns (deterministic functions of time)

```lua
--!strict
-- Returns which groups are on at time t (seconds) for a pattern; same on every client.
-- Groups: "L" (left/red), "R" (right/blue), "W" (white/takedown, wig-wag)
type Frame = { L: boolean, R: boolean, W: boolean }

local PATTERNS: { [string]: { period: number, steps: { Frame } } } = {
	-- classic alternating double-flash, 8 steps over 0.8 s
	Alternate = { period = 0.8, steps = {
		{ L = true, R = false, W = false }, { L = false, R = false, W = false },
		{ L = true, R = false, W = false }, { L = false, R = false, W = false },
		{ L = false, R = true, W = false }, { L = false, R = false, W = false },
		{ L = false, R = true, W = false }, { L = false, R = false, W = false },
	} },
	-- quad flash + wig-wag
	QuadWig = { period = 1.2, steps = {
		{ L = true, R = false, W = true }, { L = false, R = false, W = true },
		{ L = true, R = false, W = true }, { L = false, R = false, W = true },
		{ L = false, R = true, W = false }, { L = false, R = false, W = false },
		{ L = false, R = true, W = false }, { L = false, R = false, W = false },
	} },
}

local function frameAt(pattern: string, t: number, phase: number): Frame
	local p = PATTERNS[pattern] or PATTERNS.Alternate
	local u = ((t + phase) % p.period) / p.period
	return p.steps[math.floor(u * #p.steps) + 1]
end
-- t = workspace:GetServerTimeNow(); phase = per-vehicle offset (hash of vehicle id) so cars don't sync
```

Update at render rate on the local car and the 6 nearest emergency vehicles; farther ones only the Neon
segments at 15 Hz; beyond 600 studs only the glow sprites.

## Rules

- Flash rate 1.5–4 Hz per light (photosensitivity: avoid full-screen flashing and > 3 Hz large-area
  red flashes; the effect is on small lamps, but offer a "reduce flashing" setting that slows patterns
  and disables spill lights).
- Spill lights `Shadows = false` (cost).
- Do **not** use `Highlight` for lights (255 cap, costly).
- Colours stay saturated; white only for takedown/wig-wag.

## Common mistakes

- Server-side toggling (replicates every flash, laggy, out of sync).
- Only Neon (no spill light) → no light on the road/car, flat look.
- Too many spill lights per car (≥ 6) — expensive in multi-unit pursuits.
- All cars flashing in perfect sync (looks fake) — add per-vehicle phase.

## Apply to PATROLRIDER

- [ ] Vehicle client code (owner: vehicle controller): `LightbarController` using `frameAt`, pattern id from
  the loadout (`src/shared/Config/Customization.luau`), spill lights, glow sprites, wet streak sources.
- [ ] `src/shared/Vehicle/VehicleBuilder.luau`: lightbar model from contract `LightbarMount`; segment
  parts named `L1..Ln`, `R1..Rn`, `W1..Wn`.
- [ ] Settings: "Reduce flashing" toggle in `ProfileTemplate` settings.
