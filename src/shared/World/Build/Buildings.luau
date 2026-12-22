--!strict
--[[
	Buildings — fills Plan blocks with a few parts each, styled by kind:
	towers with a podium, spandrel bands, corner fins, setback, crown, mast and
	aviation beacon and inset window cells; commercial boxes with a shopfront
	band and a dark sign backboard carrying neon tubes on the street side;
	houses, warehouses, port container stacks and cranes, civic halls.
	Window parts carry the `WorldConfig.Tags.Window` tag (EnvironmentController
	lights a deterministic subset at night); beacons carry `Tags.Beacon`.
	Variety is deterministic per block (Core/Rng); neighbours alternate dark
	glass and light concrete towers.
]]

local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Block = PlanTypes.Block
type Plan = PlanTypes.Plan
export type Job = () -> ()

local C = WorldConfig.Colors
local B = WorldConfig.Buildings
local WINDOW_TAG = WorldConfig.Tags.Window
local BEACON_TAG = WorldConfig.Tags.Beacon

local Buildings = {}

-- Large surfaces stay low-saturation (note 25): pull toward luminance grey.
local function desaturate(colors: { Color3 }): { Color3 }
	local result: { Color3 } = {}
	for _, color in colors do
		local grey = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
		table.insert(result, color:Lerp(Color3.new(grey, grey, grey), B.desaturate))
	end
	return result
end

local GLASS_TOWERS = desaturate({
	B.darkGlass,
	Color3.fromRGB(70, 84, 98),
	Color3.fromRGB(48, 56, 66),
	Color3.fromRGB(62, 74, 80),
})
local CONCRETE_TOWERS = desaturate({
	B.lightConcrete,
	Color3.fromRGB(150, 146, 136),
	Color3.fromRGB(122, 128, 134),
	Color3.fromRGB(160, 154, 146),
})
local COMMERCIAL_COLORS = desaturate({
	Color3.fromRGB(186, 176, 160),
	Color3.fromRGB(150, 160, 170),
	Color3.fromRGB(196, 150, 120),
	Color3.fromRGB(120, 128, 120),
})
local SIGN_COLORS = { -- neon tube colours (emitters keep full saturation)
	Color3.fromRGB(255, 60, 90),
	Color3.fromRGB(60, 200, 255),
	Color3.fromRGB(255, 200, 60),
	Color3.fromRGB(120, 255, 140),
}
local HOUSE_COLORS = desaturate({
	Color3.fromRGB(214, 204, 186),
	Color3.fromRGB(176, 196, 206),
	Color3.fromRGB(206, 180, 160),
	Color3.fromRGB(190, 200, 170),
	Color3.fromRGB(230, 226, 214),
})
local ROOF_COLORS = desaturate({
	Color3.fromRGB(90, 60, 50),
	Color3.fromRGB(60, 64, 70),
	Color3.fromRGB(110, 80, 60),
})
local CONTAINER_COLORS = {
	Color3.fromRGB(180, 60, 40),
	Color3.fromRGB(40, 90, 160),
	Color3.fromRGB(200, 150, 40),
	Color3.fromRGB(60, 130, 80),
	Color3.fromRGB(140, 140, 150),
}

local function box(
	kit: Kit,
	category: string,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	collide: boolean?,
	name: string?
): BasePart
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
	local band = box(
		kit,
		"Buildings",
		base * CFrame.new(0, y, 0),
		Vector3.new(x + 0.3, height, z + 0.3),
		C.WindowDay,
		Enum.Material.Glass,
		false,
		"Windows"
	)
	band.CastShadow = false
	band:AddTag(WINDOW_TAG)
end

