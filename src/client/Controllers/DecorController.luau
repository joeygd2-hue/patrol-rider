--!strict
--[[
	DecorController — builds the client-only decoration (World/Build/Decor:
	cat's eyes, guardrail posts, trees, delineators) in the cells near the
	camera, from a pool of anchored, non-colliding, non-queryable parts.

	  * every WorldConfig.Decor.interval seconds: cells whose centre is within
	    `radius` (graphicsLow: `lowRadius`) of the camera are queued nearest
	    first; built cells beyond radius + hysteresis go back to the pool;
	  * two layers: a cell within `nearRadius` (graphicsLow: `lowNearRadius`)
	    gets all its items, a farther one only its far-layer items (trees);
	    the near items of a cell beyond nearRadius + hysteresis are released;
	  * every frame: at most `partsPerFrame` parts are placed (no hitches);
	  * parts carry their kind's tag/attribute, so EnvironmentController
	    restyles them (cat's eyes glow at night) like server-built parts.

	  * once the road kit's meshes are built (pack `kit_road`, CarMesh/
	    MeshFactory) the cells are laid out again with modelled barriers, rails,
	    noise walls and lamp poles in place of the plain decoration blocks. The
	    server's blocks stay inside them as colliders and as the far view.

	Nothing here is replicated or collides; the server never builds decor.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Decor = require(Shared.World.Build.Decor)
local RoadKitConfig = require(Shared.Config.RoadKitConfig)
local Trove = require(Shared.Core.Trove)
local WorldConfig = require(Shared.Config.WorldConfig)
local WorldData = require(Shared.World.WorldData)

local Lamps = require(script.Parent.Environment.Lamps)
local MeshFactory = require(script.Parent.Parent.CarMesh.MeshFactory)
local ProfileController = require(script.Parent.ProfileController)

type Cell = Decor.Cell

local DecorController = {
	Priority = 70,
	MESH_PRIORITY = 3.8, -- right after the player's own car (CarMeshController.PRIORITY)
}

local CONFIG = WorldConfig.Decor
local trove = Trove.new()
local set: Decor.DecorSet? = nil
local folder: Folder? = nil
local built: { [number]: { BasePart } } = {} -- cell key -> parts placed so far
local progress: { [number]: number } = {} -- cell key -> next item index
local queue: { Cell } = {} -- cells to build, farthest first (pop from the end)
local pool: { BasePart } = {}
type Clones = { template: MeshPart, offset: Vector3, size: Vector3, pool: { BasePart } }
local clones: { [string]: Clones } = {} -- road kit piece -> its template and spare clones
local timer = math.huge
local placed = 0

local function byDistanceDescending(a: Cell, b: Cell): boolean
	return a.distance > b.distance
end

local function newPart(): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- A clone of a road kit piece; the item's size is a scale.
local function placeMesh(item: Decor.Item, source: Clones, parent: Instance): BasePart
	local part = table.remove(source.pool)
	if not part then
		local fresh = source.template:Clone()
		fresh.Name = item.kind
		fresh.Anchored = true
		part = fresh
	end
	local found = part :: BasePart
	found.Size = source.size * item.size
	found.CFrame = item.cframe * CFrame.new(source.offset * item.size)
	found.Parent = parent
	placed += 1
	return found
end

local function place(item: Decor.Item, parent: Instance): BasePart
	local kind = Decor.KINDS[item.kind]
	local source = if kind.mesh then clones[kind.mesh] else nil
	if source then
		return placeMesh(item, source, parent)
	end
	local part = table.remove(pool) or newPart()
	part.Name = item.kind
	part.Size = item.size
	part.CFrame = item.cframe
	part.Color = kind.colors[item.variant] or kind.colors[1]
	part.Material = kind.material;
	(part :: Part).Shape = kind.shape or Enum.PartType.Block
	part.CastShadow = kind.shadow == true
	local values = kind.values
	if kind.attribute then
		part:SetAttribute(kind.attribute, if values then values[item.variant] else nil)
	end
	part.Parent = parent
	if kind.tag then
		part:AddTag(kind.tag)
	end
	placed += 1
	return part
end

local function recycle(part: BasePart)
	for _, tag in part:GetTags() do
		part:RemoveTag(tag)
	end
	part.Parent = nil
	local kind = Decor.KINDS[part.Name]
	local source = if kind and kind.mesh then clones[kind.mesh] else nil
	table.insert(if source then source.pool else pool, part)
end

local function release(key: number)
	local parts = built[key]
	if not parts then
		return
	end
	for _, part in parts do
		recycle(part)
	end
	placed -= #parts
	built[key] = nil
	progress[key] = nil
end

-- Releases a cell's parts beyond its first `keep` items (its near layer).
local function trim(key: number, keep: number)
	local parts = built[key]
	if not parts or #parts <= keep then
		return
	end
	for index = #parts, keep + 1, -1 do
		recycle(parts[index])
		parts[index] = nil
		placed -= 1
	end
	progress[key] = keep + 1
end

local function cameraPosition(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

-- Re-plans which cells should exist around `origin` (queue + releases).
local function refresh(origin: Vector3)
	local current = set
	if not current then
		return
	end
	local low = ProfileController.getSetting("graphicsLow") == true
	local radius = if low then CONFIG.lowRadius else CONFIG.radius
	local nearRadius = math.min(if low then CONFIG.lowNearRadius else CONFIG.nearRadius, radius)
	local keep = radius + CONFIG.hysteresis
	local nearKeep = nearRadius + CONFIG.hysteresis
	local flat = Vector3.new(origin.X, 0, origin.Z)
	for key in built do
		local cell = current.cells[key]
		local distance = if cell then (cell.centre - flat).Magnitude else math.huge
		if not cell or distance > keep then
			release(key)
		elseif distance > nearKeep then
			trim(key, cell.farCount)
		end
	end
	table.clear(queue)
	local size = current.cellSize
	for cx = math.floor((origin.X - radius) / size), math.floor((origin.X + radius) / size) do
		for cz = math.floor((origin.Z - radius) / size), math.floor((origin.Z + radius) / size) do
			local cell = current.cells[Decor.key(cx, cz)]
			if cell then
				local distance = (cell.centre - flat).Magnitude
				local want = if distance <= nearRadius then #cell.items else cell.farCount
				if distance <= radius and (progress[cell.key] or 1) <= want then
					cell.distance = distance
					cell.want = want
					table.insert(queue, cell)
				end
			end
		end
	end
	table.sort(queue, byDistanceDescending)
end

-- Places up to `budget` parts from the queue, nearest cell first.
local function buildSome(budget: number)
	local parent = folder
	if not parent then
		return
	end
	local remaining = budget
	while remaining > 0 and #queue > 0 do
		local cell = queue[#queue]
		local parts = built[cell.key]
		if not parts then
			parts = {}
			built[cell.key] = parts
		end
		local index = progress[cell.key] or 1
		local items = cell.items
		local want = math.min(cell.want, #items)
		while remaining > 0 and index <= want do
			table.insert(parts, place(items[index], parent))
			index += 1
			remaining -= 1
		end
		progress[cell.key] = index
		if index > want then
			queue[#queue] = nil
		end
	end
end

-- One frame of decor work; driven by Heartbeat, exposed for tests. Does not yield.
function DecorController.update(dt: number)
	timer += dt
	if timer >= CONFIG.interval then
		timer = 0
		refresh(cameraPosition())
	end
	buildSome(CONFIG.partsPerFrame)
end

-- The road kit's meshes are ready: lay every cell out again with them.
local function useKit(kit: MeshFactory.Set)
	local current = set
	if not current then
		return
	end
	for _, piece in kit.pieces do
		if RoadKitConfig.looks[piece.name] and not clones[piece.name] then
			piece.template.Transparency = RoadKitConfig.looks[piece.name].transparency or 0
			clones[piece.name] = {
				template = piece.template,
				offset = piece.offset,
				size = piece.template.Size,
				pool = {},
			}
		end
	end
	for name in RoadKitConfig.looks do
		if not clones[name] then
			return -- an incomplete pack: keep the blocks
		end
	end
	local keys = {}
	for key in built do
		table.insert(keys, key)
	end
	for _, key in keys do
		release(key)
	end
	table.clear(queue)
	Decor.choose(current, true)
	Lamps.useModelledPoles()
	timer = math.huge
end

-- Counts for tests and the debug overlay: parts placed, pooled, cells live, queued.
function DecorController.getStats(): { placed: number, pooled: number, cells: number, queued: number }
	local cells = 0
	for _ in built do
		cells += 1
	end
	local pooled = #pool
	for _, source in clones do
		pooled += #source.pool
	end
	return { placed = placed, pooled = pooled, cells = cells, queued = #queue }
end

-- The generated decoration set (nil before Start).
function DecorController.getSet(): Decor.DecorSet?
	return set
end

function DecorController.Init(_self: any) end

function DecorController.Start(_self: any)
	set = Decor.build(WorldData.get().plan)
	local localFolder = Instance.new("Folder")
	localFolder.Name = "LocalDecor"
	localFolder.Parent = workspace
	folder = localFolder
	trove:Add(localFolder)
	trove:Add(RunService.Heartbeat:Connect(DecorController.update))
	MeshFactory.request(RoadKitConfig.pack, DecorController.MESH_PRIORITY, useKit)
end

return DecorController
