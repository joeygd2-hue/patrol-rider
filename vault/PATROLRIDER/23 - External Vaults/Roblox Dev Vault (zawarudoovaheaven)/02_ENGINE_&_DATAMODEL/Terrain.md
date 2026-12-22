---
aliases: [Terrain, Voxel Terrain, FillBlock, ReadVoxels, WriteVoxels]
tags:
  - roblox-dev
  - engine/terrain
type: api
last_updated: 2026-12-12
status: complete
---
# Terrain
> `Workspace.Terrain` is a voxel-based world with materials and water that can be sculpted by tools or edited from scripts with Fill and Read/WriteVoxels APIs.

Up: [[MOC_Engine_DataModel]]

## Overview
Terrain stores occupancy and material per voxel (cells of 4 studs). Unlike parts it supports organic shapes, caves, water and smooth blending, and it streams efficiently. Scripts reach it as `workspace.Terrain` ([[Workspace]]). Generated worlds use it heavily ([[Procedural_Generation]], [[Noise_Functions]]).

## Key API
- **Fill**: `FillBlock(cframe, size, material)`, `FillBall(center, radius, material)`, `FillCylinder`, `FillWedge`, `FillRegion(region, resolution, material)`.
- **Edit**: `ReplaceMaterial(region, resolution, from, to)`, `Clear()`.
- **Bulk data**: `ReadVoxels(region, resolution)` returns material and occupancy 3D arrays; `WriteVoxels(region, resolution, materials, occupancy)` writes them. Regions are `Region3` aligned to the 4-stud grid (use `:ExpandToGrid(4)`).
- **Copy**: `CopyRegion` and `PasteRegion`.
- **Water properties**: `WaterWaveSize`, `WaterWaveSpeed`, `WaterReflectance`, `WaterTransparency`, `WaterColor`.
- **Materials**: `Enum.Material.Grass`, `Sand`, `Rock`, `Water`, and others; custom looks via `MaterialService` ([[Materials_and_SurfaceAppearance]]).
- **Bounds**: `MaxExtents` shows the terrain's region.

## Example
```lua
local terrain = workspace.Terrain

-- Carve a crater, then fill with water
terrain:FillBall(Vector3.new(0, 0, 0), 20, Enum.Material.Air)
terrain:FillBall(Vector3.new(0, -10, 0), 16, Enum.Material.Water)

-- Heightmap-based fill using noise
local function buildHill(cx: number, cz: number, size: number)
	for x = 0, size - 1, 4 do
		for z = 0, size - 1, 4 do
			local h = math.noise((cx + x) / 64, (cz + z) / 64) * 20 + 20
			terrain:FillBlock(
				CFrame.new(cx + x, h / 2, cz + z),
				Vector3.new(4, h, 4),
				Enum.Material.Grass
			)
		end
	end
end
```

## Gotchas and best practices
- Fill calls are synchronous and can hitch on large volumes. Generate in chunks across frames ([[Frame_Budgeting]], [[Task_Library]]).
- `ReadVoxels` and `WriteVoxels` are the fastest way to bulk edit; avoid thousands of small `FillBlock` calls.
- Terrain edits made on the server replicate to clients; client-only edits are local. Mass terrain changes mean large replication bursts ([[Network_Performance]], [[Replication_Engine]]).
- Water interacts with Humanoid swimming ([[Humanoid_and_Characters]]) and with raycasts via `IgnoreWater` ([[Raycasting_and_Spatial_Queries]]).
- Terrain participates in physics and streaming; huge regions affect memory and [[StreamingEnabled]].
- Rendering detail and water settings change GPU cost ([[Rendering_Pipeline]]).
- Persisting generated terrain means saving the seed and re-running generation, or storing voxel data externally ([[DataStoreService]]).
- Check current docs for any newer terrain generation and material APIs.

## Related
- [[Workspace]] — owner of `Terrain`.
- [[Procedural_Generation]] — building worlds from seeds.
- [[Noise_Functions]] — heightmaps via `math.noise`.
- [[Frame_Budgeting]] — time-slicing fills.
- [[Raycasting_and_Spatial_Queries]] — terrain queries.
- [[Materials_and_SurfaceAppearance]] — terrain material look.
- [[Rendering_Pipeline]] — terrain rendering cost.
