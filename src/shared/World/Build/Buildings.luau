--!strict
--[[
	Buildings — fills Plan blocks with a few parts each, styled by kind:
	towers with lit window bands, commercial boxes with sign bands, houses,
	warehouses, port container stacks and cranes, civic halls. Window bands
	carry the `WorldConfig.Tags.Window` tag; EnvironmentController lights them
	at dusk. Variety is deterministic per block (Core/Rng).
]]

local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Block = PlanTypes.Block
export type Job = () -> ()

local C = WorldConfig.Colors
local WINDOW_TAG = WorldConfig.Tags.Window

local Buildings = {}

local TOWER_COLORS = {
	Color3.fromRGB(70, 84, 98),
	Color3.fromRGB(122, 128, 134),
	Color3.fromRGB(48, 56, 66),
	Color3.fromRGB(150, 146, 136),
	Color3.fromRGB(88, 104, 112),
}
local COMMERCIAL_COLORS = {
	Color3.fromRGB(186, 176, 160),
	Color3.fromRGB(150, 160, 170),
	Color3.fromRGB(196, 150, 120),
	Color3.fromRGB(120, 128, 120),
}
local SIGN_COLORS = {
	Color3.fromRGB(255, 80, 70),
	Color3.fromRGB(70, 180, 255),
	Color3.fromRGB(255, 200, 60),
	Color3.fromRGB(120, 255, 140),
}
local HOUSE_COLORS = {
	Color3.fromRGB(214, 204, 186),
	Color3.fromRGB(176, 196, 206),
	Color3.fromRGB(206, 180, 160),
	Color3.fromRGB(190, 200, 170),
	Color3.fromRGB(230, 226, 214),
}
local ROOF_COLORS = {
	Color3.fromRGB(90, 60, 50),
	Color3.fromRGB(60, 64, 70),
	Color3.fromRGB(110, 80, 60),
}
local CONTAINER_COLORS = {
	Color3.fromRGB(180, 60, 40),
	Color3.fromRGB(40, 90, 160),
	Color3.fromRGB(200, 150, 40),
	Color3.fromRGB(60, 130, 80),
	Color3.fromRGB(140, 140, 150),
}

local function box(kit: Kit, category: string, cframe: CFrame, size: Vector3, color: Color3, material: Enum.Material, collide: boolean?, name: string?): BasePart
	return kit:part(category, {
		size = size,
		cframe = cframe,
		color = color,
		material = material,
		collide = collide,
		shadow = size.Y > 6,
		name = name,
	})
end

-- A lit window band wrapped around a body of footprint (x, z) at height y.
local function windowBand(kit: Kit, base: CFrame, x: number, z: number, y: number, height: number)
	local band = box(kit, "Buildings", base * CFrame.new(0, y, 0), Vector3.new(x + 0.3, height, z + 0.3), C.WindowDay, Enum.Material.Glass, false, "Windows")
	band.CastShadow = false
	band:AddTag(WINDOW_TAG)
end

local function tower(kit: Kit, block: Block, rng: Rng.Rng)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z = block.size.X - 8, block.size.Z - 8
	local height = math.max(block.size.Y, 60)
	local color = rng:Pick(TOWER_COLORS)
	local material = if rng:Chance(0.5) then Enum.Material.Glass else Enum.Material.Concrete
	local lower = if rng:Chance(0.4) then height * 0.65 else height
	box(kit, "Buildings", base * CFrame.new(0, lower / 2, 0), Vector3.new(x, lower, z), color, material, true, "Tower")
	local top = lower
	if lower < height then
		local ux, uz = x * 0.68, z * 0.68
		box(kit, "Buildings", base * CFrame.new(0, lower + (height - lower) / 2, 0), Vector3.new(ux, height - lower, uz), color, material, true, "Tower")
		top = height
		windowBand(kit, base, ux, uz, lower + (height - lower) * 0.5, 3)
	end
	local bands = math.clamp(math.floor(lower / 70), 2, 5)
	for index = 1, bands do
		windowBand(kit, base, x, z, lower * index / (bands + 1), 3)
	end
	box(kit, "Buildings", base * CFrame.new(0, top + 4, 0), Vector3.new(x * 0.4, 8, z * 0.4), C.Concrete, Enum.Material.Concrete, true, "Roof")
end

local function commercial(kit: Kit, block: Block, rng: Rng.Rng)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z, h = block.size.X - 6, block.size.Z - 6, math.max(block.size.Y, 14)
	box(kit, "Buildings", base * CFrame.new(0, h / 2, 0), Vector3.new(x, h, z), rng:Pick(COMMERCIAL_COLORS), Enum.Material.Concrete, true, "Store")
	local sign = box(kit, "Buildings", base * CFrame.new(0, h - 3, 0), Vector3.new(x + 0.4, 2.4, z + 0.4), rng:Pick(SIGN_COLORS), Enum.Material.Neon, false, "SignBand")
	sign.CastShadow = false
	windowBand(kit, base, x, z, h * 0.4, 4)
