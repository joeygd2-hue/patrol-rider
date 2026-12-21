---
tags: [graphics, editableimage, editablemesh, procedural, no-upload]
source-types: [official-docs, own-analysis]
licence: own words; API facts from Roblox Creator Docs reference pages (CC BY 4.0), copies in ../Sources/Pipeline/
---
# 21 — EditableImage / EditableMesh: procedural textures and meshes without uploads

> **Takeaway:** This is the only way to get *textures* (asphalt grain, window grids, sign faces,
> plates) and *curved meshes* into a code-built place without uploading assets. It works on clients and
> servers, **but fails in published games until the owner turns on "Enable Mesh / Image APIs"**
> (Creator Dashboard ⟩ Configure ⟩ Settings; Studio: Experience Settings ⟩ Security ⟩ "Allow Mesh / Image
> APIs"), it has strict client memory budgets (creation can return nil), images max 1024², meshes max
> 60,000 vertices / 20,000 triangles. Use it for a few shared, small, reused images — not per-object art.

## Sources

- `../Sources/Pipeline/reference_engine_classes_EditableImage.yaml.md` and
  `..._EditableMesh.yaml.md` (Roblox API reference, CC BY 4.0): toggle, permissions, memory limits,
  `Size` max 1024×1024 and not resizable, one EditableImage updated on screen per frame,
  `AssetService:CreateDataModelContentAsync()` converts a finished editable to opaque `Content` to save
  budget, EditableMesh limit 60,000 vertices / 20,000 triangles (quads count as 2).
- research/05 §11.9 (API summary, `Content.fromObject`, `CreateMeshPartAsync`).
- Verified in type defs: `AssetService:CreateEditableImage(options?)`, `EditableImage:WritePixelsBuffer
  (position, size, buffer)`, `DrawRectangle(position, size, color, transparency?, …)`,
  `Content.fromObject(object)`, `AssetService:CreateDataModelContentAsync(content, options?)`.
- Property support (cloned API reference): `Decal.TextureContent` and `MeshPart.TextureContent` accept
  `EditableImage` (security None — scriptable). `Texture` inherits `TextureContent` from `Decal`.
  `SurfaceAppearance.ColorMapContent` can hold an EditableImage but its **write security is
  PluginSecurity** (not from game scripts). `MaterialVariant` maps are PluginSecurity → **no procedural
  MaterialVariants at runtime**.

## What it can do for PATROLRIDER (ranked)

| Use | How | Images | Value |
|---|---|---|---|
| Facade window atlas | 512² or 256² image, transparent cells; `Texture` on invisible shell over a neon/dark core (note 13) | 2–4 | Very high (city looks built, lit grid at night) |
| Asphalt grain + tyre-darkened lanes | 256² noise tile, `Texture` on road slabs with `StudsPerTileU/V = 16`, Color multiply, Transparency 0.4 | 1–2 | High at speed close to camera; costs one texture per road part (~1,500) — use only on highway lanes near the camera (client adds/removes textures within 600 studs) |
| Dashed lane line texture | 64×512 image (dash/gap), `Texture` on one transparent strip per lane per run | 1 | Saves ~4,000 parts vs. geometry dashes |
| Licence plates, unit numbers | `DrawRectangle` + glyph atlas → `Decal.TextureContent` | 1 per car (small, 128×64) | Medium |
| Sign faces / chevrons | draw arrows/borders → `Decal` | few | Medium |
| Minimap tiles | draw road graph lines | 4–16 | UI |
| Curved guardrail / barrier / tunnel meshes | `EditableMesh` swept profiles → `AssetService:CreateMeshPartAsync(Content.fromObject(mesh))` | — | High visual, complex; prefer `GeometryService:SweepPartAsync` (beta "Solid Modeling On Meshes", UNVERIFIED in live servers) or offline Blender meshes |

## Luau — procedural window atlas with a fallback

```lua
--!strict
local AssetService = game:GetService("AssetService")

local function makeWindowAtlas(seed: number): Content?
	local ok, img = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(256, 256) })
	end)
	if not ok or img == nil then
		return nil -- toggle off in a published game, or client memory budget exhausted
	end
	local W, H = 256, 256
	local cols, rows = 4, 8           -- 4 bays × 8 floors per tile
	local cw, ch = W // cols, H // rows
	local buf = buffer.create(W * H * 4)
	local rng = Random.new(seed)
	for cy = 0, rows - 1 do
		for cx = 0, cols - 1 do
			local blind = rng:NextNumber() < 0.3     -- opaque dark cell (unlit / blinds)
			for y = cy * ch, (cy + 1) * ch - 1 do
				for x = cx * cw, (cx + 1) * cw - 1 do
					local lx, ly = x - cx * cw, y - cy * ch
					local frame = lx < 3 or lx >= cw - 3 or ly < 5 or ly >= ch - 2 -- mullions + spandrel
					local i = (y * W + x) * 4
					if frame then
						buffer.writeu8(buf, i, 58); buffer.writeu8(buf, i + 1, 62); buffer.writeu8(buf, i + 2, 68); buffer.writeu8(buf, i + 3, 255)
					elseif blind then
						buffer.writeu8(buf, i, 30); buffer.writeu8(buf, i + 1, 32); buffer.writeu8(buf, i + 2, 36); buffer.writeu8(buf, i + 3, 255)
					else
						buffer.writeu8(buf, i, 0); buffer.writeu8(buf, i + 1, 0); buffer.writeu8(buf, i + 2, 0); buffer.writeu8(buf, i + 3, 0) -- transparent: core shows
					end
				end
			end
		end
	end
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), buf)
	-- Optional: free the editable budget once final (verified signature; behaviour UNVERIFIED in live games)
	local ok2, opaque = pcall(function()
		return AssetService:CreateDataModelContentAsync(Content.fromObject(img))
	end)
	if ok2 and opaque then
		img:Destroy()
		return opaque
	end
	return Content.fromObject(img)
end

local function applyFacade(shell: BasePart, atlas: Content, face: Enum.NormalId, offsetU: number)
	local t = Instance.new("Texture")
	t.TextureContent = atlas
	t.Face = face
	t.StudsPerTileU = 32 -- 4 bays × 8 studs
	t.StudsPerTileV = 96 -- 8 floors × 12 studs
	t.OffsetStudsU = offsetU
	t.Parent = shell
end
```

Generate on **each client** (editable content is local to the peer that made it; research/05 §11.9),
once at start, 2–4 atlases shared by all buildings (multi-referencing one image saves budget —
official note).

## Procedure

1. Owner turns on the toggle (Creator Dashboard) — required before any of this ships.
2. Implement behind a feature flag with a geometry fallback (note 13's lit cells) when creation returns nil.
3. Measure memory in the Developer Console (F9 ⟩ Memory ⟩ GraphicsTexture) on a 3 GB Android phone.
4. Long-term: turn the best procedural images into real assets with
   `AssetService:CreatePlatformContentAsync` from a Studio/Open Cloud Luau context (research/05 §11.9,
   §16.3) — then the toggle and memory budget no longer matter.

## Common mistakes

- No nil-check (crash on low-memory phones or with the toggle off).
- Per-building unique images (budget exhaustion).
- Updating several displayed EditableImages each frame (only one updates on screen per frame).
- Trying to drive `SurfaceAppearance`/`MaterialVariant` maps from game scripts (PluginSecurity).
- Expecting server-made editables to replicate to clients (treat as local).

## Apply to PATROLRIDER

- [ ] Owner action: enable "Enable Mesh / Image APIs" (record in `coordination/`), only after reviewing
  the Terms of Use link on the API page.
- [ ] New `src/client/Controllers/ProceduralTextureController.luau`: atlases + application to tagged
  shells (`FacadeShell` tag from `Buildings.luau`), fallback to geometry.
- [ ] `src/shared/World/Build/Buildings.luau`: emit an invisible `FacadeShell` part per tower.
