--!strict
--[[
	LowRise — the small buildings: commercial boxes (shopfront glass, a dark
	sign backboard with neon tubes on the street side that light only at
	night), houses (plaster body, gable roof of two wedges, a front window
	panel on the street side), warehouses, port container stacks and cranes,
	civic halls. Each builder takes the block, a per-block Rng and the street
	cell set (to find the street side).
]]

local Facades = require(script.Parent.Facades)
local Frontage = require(script.Parent.Frontage)
local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local Towers = require(script.Parent.Towers)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Block = PlanTypes.Block
export type Cells = { [number]: boolean }

local C = WorldConfig.Colors
local B = WorldConfig.Buildings
local H = WorldConfig.Houses
local desaturate = Towers.desaturate

local COMMERCIAL_COLORS = desaturate({
	Color3.fromRGB(186, 176, 160),
	Color3.fromRGB(150, 160, 170),
	Color3.fromRGB(196, 150, 120),
	Color3.fromRGB(120, 128, 120),
})
local SIGN_LOOKS = Frontage.signLooks
local FR = WorldConfig.Frontage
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

local LowRise = {}
LowRise.signLooks = SIGN_LOOKS

local function box(
	kit: Kit,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	collide: boolean?,
	name: string?
): BasePart
	return kit:part("Buildings", {
		size = size,
		cframe = cframe,
		color = color,
		material = material,
		collide = collide,
		shadow = size.Y > 6,
		name = name,
	})
end

-- Side of a box (1..4 = +X, -X, +Z, -Z) closest to a city street.
function LowRise.streetFace(roadCells: Cells?, centre: Vector3, x: number, z: number): number
	if not roadCells then
		return 4
	end
	local best, bestScore = 4, -1
	for face, normal in Facades.normals do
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

local function commercial(kit: Kit, block: Block, rng: Rng.Rng, roadCells: Cells?, detailed: boolean?)
	local x, z, h = block.size.X - 6, block.size.Z - 6, math.max(block.size.Y, 14)
	local face = LowRise.streetFace(roadCells, block.center, x, z)
	if detailed then
		Frontage.storefronts(kit, block, rng, face)
		return
	end
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	box(
		kit,
		base * CFrame.new(0, h / 2, 0),
		Vector3.new(x, h, z),
		rng:Pick(COMMERCIAL_COLORS),
		Enum.Material.Concrete,
		true,
		"Store"
	)
	-- street face: a shopfront lit at night and, over it, a window grid
	-- (no more glass ring round the whole box)
	local normal = Facades.normals[face]
	local across = if face <= 2 then z else x
	local depth = if face <= 2 then x else z
	local glass = normal * (depth / 2 + 0.15) + Vector3.new(0, 1 + FR.shopfrontHeight / 2, 0)
	local shopfront = box(
		kit,
		base * CFrame.lookAt(glass, glass + normal),
		Vector3.new(across - 6, FR.shopfrontHeight, 0.3),
		WorldConfig.NightLooks[FR.shopLook].day,
		Enum.Material.SmoothPlastic,
		false,
		"Shopfront"
	)
	shopfront.CastShadow = false
	shopfront:SetAttribute("CatsEye", FR.shopLook)
	shopfront:AddTag(WorldConfig.Tags.CatsEye)
	Facades.addFaces(kit, base, x, z, FR.groundFloor, h, {
		style = FR.upperStyle,
		look = FR.shopLook,
		frame = B.trimDark,
		rng = rng,
		faces = { face },
	})
	-- dark backboard with 2-4 neon tubes on the street side (not a neon box)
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
		onFace(0.25, 0, y),
		sized(length, 3.6, 0.5),
		B.backboard,
		Enum.Material.SmoothPlastic,
		false,
		"SignBoard"
	)
	board.CastShadow = false
	local tubes = rng:NextInteger(B.signTubes[1], B.signTubes[2])
	local look = rng:Pick(SIGN_LOOKS)
	local slot = length / tubes
	for index = 1, tubes do
		local along = -length / 2 + slot * (index - 0.5)
		local tubeLength = slot * rng:Range(0.55, 0.85)
		local lift = if index % 2 == 0 then 0.7 else -0.7
		local tube = box(
			kit,
			onFace(0.65, along, y + lift),
			sized(tubeLength, 0.5, 0.3),
			WorldConfig.NightLooks[look].day,
			Enum.Material.SmoothPlastic, -- EnvironmentController makes it Neon at night only
			false,
			"SignTube"
		)
		tube.CastShadow = false
		tube:SetAttribute("CatsEye", look)
		tube:AddTag(WorldConfig.Tags.CatsEye)
	end
end

-- Gable roof over a body of footprint x by z with walls `h` tall: two
-- wedges meeting at a ridge along the longer side. Returns the rise.
function LowRise.gable(kit: Kit, base: CFrame, x: number, z: number, h: number, color: Color3): number
	local alongX = x >= z
	local span = if alongX then z else x -- across the ridge
	local length = (if alongX then x else z) + 2 * H.overhang
	local half = span / 2 + H.overhang
	local rise = half * math.tan(H.roofPitch)
	-- turn so that local X runs along the ridge
	local frame = base
		* CFrame.new(0, h + rise / 2, 0)
		* (if alongX then CFrame.new() else CFrame.Angles(0, math.pi / 2, 0))
	for _, side in { -1, 1 } do
		-- a wedge's high edge is at its +Z; the -Z side faces the eave
		kit:part("Buildings", {
			className = "WedgePart",
			size = Vector3.new(length, rise, half),
			cframe = frame * CFrame.new(0, 0, side * half / 2) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0),
			color = color,
			material = Enum.Material.RoofShingles,
			collide = true,
			shadow = true,
			name = "Roof",
		})
	end
	return rise
