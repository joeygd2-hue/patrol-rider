---
tags: [graphics, vfx, particles, beams, trails, rain]
source-types: [official-docs, community, own-analysis]
licence: own words; property names verified in tools/types/globalTypes.d.luau; behaviour from Roblox Creator Docs (CC BY 4.0)
---
# 16 — Particles, beams and trails (rain, spray, exhaust, light shafts, speed)

> **Takeaway:** VFX is where a code-only game can look "expensive" fastest: rain streaks around the
> camera, tyre spray behind every car in the wet, volumetric headlight cones in fog (`Beam`s), tail-light
> streak `Trail`s at speed, and sparks/smoke on impacts. All of it runs on the client, pooled, and only
> near the camera. Built-in textures (`rbxasset://textures/particles/*.dds`, `glow.png`,
> `whiteCircle.png`) are enough for a first pass.

## Sources

- Roblox Creator Docs: *Particle emitters*, *Beams*, *Trails*, *Custom particle effects* —
  `../Sources/VFX/` (CC BY 4.0). *Improve performance*: "property changes to ParticleEmitters can have a
  dramatic impact on performance"; particles/decals don't batch.
- research/05 §11.8, §12.3: built-in textures `rbxasset://textures/particles/smoke_main.dds`,
  `fire_main.dds`, `sparkles_main.dds`, `explosion01_*`, `SquareParticle.png`; top-level `glow.png`,
  `gradient.png`, `whiteCircle.png`, `noise.dds` (file manifest; visual look of each UNVERIFIED in Studio).
- Community reference (Apache-2.0, not copied): buildthomas/Rain — a camera-following rain module with
  splash collisions and occlusion handling: https://github.com/buildthomas/Rain

## Verified properties

`ParticleEmitter`: `Rate`, `Lifetime: NumberRange`, `Speed: NumberRange`, `SpreadAngle: Vector2`,
`Size/Transparency/Squash: NumberSequence`, `Color: ColorSequence`, `Texture`, `Orientation`
(`FacingCamera`, `FacingCameraWorldUp`, `VelocityParallel`, `VelocityPerpendicular`), `Acceleration`,
`Drag`, `VelocityInheritance`, `LockedToPart`, `LightEmission`, `LightInfluence`, `Brightness`,
`EmissionDirection`, `Shape` (`Box`/`Cylinder`/`Disc`/`Sphere`), `ShapeInOut`, `ShapeStyle`,
`FlipbookLayout` (`Grid2x2/4x4/8x8`), `FlipbookMode`, `FlipbookFramerate`, `TimeScale`, `ZOffset`,
`Emit(n)`, `Clear()`.
`Beam`: `Attachment0/1`, `Width0/1`, `CurveSize0/1`, `Color`, `Transparency`, `Texture`, `TextureMode`
(`Static`/`Stretch`/`Wrap`), `TextureLength`, `TextureSpeed`, `FaceCamera`, `LightEmission`,
`LightInfluence`, `Brightness`, `Segments`, `ZOffset`.
`Trail`: `Attachment0/1`, `Lifetime`, `MinLength`, `MaxLength`, `WidthScale`, `Color`, `Transparency`,
`Texture`, `TextureMode`, `TextureLength`, `FaceCamera`, `LightEmission`, `LightInfluence`, `Brightness`.

## Recipes

**Rain streaks (camera volume).** Current emitter uses `sparkles_main.dds` (a star — wrong shape).

```lua
particles.Texture = "rbxasset://textures/whiteCircle.png" -- soft dot squashed into a streak (UNVERIFIED look; fallback SquareParticle.png)
particles.Orientation = Enum.ParticleOrientation.VelocityParallel
particles.Size = NumberSequence.new(0.06)
particles.Squash = NumberSequence.new(6)          -- long thin streaks
particles.Speed = NumberRange.new(140, 170)
particles.Lifetime = NumberRange.new(0.45, 0.6)
particles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.55), NumberSequenceKeypoint.new(1, 0.7) })
particles.Color = ColorSequence.new(Color3.fromRGB(190, 204, 222))
particles.LightInfluence = 1   -- lit by lamps/headlights: streaks glow in light pools
particles.LightEmission = 0.15
particles.Rate = 600 -- high; 150 on graphicsLow
```
Emitter part 140 × 1 × 140 at camera +45 studs, **offset forward by velocity × 0.35 s** so a fast car
drives into rain instead of out of it. Wind slant: `Acceleration = Vector3.new(windX, -40, windZ)`.

