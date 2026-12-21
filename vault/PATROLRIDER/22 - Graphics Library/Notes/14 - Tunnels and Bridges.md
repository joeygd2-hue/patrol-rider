---
tags: [graphics, tunnels, bridges, infrastructure]
source-types: [reference-frames, own-analysis, official-docs]
licence: own words
---
# 14 — Tunnels and bridges

> **Takeaway:** Tunnels are the most cinematic moment in a highway game (Night Rider's best frames):
> a **strong colour switch** (blue night → orange sodium), **converging lamp lines** that strobe past,
> darker `Ambient`, reflective walls and a bright portal on exit. Bridges sell scale through **repeated
> structure** (girders, piers, cables/arches, railings, lamp rhythm) and a view over water.

## Sources

- Reference: `research/media/nightrider/trailer_sheet3.jpg` (row 2: tunnel, orange strip lamps on both
  upper corners, red/orange cast on road and bike, dark ceiling); Ghost Driver overpass frames
  (`trailer_sheet3.jpg` row 3).
- Roblox Creator Docs: *Global lighting* (`Ambient` lights occluded areas), *Light sources*, *Improve
  performance* (shadow/light advice) — `../Sources/` (CC BY 4.0).
- `docs/reports/world.md` (Eastridge and Hollow Hill tunnels: 1,000 studs, warm lamps every 60 studs,
  rock mass on top).

## Tunnel recipe

| Element | Spec |
|---|---|
| Cross-section | road + shoulders, walls 22 tall, **curved/chamfered upper corners**: add a 45° slab (or WedgePart) 4 × 4 along each top corner — the chamfer is where the lamps sit and what makes it read as a tunnel, not a box. |
| Wall finish | lower 6 studs: light tiles — `CeramicTiles` (210,206,196) (reflects the lamps); above: `Concrete` (110,110,108); ceiling dark (50,50,52) with `Metal` fan boxes every 200 studs. |
| Lamps | two continuous dashed lines in the chamfers: Neon (255,160,70) 0.4 × 0.3 × 8 every 12 studs (dash 8 / gap 4 → near-continuous streak at speed); `PointLight` every 5th lamp (Range 34, Brightness 1.8, Color (255,170,90), Shadows false). Night Rider's "streaking orange lines" come from this density. |
| Emergency lay-by lights | small green Neon (40,255,120) exit signs every 150 studs on the wall (0.8 × 0.5). |
| Kerb | 1 stud high walkway each side with a reflective post (white Neon 0.2 × 0.8) every 25 studs. |
| Portal | concrete headwall 4 studs thick, 30 tall, wider than the bore, with the tunnel name plate (SurfaceGui, HighwayGothic); 50-stud **light ramp** zone inside the entrance with brighter lamps (every 6 studs) — real tunnels do this for eye adaptation. |
| Lighting inside | `Ambient` is what lights occluded space: with `Ambient` ≤ (24,24,34) the interior goes dark-orange from the lamps alone. Optionally lerp `ExposureCompensation` +0.3 while the camera is inside (eye adaptation), back over 1.5 s after exit. |
| Sound | (audio) reverb zone — big perceptual win, not graphics. |

Part count: 1,000-stud tunnel × 2 lines × (1,000/12) ≈ 170 lamps per carriageway → 680 for both tunnels
(today 66 lamps every 60). Fine.

### Exposure adaptation snippet (client)

```lua
local inTunnel = false -- set by a cheap test: raycast up 40 studs hits a part named "TunnelRoof"
local target = 0
local function adapt(dt: number, base: number)
	target = if inTunnel then base + 0.3 else base
	local L = game:GetService("Lighting")
	L.ExposureCompensation += (target - L.ExposureCompensation) * math.min(1, dt / 1.5)
end
```

## Bridge recipe

| Element | Spec |
|---|---|
| Deck edge | visible fascia girder: 3-stud-tall `Concrete` (150,150,146) band below the deck edge, darker drip line under it. |
| Piers | hammerhead piers: column 6 × H × 6 + cap 24 × 3 × 6 under the deck (current: plain 6 × 6 columns). Spacing 120 ✓. |
| Railing | concrete parapet 2.9 tall (same F-shape as median) + metal top rail 0.3 tall on 0.3 posts every 8 studs on the river span only. |
| Signature span (river) | one feature structure per bridge: steel arch (12–16 slabs along a parabola, `Metal` painted (200,80,40) or (60,110,170)) with vertical hangers every 20 studs, or two cable-stay pylons 120 tall. Lit at night with `SurfaceLight`s up the pylon (Brightness 1, Range 20). This is a skyline landmark visible for kilometres. |
| Lamps | median poles every 120 on the span (tighter rhythm than land). |
| Expansion joints | at each abutment (note 12). |
| Water | Terrain water: `WaterColor` (26,52,64) night / (40,78,102) day, `WaterReflectance` 0.6, `WaterTransparency` 0.3, `WaterWaveSize` 0.15, `WaterWaveSpeed` 6. Water reflects the sky → the night sky colour matters. |

## Common mistakes

- Tunnels lit by bright blue ambient (no colour switch).
- Sparse tunnel lamps (every 60): at 200 mph they blink instead of streaking.
- Box-section tunnels with no chamfer, no tiles, no portal.
- Bridges with only flat decks on square columns — no fascia, no landmark.
- Water with default colour (too bright) at night.

## Apply to PATROLRIDER

- [ ] `src/shared/World/Build/Roads.luau` `highwayRoad()` tunnel branch: add chamfer slabs, tile band,
  dark ceiling; lamp spacing 60 → 12 (two lines), PointLight every 5th; entrance light ramp;
  name roof parts `TunnelRoof` (for the client test).
- [ ] `Roads.piers()`: hammerhead caps; bridge fascia; river-span feature arch (new `Sites`-style job).
- [ ] `src/shared/World/Build/Roads.luau` `groundJobs()` water: set `workspace.Terrain.WaterColor`,
  `WaterReflectance`, `WaterTransparency`, `WaterWaveSize`, `WaterWaveSpeed` (or in `WorldService`).
- [ ] `src/client/Controllers/EnvironmentController.luau`: tunnel exposure adaptation.
