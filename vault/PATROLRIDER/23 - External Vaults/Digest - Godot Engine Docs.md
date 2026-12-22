---
tags: [external-vault, digest, lighting, post-processing, performance]
source: https://docs.godotengine.org/en/stable/
license: CC BY 3.0
created: 2026-12-22
---
# Digest: Godot Engine Docs (rendering, lighting, performance)

Our summary of [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/SOURCE|the copied Godot chapters]] (CC BY 3.0). Godot is a different engine: property names below do **not** exist in Roblox. We use these chapters because they explain the *ideas* behind lighting, post-processing and mobile GPU cost clearly and with screenshots; the right column of each item maps the idea to Roblox and PATROLRIDER.

Prefix for links below: `23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/`.

## Light and exposure

1. **Real-world light units as a sanity check.** Household bulb 600 to 1200 lumens, candle about 13 lm, streetlight about 60,000 lm; direct sun about 100,000 lux, typical room about 50 lux, moonlit ground about 0.1 lux. [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/3d/physical_light_and_camera_units|Physical light and camera units]]. *Roblox:* there are no physical units, but the ratios tell you night must be lit mostly by artificial lights, and that a street light should out-shine a window by a wide margin.
2. **Colour temperature:** 6500 K is white; the clear-day sun 5500 to 6000 K; sunrise/sunset around 1850 K; higher = bluer (same page). *PATROLRIDER:* sodium street lights warm, LED headlights near white, moonlight/ambient cool blue (see [[Digest - Physically Based]] for RGB values).
3. **Tonemapping decides how bright lights roll off.** Linear clips highlights (blown out); Reinhard rolls off but looks dull; Filmic gives better contrast; ACES is high-contrast and desaturates bright values; AgX keeps hue best as colours get brighter. White reference 6.0 to 8.0 for photoreal lighting. [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/3d/environment_and_post_processing|Environment and post-processing]]. *Roblox:* the Lighting style and `ExposureCompensation` play this role; our neon and lightbars need highlight roll-off, not clipping. See [[06 - Post-Processing Stack]].
4. **Glow (bloom) simulates light bleeding past the brightest value the screen can show**; use it on what is truly bright, not everything (same page, section Glow; also [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/3d/high_dynamic_range|High dynamic range]]). *Roblox:* `BloomEffect` Threshold high enough that only neon, lamps and lightbars bloom.
5. **Two fog types, plus two tints.** Depth fog grows with distance; height fog fills everything below (or above) a height; **Sun Scatter** tints fog toward the light colour when looking at the sun; **Aerial Perspective** tints fog with the sky colour so distant geometry melts into the sky (same page, section Fog). *Roblox:* `Atmosphere` Density/Offset (depth), Haze/Glare (sun scatter); low ground haze can be faked with Atmosphere Offset. Hides streaming edges at the map border. See [[04 - Atmosphere and Fog]].

## Light count and shadows

6. **Light limits exist even in modern renderers.** Godot's Mobile renderer: at most 8 omni + 8 spot lights per mesh and 256 + 256 in view; up to 8 directional lights, each extra shadowed one lowers shadow resolution. Past the limit, lights pop as the camera moves. [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/3d/lights_and_shadows|Lights and shadows]]. *Roblox:* similar popping happens on phones when many `PointLight`s overlap; keep the count per street segment small.
7. **Distance fade lights instead of switching them off**: fade over a begin + length distance, then cull (same page, section Light/shadow distance fade). *PATROLRIDER:* fade street-light `Brightness` with distance from the camera on the client rather than toggling, to avoid popping.
8. **Fake bounce light cheaply.** For a sun: a second, shadowless directional light rotated 180 degrees. For a lamp: a child light at the same spot with Range +25 to 50%, Shadows off and 10 to 40% of the energy. [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/3d/global_illumination/faking_global_illumination|Faking global illumination]]. *PATROLRIDER:* under-bridge and tunnel lights, and the warm pool around gas stations.

## Materials

9. **Normal maps must be OpenGL style (X+, Y+, Z+)**; maps made for DirectX-style engines need their Y (green) axis flipped. Leave Specular at 0.5 unless you have a reason. [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/3d/standard_material_3d|Standard Material 3D]]. *Roblox:* SurfaceAppearance also expects OpenGL normal maps.
10. **Decals** project detail (cracks, tyre marks, puddles, oil stains) onto existing surfaces without new geometry. [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/3d/using_decals|Using decals]]. *Roblox:* `Decal`/`Texture` on road parts; keep them few per area (each is extra overdraw).

## Mobile performance

11. **Mobile GPUs are tile-based: overdraw and dense geometry in a small screen area hurt most.** "Don't worry about vertex count on mobile, but avoid concentration of vertices in small parts of the screen"; use a smaller LOD for far-away vehicles and characters. [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/performance/gpu_optimization|GPU optimization]]. *PATROLRIDER:* distant traffic cars and building details are the risk; low-detail LOD for cars beyond a few hundred studs.
12. **Transparent objects cannot be batched by material and are drawn back to front, so use as few as possible.** [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/performance/optimizing_3d_performance|Optimizing 3D performance]]. *Roblox:* Transparency only 0 or 1 on world parts where possible.
13. **Visibility ranges with hysteresis** (Begin/End plus a margin or fade) swap or hide meshes by distance without flicker. [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/3d/visibility_ranges|Visibility ranges]], [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/3d/mesh_lod|Mesh LOD]]. *PATROLRIDER:* any client-side decor culling needs a margin so props do not flicker at the boundary.
14. **Instancing many copies of one mesh** is the cheap way to draw thousands of props. [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/3d/using_multi_mesh_instance|Using MultiMeshInstance]]. *Roblox:* identical MeshParts with the same MeshId/texture instance automatically; reuse meshes.
15. **Measure before optimising**: CPU vs GPU bound, draw calls, then fix the real bottleneck. [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/performance/general_optimization|General optimization]]. *Roblox:* MicroProfiler and the render stats.
16. **Anti-aliasing trade-offs**: MSAA only fixes geometry edges (no blur); FXAA adds moderate blur; TAA blurs more when the camera moves and can ghost. [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/3d/3d_antialiasing|3D antialiasing]]. Relevant to thin road lines and fences shimmering at speed.

## UI

17. **Design for one base resolution and scale**, with anchors and containers instead of fixed pixel positions. [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/rendering/multiple_resolutions|Multiple resolutions]], [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/ui/size_and_anchors|Size and anchors]], [[23 - External Vaults/Godot Engine Docs (rendering, lighting, performance)/ui/gui_containers|GUI containers]]. *Roblox:* Scale-based `UDim2`, `UIScale`, `UIListLayout`; our `src/client/UI/Layout.luau`.
