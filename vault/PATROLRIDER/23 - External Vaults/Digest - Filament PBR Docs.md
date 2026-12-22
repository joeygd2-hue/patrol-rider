---
tags: [external-vault, digest, pbr, materials, lighting]
source: https://google.github.io/filament/Filament.html
license: Apache-2.0
created: 2026-12-22
---
# Digest: Filament PBR Docs (Google)

Our summary of the two expert documents in [[23 - External Vaults/Filament PBR Docs (Google)/SOURCE|Filament PBR Docs]]: [[23 - External Vaults/Filament PBR Docs (Google)/Physically Based Rendering in Filament|Physically Based Rendering in Filament]] (theory) and [[23 - External Vaults/Filament PBR Docs (Google)/Filament Materials Guide|Filament Materials Guide]] (artist parameters). Filament is Google's real-time renderer; its rules are engine-neutral and apply directly to Roblox `SurfaceAppearance` maps and `MaterialVariant`s. Section names are given so you can search the long files.

## Base colour, metalness, roughness

1. **Non-metal base colour in sRGB 50 to 240** (strict) or 30 to 240 (tolerant). Nothing in nature is pure black or pure white as an albedo. (PBR doc, section "Parameterization", artist guidelines.) *PATROLRIDER:* the darkest asphalt and tyres stay at or above about 30 to 50 sRGB; measured values in [[Digest - Physically Based]] (fresh asphalt 58,57,56; tyre 42,42,42).
2. **Metal base colour luminosity 67 to 100% (sRGB 170 to 255)**; dirty or oxidised metal goes lower (same section). Chrome trim, wheel rims and guard rails.
3. **Metallic is 0 or 1**; in-between values are only for transitions (dirt over metal, masks). Same section; the Materials Guide repeats it.
4. **Measured metal colours** (sRGB): silver (0.97, 0.96, 0.91), aluminium (0.91, 0.92, 0.92), iron (0.77, 0.78, 0.78), titanium (0.76, 0.73, 0.69), copper (0.97, 0.74, 0.62), gold (1.00, 0.85, 0.57). Table "fNormalMetals". *PATROLRIDER:* aluminium for barriers and sign frames, iron for weathered poles.
5. **Dielectric reflectance is about 4%** (IOR 1.5) for most non-metals: plastics and glass 4 to 5%, fabric 4 to 5.6%, liquids 2 to 4%. Use 4% (reflectance 0.5 linear, 127 sRGB) when unsure and never below 2% (90 sRGB). Sections "Reflectance remapping" and the artist guidelines after it. *Roblox:* there is no reflectance map; it is fixed internally, so only roughness and metalness control shine.
6. **Roughness is perceptual**: in Filament the artist value is squared before shading, so the slider feels even to the eye; whatever the engine, tune by eye in small steps. Section "Roughness remapping and clamping"; Frostbite clamps roughness to about 0.045 to avoid specular aliasing on tiny highlights. *PATROLRIDER:* do not use roughness 0 on world surfaces viewed at speed; it sparkles.
7. **Car paint is a two-layer material (clear coat over a base).** Filament adds a second specular lobe with its own roughness; `clearCoat` should be 0 or 1. Materials Guide, section "Clear coat". *Roblox:* SurfaceAppearance has no clear-coat channel; our workaround (roughness about 0.15 to 0.25 for glossy paint, metalness 0) is in [[11 - PBR SurfaceAppearance Workflow]].
8. **Emissive is light, measured in nits, and meant for an HDR pipeline with bloom** (Materials Guide, section "Emissive"). *Roblox:* `Neon` and the SurfaceAppearance emissive mask; pair with `BloomEffect` so only emissive parts glow ([[08 - Emissive Surfaces, Neon and Glow]]).

## Light, exposure and colour temperature

9. **Use physical ratios between lights.** Measured illuminance: direct sun 100,000 lux at 10 am and 105,000 at noon, sun plus sky 120,000 to 130,000 lux, a full moon about 1 lux (PBR doc, section "Directional lights", table "sunSkyIlluminance"). Even without physical units in Roblox, keep the ratio sun ≫ street light ≫ window glow.
10. **Exposure is one number (EV100)**; +1 EV doubles brightness (section "Physically based camera"). *Roblox:* `Lighting.ExposureCompensation` is a stop-based bias (+1 = twice as bright per the LihFolk note); adjust it once per time-of-day preset instead of raising every light.
11. **Colour temperatures of real light sources** (section "Color temperature" table): candle 1,850 to 1,930 K; sunrise/sunset 2,000 to 3,000 K; household tungsten 2,500 to 2,900 K; fluorescent 3,200 to 3,700 K; noon sun 5,000 to 5,400 K; daylight 5,500 to 6,500 K; overcast sky 6,000 to 7,500 K; outdoor shade 7,000 to 8,000 K. *PATROLRIDER:* night ambient and shadows lean cool (7,000 K+ look), street lights warm, headlights near daylight; the table's hex swatches are ready colours.
12. **Separate light colour from intensity** and specify colour as temperature where possible (section "Lights parameterization"). *PATROLRIDER:* keep a temperature-to-`Color3` table in config instead of hand-picked RGB per light.
13. **Luminous efficacy**: incandescent 14 to 35 lm/W, LED 28 to 100 lm/W, fluorescent 60 to 100 lm/W (section "Units", luminous efficacy table). Useful when matching real lamp brightness from packaging.

## Reading the images

14. The documents include comparison renders for every parameter (roughness ramps, metal vs dielectric, clear coat on and off, anisotropy, sheen) in `images/`. Use them as a visual target when tuning MaterialVariants in Studio.
