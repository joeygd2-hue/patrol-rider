---
tags: [reference, roblox, animation, combat]
created: 2026-11-14
updated: 2026-11-14
---
# Roblox M1 Combo Animation Study
> [!info] What this is
> The animation files in a community pack, measured with `anim.luau`. Use the numbers when timing your own M1 chains. Related: [[Katana Animation Guide]] · [[Cat Animation Craft]]

## Lengths (KeyframeSequence end time)
| Weapon | File | M1 1 | M1 2 | M1 3 | M1 4 | Idle |
|---|---|---|---|---|---|---|
| Fists | `fist m1` | 0.42 s | 0.42 s | 0.42 s | 0.58 s | – |
| Claws | `Claw m1` | 0.53 s | 0.53 s | 0.48 s | 0.53 s (old 0.38) | 5.00 s loop |
| Greatsword | `Artorias GS m1` | 0.80 s | 0.77 s | 0.80 s | (1.08 s extra) | – |
| Hammer | `Deepcrusher` | 0.75 s | 0.75 s | 0.73 s | 0.82 s | 3.33 s loop |
| Spear | `spear` | 0.73 s | 0.90 s | 0.90 s | 0.90 s | – |
| Greatsword idle | `sword idle practice` | | | | | 3.75 s loop |
| Twin blades | `asriel weapons` | Run 0.58 s · walk 1.30 s | | | | 3.30 s loop |

**Rule of thumb from these:** light weapons 0.4–0.55 s per swing, heavy 0.75–0.9 s; the **last hit is longer** (fist 0.58 vs 0.42, hammer 0.82 vs 0.75) to sell the finisher.

## How the rigs are built (all R6)
- **Weapon on a Motor6D.** The greatsword, hammer and spear are joined to `Right Arm` with a Motor6D named `Handle` (greatsword C0 = (0, −0.9, 0.04)). The animation keys the `Handle` pose, so the blade can twist in the hand. Greatsword M1 1 keys Handle in 76 of 78 keyframes; it rotates the blade −137° at the peak.
- **Claws** are MeshParts welded over each arm (Metal #9FA1AC + Neon #DA8541 claw).
- Animated joints: fist/greatsword/hammer M1s move only **Torso, Head, both arms and the weapon** (legs untouched, so they blend with walking). Claw and spear also key the legs.
- **All keys use Linear easing** with a keyframe every 1–3 frames (Moon Animator-style bake). Greatsword M1 1 is 17 keys in 0.8 s: windup 0–0.1 s, torso spins 16°→171° between 0.18 and 0.43 s, then recovers. Smoothness comes from dense keys, not easing.
- Rigs carry real avatar accessories (fox ears, wolf-cut hair) and Shirt/Pants: these are showcase dummies, not clean rigs.

## Weapon data attributes (Claw / Deepcrusher)
The weapon MeshParts carry a Deepwoken-style item schema as attributes: `BackendName` (Wraithclaw, Boltcrusher (Surge)), `Category` (Elemental), `Animation` (Fists, Greathammer), `1H_Idle` / `2H_Idle`, `Holster` (Hands, Back), `Offset` / `IdleOffset` (CFrame components), `Alloyable`, `Enchantable`, `Enchant`, `Enchanted`, `Author`, `WeaponType`. Good template for your own weapon data (attributes on the model, read by one equip system). The names are someone else's game: don't copy them.

## Skinned wings (`WingsOS`)
- One MeshPart `Wings` (20.8 × 12.9 studs, Glass #005155, CastShadow off) on a Motor6D from the root, with **36 Bones** (`Bone.006.L`, `.009.L` … per feather chain).
- `WingsIdle` (4.44 s loop, Idle priority) keys **every Bone** in 121 keys (~27 FPS bake from Blender, Linear/Out). Proves Bone poses work in a normal KeyframeSequence, so skinned capes, tails and wings can be animated with the same Animator as the body.
- A SpotLight + PointLight and 6 Textures decorate the rig.

## Other
- `BasicM1`: one 3.5 s looped sequence with the whole chain on one timeline (211 keys). Fine for previews; split into separate tracks for gameplay so each hit can be cancelled.
- `spear` M1s are saved with `Loop = true`: a mistake that would replay the swing. Check Loop when importing.
- `sword idle practice` has 5 Trails (orange #FF5911 → pink #EE0058) with a `Transparency_Curve` attribute (EmitModule curve format, see [[EmitModule Mesh and Curve Rules]]).
- None of these have markers or named keyframes; hit timing would have to come from the code. Add `Hit` markers to your own anims (and publish them, or markers won't fire).