end

local function house(kit: Kit, block: Block, rng: Rng.Rng, roadCells: Cells?)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z, h = block.size.X - 14, block.size.Z - 14, math.max(block.size.Y - 4, 10)
	local wall = rng:Pick(HOUSE_COLORS)
	box(kit, base * CFrame.new(0, h / 2, 0), Vector3.new(x, h, z), wall, Enum.Material.Plaster, true, "House")
	LowRise.gable(kit, base, x, z, h, rng:Pick(ROOF_COLORS))
	if rng:Chance(H.windowChance) then
		-- front windows on the street side: lit by the BuildingWindow subset
		-- at night, mullions drawn near the camera (Facades style "house")
		local face = LowRise.streetFace(roadCells, block.center, x, z)
		local across = if face <= 2 then z else x
		local width = math.floor(across * 0.6)
		local style = WorldConfig.Facades.styles.house
		local normal = Facades.normals[face]
		local depth = if face <= 2 then x else z
		local centre = normal * (depth / 2 + 0.1) + Vector3.new(0, h * 0.5, 0)
		local panel = kit:part("Buildings", {
			size = Vector3.new(width, H.windowHeight, 0.3),
			cframe = base * CFrame.lookAt(centre, centre + normal),
			color = C.WindowDay,
			material = Enum.Material.Glass,
			name = "HouseWindows",
		})
		panel:SetAttribute("Cols", math.max(1, math.floor(width / style.bay + 0.5)))
		panel:SetAttribute("Rows", 1)
		panel:SetAttribute("Seed", rng:NextInteger(1, 2 ^ 30))
		panel:SetAttribute("Style", "house")
		panel:SetAttribute("Frame", wall)
		panel:AddTag(WorldConfig.Facades.tag)
		panel:AddTag(WorldConfig.Tags.Window)
	end
end

local function warehouse(kit: Kit, block: Block, rng: Rng.Rng)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z, h = block.size.X - 10, block.size.Z - 10, math.max(block.size.Y, 20)
	local color = if rng:Chance(0.5) then Color3.fromRGB(150, 154, 160) else Color3.fromRGB(170, 150, 120)
	box(
		kit,
		base * CFrame.new(0, h / 2, 0),
		Vector3.new(x, h, z),
		color,
		Enum.Material.CorrodedMetal,
		true,
		"Warehouse"
	)
	box(
		kit,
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
	box(kit, base * CFrame.new(0, 0.5, 0), Vector3.new(x, 1, z), C.Concrete, Enum.Material.Concrete, true, "Quay")
	for index = 1, 3 do
		local stack = rng:NextInteger(1, 3)
		local offset = (index - 2) * (z / 3.2)
		box(
			kit,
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
		local orange = Color3.fromRGB(220, 120, 40)
		for _, dz in { -14, 14 } do
			box(
				kit,
				base * CFrame.new(x / 2 - 10, legHeight / 2, dz),
				Vector3.new(4, legHeight, 4),
				orange,
				Enum.Material.Metal,
				true,
				"CraneLeg"
			)
		end
		box(
			kit,
			base * CFrame.new(x / 2 - 10, legHeight + 3, 0),
			Vector3.new(6, 6, 34),
			orange,
			Enum.Material.Metal,
			true,
			"CraneBeam"
		)
		box(
			kit,
			base * CFrame.new(x / 2 + 50, legHeight + 3, 0),
			Vector3.new(120, 4, 6),
			orange,
			Enum.Material.Metal,
			false,
			"CraneBoom"
		)
	end
end

local function civic(kit: Kit, block: Block, rng: Rng.Rng, roadCells: Cells?, detailed: boolean?)
	local x, z, h = block.size.X - 12, block.size.Z - 12, math.max(block.size.Y, 24)
	if detailed then
		Frontage.civic(kit, block, rng, LowRise.streetFace(roadCells, block.center, x, z))
		return
	end
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	box(
		kit,
		base * CFrame.new(0, h / 2, 0),
		Vector3.new(x, h, z),
		Color3.fromRGB(196, 190, 176),
		Enum.Material.Limestone,
		true,
		"Civic"
	)
	box(
		kit,
		base * CFrame.new(0, h + 1, 0),
		Vector3.new(x + 2, 2, z + 2),
		Color3.fromRGB(120, 116, 110),
		Enum.Material.Slate,
		true,
		"Roof"
	)
	-- window grids on every face (was one glass ring)
	Facades.addFaces(kit, base, x, z, 2, h, {
		style = rng:Pick(FR.civicStyles),
		look = FR.civicLook,
		frame = Color3.fromRGB(120, 116, 110),
		rng = rng,
	})
end

LowRise.styles = {
	Commercial = commercial,
	House = house,
	Warehouse = warehouse,
	Port = port,
	Civic = civic,
} :: { [string]: (Kit, Block, Rng.Rng, Cells?, boolean?) -> () }

return LowRise
