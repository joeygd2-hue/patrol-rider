---
tags: [note, roblox, weapon, recipe]
created: 2026-11-14
updated: 2026-11-14
---
# Roblox Weapon Rigging Recipe
> [!info] One idea
> Imported weapon models (3D Importer, Toolbox, someone's model file) usually arrive as loose, colliding MeshParts. Do this before a player holds one.

1. **Pick a root part**: the grip (`Cylinder.001` for the dragon katana). Set it as `PrimaryPart`.
2. **Weld every other part to the root** with `WeldConstraint` (or `Weld` with C0 = `root.CFrame:ToObjectSpace(part.CFrame)` if it will be cloned at runtime).
3. **All parts:** `Anchored=false`, `CanCollide=false`, `CanTouch=false`, `CanQuery=false`, `Massless=true`, `CastShadow` only on the big pieces. Set `CollisionFidelity=Box` (cheapest; it never collides anyway).
4. **Holding:** a `Motor6D` named `WeaponHold` from Right Arm (R6) / RightHand (R15) to the root. Animations can then move the weapon (community katana files do this). A `Tool` + `Handle` is simpler but the grip can't be animated.
5. **Axis:** find which local axis the blade/barrel points along (dragon katana: +X). Rotate the Motor6D C1 so it lines up with the arm's −Z (a working R6 katana rule from [[Katana Slash VFX Breakdown]]).
6. **Hitbox:** never the meshes. Use an invisible box or `workspace:GetPartBoundsInBox` along the blade on the server.
7. **Phone check:** count SurfaceAppearances × 4 maps. More than ~3 sets on a weapon many players carry → bake to one atlas.
