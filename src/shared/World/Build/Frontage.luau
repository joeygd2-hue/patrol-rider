--!strict
--[[
	Frontage — the street fronts a new player sees first (owner, studio view
	2026-12-22: "long blank stucco walls with one blue stripe on both sides of
	Patrol Drive"). Commercial and civic blocks chosen by Frontage.select
	(near the headquarters deploy spawn, along WorldConfig.Frontage.streets):

	  * Commercial: a row of 2-4 storefronts along the street face, each with
	    its own height (shop storey + 0-2 floors of flats), colour, material
	    and some stepped back from the building line; a shopfront lit at
	    night (CatsEye night look), a door, a name board (SurfaceGui text)
	    and a cornice; the flats get a facade window grid (FacadeController).
	    The widest storefront carries the block's neon sign (SignBoard +
	    SignTubes, as every commercial block).
	  * Civic: a podium with a lit glass lobby, doors, an entrance canopy, a
	    name plate and a flagpole; the main mass set back from the podium
	    with window grids on every face and a cornice; tall blocks get a
	    set-back top storey.

	Everything is built in a frame whose local -Z points at the street (the
	block's street face from LowRise.streetFace). Pure apart from the Kit.
]]

local Facades = require(script.Parent.Facades)
local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Block = PlanTypes.Block
type Plan = PlanTypes.Plan

local FR = WorldConfig.Frontage
local B = WorldConfig.Buildings
local LOOKS = WorldConfig.NightLooks

local Frontage = {}
-- neon tube looks (WorldConfig.NightLooks): saturated at night, painted by day
Frontage.signLooks = { "signRed", "signCyan", "signAmber", "signGreen" }

-- Ids of the blocks that get the detailed street front. Pure.
function Frontage.select(plan: Plan): { [number]: boolean }
	local chosen: { [number]: boolean } = {}
	local origin: Vector3? = nil
	for _, spawn in plan.spawns do
		if spawn.kind == "HQ" then
			origin = spawn.cframe.Position
			break
		end
	end
	local wanted: { [string]: boolean } = {}
	for _, name in FR.streets do
		wanted[name] = true
	end
	local segments: { { Vector3 } } = {}
	for _, road in plan.roads do
		if road.name and wanted[road.name] then
			for index = 2, #road.points do
				table.insert(segments, { road.points[index - 1], road.points[index] })
			end
		end
	end
	for _, block in plan.blocks do
		if block.kind ~= "Commercial" and block.kind ~= "Civic" then
			continue
		end
		local c = Vector3.new(block.center.X, 0, block.center.Z)
		local hit = origin ~= nil and (c - Vector3.new(origin.X, 0, origin.Z)).Magnitude <= FR.radius
		if not hit then
			local within = FR.reach + math.max(block.size.X, block.size.Z) / 2
			for _, segment in segments do
				local a, b = segment[1], segment[2]
				local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
				local ap = Vector3.new(c.X - a.X, 0, c.Z - a.Z)
				local length2 = ab:Dot(ab)
				local u = if length2 > 1e-6 then math.clamp(ap:Dot(ab) / length2, 0, 1) else 0
				if (ap - ab * u).Magnitude <= within then
					hit = true
					break
				end
			end
		end
		if hit then
			chosen[block.id] = true
		end
	end
	return chosen
end

local function part(
	kit: Kit,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	name: string,
	collide: boolean?
): BasePart
	return kit:part("Buildings", {
		size = size,
		cframe = cframe,
		color = color,
		material = material,
		collide = collide == true,
		shadow = collide == true and size.Y > 6,
		name = name,
	})
end

-- A shop window lit at night through the CatsEye hook (painted by day).
local function lit(kit: Kit, cframe: CFrame, size: Vector3, look: string, name: string): BasePart
	local window = part(kit, cframe, size, LOOKS[look].day, Enum.Material.SmoothPlastic, name)
	window:SetAttribute("CatsEye", look)
	window:AddTag(WorldConfig.Tags.CatsEye)
	return window
end

-- A dark board with a name in self-lit letters, facing local -Z of `cframe`.
local function nameBoard(kit: Kit, cframe: CFrame, size: Vector3, text: string, ink: Color3, name: string): BasePart
	local board = part(kit, cframe, size, B.backboard, Enum.Material.SmoothPlastic, name)
	kit:text(board, Enum.NormalId.Front, text, ink)
	return board
end

-- The frame at the block centre whose local -Z points out of street face
-- `face` (1..4 = +X, -X, +Z, -Z), and the footprint's width along that face
-- and depth away from it.
local function streetFrame(block: Block, face: number, x: number, z: number): (CFrame, number, number)
	local normal = Facades.normals[face]
	local base = CFrame.lookAt(
		Vector3.new(block.center.X, 0, block.center.Z),
		Vector3.new(block.center.X, 0, block.center.Z) + normal
	)
	if face <= 2 then
		return base, z, x
	end
	return base, x, z
end

-- The neon sign every commercial block carries (backboard + tubes, lit at
-- night only), on the face plane at local z = `front` of `frame`.
local function neonSign(kit: Kit, frame: CFrame, u: number, front: number, y: number, width: number, rng: Rng.Rng)
	local board = part(
		kit,
		frame * CFrame.new(u, y, front - 0.25),
		Vector3.new(width, 3.6, 0.5),
		B.backboard,
		Enum.Material.SmoothPlastic,
		"SignBoard"
	)
	board.CastShadow = false
	local tubes = rng:NextInteger(B.signTubes[1], B.signTubes[2])
	local look = rng:Pick(Frontage.signLooks)
	local slot = width / tubes
	for index = 1, tubes do
		local along = u - width / 2 + slot * (index - 0.5)
		local lift = if index % 2 == 0 then 0.7 else -0.7
		local tube = part(
			kit,
			frame * CFrame.new(along, y + lift, front - 0.65),
			Vector3.new(slot * rng:Range(0.55, 0.85), 0.5, 0.3),
			LOOKS[look].day,
			Enum.Material.SmoothPlastic,
			"SignTube"
		)
		tube:SetAttribute("CatsEye", look)
		tube:AddTag(WorldConfig.Tags.CatsEye)
	end
end

-- A row of storefronts filling a commercial block's street face.
function Frontage.storefronts(kit: Kit, block: Block, rng: Rng.Rng, face: number)
	local frame, width, depth = streetFrame(block, face, block.size.X - 6, block.size.Z - 6)
	local count = math.clamp(math.floor(width / FR.storefrontWidth + 0.5), 2, 4)
	local weights: { number } = {}
	local total = 0
	for index = 1, count do
		weights[index] = rng:Range(0.7, 1.3)
		total += weights[index]
	end
	local widest, widestWidth = 1, 0
	for index = 1, count do
		local w = width * weights[index] / total
		if w > widestWidth then
			widest, widestWidth = index, w
		end
	end
	local names = rng:Shuffle(table.clone(FR.shopNames))
	local u0 = -width / 2
	local previousFloors = -1
	for index = 1, count do
		local w = width * weights[index] / total
		local u = u0 + w / 2
		u0 += w
		-- neighbours never share a height
		local floors = rng:NextInteger(FR.upperFloors[1], FR.upperFloors[2])
		if floors == previousFloors then
			floors = (floors + 1) % (FR.upperFloors[2] + 1)
		end
		previousFloors = floors
		local h = FR.groundFloor + floors * B.floor + FR.parapet
		local setback = if rng:Chance(FR.setbackChance) then rng:Range(2, FR.setback) else 0
		local d = depth - setback
		local front = -depth / 2 + setback -- the storefront's face plane (local z)
		local zc = front + d / 2
		local skin = rng:Pick(FR.shopColors)
		local bodyFrame = frame * CFrame.new(u, 0, zc)
		part(
			kit,
			bodyFrame * CFrame.new(0, h / 2, 0),
			Vector3.new(w - 0.4, h, d),
			skin.color,
			skin.material,
			"Store",
			true
		)
		-- shopfront glass lit at night, a door, the name board, a cornice
		local glassWidth = w - 4
		lit(
			kit,
			frame * CFrame.new(u, 1 + FR.shopfrontHeight / 2, front - 0.15),
			Vector3.new(glassWidth, FR.shopfrontHeight, 0.3),
			FR.shopLook,
			"Shopfront"
		)
		local doorAt = u + (if rng:Chance(0.5) then -1 else 1) * (glassWidth / 2 - FR.doorWidth / 2 - 1.5)
		part(
			kit,
			frame * CFrame.new(doorAt, 1 + 4, front - 0.4),
			Vector3.new(FR.doorWidth, 8, 0.4),
			B.trimDark,
			Enum.Material.SmoothPlastic,
			"Door"
		)
		local signY = 1 + FR.shopfrontHeight + 0.4 + FR.signHeight / 2
		if index == widest then
			neonSign(kit, frame, u, front, signY, glassWidth * 0.8, rng)
		else
			nameBoard(
				kit,
				frame * CFrame.new(u, signY, front - 0.25),
				Vector3.new(glassWidth * 0.85, FR.signHeight, 0.4),
				names[(index - 1) % #names + 1],
				rng:Pick(FR.signInk),
				"ShopSign"
			)
		end
		part(
			kit,
			bodyFrame * CFrame.new(0, h + FR.cornice / 2, 0),
			Vector3.new(w - 0.2, FR.cornice, d + 0.6),
			B.trimLight,
			Enum.Material.Concrete,
			"Cornice"
		)
		if floors > 0 then
			-- flats over the shop: a window grid on the street face (face 4 = local -Z)
			Facades.addFaces(kit, bodyFrame, w - 0.4, d, FR.groundFloor, h, {
				style = FR.upperStyle,
				look = FR.shopLook,
				frame = skin.color:Lerp(Color3.new(0, 0, 0), 0.35),
				rng = rng,
				faces = { 4 },
			})
		end
	end
end

-- A civic complex: podium with a lobby, set-back main mass, cornice.
function Frontage.civic(kit: Kit, block: Block, rng: Rng.Rng, face: number)
	local frame, width, depth = streetFrame(block, face, block.size.X - 12, block.size.Z - 12)
	local h = math.max(block.size.Y, 30)
	local podium = FR.civicPodium
	local stone = rng:Pick({
		{ color = Color3.fromRGB(196, 190, 176), material = Enum.Material.Limestone },
		{ color = Color3.fromRGB(176, 168, 150), material = Enum.Material.Sandstone },
		{ color = Color3.fromRGB(150, 150, 146), material = Enum.Material.Concrete },
	})
	local front = -depth / 2
	part(
		kit,
		frame * CFrame.new(0, podium / 2, 0),
		Vector3.new(width, podium, depth),
		stone.color,
		stone.material,
		"Civic",
		true
	)
	-- lobby: lit glass, doors, canopy, name plate
	local lobby = width * 0.5
	lit(kit, frame * CFrame.new(0, 6, front - 0.15), Vector3.new(lobby, 10, 0.3), FR.civicLook, "Lobby")
	part(
		kit,
		frame * CFrame.new(0, 5, front - 0.4),
		Vector3.new(10, 8, 0.4),
		B.trimDark,
		Enum.Material.SmoothPlastic,
		"Door"
	)
	part(
		kit,
		frame * CFrame.new(0, 12, front - FR.civicCanopy / 2),
		Vector3.new(lobby + 8, 1, FR.civicCanopy),
		B.trimDark,
		Enum.Material.Metal,
		"Canopy",
		true
	)
	nameBoard(
		kit,
		frame * CFrame.new(0, 14.2, front - 0.25),
		Vector3.new(lobby * 0.9, 2.6, 0.4),
		rng:Pick(FR.civicNames),
		Color3.fromRGB(250, 240, 214),
		"CivicSign"
	)
	-- flag beside the entrance (a cylinder's axis is its local X: turned upright)
	local poleAt = frame * CFrame.new(lobby / 2 + 10, 0, front - 4)
	kit:part("Buildings", {
		size = Vector3.new(30, 0.6, 0.6),
		cframe = poleAt * CFrame.new(0, 15, 0) * CFrame.Angles(0, 0, math.pi / 2),
		color = B.trimLight,
		material = Enum.Material.Metal,
		shape = Enum.PartType.Cylinder,
		collide = true,
		name = "Flagpole",
	})
	kit:part("Buildings", {
		size = Vector3.new(7, 4, 0.2),
		cframe = poleAt * CFrame.new(3.8, 27.5, 0),
		color = Color3.fromRGB(30, 60, 140),
		material = Enum.Material.Fabric,
		name = "Flag",
	})
	-- main mass, set back from the podium front and sides
	local inset = FR.civicInset
	local mw, md = width - inset * 2, depth - inset
	local massFrame = frame * CFrame.new(0, 0, inset / 2)
	part(
		kit,
		massFrame * CFrame.new(0, (podium + h) / 2, 0),
		Vector3.new(mw, h - podium, md),
		stone.color,
		stone.material,
		"CivicMass",
		true
	)
	Facades.addFaces(kit, massFrame, mw, md, podium, h, {
		style = rng:Pick(FR.civicStyles),
		look = FR.civicLook,
		frame = stone.color:Lerp(Color3.new(0, 0, 0), 0.4),
		rng = rng,
	})
	part(
		kit,
		massFrame * CFrame.new(0, h + FR.cornice / 2, 0),
		Vector3.new(mw + 1.2, FR.cornice, md + 1.2),
		B.trimLight,
		Enum.Material.Concrete,
		"Cornice"
	)
	if h >= FR.civicPenthouseFrom then
		local pw, pd = mw * 0.55, md * 0.55
		local top = h + FR.cornice
		local storey = B.floor + FR.parapet
		part(
			kit,
			massFrame * CFrame.new(0, top + storey / 2, 0),
			Vector3.new(pw, storey, pd),
			stone.color,
			stone.material,
			"Penthouse",
			true
		)
		Facades.addFaces(kit, massFrame, pw, pd, top, top + storey, {
			style = "ribbon",
			look = FR.civicLook,
			frame = B.trimDark,
			rng = rng,
			faces = { 4 },
		})
	end
end

return Frontage
