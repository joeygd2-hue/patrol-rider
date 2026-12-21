---
tags: [graphics, reference, look-targets]
---
# Reference targets — what makes Ghost Driver and Night Rider look good

Frames examined (all under `research/media/`, captured from public game pages and trailers):

- `ghostdriver/trailer_sheet1.jpg`, `trailer_sheet2.jpg`, `trailer_sheet3.jpg`, `trailer_sheet4.jpg`,
  `thumb1.jpg`
- `nightrider/trailer_sheet1.jpg`, `trailer_sheet2.jpg`, `trailer_sheet3.jpg`, `trailer_t0175.jpg`,
  `gamepage.jpg`
- `midnightchasers/thumbs_sheet.jpg` (thumbnail key art — painted/rendered marketing images, **not**
  in-game; useful only as a target for our own store art)

Colour values are estimates read by eye from compressed video frames (±10–15 per channel); distances
are estimates from perspective. They are targets to tune toward in Studio, not measurements.

## Ghost Driver (sheets 1–4, thumb1)

| Aspect | Observation | Measurable target for PATROLRIDER |
|---|---|---|
| Time of day | Hero shots at **golden hour/sunset**: sun ~5° above horizon, top-centre; also overcast daylight (sheet 3 row 3) and a night cockpit sequence. | Golden-hour keyframe ≈ clock 16.8–18.2 (note 03), lasts ≥ 4 real minutes per day. |
| Sky | **Custom skybox**: dramatic orange→pink→purple cloudscape with dark storm clouds overhead; bright sun disc with glare. Not achievable with built-in sky + `Clouds` alone. | Track B: CC0 sunset HDRI → cubemap. Code-only: Clouds Cover 0.65–0.7, Color (255,170–224,150–196), Atmosphere Glare 0.6–0.9, Decay purple (90–120,70–92,120–128). |
| Fog / atmosphere | Light warm haze; distant towers lose contrast but keep silhouettes (moderate Offset). | Atmosphere Density ~0.3, Offset ~0.2–0.25, Haze 1.5–2.0, Color sampled from sky horizon. |
| Bloom | Moderate: sun, tail lights, headlights, chrome edges glow; no smearing of concrete. | Bloom Threshold ~1.4–1.7 at golden hour, Intensity 0.5–0.8. |
| Road | Smooth dark-grey asphalt with **visible wet sheen** in overcast shots (sheet 3 row 3: reflections of cars), light grain; white dashed lane lines, solid edge lines; tyre-darkened lanes. | Asphalt (52,54,58), MaterialVariant with low roughness when wet (note 09); dashes 11/33 (note 12). |
| Barriers & rails | **Blue W-beam guardrail** on the left (strong accent colour), concrete median with **green-painted elements on top**, chevron warning signs (black/white) on curves, overpass concrete piers. | Guardrail accent (50,90,160) option; F-shape median; chevrons on the four corner sweepers. |
| Buildings | Office blocks with **dense horizontal window grids** (texture), glass towers with vertical mullions, mixed heights, a few landmark towers; trees in front. Buildings are close to the highway (urban canyon). | Facade atlas (note 13) or spandrel bands every floor; height variety 14–420; towers along sightlines. |
| Vegetation | Leafy broadleaf trees (mesh) at the verge and between buildings; roadside grass. | Tree clumps 30–150 studs from the rail (note 15). |
| Traffic & cars | Detailed modern car meshes (real-car likenesses — we must stay original), glossy paint, LED tail graphics with bloom, motion-blurred wheels; heavy same-direction traffic. | Mesh cars per contract; tail LED strips; realistic traffic colour mix (note 17). |
| Camera | Low chase camera ~1.1 car-heights, car ~25–30 % of frame width, wide FOV; strong motion blur (video capture). | FOV 70→88 with speed, distance 15→17.5 (note 28). |
| Grading | Warm, slightly high contrast; filmic. | CC Contrast 0.12–0.14, Saturation +0.1, Tint (255,236,220) at golden hour. |
| Interior (night) | Dark cabin, starlight headliner, blue ambient strips, digital cluster and centre screen glowing. | Note 18. |
| UI/garage | Showroom with bright overhead panel lights, dark topographic floor pattern, stats card (Top Speed, Horsepower, Drivetrain, 0–60) and a green BUY button; customisation menus with icon grids. | Note 24 tokens. |

