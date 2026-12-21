---
tags: [graphics, vehicles, interior, dashboard, ui-in-world]
source-types: [reference-frames, official-docs, own-analysis]
licence: own words
---
# 18 — Vehicle interiors and dashboards

> **Takeaway:** Ghost Driver's cockpit view sells luxury with three things: a **dark interior** that
> frames the bright road, **self-lit digital clusters and screens**, and **ambient light details**
> (star-light headliner, blue/purple accent strips). Build the cluster and screens as `SurfaceGui`s
> with `LightInfluence = 0`, keep the cabin dark via `Ambient`, and add a few Neon accent strips.

## Sources

- Reference: `research/media/ghostdriver/trailer_sheet1.jpg` (rows 2–3: starlight headliner, blue
  ambient strips, digital cluster, centre screen), `trailer_sheet4.jpg` row 1 (dusk cockpit: dashboard
  dark, sky bright through the windscreen, hanging air freshener, mirror).
- research/05 §11.8 (SurfaceGui properties, MaxDistance, update ≤ 10 Hz, rotate needle instead of
  re-rasterising text), `GAME_DESIGN.md` §3 customisation list (dash theme, display theme, ambient light).

## Recipe

| Element | Build | Values |
|---|---|---|
| Cabin darkness | `Lighting.Ambient` ≤ (24,24,34) at night, ≤ (50,50,56) day; interior materials dark | dash (32,32,34) `SmoothPlastic`/`Fabric`; seats (40,38,36) `Leather` |
| Cluster | flat quad `ClusterScreen` (contract) with a `SurfaceGui`, `SizingMode = PixelsPerStud`, `PixelsPerStud = 120`, `LightInfluence = 0`, `Brightness = 1.6`, `MaxDistance = 40`, `Face` per mesh orientation | speed digits in `Font.fromName("Michroma")` or `Zekton`, RPM arc as rotated `Frame`s/`ImageLabel`, gear letter |
| Centre screen | `DashScreen` SurfaceGui | radar readout, minimap mirror, call card — reuse HUD components at lower update rate (≤ 10 Hz) |
| Ambient strips | 0.08-thick Neon strips along dash and door cards | colour from customisation (default (90,120,255)); Transparency 0.2 |
| Starlight headliner | 40–80 tiny Neon spheres 0.05 on the headliner (client-only, local car only) or a SurfaceGui with dot pattern | white (220,225,255) |
| Mirror | rear-view mirror housing; no real reflection (Roblox has no planar mirrors) — use a `ViewportFrame` only if needed (expensive; renders a second view of cloned geometry) | prefer a dark glass "mirror" with SurfaceGui showing police light glow when lights are on |
| Steering wheel | Motor6D/CFrame rotation from steer input (client) | ±450° visual |
| Police kit | laptop with glowing screen, radio head with green digits, radar head unit with red/green numbers | SurfaceGui self-lit, MaxDistance 20 |

## Performance

- SurfaceGuis are separate render targets; keep ≤ 4 in the local car, none in traffic cars, `MaxDistance`
  20–40 so they don't render for other players' cars.
- Update numbers at ≤ 10 Hz; animate needles/arcs by rotation (no text re-raster per frame).

## Procedure

1. Camera at driver eye point (`SeatDriver` empty + 2.3 studs up), FOV 70.
2. Interior meshes ≤ 6k tris (contract); textures dark, roughness 0.6–0.8.
3. Lights off in cabin; screens provide glow; at night bloom catches the cluster.
4. Test at dusk: interior must not be pitch black (raise `Ambient` slightly by day presets).

## Common mistakes

- Bright, fully lit interiors (kills the "looking out" contrast).
- Text-heavy screens re-rendered every frame.
- SurfaceGui `LightInfluence = 1` (screens look printed on paper at night).

## Apply to PATROLRIDER

- [ ] Vehicle controller (owner of `src/client/Controllers/VehicleController.luau`): cockpit camera
  and SurfaceGui cluster on `ClusterScreen`/`DashScreen` parts from the mesh contract.
- [ ] `src/shared/Config/Customization.luau`: ambient-light colour list feeds the Neon strips.
