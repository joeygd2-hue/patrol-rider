--!strict
--[[
	RoadGrain — asphalt grain visible from the chase camera (owner target 6).

	The built-in Asphalt material is too fine to read at speed, so the road
	surfaces (tag RoadSurface) nearest the camera get Texture overlays on
	their top face: a light aggregate speckle and a darker mottle at a
	different scale (WorldConfig.RoadGrain.layers), lit like the road itself
	(so the grain is strongest inside the car's own light pools). Only the
	`maxSurfaces` nearest surfaces within `radius` carry overlays; textures
	are pooled and moved between surfaces, re-evaluated every `interval`.
	graphicsLow: `lowMaxSurfaces` surfaces with the first layer only.
	The texture id is config, so the local session can swap the built-in
	noise for an uploaded asphalt texture without code changes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.WorldConfig)

local GRAIN = WorldConfig.RoadGrain

type Surface = { part: BasePart, index: number, layers: { Texture }?, distance: number, mark: number }

local RoadGrain = {}

local surfaces: { Surface } = {}
local surfaceOf: { [Instance]: Surface } = {}
local pool: { Texture } = {}
local order: { number } = {} -- scratch: surface indices in range
local timer = math.huge
local mark = 0
local dressed = 0

local function byDistance(a: number, b: number): boolean
	return surfaces[a].distance < surfaces[b].distance
end

local function newTexture(): Texture
	local texture = table.remove(pool)
	if texture then
		return texture
	end
	local created = Instance.new("Texture")
	created.Name = "Grain"
	created.Face = Enum.NormalId.Top
	return created
end

local function undress(surface: Surface)
	local layers = surface.layers
	if not layers then
		return
	end
	surface.layers = nil
	dressed -= 1
	for _, texture in layers do
		texture.Parent = nil
		table.insert(pool, texture)
	end
end

local function dress(surface: Surface, layerCount: number)
	if surface.layers and #(surface.layers :: { Texture }) == layerCount then
		return
	end
	undress(surface)
	local layers: { Texture } = {}
	for index = 1, layerCount do
		local look = GRAIN.layers[index]
		local texture = newTexture()
		texture.Texture = GRAIN.texture
		texture.StudsPerTileU = look.studsPerTile
		texture.StudsPerTileV = look.studsPerTile
		texture.OffsetStudsU = look.offset
		texture.OffsetStudsV = look.offset * 0.61
		texture.Color3 = look.color
		texture.Transparency = look.transparency
		texture.Parent = surface.part
		table.insert(layers, texture)
	end
	surface.layers = layers
	dressed += 1
end

function RoadGrain.track(part: Instance)
	if not part:IsA("BasePart") or surfaceOf[part] then
		return
	end
	local surface: Surface = { part = part, index = #surfaces + 1, layers = nil, distance = 0, mark = 0 }
	table.insert(surfaces, surface)
	surfaceOf[part] = surface
	timer = math.huge -- evaluate on the next update
end

function RoadGrain.untrack(part: Instance)
	local surface = surfaceOf[part]
	if not surface then
		return
	end
	if surface.layers then
		-- streamed out or destroyed: its textures go with it (a destroyed
		-- instance cannot be reparented), so they are not pooled
		surface.layers = nil
		dressed -= 1
	end
	surfaceOf[part] = nil
	local last = surfaces[#surfaces]
	surfaces[surface.index] = last
	last.index = surface.index
	surfaces[#surfaces] = nil
end

-- Distance (studs) from `point` to the part's box. Pure.
function RoadGrain.boxDistance(cframe: CFrame, size: Vector3, point: Vector3): number
	local o = cframe:PointToObjectSpace(point)
	local dx = math.max(math.abs(o.X) - size.X / 2, 0)
	local dy = math.max(math.abs(o.Y) - size.Y / 2, 0)
	local dz = math.max(math.abs(o.Z) - size.Z / 2, 0)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Re-evaluates which surfaces carry grain around `origin`.
function RoadGrain.update(origin: Vector3, dt: number, lowGraphics: boolean)
	timer += dt
	if timer < GRAIN.interval then
		return
	end
	timer = 0
	local maxCount = if not GRAIN.enabled then 0 elseif lowGraphics then GRAIN.lowMaxSurfaces else GRAIN.maxSurfaces
	local layerCount = if lowGraphics then math.min(1, #GRAIN.layers) else #GRAIN.layers
	mark += 1
	table.clear(order)
	if maxCount > 0 then
		for index, surface in surfaces do
			local part = surface.part
			local distance = RoadGrain.boxDistance(part.CFrame, part.Size, origin)
			surface.distance = distance
			if distance <= GRAIN.radius then
				table.insert(order, index)
			end
		end
		if #order > maxCount then
			table.sort(order, byDistance)
		end
		for rank = 1, math.min(#order, maxCount) do
			local surface = surfaces[order[rank]]
			surface.mark = mark
			dress(surface, layerCount)
		end
	end
	for _, surface in surfaces do
		if surface.mark ~= mark and surface.layers then
			undress(surface)
		end
	end
end

-- Number of surfaces carrying grain overlays.
function RoadGrain.dressedCount(): number
	return dressed
end

return RoadGrain
