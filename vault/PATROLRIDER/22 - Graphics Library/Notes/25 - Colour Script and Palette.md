---
tags: [graphics, colour, palette, art-direction]
source-types: [reference-frames, own-analysis]
licence: own words
---
# 25 — Colour script and palette

> **Takeaway:** The look is **"sodium & neon on blue"**: a cool, desaturated world (slate blues,
> concrete greys, dark asphalt) so that the warm and saturated accents — sodium lamps, tail lights,
> emergency red/blue, shop neon — carry all the colour. Keep large surfaces at low saturation
> (≤ 15 %) and mid values; reserve saturation > 60 % for emitters and the player's car.

## Sources

- Reference frames (measured by eye from `research/media/`; values approximate, ±10):
  Night Rider night sky/fog ≈ (80,92,125); trees ≈ (25,35,60); road ≈ (60,62,66) with grain; tunnel
  orange ≈ (255,150,60). Ghost Driver golden hour sky orange (240,150,80) → purple (90,70,110); facades
  cool grey (150,160,175); guardrail blue (40,90,170); barrier top green (40,140,80).
- Notes [[02 - Outdoor Night Scene Recipe]], [[03 - Day, Golden Hour and Dusk Recipes]].

## Palette

| Role | Day RGB | Night RGB (as lit) | Saturation |
|---|---|---|---|
| Asphalt | (52,54,58) | (30,34,44) | ~5 % |
| Lane paint white | (222,222,214) | (170,176,190) | 0–5 % |
| Lane paint yellow | (226,180,40) | (180,150,60) | high (functional) |
| Concrete | (168,166,160) | (80,86,100) | 5 % |
| Metal (galvanised) | (150,156,162) | (70,78,92) | 5 % |
| Guardrail accent (optional, Ghost Driver blue) | (50,90,160) | — | 50 % (one accent only) |
| Sign green | (0,105,62) | self-lit | functional |
| Vegetation | (58,82,50) | (20,30,40) | 25 % |
| Glass towers | (60,78,96) | (20,26,36) + lit cells | 20 % |
| Fog/sky night | — | (78,90,120) | 20 % |
| Sky golden | (255,196,150) / (120,92,128) | — | |
| Sodium lamp | — | (255,176,92) | 64 % |
| LED lamp | — | (236,242,255) | 5 % |
| Window warm / cool | — | (255,214,150) / (205,225,255) | |
| Emergency red / blue | — | (255,30,30) / (40,90,255) | 90 % |
| Tail / brake | — | (200,20,15) / (255,40,30) | 90 % |
| MHP livery | dark navy (20,32,60) + white (235,238,242) + reflective gold stripe (210,170,70) | | |

## Colour-script by moment

| Moment | Dominant | Accent | Grade |
|---|---|---|---|
| First join (HQ, dusk/blue hour) | blue-violet sky, warm windows | red/blue lightbars on the apron | contrast 0.14 |
| Patrol at night | slate blue fog | sodium orange lamps | Tint (222,232,255) |
| Tunnel | orange | white headlights | warm |
| Pursuit | blue night | red/blue flashes dominate | +saturation 0.05 during pursuit |
| Golden hour | orange/purple | cool shadows | Tint (255,238,220) |
| Rain | grey-blue, darker | streaked lights on road | saturation −0.15 |
| Arrest sting | desaturate world −0.4, keep lights | gold UI | 0.6 s |

## Rules

1. Never two saturated large surfaces in one frame.
2. The player's car should be the highest-contrast object in the chase view (livery white panels).
3. Warm vs cool separation: lights warm, ambient cool (night); key warm, shadow cool (golden).
4. Pick colours in HSV: large surfaces S ≤ 0.15, V 0.2–0.65.

## Apply to PATROLRIDER

- [ ] `src/shared/Config/WorldConfig.luau` `Colors` → palette above (plus `SodiumLamp`, `LedLamp`,
  `WindowCool`, `GuardrailAccent`).
- [ ] `src/shared/World/Build/Buildings.luau`: `TOWER_COLORS`, `COMMERCIAL_COLORS`, `HOUSE_COLORS`,
  `SIGN_COLORS` desaturate ~20 %; `SIGN_COLORS` become neon tube colours only.
- [ ] Pursuit/arrest grade hooks in the client effect module (note 06).