-- One inset window cell on a face of a box (centre `base`, footprint x by z):
-- `face` 1..4 = +X, -X, +Z, -Z; `along` offset on the face, `y` its centre.
local function windowCell(
	kit: Kit,
	base: CFrame,
	x: number,
	z: number,
	face: number,
	along: number,
	y: number,
	width: number,
	height: number
)
	local depth = 0.3 -- outer face 0.15 proud of the wall, inside the spandrel plane (0.2)
	local cframe: CFrame
	local size: Vector3
	if face <= 2 then
		local sign = if face == 1 then 1 else -1
		cframe = base * CFrame.new(sign * x / 2, y, along)
		size = Vector3.new(depth, height, width)
	else
		local sign = if face == 3 then 1 else -1
		cframe = base * CFrame.new(along, y, sign * z / 2)
		size = Vector3.new(width, height, depth)
	end
	local cell = box(kit, "Buildings", cframe, size, C.WindowDay, Enum.Material.Glass, false, "WindowCell")
	cell.CastShadow = false
	cell:AddTag(WINDOW_TAG)
end

-- Spandrel bands at floor lines from `from` to `to` (exclusive of the top).
local function bands(
	kit: Kit,
	base: CFrame,
	x: number,
	z: number,
	from: number,
	to: number,
	every: number,
	color: Color3
)
	local step = B.floor * every
	local y = from + step
	while y < to - 2 do
		local band = box(
			kit,
			"Buildings",
			base * CFrame.new(0, y, 0),
			Vector3.new(x + 0.4, 1.6, z + 0.4),
			color,
			Enum.Material.Concrete,
			false,
			"Spandrel"
		)
		band.CastShadow = false
		y += step
	end
end

-- Inset lit window cells scattered over the faces of the box between
-- heights `from` and `to` (mid-floor, clear of corner fins and bands).
local function cells(
	kit: Kit,
	rng: Rng.Rng,
	base: CFrame,
	x: number,
	z: number,
	from: number,
	to: number,
	count: number
)
	local floors = math.floor((to - from) / B.floor)
	if floors < 1 then
		return
	end
	for _ = 1, count do
		local face = rng:NextInteger(1, 4)
		local faceWidth = if face <= 2 then z else x
		local bays = rng:NextInteger(1, 3)
		local width = math.min(bays * 8, faceWidth - 6)
		if width < 4 then
			continue
		end
		local along = rng:Range(-(faceWidth - width) / 2 + 2, (faceWidth - width) / 2 - 2)
		local floorIndex = rng:NextInteger(0, floors - 1)
		local y = from + floorIndex * B.floor + B.floor / 2
		windowCell(kit, base, x, z, face, along, y, width, B.floor * 0.7)
	end
end

export type TowerShape = { x: number, z: number, height: number, lower: number, ux: number, uz: number }

-- The tower massing tower() builds for `block` (footprint, height, setback),
-- replaying the same per-block random sequence. Pure; used by the Skyline.
function Buildings.towerShape(block: Block, seed: number): TowerShape
	local rng = Rng.new(seed * 31 + block.id * 7919)
	local x, z = block.size.X - 8, block.size.Z - 8
	local height = math.max(block.size.Y, 60)
	rng:Pick(if block.id % 2 == 0 then GLASS_TOWERS else CONCRETE_TOWERS) -- colour draw, as in tower()
	local podium = B.floor * B.podiumFloors
	local lower = height
	if rng:Chance(B.setbackChance) then
		lower = math.max(podium + B.floor * 4, math.floor(height * 0.68 / B.floor) * B.floor)
	end
	local ux, uz = if lower < height then x * 0.7 else x, if lower < height then z * 0.7 else z
	return { x = x, z = z, height = height, lower = lower, ux = ux, uz = uz }
end

