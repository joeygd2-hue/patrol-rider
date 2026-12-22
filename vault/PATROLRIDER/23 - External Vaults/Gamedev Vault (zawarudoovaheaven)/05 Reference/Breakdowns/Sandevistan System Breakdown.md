---
tags: [reference, roblox, vfx, scripting]
created: 2026-11-14
updated: 2026-11-14
---
# Sandevistan System Breakdown
> [!info] Source: a community open-source file. Client-only time-slow mode in `StarterPlayerScripts.SandevistanSystem` (MainScript 503 lines, VisualEffectsModule 359, SettingsModule). Server side is just a weld, a highlight and a ragdoll script.

## How it plays
- **R** toggles. Activation: fade to black (0.15 s) → **two `ColorCorrectionEffect`s at Contrast −1 for 0.05 s** (colour invert flash) → green tint fades in.
- While on: WalkSpeed 16→20 (sprint 30→43.5), JumpPower 40→55, FOV 60→80 (sprint 95), faint white Highlight (FillTransparency 0.85) on you, looping afterimage sound.
- **Costs health:** drains 6.5 HP/s; tint turns red under 25 HP and pulses dark red under 15. Off: 0.5 s cooldown, then heals 20 HP/s after 0.5 s.
- **Blood border:** full-screen ImageLabel (`rbxassetid://<id>`, red `#A10000`) that fades in steps of 10 missing HP when hurt and not active.
- Death: 1.5 s fade to black + FOV pushed to 50 then 20.

## Afterimage recipe (the core trick)
Every 0.075 s, if the root moved more than 0.1 studs:
1. `character:Clone()` (needs `Character.Archivable = true`), delete HumanoidRootPart, GUIs, lights, sounds, highlights, welds.
2. Every BasePart: Anchored, CanCollide off, SmoothPlastic, CastShadow off, CollisionGroup "NoCollision".
3. Humanoid name display off, Health 0.
4. Add a Highlight: FillTransparency 0.65, OutlineTransparency 0.95, DepthMode Occluded, **FillColor = rainbow from time** (`sin(t)`, `sin(t+2)`, `sin(t+4)` × 127 + 128, t = tick()·2).
5. Place it 1.25 studs behind you (`LookVector * -1.25`), `Debris:AddItem(clone, 3.25)`.

## Settings worth copying
`SettingsModule` holds every number (colours, tween times, FOVs, speeds) in one table: good pattern for tuning without touching logic.

## Problems to fix before using
- **Highlight cap:** 3.25 s / 0.075 s ≈ 43 clones alive, each with a Highlight; Roblox renders only 31 at once, so older ghosts lose their colour. Use 0.12 s spacing or a 1.5 s life, or tint parts instead of using Highlights.
- Full character clones every 75 ms is heavy on phones; clone a stripped "ghost template" once and reuse (pool) it.
- Health drain is client-side only; a real game must drain on the server.
- Old `coroutine.wrap` loop, `tick()`; fine but dated.

## Use for us
A cheap version (pooled R6 ghosts, 8 alive, rainbow tint, invert flash on start) would suit a speed/dash move. See also [[Roblox VFX Script Patterns]] (after-images).
