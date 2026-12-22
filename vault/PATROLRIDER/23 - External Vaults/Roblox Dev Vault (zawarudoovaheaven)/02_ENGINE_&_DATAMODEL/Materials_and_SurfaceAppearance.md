---
aliases: [MaterialService, MaterialVariant, SurfaceAppearance, PBR]
tags:
  - roblox-dev
  - engine/rendering
type: concept
last_updated: 2026-12-12
status: complete
---
# Materials and SurfaceAppearance
> Part appearance comes from a built-in `Material` enum, optional `MaterialVariant` overrides, and per-mesh `SurfaceAppearance` PBR textures.

Up: [[MOC_Engine_DataModel]]

## Overview
Every `BasePart` has `Material` and `Color`. Roblox's built-in materials carry textures, roughness and reflectance. You can override them globally with `MaterialService` or per object with a `SurfaceAppearance` on a `MeshPart`. These choices set both look and GPU/memory cost ([[Rendering_Pipeline]]).

## How it works
- **Built-in Material**: `Enum.Material.Plastic`, `Wood`, `Metal`, `Neon`, `Glass`, and so on. `Neon` glows under bloom; `Glass` is transparent and costs more.
- **MaterialVariant** (parented to `MaterialService`): replaces a built-in material's textures (`ColorMap`, `NormalMap`, `MetalnessMap`, `RoughnessMap`) and `StudsPerTile`. Apply per part via `Part.MaterialVariant = "Name"` or by setting the base material's variant globally via `MaterialService`.
- **SurfaceAppearance** (child of a `MeshPart`): PBR maps `ColorMap`, `NormalMap`, `MetalnessMap`, `RoughnessMap`, and `AlphaMode` (Overlay, Transparency, TintMask). Use it on meshes instead of the mesh's baked `TextureID`.
- **Textures and Decals**: `Texture` tiles, `Decal` projects; both can add draw cost and memory.
- **Lighting interaction**: PBR responds to [[Lighting_Technologies]] (environment specular, `Future` or `ShadowMap`). Flat Plastic parts are cheapest.

## Example
```lua
local MaterialService = game:GetService("MaterialService")

local variant = Instance.new("MaterialVariant")
variant.Name = "WornBrick"
variant.BaseMaterial = Enum.Material.Brick
variant.ColorMap = "rbxassetid://0" -- replace
variant.NormalMap = "rbxassetid://0"
variant.StudsPerTile = 8
variant.Parent = MaterialService

local wall = workspace.Wall
wall.Material = Enum.Material.Brick
wall.MaterialVariant = "WornBrick"

local mesh = workspace.Statue :: MeshPart
local sa = Instance.new("SurfaceAppearance")
sa.ColorMap = "rbxassetid://0"
sa.AlphaMode = Enum.AlphaMode.Overlay
sa.Parent = mesh
```

## Gotchas and best practices
- Texture memory is the main mobile budget; use the smallest resolution that looks acceptable and avoid unique textures per object ([[Rendering_and_Mobile_Performance]], [[Memory_Categories]]).
- A shared `MaterialVariant` and shared textures keep batches intact ([[Instancing_and_Draw_Calls]]). Per-instance unique textures break instancing.
- Neon plus Bloom is cheap glow, while many real lights are not ([[Lighting_Technologies]]).
- Transparent parts sorted back-to-front cause overdraw; avoid large glass walls.
- Asset moderation and ownership apply; textures must be approved and usable in the experience ([[UGC_and_Avatar_Marketplace]] covers marketplace assets).
- `SurfaceAppearance` only works on `MeshPart`s; for plain parts use MaterialVariants.
- Check current docs for supported texture sizes and compression behavior.
- Changing materials every frame defeats batching; tween colors instead ([[TweenService]]).

## Related
- [[Rendering_Pipeline]] — shading cost context.
- [[Lighting_Technologies]] — how PBR reacts to light.
- [[Meshes_and_Assets]] — mesh textures and import.
- [[Instancing_and_Draw_Calls]] — batching impact.
- [[Rendering_and_Mobile_Performance]] — texture memory budgets.
- [[Memory_Categories]] — measuring texture memory.
- [[UGC_and_Avatar_Marketplace]] — marketplace assets.
