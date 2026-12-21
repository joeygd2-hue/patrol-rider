---
tags: [graphics, vehicles, art-direction, modelling]
source-types: [reference-frames, community, own-analysis]
licence: own words; DevForum threads linked only
---
# 17 — Vehicle exterior art direction and proportions

> **Takeaway:** The reference games' cars are detailed meshes (real-car likenesses — which we must not
> copy; GAME_DESIGN §1 pillar 5, research/05 §15.4). What makes them read as "premium" is not polygon
> count but **stance** (big wheels flush with the body, low ride height), **correct proportions**,
> **glossy reflective paint**, **dark tinted glass**, and **sharp lamp graphics** (LED bars, signature
> DRLs). Get those right in Blender and the cars will look reference-grade; get them wrong and no
> amount of lighting helps.

## Sources

- Reference frames: Ghost Driver `trailer_sheet1/2/3/4.jpg`, `thumb1.jpg`; Midnight Chasers
  `thumbs_sheet.jpg` (thumbnail art); Night Rider garage `trailer_sheet2.jpg`.
- `docs/LOCAL_SESSION.md` §C vehicle mesh contract (sizes, part names, budgets).
- DevForum (community, own words): low-poly modelling basics and common mistakes; Blender car modelling
  threads — https://devforum.roblox.com/t/common-mistakes-and-ways-to-improve-when-modeling-low-poly/525676 ,
  https://devforum.roblox.com/t/making-a-realistic-car-with-a-chassis-blender/1308847

## Proportion rules (real-car ratios → studs at 0.28 m/stud)

| Rule | Value | Example (`sentinel` 18.6 × 6.8 × 5.2, wb 10.6) |
|---|---|---|
| Wheel diameter / body height | 0.45–0.5 (sport 0.5–0.55) | 2.4–2.6 (contract radius 1.2 ✓) |
| Tyre outer face vs. body side | flush to 0.1 inset | track ≈ width − 0.9 × tyre width |
| Ride height (sill to ground) | 0.5–0.6 studs sports, 0.7–0.8 sedan, 1.0+ SUV | |
| Front overhang / wheelbase | 0.3–0.35 | 3.3–3.7 |
| Beltline (window sill) height / body height | 0.55–0.62 | 2.9–3.2 above ground |
| Greenhouse (glass) height / body height | 0.3–0.36 | ~1.7 |
| Windscreen rake from vertical | 58–64° | |
| Body side tumblehome (top narrower) | glass 8–12 % narrower than shoulders | |
| Wheel-arch gap above tyre | 0.15–0.3 (sport), 0.4 (SUV) | |
| Rim diameter / tyre diameter | 0.68–0.75 (big rims read "modern") | rim ~1.75 |

## Design language for original police cars

- Invented marques (Halberd, Corva, Marlow, Brannock, Vireo, Kestrel, Aurelia) need **recognisable
  signature lights** instead of logos: e.g. Halberd = twin horizontal LED bars; Brannock = three
  vertical slats; Vireo = C-shaped DRLs. Lamps are the brand at night.
- Livery: two-tone (black/white or dark blue/white) with a reflective stripe; unit number on roof
  (readable from the air unit), doors and boot; "MERIDIAN HIGHWAY PATROL" side text — all as decals
  (track B) or SurfaceGuis (code, `LightInfluence = 1` so they're lit like paint).
- Push bar, spotlight on A-pillar, antennae, lightbar (low-profile LED) — police silhouette cues.
- Avoid copying real grille shapes/badges; silhouettes inspired by a class (full-size sedan, muscle
  coupe, mid-engine) are fine.

## Paint look (Roblox)

- MeshPart + SurfaceAppearance with Overlay paint mask (note 11): roughness 0.18, metalness 0.
- Without SurfaceAppearance: `Material = Enum.Material.SmoothPlastic` looks toy-like; use
  `Enum.Material.Metal` with a mid-value colour for a metallic finish, or `Glass` (Transparency 0) for a
  deep glossy black/dark finish (reflects the sky strongly) — test both; built-in material appearances
  are not tunable.
- Glass: `Enum.Material.Glass`, Color (20,24,30), Transparency 0.2–0.35 (dark tint hides the empty
  interior on traffic cars; set 0 + very dark colour on traffic cars to avoid overdraw).
- Tyres: `Enum.Material.Rubber` (listed in research/05 §12.2), colour (30,30,30); rims `Metal`
  (190,192,196) or black (40,40,42).

## Code-only interim car (until meshes land)

Parts per car ≈ 18: lower body (box), upper body/greenhouse (box, Glass), hood and boot wedges (rake),
bumpers (thin boxes, darker), 4 wheels (Cylinder, axis X), 4 rim discs (Cylinder 0.1 thick, Metal),
2 head + 2 tail lamp bars (Neon), side skirt strip (dark). `SpecialMesh` primitives (`MeshType.Wedge`,
`Cylinder`, `Sphere`) can round corners visually on a box collider (research/05 §12.3).
Traffic cars: ≤ 8 parts; colours from a realistic car-colour distribution (≈ 25 % white, 20 % black,
18 % grey, 15 % silver, 10 % blue, 8 % red, 4 % other) — this alone makes traffic look believable.

## Procedure (local session)

1. Block out in Blender at stud scale against the contract dimensions; check side/front/top against the
   proportion table.
2. Model to ≤ 12k tris body+trim; bevel visible hard edges (2 segments) — specular highlights need bevels.
3. Separate meshes per contract (`Body`, `Trim`, `Glass`, `Interior`, `Wheel`, lamps…).
4. Bake AO + panel lines to greyscale colour + paint mask alpha; roughness map; normal map for grilles/vents.
5. LOD at ~40 %; import; save `.rbxm` to `assets/models/vehicles/<id>.rbxm`.

## Common mistakes

- Small wheels sunk inside the body; high ride height (the "Roblox car" look).
- No bevels → no highlights → looks like cardboard.
- Pure-black glass with no reflections; or clear glass showing an empty interior.
- Chrome everywhere; bright saturated paint on traffic cars (real traffic is mostly greyscale).
- Real brand logos or grille copies (IP risk; research/05 §15.4).

## Apply to PATROLRIDER

- [ ] `src/shared/Vehicle/VehicleBuilder.luau` (STUB): interim multi-part body per proportions; switch
  to `ReplicatedStorage.Assets` meshes when present.
- [ ] `src/shared/Vehicle/CivilianBuilder.luau`: realistic colour distribution; Glass dark; 8-part body.
- [ ] `src/shared/Config/VehicleCatalog.luau`: keep `body` dims consistent with the contract table.
