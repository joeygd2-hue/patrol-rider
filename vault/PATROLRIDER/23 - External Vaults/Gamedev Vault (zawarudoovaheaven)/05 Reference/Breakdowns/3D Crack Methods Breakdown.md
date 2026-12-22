---
tags: [reference, roblox, vfx, crack, parallax, ground]
created: 2026-11-21
updated: 2026-11-21
---
# 3D Crack Methods Breakdown

How to dump them again: extract the file from the zip into an empty scratch folder, then `lune run <tools>\dump_any.luau <file> <outdir>` (tree, counts, scripts as text).

## Crack-methods file (94 kB, 3 LocalScripts, 1 module, no emitters)
A demo place with two ways to make a flat floor look like it has a deep glowing crack. Nothing is cut out of the floor in either.

### Method 1: stacked parallax images (`ParallaxWindows`, 918 lines, by Fake_Bobcat)
- An invisible part (`3dCrackFloor`, 20 x 20) carries a SurfaceGui. `3D_Crack` adds **100 ImageLabels** of the same crack silhouette (image <id>), each one **0.1 stud deeper** than the last (`PosOffset = (-0.1 * (i - 1), 0, 0)`).
- Colour runs from black at the surface to violet at the bottom (`Color3.new():Lerp(violet, i / 100)`); the shallow ones have the higher ZIndex; the deepest one uses a different image (<id>) as the floor.
- Every frame `:Step()` moves and resizes each image so it sits where a thing at that depth would be seen from the camera: a ray from the camera through the layer's real position, cut with the surface plane (`calcParallax`), and a size factor `wallDist / pointDist` (`getSizeAndPosition`).
- The depth comes only from the layers sliding against each other as the camera moves. No mesh, no mask: the layers are not clipped to the opening.
- Built-in throttling worth copying: frame rate falls from 60 to 10 between 10 and 200 studs (`MaxUpdateDistance`, `MinUpdateDistance`), a `LazyCheckingModifier` for surfaces that are not visible, an `UpdateRange` per frame, and a split into `ComputeStep` and `ApplyStep`.
- Cost: 100 image updates per crack per frame. Fine for one hero crack, not for a street full of them.

### Method 2: ViewportFrame with a crack mesh (`StarterGui.SurfaceGui.LocalScript`, 61 lines)
- A SurfaceGui on the floor part holds a ViewportFrame with a `CrackMesh` (one MeshPart, 20 x 3.67 x 20, with a SurfaceAppearance). Each step the mesh is sized to the floor part and hung just under it, and the viewport camera gets an off-axis projection from the player's camera position (FOV from the distance to the surface, frame position and size from the camera's offset over the surface).
- True 3D, correct from every side, but it needs a mesh asset and one ViewportFrame render per crack.

## Crack-floor model (449 kB)
A skinned crack mesh: `RootPart` with about 150 bones (`CF`, `CF.001`...), 3 mesh pieces, a decal and one KeyframeSequence. The crack is **animated open** by moving the bones apart. The idea to take: a crack should arrive, not pop in.

## What carries over to our own effects
1. **Depth = parallax.** Something drawn on the surface reads as lying below it when it shifts toward the camera by `depth * sideways distance / (camera height + depth)`. One or two moving layers are enough when the opening is narrow.
2. **Clip to the opening.** Method 1 skips this and its layers stick out past the rim. For a narrow crack the fix is cheap: only the part of the shifted layer that still lies inside the opening is drawn, and the rest of the opening shows the far wall.
3. **Colour ramp with depth:** dark at the rim, glow at the bottom.
4. **Throttle by distance and by camera movement.** Nothing needs updating while the camera stands still.
5. **Open over time**, from the source to the tip.

## How this was applied (Lava ground cracks, CityFX kind `seep`)
Flat beams, no images or meshes, nothing uploaded. Per crack point the opening is split into a far-wall band (on the side away from the camera) and the lava (pushed to the near side); the split is `clamp(side * depth / (height + depth), +-0.42 * width)` with `depth = 0.38 * width + 0.1`, written only when it changes by more than 0.012 studs, at most 30 times a second, only while the camera moves and only within about 110 studs. The crack opens point by point (0.05 s per point). Details and numbers: the game Snow Village Kit.
