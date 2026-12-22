---
tags: [external-vault, digest, pbr, materials, lighting, colour]
source: https://github.com/AntonPalmqvist/physically-based
license: CC0 1.0
created: 2026-12-22
---
# Digest: Physically Based (measured PBR and light values)

Ready-to-type numbers from [[23 - External Vaults/Physically Based (PBR values)/SOURCE|Physically Based]] (CC0). Full tables: [[23 - External Vaults/Physically Based (PBR values)/Materials Table|Materials Table]] (122 rows) and [[23 - External Vaults/Physically Based (PBR values)/Light Sources Table|Light Sources Table]] (about 120 rows). We converted the database's linear colours to 8-bit sRGB, which is what `Color3.fromRGB` and an albedo texture use. A roughness value r corresponds to a grey of about r x 255 in a `RoughnessMap` (assuming a linear map; confirm in Studio).

Measured values are the honest starting point; a stylised night look may push saturation and brightness afterwards, but start here and change on purpose.

## Road and city surfaces (base colour sRGB, roughness, metalness)

1. **Fresh asphalt**: (58,57,56) #3A3938, roughness 0.5, metal 0. Our road base. Older asphalt is lighter and greyer; the database only has fresh, so lighten by eye for worn lanes.
2. **Concrete**: (189,189,189) #BDBDBD, roughness 0.5. Barriers, bridge decks, kerbs. Much lighter than most people paint it, which is why concrete in our first build looked dead.
3. **Brick**: (140,87,70) #8C5746, roughness 1.0. Older facades.
4. **Grass**: (91,102,57) #5B6639, roughness 0.5. Verges and medians; real grass is darker and less saturated than Roblox's default green.
5. **Sand** (177,167,132), **snow** (237,237,237, roughness 0.5), **charcoal** (39,39,39, roughness 1.0) as limits for very light and very dark surfaces.
6. **Water**: (251,255,255), roughness 0, IOR 1.33. For puddles the colour comes from reflections, not albedo (see [[09 - Wet Roads and Reflections]]).

## Vehicles

7. **Tyre / rubber**: (42,42,42) #2A2A2A, roughness 0.7. Never pure black.
8. **Car paint**: roughness 0, IOR 1.5, tagged acrylic/lacquer/clear coat; the listed colour (89,89,89) is a neutral placeholder, paint colour is a design choice. Roblox has no clear-coat layer, see [[Digest - Filament PBR Docs]] item 7.
9. **Chromium** (211,216,218) metal 1 roughness 0; **aluminium** (245,246,246) metal 1; **anodised black aluminium** (63,63,63) metal 1 roughness 0.3 (black trim, roof racks); **iron** (192,190,187) metal 1.
10. **Glass**: near-white base colour, roughness 0, IOR 1.52: windows get their look from reflection and transparency, not a dark albedo.

## Light colours (sRGB) and intensities

11. **Car headlights**: LED (255,230,208) #FFE6D0, 5,000 to 6,000 K, 2,000 to 5,000 lm; halogen (255,196,134) #FFC486, 3,400 to 4,000 K, 1,000 to 2,000 lm. *PATROLRIDER:* police cars LED white, older civilian cars halogen-warm: instantly varied traffic at night ([[20 - Headlights and Tail Lights]]).
12. **Street light, sodium vapour**: (255,226,0) #FFE200, 2,000 to 140,000 lm (very wide range by lamp size). Pure sodium is very yellow; our suggestion for a modern city: mix in LED street lights near the 4,000 K black-body colour (255,211,165).
13. **Fluorescent tubes** (shop fronts, tunnels, gas station canopies): 2,700 K (255,172,89), 4,000 K (255,211,165), 6,500 K (255,249,254); 500 to 5,000 lm.
14. **Moon, full**: (255,214,170) #FFD6AA, 4,100 K, 0.32 lux (the Filament doc quotes about 1 lux; both say "tiny"); crescent 0.05 lux. **Clear moonless night sky** 0.002 lux. **Sunset sun** (255,168,81) 2,600 K, 3,000 lux; **midday sun** up to 100,000 lux; **clear sky dome** (205,217,255), 10,000 K. Note the measured moon is *warm*: games tint moonlight blue by convention ([[Digest - The Level Design Book]] item 2), a deliberate artistic lie.
15. **Black-body colour ramp** for any temperature (1,000 K to 11,000 K, e.g. 3,000 K = 255,184,109; 5,000 K = 255,230,208; 8,000 K = 227,231,255). Use it to build one temperature-to-colour table in config instead of hand-picked RGB per light.
16. **Candle** (255,129,0), 1,850 K, 13 lm: the floor for tiny warm accents (window candles, signage glow).

## How to use

- Copy a row's sRGB triple into `Color3.fromRGB` for Parts/MaterialVariants or into the albedo when painting textures; roughness into the grey level of the RoughnessMap (SurfaceAppearance or MaterialVariant).
- Keep the ratios: at night, light *colours* separate districts (warm sodium highway vs cool LED downtown), intensities separate importance.
- Data files `materials.json` and `lightsources.json` sit next to the tables (with references per row) if a tool needs them.
