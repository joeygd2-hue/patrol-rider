---
tags: [graphics, neon, emissive, bloom]
source-types: [official-docs, own-analysis]
licence: own words; emissive property semantics from Roblox Creator Docs (CC BY 4.0)
---
# 08 — Emissive surfaces, Neon and glow

> **Takeaway:** There are three ways to make something glow: (1) `Material = Neon` (whole part,
> self-lit, blooms; code-only), (2) `EmissiveMaskContent` + `EmissiveStrength` + `EmissiveTint` on
> `SurfaceAppearance`, `MaterialVariant` or `Decal`/`Texture` (masked glow; needs an image),
> (3) `SurfaceGui`/`BillboardGui` with `LightInfluence = 0` and `Brightness` > 1 (text and screens).
> None of them illuminate surroundings — add lights (note 07). Colour and size discipline make glow
> look expensive: small, saturated cores; white-hot centres; never large neon slabs.

## Sources

- Roblox Creator Docs: *PBR textures → Emissive mask* (`EmissiveStrength` 50 %/100 %, `EmissiveTint`),
  *Create neon signs* (black backboard + `Neon` border + Neon text; Color (170,0,0)) —
  `../Sources/Materials/` (CC BY 4.0).
- API reference `Decal.EmissiveStrength`: default 1, negative treated as 0, 0 turns glow off; very large
  values clamp to white (verified in the cloned reference; scriptable, security None).
- Type defs: `Decal`/`Texture`/`SurfaceAppearance`/`MaterialVariant` all have `EmissiveMaskContent`,
  `EmissiveStrength`, `EmissiveTint`; `SurfaceGui.LightInfluence`, `SurfaceGui.Brightness`.

## How Neon behaves (practical)

- Neon renders the part colour at high intensity, ignores lighting, and blooms above
  `BloomEffect.Threshold`. Its apparent brightness follows `Color` value: (255,180,90) blooms strongly;
  (120,90,50) glows faintly — use dark neon for "off but lit" states and dim reflectors.
- Neon on a large surface reads as a flat colour card (no detail). Keep neon areas thin (≤ 0.5 stud
  in one dimension) or small, and frame them with dark geometry (housing, bezel, backboard).
- Transparency on Neon (0.2–0.6) makes a softer glow and a halo-like look — but partial transparency
  costs overdraw; use sparingly.
- Bloom is screen-space: a tiny neon element far away still blooms → great for distant lamps,
  beacons, tail lights.

## Recipes

| Element | Geometry | Colour (on / off) |
|---|---|---|
| Sodium highway lamp | 1.6 × 0.35 × 3.2 Neon lens under a 1.8 × 0.5 × 3.4 dark metal housing | (255,176,92) / (70,70,72) SmoothPlastic |
| LED street lamp | 0.8 × 0.2 × 2.6 lens | (236,242,255) |
| Traffic signal lamp | Cylinder/ball 1.0 diameter, recessed 0.2 in a black visor | R (255,40,25)/(60,14,10); Y (255,176,30)/(64,46,12); G (40,255,150)/(10,56,36) |
| Lit window | inner panel set 0.3 studs behind the facade plane | warm (255,214,150), cool (205,225,255), TV-blue (150,170,255) 5 % |
| Shop sign band | 0.6-stud neon letters/tube on dark backboard, not a full neon box | saturated hues (255,60,90), (60,200,255), (255,200,60) |
| Aviation beacon | 0.6 ball on mast top | (255,40,30), blink 1 Hz |
| Raised pavement marker (cat's eye) | 0.5 × 0.15 × 0.35 | white (150,150,140), amber (160,110,30) on the median edge |
| Tail light LED bar | 0.15-stud tall strip across the rear | (255,30,20) / off (90,10,10) |

## Snippet — SurfaceGui that glows (screens, gantry signs, dashboards)

```lua
local gui = Instance.new("SurfaceGui")
gui.Face = Enum.NormalId.Back
gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
gui.PixelsPerStud = 24
gui.LightInfluence = 0   -- self-lit
gui.Brightness = 2.5     -- >1 so it blooms at night (0..1000 per research/05 §11.8)
gui.MaxDistance = 600
gui.Parent = signPart
```

## Procedure

1. Decide the emissive hierarchy per scene (what should be brightest): signals & emergency lights >
   vehicle lights > lamps > signs > windows.
2. Assign colour values in that order; check at night with Bloom Threshold 0.95.
3. Add a dark frame around each emitter (bezel/visor/housing) — the contrast does half the work.
4. Pair key emitters with lights (lamps, tunnel strips, lightbars, brake lights).

## Common mistakes

- Whole sign boxes/bands in Neon (current `SignBand`): reads as a flat coloured stripe.
- Window bands as one continuous neon ribbon around the building (current) — reads as a stripe, not
  windows; break into cells and vary lit/unlit (note 13).
- Pure white neon everywhere: no colour story; use warm/cool families (note 25).
- Expecting Neon to light the road or car body.
- SurfaceGui text with `LightInfluence = 1` at night: invisible.

## Apply to PATROLRIDER

- [ ] `src/shared/World/Build/Buildings.luau` `commercial()`: replace full neon `SignBand` with a dark
  backboard + 2–4 neon letters/tubes (thin parts) per facade; `windowBand()` → cell windows (note 13).
- [ ] `src/client/Controllers/EnvironmentController.luau` `applySignal()`: off colours to the darker
  values above; add a black visor part in `StreetFurniture.trafficLightJobs`.
- [ ] `src/shared/World/Build/Kit.luau` `Kit.text()`: `Brightness = 1.5` → 2.5 for gantry signs at
  night, `FontFace = Font.fromName("HighwayGothic")` instead of `Enum.Font.GothamBold` (no Gotham family
  file ships — research/05 §11.3).
- [ ] Add cat's eyes along lane lines every 80 studs (note 12) — very cheap, huge night payoff.
