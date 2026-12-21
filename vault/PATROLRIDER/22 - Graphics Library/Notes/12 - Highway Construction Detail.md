---
tags: [graphics, roads, highway, markings, barriers, signage]
source-types: [own-analysis, community, reference-frames]
licence: own words; real-world dimensions are general engineering knowledge (US MUTCD/AASHTO-style values, converted at 1 stud = 0.28 m) — verify against a standard before treating as authoritative
---
# 12 — Highway construction detail (markings, barriers, joints, signage, gantries)

> **Takeaway:** The road is 60 % of every frame in a driving game. What makes the reference highways
> read as "real" is **rhythm and correct proportions**: dashed lane lines (the strongest speed cue),
> a sloped concrete median barrier, a W-beam guardrail on posts, tall lamp poles at a steady cadence,
> overhead sign gantries, shoulder colour change, rumble/expansion detail and cat's eyes at night.
> PATROLRIDER currently draws continuous lane lines and solid-wall rails — fixing that is the cheapest
> big upgrade in the whole plan.

## Sources

- Reference frames: Ghost Driver `trailer_sheet1/3/4.jpg` (blue guardrail, concrete median with green
  top, chevron signs, overpasses, tall poles), Night Rider `trailer_sheet1.jpg` (dashed white lines, solid
  yellow left edge, green gantry sign "GAS • FOOD EXIT 4 1/4 MILE", concrete barrier, guardrail).
- DevForum (community, own words): markings that are too thick look unrealistic; white edge lines on
  shoulders, yellow separates directions; PBR + reference photos; overhanging signs; keep road triangle
  counts low — https://devforum.roblox.com/t/how-do-i-improve-this-road/1504274 ,
  https://devforum.roblox.com/t/best-way-to-make-good-highway-signs/495722 ,
  https://devforum.roblox.com/t/help-with-making-road-realistic/2080970
- `docs/reports/world.md` (current geometry and part counts).

## Real-world dimensions → studs (1 stud = 0.28 m)

| Element | Real | Studs | Current PATROLRIDER |
|---|---|---|---|
| Lane width | 3.6 m | 12.9 | 14 (fine — slightly generous for 200 mph) |
| Lane line width | 10–15 cm | 0.36–0.54 | 0.45 ✓ |
| Edge line width | 15–20 cm | 0.55–0.7 | 0.6 ✓ |
| Lane line dash / gap (US) | 3 m / 9 m | 10.9 / 32.7 | **continuous** ✗ |
| Concrete median barrier (New Jersey/F-shape) height | 81 cm | 2.9 | 4.2 tall, 0.9 wide box ✗ |
| — base width / top width | 61 cm / 15 cm | 2.2 / 0.55 | |
| W-beam guardrail: rail centre height | ~0.7 m | 2.5 | solid 3.2-tall slab ✗ |
| — rail depth / height | 8 cm / 31 cm | 0.3 / 1.1 | |
| — post spacing | 1.9 m | 6.8 (use 13.6 = every 2nd for budget) | none |
| Highway lamp pole height | 10–14 m | 36–50 | 24 |
| Lamp spacing | 40–70 m | 140–250 | 180 ✓ |
| Overhead sign clearance | ≥ 5.2 m | ≥ 18.6 | gantry height ok |
| Gantry sign panel | ~3.6 × 7 m | 13 × 25 | 36 × 10 (too wide/short) |
| Expansion joint (bridge) | 5–10 cm steel strip | 0.3 | none |
| Rumble strip on shoulder | 30 cm wide bands | 1.1 | none |
| Raised pavement marker spacing | 12–24 m | 43–86 | none |

## Build recipes (parts only, code-only)

**Dashed lane lines.** Replace each continuous separator with dashes: length 11, gap 33 (period 44).
Highway loop ≈ 42,000 studs × 3 separators × 2 carriageways / 44 ≈ **5,700 parts** (replacing ~1,300
strips: +4,400 parts; budget 25,000 vs. 16,117 today → OK). Merge consecutive dashes on curves per run
as today. Keep edge lines continuous. Name `LaneDash`, `CastShadow false`, `CanQuery false`.

**Speed cue bonus:** the dash period sets the flicker rate: at 200 mph (319 studs/s) a 44-stud period
gives ~7 dashes/s — a strong, readable speed sensation. Don't go shorter than 30 (strobing on 30 fps
phones).

**Median barrier (F-shape approximation, 4 parts per run-segment, each side builds half):**

```lua
-- along the median line a→b; offsets are from the barrier centre line
local H = 2.9
kit:slab("Barriers", a, b, 2.2, 0.25, { color = C.Concrete, material = Enum.Material.Concrete, collide = true, lateral = l, raise = 0.25 })          -- foot
kit:slab("Barriers", a, b, 1.5, 0.9,  { color = C.Concrete, material = Enum.Material.Concrete, collide = true, lateral = l, raise = 1.15 })           -- lower slope (approximated)
kit:slab("Barriers", a, b, 0.6, 1.75, { color = C.Concrete, material = Enum.Material.Concrete, collide = true, lateral = l, raise = H, shadow = true }) -- stem
kit:slab("Barriers", a, b, 2.25, 0.12,{ color = Color3.fromRGB(128,126,122), material = Enum.Material.Concrete, lateral = l, raise = 0.12 })          -- grime base strip
```

