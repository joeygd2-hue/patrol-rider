---
tags: [external-vault, digest, level-design, lighting, composition, local-only]
source: https://book.leveldesignbook.com/
license: CC BY-NC-SA 4.0 (source not committed; this digest is our own summary)
created: 2026-12-22
---
# Digest: The Level Design Book (local-only source)

Our own-words summary of Robert Yang's *Level Design Book*. Its licence (CC BY-NC-SA 4.0) does not allow the text into this public repository, so the 65 pages are only in the git-ignored `research/vaults/level-design-book/pages/` (file names like `process__lighting__darkness.md`) and online. See [[Local-only - The Level Design Book]]. Links below go to the web pages. The book is written for 3D levels in general; *PATROLRIDER* lines map each idea to our city and highway.

## Night lighting that stays playable

1. **"Feel dark, don't be dark."** Games follow film's convention: make the night look dark through contrast, colour and specular highlights while keeping the image bright enough to read. Pitch-black accuracy just frustrates players. [Lighting for darkness](https://book.leveldesignbook.com/process/lighting/darkness). *PATROLRIDER:* the road, the suspect car and junctions must always be readable at night.
2. **Moonlight is blue-ish in games** (white in reality); use dim, shadowless, soft blue fill lights; let *some* shadows fall to true black so the full range is used, and use directional ambient instead of one flat ambient everywhere (same page). Our first build's single flat grey ambient is exactly the anti-pattern.
3. **Do not darken the night with dark textures.** Keep albedo in the midtones and let lights create darkness; dark textures look bad when relit and force lights to overbright ranges. The book's general lighting page puts main diffuse textures at 50 to 100% brightness. [Lighting](https://book.leveldesignbook.com/process/lighting). Agrees with Filament's sRGB 50 to 240 range ([[Digest - Filament PBR Docs]]).
4. **Rim light silhouettes; dark subjects against a brighter horizon.** Their Overwatch 2 example: the night map is actually fairly bright; characters read as darker silhouettes against a lighter sky. [Lighting for darkness](https://book.leveldesignbook.com/process/lighting/darkness). *PATROLRIDER:* keep the sky near the horizon a bit lighter than the skyline so buildings and cars read as shapes; city glow helps.
5. **Avoid plain blue/orange ("blorange")**; add a third colour (purple, yellow) or shift the hues (same page). See our palette in [[25 - Colour Script and Palette]]; police red/blue lights already add accents.
6. **Light in four passes:** global (sky, ambient, atmosphere, emissive key lights), then wayfinding lights on the critical path, then gameplay lights, then detail/mood, and stop tweaking early. Build a hierarchy: important exits get more important-looking light. [Lighting](https://book.leveldesignbook.com/process/lighting). *PATROLRIDER:* global → highway on-ramps and junctions → pursuit hot spots → decoration.
7. **Every light needs a fixture.** A light with no visible cause looks odd; a single fixture can motivate many invisible lights (their example: 2 fixtures, 11+ lights). Same page. *PATROLRIDER:* every `PointLight`/`SpotLight` sits in a visible lamp, sign or window.

## Composition, landmarks and wayfinding

8. **Spatial composition over screenshot composition.** Contrast masses by height, density, orientation and shape (a round thing among boxes, a tower among low blocks). [Composition](https://book.leveldesignbook.com/process/blockout/massing/composition). *PATROLRIDER:* each district needs one tall or oddly shaped landmark visible from the highway.
9. **Landmarks must be useful**, i.e. help orientation during play, not just decorate the skybox (same page).
10. **Sightlines, not "leading lines".** Open views toward the next space work; converging set dressing meant to subconsciously steer players mostly fails in playtests (same page). *PATROLRIDER:* keep long views down the highway and toward the city centre open.
11. **Wayfinding aids have different certainty.** The book rates them roughly: subtle cues (sound, details) 1 to 20%; lighting/colour, signage, sightlines 35 to 60%; dynamic world UI such as a glowing GPS route about 92%; always-on HUD objective markers about 97%; hard barriers about 98%. [Wayfinding](https://book.leveldesignbook.com/process/blockout/wayfinding). *PATROLRIDER:* a pursuit needs the high-certainty tools (HUD marker, minimap route), with lighting and signs as support.

## Map edges and terrain

12. **Landscape follows nature's logic**: water curves around obstacles, vegetation holds slopes, elevation changes wind and biome. Work in order: terrain layout, blockout, metrics, art pass. [Landscape](https://book.leveldesignbook.com/process/blockout/massing/landscape). *PATROLRIDER:* hills and treelines at the map edge should look eroded and natural, not like walls.
13. **Path types** like ledge paths (open on one side) and cuttings (enclosed on both) give contrast between open views and enclosure (same page). *PATROLRIDER:* alternate highway stretches with open views and stretches in cuttings or between sound walls.

## Kits, texturing and performance

14. **Stress-test a modular kit before the art pass**: do not stop at the ideal case; run the book's loopback test (illustrated there with a diagram), the stack test (multi-level builds: floors need real thickness, not paper-thin) and the gap test (enough glue pieces for off-angle joins, essential for tunnels); check collision so nothing gets stuck. [Modular kit design](https://book.leveldesignbook.com/process/blockout/metrics/modular). *PATROLRIDER:* bridge, ramp and sound-wall pieces in `Build/Kit.luau`.
15. **Texture scale must be believable** (no brick texture on a 2 cm wall); gather a palette before texturing; use trims and trim sheets. [Texturing](https://book.leveldesignbook.com/process/env-art/texturing).
16. **Draw-call budgets per device class** (approximate): old phones 50 to 100; modern phones 100 to 400; low-spec desktop 500 to 1000; mid-spec desktop about 2000; high-end desktop about 5000. Reduce with batching (merge) or instancing (repeat identical meshes; ideal for modular kits). [Optimization](https://book.leveldesignbook.com/process/env-art/optimization). *PATROLRIDER:* phones are our floor; repeat identical meshes rather than building unique ones.