local function tower(kit: Kit, block: Block, rng: Rng.Rng)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z = block.size.X - 8, block.size.Z - 8
	local height = math.max(block.size.Y, 60)
	local dark = block.id % 2 == 0 -- neighbours alternate dark glass / light concrete
	local color = if dark then rng:Pick(GLASS_TOWERS) else rng:Pick(CONCRETE_TOWERS)
	local material = if dark then Enum.Material.Glass else Enum.Material.Concrete
	local trim = if dark then B.trimDark else B.trimLight
	local floors = math.floor(height / B.floor)
	local every = if floors > B.tallFloors then B.tallBandFloors else B.bandFloors

	-- podium: two wider floors with a lit shopfront band
	local podium = B.floor * B.podiumFloors
	box(
		kit,
		"Buildings",
		base * CFrame.new(0, podium / 2, 0),
		Vector3.new(x + 6, podium, z + 6),
		trim,
		Enum.Material.Concrete,
		true,
		"Podium"
	)
	windowBand(kit, base, x + 6, z + 6, podium * 0.4, B.floor * 0.5)

	-- shaft (+ optional setback): spandrel bands, corner fins, window cells
	local lower = height
	if rng:Chance(B.setbackChance) then
		lower = math.max(podium + B.floor * 4, math.floor(height * 0.68 / B.floor) * B.floor)
	end
	box(kit, "Buildings", base * CFrame.new(0, lower / 2, 0), Vector3.new(x, lower, z), color, material, true, "Tower")
	bands(kit, base, x, z, podium, lower, every, trim)
	for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local fin = box(
			kit,
			"Buildings",
			base * CFrame.new(corner[1] * x / 2, lower / 2, corner[2] * z / 2),
			Vector3.new(1.2, lower, 1.2),
			trim,
			Enum.Material.Concrete,
			false,
			"Fin"
		)
		fin.CastShadow = false
	end
	local total = rng:NextInteger(B.cells[1], B.cells[2])
	local top = lower
	local ux, uz = x, z
	if lower < height then
		ux, uz = x * 0.7, z * 0.7
		box(
			kit,
			"Buildings",
			base * CFrame.new(0, lower + (height - lower) / 2, 0),
			Vector3.new(ux, height - lower, uz),
			color,
			material,
			true,
			"Tower"
		)
		bands(kit, base, ux, uz, lower, height, every, trim)
		top = height
		local upperShare = math.floor(total * (height - lower) / (height - podium) + 0.5)
		cells(kit, rng, base, ux, uz, lower, height, upperShare)
		total -= upperShare
	end
	cells(kit, rng, base, x, z, podium, lower, total)

	-- crown: parapet cap + mechanical box; mast with an aviation beacon on tall towers
	box(
		kit,
		"Buildings",
		base * CFrame.new(0, top + 0.6, 0),
		Vector3.new(ux + 0.8, 1.2, uz + 0.8),
		trim,
		Enum.Material.Concrete,
		true,
		"Parapet"
	)
	box(
		kit,
		"Buildings",
		base * CFrame.new(0, top + 5, 0),
		Vector3.new(ux * 0.4, 8, uz * 0.4),
		C.Concrete,
		Enum.Material.Concrete,
		true,
		"Roof"
	)
	if height > B.beaconHeight then
		local mastBase = top + 9
		local mast = box(
			kit,
			"Buildings",
			base * CFrame.new(0, mastBase + B.mastHeight / 2, 0),
			Vector3.new(0.6, B.mastHeight, 0.6),
			C.Metal,
			Enum.Material.Metal,
			false,
			"Mast"
		)
		mast.CastShadow = false
		local beacon = kit:part("Buildings", {
			size = Vector3.new(1, 1, 1),
			cframe = base * CFrame.new(0, mastBase + B.mastHeight + 0.5, 0),
			color = WorldConfig.Windows.beaconOff,
			material = Enum.Material.SmoothPlastic,
			shape = Enum.PartType.Ball,
			name = "Beacon",
		})
		beacon:AddTag(BEACON_TAG)
	end
end

-- Side of a box (1..4 = +X, -X, +Z, -Z) closest to a city street.
local function streetFace(roadCells: { [number]: boolean }?, centre: Vector3, x: number, z: number): number
	if not roadCells then
		return 4
	end
	local best, bestScore = 4, -1
	local normals = { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }
	for face, normal in normals do
		local extent = if face <= 2 then x / 2 else z / 2
		local score = 0
		for _, reach in { 20, 40, 60 } do
			local probe = centre + normal * (extent + reach)
			local cx, cz = math.floor(probe.X / 32), math.floor(probe.Z / 32)
			for dx = -1, 1 do
				for dz = -1, 1 do
					if roadCells[cx * 100000 + cz + dx * 100000 + dz] then
						score += 1
					end
				end
			end
		end
		if score > bestScore then
			best, bestScore = face, score
		end
	end
	return best
end