True slopes: two `WedgePart`s per side per segment (orientation convention UNVERIFIED — research/05 §17
item 13; verify once, wrap in one helper). Add a **glare screen** on top on straights (Ghost Driver's
green elements): 0.15-wide `Metal` fins (40,110,70), 1.2 tall, every 2 studs — expensive; instead use
one continuous 0.1-wide panel (Transparency 0) of the same colour, 1.2 tall.

**Guardrail:** rail = slab 0.3 × 1.1 at raise 3.0 (`Metal`, (150,156,162)); second thin slab
0.35 × 0.2 at raise 2.45 as the W-beam's lower lip shadow (darker (110,114,118)); posts 0.5 × 2.6 × 0.5
every 13.6 studs (`Metal` (110,114,118)), only on segments the player can see closely (outer edge of
straights and curves). Cost: ~84,000 studs of rail / 13.6 ≈ 6,200 posts — too many for all; use posts on
curves and bridges only (~2,000), or render posts client-side from a pool (note 27).

**Shoulder:** a separate slab with colour (66,66,68) between edge line and rail, plus **rumble bands**:
1.1 × 0.06 × 0.6 dark strips every 2.2 studs only on the 400 studs before each exit (cost ~3,000 parts
total — optional).

**Cat's eyes (raised markers):** 0.5 × 0.12 × 0.35 Neon, white (150,150,140) on lane lines every 88
studs (every 2nd dash gap), amber (160,110,30) along the median edge. ~3,000 parts; at night they
create the classic converging dotted lines. Day: same parts, `SmoothPlastic` (switch with lights).

**Expansion joints on bridges:** at each deck end and every 300 studs: 0.3-wide `Metal` strip across all
lanes (raise 0.02) + 0.3-wide dark gap strip next to it. Tiny count, adds "built" detail and an audible
cue (audio team: thump sound).

**Lamp poles:** move to the median: one pole, double arm (reach 9 each side), height 36, heads at
36 − 0.5. Halves pole count vs. both sides, matches reference highways, frees the outer verge for trees.

**Overhead gantries (every interchange, 1,300 and 400 studs before the exit):** two `Metal` truss legs
(1.4 × H × 1.4) outside the shoulders, a solid 1.6 × 2.4 beam (a see-through truss would need many
parts or a mesh — leave it to the track-B road kit), sign panels 25 × 13 green (0,105,62) with a 0.4 white
border inset (a second slab 0.05 in front, slightly smaller, white; then the green face 0.4 smaller) —
the border is what makes a sign look official. Text: `Kit.text` with `FontFace` HighwayGothic, white,
self-lit `Brightness` 2.5 at night (retroreflective look). Add exit-number tab on top-right (5 × 3.5).
Two small flood `SpotLight`s per panel at night (note 07).

**Chevron curve signs (Ghost Driver):** on the outside of the four corner sweepers, every 60 studs,
2.5 × 3 panels, black with yellow chevrons → can be done with a SurfaceGui (`TextLabel` "›" in
`BuilderSans` ExtraBold, yellow) without uploads.

## Procedure

1. Implement dashes + cat's eyes first (largest impact per part).
2. Barrier profile and guardrail rail/post split.
3. Median lamp poles and gantry upgrade.
4. Drive the loop at 200 mph; watch for strobing dashes, z-fighting (raise markings 0.04 ✓), seams.

## Common mistakes

- Continuous lane lines (kills speed perception) — **current state**.
- Barriers/rails as flat boxes: read as walls; the sloped base + shadow line is what reads as concrete
  barrier.
- Pure white markings blooming at day; neon cat's eyes too bright (keep colour value ≤ 160).
- Signs without a border, with default fonts, or lit by scene light at night (unreadable).
- Z-fighting markings (always raise ≥ 0.03 above the road top).

## Apply to PATROLRIDER

- [ ] `src/shared/World/Build/Roads.luau` `highwayRoad()`: `line()` for `k = 1, lanes - 1` → dashed
  helper (11 on / 33 off) ; median barrier → profile above; guardrail slab → rail + posts; add
  shoulder slab, cat's eyes, bridge expansion joints (`elevated` runs).
- [ ] `src/shared/World/Props/StreetFurniture.luau` `lightJobs()`: highway poles to the median, height
  24 → 36, double arm; `signJobs()`: panel 36 × 10 → 25 × 13 with border and exit tab.
- [ ] `src/shared/World/Build/Kit.luau` `Kit.text()`: `label.Font = Enum.Font.GothamBold` →
  `label.FontFace = Font.fromName("HighwayGothic")` (no Gotham family file ships).
- [ ] `src/shared/Config/WorldConfig.luau`: add `Markings = { dash = 11, gap = 33, catsEyeEvery = 88 }`,
  `Build.streetLightHeight = 36`.
- [ ] Update `docs/reports/world.md` part budget after the change.
