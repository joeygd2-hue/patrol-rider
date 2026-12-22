---
tags: [note, roblox, vfx, technique]
created: 2026-11-14
updated: 2026-11-14
---
# VFX Layering and Value Tricks
> [!info] One idea
> Measured property tricks that pro Roblox VFX artists use to make effects read well. All seen in a batch of community practice VFX files; cross-check [[Roblox VFX Emitter Conventions]] and [[VFX Guide]].

## Value (light vs dark)
- **Dark twin:** duplicate a coloured layer, set `Color #000000` (or white) and **`Brightness 0`, `LightEmission 0`**. It draws black at the same shape and size. Bright layer on top + dark twin = readable on any background. Used in every file (Cosmo `Black`, Practice 1 "Br 0" copies, water #173378 twins, orb black spirals).
- `Color=#FFFFFF` with `Brightness=0` renders **black**: Brightness multiplies the colour.
- **Negative `LightEmission`** (−0.2 … −3) on a saturated colour makes a deep, darker-than-background tint instead of an additive glow (Lotus `s3` LE −2, sparks LE −2, flare LE −3, orb floor ripple −0.2).
- **LightEmission above 1** (Cosmo/Slashboom use **5**) pushes additive glow past normal; pair it with Bloom (Threshold 2) for hot cores.
- **Brightness is the mixer:** layers range from 0.04 to 150 in one orb. Balance layers with Brightness first, colour second.
- Decal `Color3` above 1 (1.2–10) makes a mesh shell glow without Neon.

## Shape and timing
- **Lifetime 0.04–0.1 s** layers = punchy one-frame flashes; mix with 1–2.5 s floor stains for linger.
- **Negative start Size** (e.g. −1.1 → 18.9): the particle is invisible until the size crosses 0, i.e. a built-in delay of a few % of its life, then it pops at speed. Free sub-frame stagger with no EmitDelay.
- **Bell transparency 1 → 0 → 1** on looping (Enabled) layers so overlaps crossfade and nothing pops.
- **Flat sprite on the ground / in a plane:** `Orientation=VelocityPerpendicular` + Speed 0.001. Faces along EmissionDirection.
- **Same sprite ×2–4 with different RotSpeed/Rotation/colour** reads as several swipes.
- **ZOffset ladder:** black blur −1.1, rings −1 … 0.4, top flashes 1–7. Keep dark layers lowest.
- `Squash` negative/positive on VelocityParallel spikes stretches them (−3 = long speed lines).

## Motion
- **Negative Speed + EmissionDirection** sends particles the opposite way (Practice 2 geyser: Surface emission, Speed −100 … −1, then gravity-like Acceleration −65/−130 brings them down).
- **Tangent emission + sideways Acceleration** curves particles into arcs (Lotus petals: EmissionDirection Left, Accel 0,0,250).
- **Sphere Surface + ShapeInOut=Inward** = sparks sucked into a charge orb.
- **Scale a whole kit** by multiplying Size, Speed and Acceleration by the same factor; keep Lifetime, Drag, Spread (Hanami Lotus Swarm Breakdown reuses the Lotus ground kit at ×0.1).
- **Arcs from beams:** CurveSize0 = −k, CurveSize1 = +k bends a beam into an arc; 8 arcs on a radius-12 ring make a circle. Two beams with ±CurveSize1 make a crescent slash.
- Beam `TextureSpeed` negative reverses the scroll direction (Practice 2 uses −1/−2 on beams drawn top → bottom so the fire texture moves upward; check direction in Studio).