local function commercial(kit: Kit, block: Block, rng: Rng.Rng, roadCells: { [number]: boolean }?)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z, h = block.size.X - 6, block.size.Z - 6, math.max(block.size.Y, 14)
	box(
		kit,
		"Buildings",
		base * CFrame.new(0, h / 2, 0),
		Vector3.new(x, h, z),
		rng:Pick(COMMERCIAL_COLORS),
		Enum.Material.Concrete,
		true,
		"Store"
	)
	windowBand(kit, base, x, z, h * 0.4, 4) -- shopfront glass
	-- dark backboard with 2-4 neon tubes on the street side (not a neon box)
	local face = streetFace(roadCells, block.center, x, z)
	local faceWidth = if face <= 2 then z else x
	local length = faceWidth * rng:Range(0.45, 0.7)
	local y = h - 3
	local function onFace(offset: number, along: number, height: number): CFrame
		if face <= 2 then
			local sign = if face == 1 then 1 else -1
			return base * CFrame.new(sign * (x / 2 + offset), height, along)
		end
		local sign = if face == 3 then 1 else -1
		return base * CFrame.new(along, height, sign * (z / 2 + offset))
	end
	local function sized(alongLength: number, height: number, depth: number): Vector3
		return if face <= 2 then Vector3.new(depth, height, alongLength) else Vector3.new(alongLength, height, depth)
	end
	local board = box(
		kit,
		"Buildings",
		onFace(0.25, 0, y),
		sized(length, 3.6, 0.5),
		B.backboard,
		Enum.Material.SmoothPlastic,
		false,
		"SignBoard"
	)
	board.CastShadow = false
	local tubes = rng:NextInteger(B.signTubes[1], B.signTubes[2])
	local tubeColor = rng:Pick(SIGN_COLORS)
	local slot = length / tubes
	for index = 1, tubes do
		local along = -length / 2 + slot * (index - 0.5)
		local tubeLength = slot * rng:Range(0.55, 0.85)
		local lift = if index % 2 == 0 then 0.7 else -0.7
		local tube = box(
			kit,
			"Buildings",
			onFace(0.65, along, y + lift),
			sized(tubeLength, 0.5, 0.3),
			tubeColor,
			Enum.Material.Neon,
			false,
			"SignTube"
		)
		tube.CastShadow = false
	end
end

local function house(kit: Kit, block: Block, rng: Rng.Rng)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z, h = block.size.X - 14, block.size.Z - 14, math.max(block.size.Y - 4, 10)
	box(
		kit,
		"Buildings",
		base * CFrame.new(0, h / 2, 0),
		Vector3.new(x, h, z),
		rng:Pick(HOUSE_COLORS),
		Enum.Material.Plaster,
		true,
		"House"
	)
	box(
		kit,
		"Buildings",
		base * CFrame.new(0, h + 1.5, 0),
		Vector3.new(x + 3, 3, z + 3),
		rng:Pick(ROOF_COLORS),
		Enum.Material.RoofShingles,
		true,
		"Roof"
	)
	if rng:Chance(0.5) then
		windowBand(kit, base, x, z, h * 0.45, 2.5)
	end
end

local function warehouse(kit: Kit, block: Block, rng: Rng.Rng)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z, h = block.size.X - 10, block.size.Z - 10, math.max(block.size.Y, 20)
	local color = if rng:Chance(0.5) then Color3.fromRGB(150, 154, 160) else Color3.fromRGB(170, 150, 120)
	box(
		kit,
		"Buildings",
		base * CFrame.new(0, h / 2, 0),
		Vector3.new(x, h, z),
		color,
		Enum.Material.CorrodedMetal,
		true,
		"Warehouse"
	)
	box(
		kit,
		"Buildings",
		base * CFrame.new(0, h + 0.75, 0),
		Vector3.new(x + 1, 1.5, z + 1),
		C.Metal,
		Enum.Material.Metal,
		true,
		"Roof"
	)
end