**Road splashes.** Second emitter on a 120 × 0.2 × 120 part at road height under the camera:
`Shape` box, `EmissionDirection = Top`, `Texture = smoke_main.dds`, Size 0.4→1.2, Lifetime 0.2–0.3,
Speed 2–5, Transparency 0.5→1, Rate 200 × wetness.

**Tyre spray (each nearby car, wet only).** Attachment behind each rear wheel:
`Texture = smoke_main.dds`, `Size` 1.5→9, `Transparency` 0.55→1, `Lifetime` 0.5–0.9, `Speed` 2–6,
`SpreadAngle (25,10)`, `Drag` 4, `VelocityInheritance` 0.25, `Color (200,206,214)` day / (90,96,110)
night, `LightInfluence 1`, `Rate = clamp(speed/320,0,1) × wetness × 60`. Pool to the 8 nearest cars;
update Rate at ≤ 10 Hz (property churn warning).

**Exhaust (idle and acceleration).** `smoke_main.dds`, Size 0.3→1.6, Transparency 0.8→1, Lifetime 0.6,
Speed 3, Color (180,180,185), Rate 12 idle / 0 cruise; backfire: `Emit(6)` of `fire_main.dds` (orange,
LightEmission 1) + a 0.1 s `PointLight` flash (Range 8).

**Tyre smoke (drift/hard brake).** `smoke_main.dds`, Size 3→14, Transparency 0.4→1, Lifetime 1.5–2.5,
Speed 1–3, Drag 1, Color (220,220,222), Rate by slip ratio.

**Sparks (collisions, scrape).** `sparkles_main.dds` or `SquareParticle.png`, `VelocityParallel`,
Squash 3, Size 0.15, Speed 30–60, Acceleration (0,−120,0), Lifetime 0.3–0.5, Color (255,190,90),
LightEmission 1, `Emit(30)` on impact.

**Volumetric headlight cones (night/fog).** Per headlight: `Beam` from an attachment at the lamp to an
attachment 45 studs ahead, `Width0 = 1.2`, `Width1 = 16`, `FaceCamera = true`, `Segments = 1`,
no texture (solid), `Color` (255,245,225), `Transparency` 0.9 → 1 (NumberSequence), `LightEmission = 1`,
`LightInfluence = 0`. Visible only when Atmosphere density ≥ 0.4 (fog/rain) — set Transparency start to
0.82 in fog. Local car only + 2–4 nearest cars.

**Tail-light streaks at speed.** `Trail` on each tail lamp (two attachments 0.25 apart vertically):
`Lifetime 0.12`, `MinLength 0.5`, `Color (255,40,30)`, `LightEmission 1`, `Transparency` 0.3 → 1,
`FaceCamera true`; enabled only above 120 mph. Gives the long-exposure red ribbons seen in trailers.

**Speed lines / wind.** An emitter on a camera-following part 30 studs ahead, `Shape = Cylinder`,
`ShapeStyle = Surface` (spawn on the tube wall, so the screen centre stays clear), part oriented along
the velocity, `EmissionDirection` toward the camera, `Orientation = VelocityParallel`, Size 0.05,
Squash 12, Transparency 0.85, Speed = vehicle speed × 0.6, Lifetime 0.15, Rate ∝ speed above 150 mph.
Keep subtle; off on graphicsLow.

**Emergency-light glow sprites.** `ParticleEmitter` with `Rate 0` and `LockedToPart`, `Emit(1)` per
flash of `glow.png` sized 4–6, LightEmission 1, Lifetime 0.08 — cheap starburst halo synced to the
pattern (note 19). Or a `BillboardGui` with an `ImageLabel` (glow.png) toggled.

## Common mistakes

- Server-side emitters on every car (replication + draw calls everywhere). Client, pooled, nearest N.
- Changing emitter properties every frame (official warning) — quantise and update at 5–10 Hz.
- Rain emitter centred on the camera at speed: drops appear to fly backwards; lead it by velocity.
- Large transparent smoke particles in great numbers → overdraw (cap Rate, shorten Lifetime).
- Using `sparkles_main.dds` for rain (star shapes).

## Apply to PATROLRIDER

- [ ] `src/client/Controllers/EnvironmentController.luau` `ensureRain()`: texture, Squash 6, Size 0.06,
  speed-lead offset, splashes emitter, rate 600/150.
- [ ] New `src/client/Controllers/VehicleFxController.luau` (vehicle owner): spray, exhaust, smoke,
  sparks, headlight beams, tail trails — pooled to nearest cars; reads `Wetness` attribute.
- [ ] `graphicsLow` gates: spray/beams/speed lines off, rain 150.
