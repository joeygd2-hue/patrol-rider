---
tags: [reference, roblox, vfx, viewportframe, library, crack, crater, portal]
created: 2026-11-14
updated: 2026-11-14
---
# ViewportStencil Breakdown
Open-source Roblox module (MIT, by Aziorux / Sebas_Devv, v1.0.1, 30 Sep 2026, ~90 stars) that draws a 3D model **inside** a surface: ground cracks, holes, craters, wall openings, portals. **Nothing is cut.** A ViewportFrame on the surface shows the model with a projection that follows the player's camera, so it looks like a real hole from any angle.

Reusable maths and tricks: [[ViewportFrame Window and Mask Techniques]]. Related: [[Roblox Crater Module and Slash Cutter]] (real-geometry craters), a cutscene VFX pass (crater), [[Roblox VFX Script Patterns]].

!vs_demo.png
*Demo: purple crack in a wall and in the floor, plus a VFX PointLight tinting both.*

## How it works (2 known tricks combined)
1. **Off-axis projection** (from EgoMoose's `rbx-viewport-window`): an invisible Part carries a SurfaceGui + ViewportFrame. Every frame, the viewport camera sits at the player's camera position and gets a skewed projection, so the picture acts like a **window**, not a flat sticker.
2. **ViewportFrame masking** (DevForum "ViewportFrame masking"): inside a ViewportFrame, faces whose **vertex alpha is erased are not drawn but still write depth**, so they hide what is behind them. The model has a flat **mask plane** with the opening cut out. Where the mask is, the frame is see-through (real floor shows); the rest of the model is only seen through the hole.

So **the mesh defines the shape**: the library only provides a rectangle; the mask makes it a crack.

## Install (no Rojo needed)
- Release assets: the module model and a demo place. Insert the module model into **ReplicatedStorage**. Children: `Projection, Renderer, RigPool, Stencil, Types, Utils`.
- Wally: `ViewportStencil = "sebasvcx/viewport-stencil@1.0.1"`.

## API (client only)
```lua
local VS = require(ReplicatedStorage.ViewportStencil)
local cf = VS.Utils.fromMouse(nil, nil, math.random() * 2 * math.pi)
if cf then VS.new(Crack:Clone(), cf, { lifetime = 10 }) end
```
- `VS.new(model, cframe, options?) -> Stencil`. **Always pass a clone**: the stencil owns the model (parents it into its ViewportFrame, destroys it with itself). Asserts: client, Model, has a BasePart, CFrame.
- `cframe` = point on the surface, **UpVector = surface normal** (floors, walls, ceilings, slopes all the same).
- `VS.getActive()` (copy, safe to destroy while looping) · `VS.destroyAll()`.
- Stencil: `.model`, `setCFrame/getCFrame`, `setSize/getSize` (Vector2 studs on X/Z), `setTransparency/getTransparency` (fade-out), `destroy()` (= `Destroy`, works with Maid/Janitor/Trove; safe twice), `isDestroyed()`. Setters on a dead stencil warn and do nothing.
- Types exported: `VS.Stencil`, `VS.StencilOptions`.

| Option | Default | Notes |
|---|---|---|
| `size` | 90% of model footprint | Clips outside it. Keep a bit smaller than the mask or a thin light line shows on the edge |
| `lifetime` | nil | `task.delay` destroy; cancelled if destroyed early |
| `destroyModel` | true | false = unparent only, reuse the model |
| `transparency` | 0 | ViewportFrame.ImageTransparency |
| `maxDistance` | 1000 | Culled + not updated past this |
| `brightness` | 1 | SurfaceGui.Brightness (glow) |
| `lightInfluence` | 1 | SurfaceGui.LightInfluence (world lights tint it) |
| `ambient` | white | ViewportFrame.Ambient |
| `lightColor` | (140,140,140) | ViewportFrame.LightColor |
| `lightDirection` | (-1,-1,-1) | Direction light **travels**, world space |

`Utils` (all return a stencil CFrame, raycasts return nil on miss; default params exclude the local character):
`fromMouse(params?, maxDist=1000, angle?)` · `fromScreenPoint(x, y, ...)` (viewport coords like `GetMouseLocation`) · `belowCharacter(char?, maxDist=10, angle?)` (down from HRP; good for slam/stomp moves) · `raycast(origin, dir, params?, angle?)` · `fromRaycastResult(result, angle?)` · `fromNormal(pos, normal, angle?)`.

## Making a stencil model (Blender → Studio)
!vs_mask_and_body.png
1. Model a flat plane with the opening cut out + the walls/bottom below it. (Example: `example/crack.blend` in the repo.)
2. **Separate** mask (plane) and body into two objects. Vertex colours are per vertex: shared edge verts would fade the body's rim too.
3. Preview: material with **Color Attribute** node, its **Alpha → Base Color**, Material Preview shading.
4. Vertex Paint mode, brush blend **Erase Alpha**, paint the **whole** mask plane (unpainted bits show in game). Finished mask previews black.
5. Export both objects as **one FBX** (no need to join). Import into Studio as a single mesh → one MeshPart.
6. Studio: `Model (PrimaryPart = MeshPart)`.
   - The **top face of PrimaryPart** goes flush with the surface → the mask must be the **highest point** of the mesh. No PrimaryPart → bounding-box top.
   - PrimaryPart UpVector aligns to the surface normal (else world up).
   - The opening should be **centred** on the mesh.
   - Keep the mask **tight** around the hole: the frame's pixels spread over the whole surface, so a big mask = blurry hole.
   - Extra parts/effects are fine **below** the mask.

## Lighting (two layers)
1. **Inside the ViewportFrame:** no Lighting service, no world lights. Only `Ambient` + one directional light (`LightColor`, `LightDirection`). This sets the shading.
2. **On the SurfaceGui:** the image is lit by the world × `LightInfluence`. Coloured lights nearby tint it. `Brightness` multiplies the result.
- Defaults (white ambient, influence 1) = flat, evenly lit, picks up nearby light colour. Good for glowing stylised cracks; a grey mesh will look flat.
- Recipes: **realistic hole** `ambient (60,60,60), lightColor (200,200,200), dir (0,-1,0), lightInfluence 0` · **glowing crack** `ambient white, lightInfluence 0, brightness 2` · **blended** `ambient (120,120,120), lightInfluence 1`.
- ViewportFrame limits: no shadows, no post-processing, Neon/Glass lowest quality (Neon = flat bright colour, no glow, lights nothing). **Bake the glow into vertex colours/textures** (the demo crack is a purple→blue gradient) and add a real PointLight + particles in the world (demo `Assets.Crack.VFX`).

## Code map (what each file does)
- `init.lua`: public table `{Utils, new, getActive, destroyAll}`.
- `Stencil.lua`: the object. Computes model offset (top of PrimaryPart → pivot), default size, acquires a rig, sets per-stencil props, parents the model into the viewport, registers with Renderer. `_render` does cull → `Projection.solve` → set CanvasSize, viewport Position/Size, camera FOV + skewed CFrame.
- `Projection.lua`: the off-axis maths (see [[ViewportFrame Window and Mask Techniques#Off-axis projection]]).
- `Renderer.lua`: one `BindToRenderStep` at **Camera priority + 1**, only while ≥1 stencil exists. Skips work if camera CFrame, ViewportSize and FOV are unchanged. Swap-remove list. Renders a new stencil immediately so it never shows a stale frame.
- `RigPool.lua`: pool (max 32) of Part + SurfaceGui + ViewportFrame + Camera. Parts live in `workspace.ViewportStencils`; SurfaceGuis in **PlayerGui** with `Adornee` (ResetOnSpawn false). Release is wrapped in pcall in case something destroyed the part.
- `Utils.lua`: normal → CFrame helpers.
- `Types.lua`: the options type.
- Tooling: Rojo projects (`default` = module only, `dev` = test place), selene (roblox std), stylua (tabs, 120 cols).

## Performance & limits
- Per frame, per stencil: bounding-sphere frustum test, `maxDistance`, and camera-in-front-of-surface test. Fail → `SurfaceGui.Enabled = false` (this also stops the ViewportFrame render, the real cost).
- GPU cost = each **visible** ViewportFrame. Keep few on screen and meshes simple (phone!).
- Client only (spawn it on each client from a remote for multiplayer moves). Not anti-aliased (slightly jagged edges). Surface is a rectangle. Overlapping stencils don't merge: the top one covers the other (8 height layers, 0.002 studs apart, stop z-fighting, not overlap).