## Night Rider (sheets 1–3, t0175, gamepage)

| Aspect | Observation | Measurable target |
|---|---|---|
| Time of day | **Night / blue hour**, permanently (in-game clock overlay reads 23:47). | Night-first: start at 21 h, long night (note 03 warp). |
| Sky & fog | Overcast **slate-blue sky ≈ (80,92,125)** fading into the same-coloured fog; visibility ~600–900 studs; tree masses dissolve to blue silhouettes. | NIGHT preset: OutdoorAmbient (52,62,88), Atmosphere Color (78,90,120), Density 0.36–0.45, Haze 1.8–2.4, Offset 0.05 (note 02). |
| Road | Mid-dark grey asphalt with **strong grain texture** (looks like a high-contrast noise texture or the built-in Asphalt material close-up), dashed white lane lines, **solid yellow left edge line**, white right edge line; some rain streaks. | Built-in Asphalt reads well close-up; keep markings high contrast: white (222,222,214), yellow (226,180,40). |
| Lighting | Tall poles with **double-arm lamps over the road**, lamps appear as small bright pinpoints with halos; road lit only lightly. | Median double-arm poles 36 studs, spacing 180, Neon pinpoint + bloom threshold 0.95 (notes 07, 12). |
| Tunnels | **Orange sodium strip lamps** along both upper corners, dense enough to streak; strong orange cast on road and vehicle; dark ceiling. | Two lamp lines every 12 studs, colour (255,160,70), Ambient ≤ (24,24,34) (note 14). |
| Signage | Green overhead gantry: "GAS • FOOD / EXIT 4 / 1/4 MILE" in a highway font, white border; signs read clearly at night. | Gantry spec in note 12; HighwayGothic; self-lit SurfaceGui Brightness 2.5. |
| Barriers | Concrete median barrier (tall, smooth), steel guardrail on the right, overpasses. | F-shape median + W-beam rail (note 12). |
| Vegetation | Dense, large broadleaf tree masses on both sides — the main silhouette element. | Tree clumps (note 15). |
| Vehicles | Simple traffic models (pickup, SUV, semi with trailer) but with **bright headlights (flare/bloom)** and red tails; player bike has a neon underglow (red) that lights the road. | Headlight glow sprites + bloom; underglow = `PointLight` under the car (Range 10–14) — a customisation item. |
| Weather | Light rain streaks, misty. | Rain preset (note 16). |
| Camera | Low first-person handlebar view with very wide FOV; also chase. | Cockpit FOV 75–85. |
| Garage | Dark workshop, red lifts, neon accents, coloured underglow on the bike, stats panel with bars and "BUY" CTA. | Note 24. |
| Key art | Night city with neon signs in pink/blue, wet road reflecting neon (purple puddle reflections). | Our showroom/key art: wet streak pool + neon signs. |

## Ten measurable targets for our scene (summary)

1. Night sky/fog one colour family around (78,90,120); no visible horizon band.
2. Lane lines visible ≥ 300 studs ahead at night without headlights; dashes 11/33.
3. Only emitters bloom at night (Threshold ≈ 0.95); concrete never blooms by day (Threshold ≥ 1.8).
4. Sodium highway lamps as pinpoints every 180 studs on 36-stud double-arm median poles.
5. Tunnels switch to orange with near-continuous lamp streaks (12-stud spacing).
6. Building facades show floor rhythm by day and lit window grids at night (25–55 % lit).
7. Trees/hills form silhouettes along ≥ 60 % of the highway length.
8. Wet state: darker road + light streaks under every lamp and tail light within 250 studs.
9. Golden hour lasts ≥ 4 minutes per in-game day with warm key / purple shadows.
10. Chase camera FOV 70→88 with speed; car occupies ~25–30 % of frame width.

## What cannot reach reference quality without uploaded assets

- Ghost Driver's **sunset skybox** (needs six uploaded images).
- **Detailed cars** (need Blender meshes + PBR maps).
- **Textured facades and asphalt** at reference fidelity (needs images; EditableImage is a partial,
  toggle-gated substitute).
- **Tree meshes** with real foliage silhouettes (part-built trees are a stylised approximation).
