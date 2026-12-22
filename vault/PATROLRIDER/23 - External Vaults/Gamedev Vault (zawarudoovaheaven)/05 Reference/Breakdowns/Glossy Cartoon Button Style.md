---
tags: [reference, roblox, ui, style]
created: 2026-11-14
updated: 2026-11-14
---
# Glossy Cartoon Button Style

## The screenshot buttons
- Shapes: rounded rectangles, **thick black outline** (about 3–4 px at 1080p → `UIStroke` Thickness 3, black, `ApplyStrokeMode.Border`).
- Colours: **green** = good/confirm (Equip Best), **red** = danger (Delete Mode), **grey** = neutral (Filter). Each has a light top and darker bottom (`UIGradient` rotation 90, light → base).
- **Text:** white, bold rounded font (Fredoka One / Luckiest Guy feel), **black text stroke** (`UIStroke` on the TextLabel, Thickness 2).
- **Texture:** faint **diagonal light stripes** across the face + a **halftone dot** pattern fading to one corner. Make both as one transparent white PNG overlay (ImageLabel, ImageTransparency ~0.8) so one image serves every colour.
- Inner shine: thin lighter band near the top edge (second frame or gradient key).

## How to build in Roblox
1. `TextButton` (no text) + `UICorner` (0.25 scale) + `UIStroke` (black, 3) + `UIGradient`.
2. Child ImageLabel: stripes + halftone overlay, `ScaleType.Crop`, clipped by its own UICorner.
3. TextLabel on top with `UIStroke` 2.
4. Hover: scale 1.05 with `UIScale`, tween 0.1 s; press: 0.95 + slightly darker gradient.
5. Keep the three colours as tokens (green `#5EDC3B`-ish, red `#F2453D`-ish, grey `#B9B9B9`-ish; pick exact values from the image when building).

## slot_ui_pack.zip (gothic, different style)
14 PNGs: dark brushed-metal slot frames 512×848 (plain + with chains), button plate 360×72 + hover, chains, skull, plus icon, diamond divider, plaque, underline, 512 background tile. Good for a dark/horror inventory; does **not** match the cartoon buttons above. Use 9-slice (`SliceCenter`) on the frame and plate.