end

local function house(kit: Kit, block: Block, rng: Rng.Rng)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z, h = block.size.X - 14, block.size.Z - 14, math.max(block.size.Y - 4, 10)
	box(kit, "Buildings", base * CFrame.new(0, h / 2, 0), Vector3.new(x, h, z), rng:Pick(HOUSE_COLORS), Enum.Material.Plaster, true, "House")
	box(kit, "Buildings", base * CFrame.new(0, h + 1.5, 0), Vector3.new(x + 3, 3, z + 3), rng:Pick(ROOF_COLORS), Enum.Material.RoofShingles, true, "Roof")
	if rng:Chance(0.5) then
		windowBand(kit, base, x, z, h * 0.45, 2.5)
	end
end

local function warehouse(kit: Kit, block: Block, rng: Rng.Rng)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z, h = block.size.X - 10, block.size.Z - 10, math.max(block.size.Y, 20)
	local color = if rng:Chance(0.5) then Color3.fromRGB(150, 154, 160) else Color3.fromRGB(170, 150, 120)
	box(kit, "Buildings", base * CFrame.new(0, h / 2, 0), Vector3.new(x, h, z), color, Enum.Material.CorrodedMetal, true, "Warehouse")
	box(kit, "Buildings", base * CFrame.new(0, h + 0.75, 0), Vector3.new(x + 1, 1.5, z + 1), C.Metal, Enum.Material.Metal, true, "Roof")
end

local function port(kit: Kit, block: Block, rng: Rng.Rng)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z = block.size.X - 10, block.size.Z - 10
	box(kit, "Buildings", base * CFrame.new(0, 0.5, 0), Vector3.new(x, 1, z), C.Concrete, Enum.Material.Concrete, true, "Quay")
	for index = 1, 3 do
		local stack = rng:NextInteger(1, 3)
		local offset = (index - 2) * (z / 3.2)
		box(kit, "Buildings", base * CFrame.new(rng:Range(-x / 4, x / 4), 1 + stack * 4.3, offset), Vector3.new(x * 0.5, stack * 8.6, 9), rng:Pick(CONTAINER_COLORS), Enum.Material.CorrodedMetal, true, "Containers")
	end
	if block.id % 2 == 0 then
		-- gantry crane facing the river (east)
		local legHeight = 70
		for _, dz in { -14, 14 } do
			box(kit, "Buildings", base * CFrame.new(x / 2 - 10, legHeight / 2, dz), Vector3.new(4, legHeight, 4), Color3.fromRGB(220, 120, 40), Enum.Material.Metal, true, "CraneLeg")
		end
		box(kit, "Buildings", base * CFrame.new(x / 2 - 10, legHeight + 3, 0), Vector3.new(6, 6, 34), Color3.fromRGB(220, 120, 40), Enum.Material.Metal, true, "CraneBeam")
		box(kit, "Buildings", base * CFrame.new(x / 2 + 50, legHeight + 3, 0), Vector3.new(120, 4, 6), Color3.fromRGB(220, 120, 40), Enum.Material.Metal, false, "CraneBoom")
	end
end

local function civic(kit: Kit, block: Block, rng: Rng.Rng)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z, h = block.size.X - 12, block.size.Z - 12, math.max(block.size.Y, 24)
	box(kit, "Buildings", base * CFrame.new(0, h / 2, 0), Vector3.new(x, h, z), Color3.fromRGB(196, 190, 176), Enum.Material.Limestone, true, "Civic")
	box(kit, "Buildings", base * CFrame.new(0, h + 1, 0), Vector3.new(x + 2, 2, z + 2), Color3.fromRGB(120, 116, 110), Enum.Material.Slate, true, "Roof")
	if rng:Chance(0.7) then
		windowBand(kit, base, x, z, h * 0.5, 3)
	end
end

local STYLES: { [string]: (Kit, Block, Rng.Rng) -> () } = {
	Tower = tower,
	Commercial = commercial,
	House = house,
	Warehouse = warehouse,
	Port = port,
	Civic = civic,
}

-- Jobs that fill every ordinary block (special sites are built by Sites).
function Buildings.jobs(kit: Kit, blocks: { Block }, seed: number): { Job }
	local jobs: { Job } = {}
	local batch: { Block } = {}
	local function flush()
		local list = batch
		batch = {}
		table.insert(jobs, function()
			for _, block in list do
				local style = STYLES[block.kind]
				if style then
					style(kit, block, Rng.new(seed * 31 + block.id * 7919))
				end
			end
		end)
	end
	for _, block in blocks do
		if STYLES[block.kind] then
			table.insert(batch, block)
			if #batch >= 20 then
				flush()
			end
		end
	end
	if #batch > 0 then
		flush()
	end
	return jobs
end

Buildings.styles = STYLES

return Buildings