local function port(kit: Kit, block: Block, rng: Rng.Rng)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z = block.size.X - 10, block.size.Z - 10
	box(
		kit,
		"Buildings",
		base * CFrame.new(0, 0.5, 0),
		Vector3.new(x, 1, z),
		C.Concrete,
		Enum.Material.Concrete,
		true,
		"Quay"
	)
	for index = 1, 3 do
		local stack = rng:NextInteger(1, 3)
		local offset = (index - 2) * (z / 3.2)
		box(
			kit,
			"Buildings",
			base * CFrame.new(rng:Range(-x / 4, x / 4), 1 + stack * 4.3, offset),
			Vector3.new(x * 0.5, stack * 8.6, 9),
			rng:Pick(CONTAINER_COLORS),
			Enum.Material.CorrodedMetal,
			true,
			"Containers"
		)
	end
	if block.id % 2 == 0 then
		-- gantry crane facing the river (east)
		local legHeight = 70
		for _, dz in { -14, 14 } do
			box(
				kit,
				"Buildings",
				base * CFrame.new(x / 2 - 10, legHeight / 2, dz),
				Vector3.new(4, legHeight, 4),
				Color3.fromRGB(220, 120, 40),
				Enum.Material.Metal,
				true,
				"CraneLeg"
			)
		end
		box(
			kit,
			"Buildings",
			base * CFrame.new(x / 2 - 10, legHeight + 3, 0),
			Vector3.new(6, 6, 34),
			Color3.fromRGB(220, 120, 40),
			Enum.Material.Metal,
			true,
			"CraneBeam"
		)
		box(
			kit,
			"Buildings",
			base * CFrame.new(x / 2 + 50, legHeight + 3, 0),
			Vector3.new(120, 4, 6),
			Color3.fromRGB(220, 120, 40),
			Enum.Material.Metal,
			false,
			"CraneBoom"
		)
	end
end

local function civic(kit: Kit, block: Block, rng: Rng.Rng)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z, h = block.size.X - 12, block.size.Z - 12, math.max(block.size.Y, 24)
	box(
		kit,
		"Buildings",
		base * CFrame.new(0, h / 2, 0),
		Vector3.new(x, h, z),
		Color3.fromRGB(196, 190, 176),
		Enum.Material.Limestone,
		true,
		"Civic"
	)
	box(
		kit,
		"Buildings",
		base * CFrame.new(0, h + 1, 0),
		Vector3.new(x + 2, 2, z + 2),
		Color3.fromRGB(120, 116, 110),
		Enum.Material.Slate,
		true,
		"Roof"
	)
	if rng:Chance(0.7) then
		windowBand(kit, base, x, z, h * 0.5, 3)
	end
end

local STYLES: { [string]: (Kit, Block, Rng.Rng, { [number]: boolean }?) -> () } = {
	Tower = tower,
	Commercial = commercial,
	House = house,
	Warehouse = warehouse,
	Port = port,
	Civic = civic,
}

-- Spatial set (32-stud cells) of city street lane points; used to turn shop
-- signs toward the street.
local function streetCells(plan: Plan?): { [number]: boolean }?
	if not plan then
		return nil
	end
	local result: { [number]: boolean } = {}
	for _, lane in plan.lanes do
		if lane.class == "Arterial" or lane.class == "Street" then
			for index = 2, #lane.points do
				local a, b = lane.points[index - 1], lane.points[index]
				local steps = math.max(1, math.ceil((b - a).Magnitude / 24))
				for step = 0, steps do
					local p = a + (b - a) * (step / steps)
					result[math.floor(p.X / 32) * 100000 + math.floor(p.Z / 32)] = true
				end
			end
		end
	end
	return result
end

-- Jobs that fill every ordinary block (special sites are built by Sites).
-- `plan` (optional) lets shop signs face the street.
function Buildings.jobs(kit: Kit, blocks: { Block }, seed: number, plan: Plan?): { Job }
	local jobs: { Job } = {}
	local roadCells: { [number]: boolean }? = nil
	local cellsReady = false
	local batch: { Block } = {}
	local function flush()
		local list = batch
		batch = {}
		table.insert(jobs, function()
			if not cellsReady then
				roadCells = streetCells(plan)
				cellsReady = true
			end
			for _, block in list do
				local style = STYLES[block.kind]
				if style then
					style(kit, block, Rng.new(seed * 31 + block.id * 7919), roadCells)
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
