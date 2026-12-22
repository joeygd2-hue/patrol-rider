--!strict
--[[
	DistrictKits — district identity on free ground (DressingConfig.kits):

	  downtown     surface lots with parked cars, roof-height "spectacular"
	               boards, food kiosks with neon, small plazas;
	  commercial   strip-mall lots with a lit pylon sign, kiosks;
	  residential  a car on a pad beside many houses, picket fences and
	               mailboxes in front, small parks with benches and swings;
	  industrial   container yards and trailer lots behind chain-link with
	               sodium masts;
	  civic        plazas with flagpoles;
	  waterfront   a railing and teal promenade lamps along both river banks;
	  rural        farmsteads (barn, silos, fence, hay) outside the loop —
	               dark silhouettes on the horizon from the Beltway.

	Every lot is checked against the clearance grid (roads + sidewalks,
	blocks, river, POIs, the HQ hub) and claimed once placed.
]]

local Clearance = require(script.Parent.Clearance)
local Dressing = require(script.Parent.Dressing)
local Lots = require(script.Parent.Lots)
local Pieces = require(script.Parent.Pieces)
local RngModule = require(script.Parent.Parent.Parent.Core.Rng)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Ctx = Dressing.Ctx
type Collector = Pieces.Collector
type Rng = RngModule.Rng

local DistrictKits = {}

local KITS = DressingConfig.kits
local CONTAINERS =
	{ "ContainerRust", "ContainerBlue", "ContainerGreen", "ContainerWhite", "ContainerOrange", "ContainerGrey" }
local AXES = { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }
local STREET = Clearance.CITY

-- Direction (one of the four axes) and distance from (x, z) to the nearest
-- street band cell within `reach`, or nil.
function DistrictKits.streetSide(
	clearance: Clearance.Clearance,
	x: number,
	z: number,
	reach: number
): (Vector3?, number)
	local best, bestDir = math.huge, nil :: Vector3?
	local step = clearance.cell
	for _, axis in AXES do
		local distance = step
		while distance <= reach and distance < best do
			local p = Vector3.new(x, 0, z) + axis * distance
			if bit32.band(clearance:maskAt(p.X, p.Z), STREET) ~= 0 then
				best, bestDir = distance, axis
				break
			end
			distance += step
		end
	end
	return bestDir, best
end

local function pick(rng: Rng, weights: { [string]: number }): string
	local names, values = {}, {}
	for name, weight in weights do
		table.insert(names, name)
	end
	table.sort(names) -- deterministic order
	for _, name in names do
		table.insert(values, weights[name])
	end
	return rng:PickWeighted(names, values)
end

local function brandSign(P: Collector, frame: CFrame, size: Vector3, brand: number)
	local panel = P:box("Panel", frame, size)
	panel.gui = { face = Enum.NormalId.Front, kind = "brand", brand = brand }
	P:box("SteelDark", frame * CFrame.new(0, 0, size.Z / 2 + 0.3), Vector3.new(size.X + 0.6, size.Y + 0.6, 0.3))
end

-- Lots ---------------------------------------------------------------------

local function lot(P: Collector, frame: CFrame, size: Vector2, rng: Rng, pylon: boolean)
	Lots.parking(P, frame, size, rng, { rows = 1 })
	if pylon and rng:Chance(DressingConfig.pylons.chance) then
		local cfg = DressingConfig.pylons
		local corner = frame * CFrame.new(size.X / 2 - 4, 0, -size.Y / 2 + 3)
		P:vcyl("SteelDark", corner.Position, cfg.height, 1.4)
		brandSign(
			P,
			corner * CFrame.new(0, cfg.height + cfg.panel.Y / 2, 0),
			cfg.panel,
			rng:NextInteger(1, #DressingConfig.Brands)
		)
		P:box(
			rng:Pick(KITS.accent.commercial),
			corner * CFrame.new(0, cfg.height + cfg.panel.Y + 0.4, 0),
			Vector3.new(cfg.panel.X, 0.6, 0.8)
		)
	end
end

local function spectacular(P: Collector, frame: CFrame, size: Vector2, rng: Rng)
	local h = KITS.spectacularHeight
	local panel = Vector3.new(size.X - 4, 16, 1)
	for _, x in { -size.X * 0.3, size.X * 0.3 } do
		P:box("SteelDark", frame * CFrame.new(x, h / 2, 2), Vector3.new(1.6, h, 1.6))
		P:beamBetween(
			"Steel",
			(frame * CFrame.new(x, 0, 6)).Position,
			(frame * CFrame.new(x, h * 0.7, 2)).Position,
			0.6
		)
	end
	brandSign(P, frame * CFrame.new(0, h + panel.Y / 2, 0), panel, rng:NextInteger(1, #DressingConfig.Brands))
	local accent = rng:Pick(KITS.accent.downtown)
	P:box(accent, frame * CFrame.new(0, h - 0.6, -0.6), Vector3.new(panel.X, 0.5, 0.4))
	P:box(accent, frame * CFrame.new(0, h + panel.Y + 0.6, -0.6), Vector3.new(panel.X, 0.5, 0.4))
	P:box("Steel", frame * CFrame.new(0, h - 1.2, -2), Vector3.new(panel.X, 0.4, 3))
	for index, x in { -panel.X * 0.3, panel.X * 0.3 } do
		local head = P:box("WhiteLamp", frame * CFrame.new(x, h - 0.6, -3.2), Vector3.new(2, 0.8, 1.2))
		if index == 1 then
			head.light = "BillboardWash"
		end
	end
end

local function kiosk(P: Collector, frame: CFrame, size: Vector2, rng: Rng, accents: { string })
	local brand = rng:NextInteger(1, #DressingConfig.Brands)
	local b = DressingConfig.Brands[brand]
	P:box("Concrete", frame * CFrame.new(0, 0.15, 0), Vector3.new(size.X, 0.3, size.Y))
	P:box("Paint", frame * CFrame.new(0, 4.6, 3), Vector3.new(14, 8.6, 9))
	P:box("Glass", frame * CFrame.new(0, 4.2, -1.55), Vector3.new(10, 3.6, 0.2))
	P:wedge("SafetyOrange", frame * CFrame.new(0, 8.4, -3.2) * CFrame.Angles(0, math.pi, 0), Vector3.new(15, 1.6, 4.4))
	local sign = P:box("Panel", frame * CFrame.new(0, 10.6, -1.4), Vector3.new(13, 2.8, 0.4))
	sign.gui = { face = Enum.NormalId.Front, kind = "text", text = b.name, ink = b.ink, font = b.font }
	local strip = P:box(rng:Pick(accents), frame * CFrame.new(0, 9.0, -1.7), Vector3.new(13, 0.3, 0.3))
	strip.light = "SignNeon"
	for _, x in { -6, 6 } do
		local tx = x + rng:Range(-1, 1)
		P:vcyl("SteelWhite", (frame * CFrame.new(tx, 0, -8)).Position, 2.6, 3.2)
		P:vcyl("SteelDark", (frame * CFrame.new(tx, 0, -8)).Position, 2.5, 0.3)
	end
	Lots.lamp(P, frame * CFrame.new(size.X / 2 - 2, 0, -size.Y / 2 + 2), 14, "WhiteLamp", "LotLamp")
end

local function plaza(P: Collector, frame: CFrame, size: Vector2, rng: Rng)
	P:box("Concrete", frame * CFrame.new(0, 0.15, 0), Vector3.new(size.X, 0.3, size.Y))
	local count = KITS.flagpoles
	for index = 1, count do
		local x = (index - (count + 1) / 2) * 10
		local height = if index == (count + 1) / 2 then 34 else 28
		P:vcyl("SteelWhite", (frame * CFrame.new(x, 0.3, 4)).Position, height, 0.6)
		local flag = P:box(
			if index % 2 == 1 then "MhpNavy" else "SignWhite",
			frame * CFrame.new(x + 2.6, height - 2, 4),
			Vector3.new(5, 3.2, 0.1)
		)
		flag.shadow = false
	end
	for _, x in { -size.X / 2 + 5, size.X / 2 - 5 } do
		P:box("ConcreteDark", frame * CFrame.new(x, 1.3, -size.Y / 2 + 6), Vector3.new(6, 2.6, 6))
		P:ball("Grass", (frame * CFrame.new(x, 3.4, -size.Y / 2 + 6)).Position, 5)
	end
	P:box("Wood", frame * CFrame.new(0, 1.2, -size.Y / 2 + 6), Vector3.new(8, 0.4, 2))
	Lots.lamp(P, frame * CFrame.new(size.X / 2 - 2, 0, 0), 14, "WhiteLamp", if rng:Chance(0.5) then "LotLamp" else nil)
end

local function park(P: Collector, frame: CFrame, size: Vector2, rng: Rng)
	P:box("Grass", frame * CFrame.new(0, 0.1, 0), Vector3.new(size.X, 0.2, size.Y))
	for _, x in { -12, 12 } do
		local bench = frame * CFrame.new(x, 0, -size.Y / 2 + 6) * CFrame.Angles(0, math.pi, 0)
		P:box("Wood", bench * CFrame.new(0, 1.5, 0), Vector3.new(6, 0.3, 1.8))
		P:box("Wood", bench * CFrame.new(0, 2.6, 0.8), Vector3.new(6, 1.6, 0.25))
	end
	-- swing frame
	local swing = frame * CFrame.new(rng:Range(-8, 8), 0, 8)
	for _, x in { -6, 6 } do
		P:beamBetween(
			"SafetyOrange",
			(swing * CFrame.new(x, 0, -3)).Position,
			(swing * CFrame.new(x, 9, 0)).Position,
			0.5
		)
		P:beamBetween(
			"SafetyOrange",
			(swing * CFrame.new(x, 0, 3)).Position,
			(swing * CFrame.new(x, 9, 0)).Position,
			0.5
		)
	end
	P:box("Steel", swing * CFrame.new(0, 9, 0), Vector3.new(12.4, 0.5, 0.5))
	for _, x in { -2.5, 2.5 } do
		P:box("Black", swing * CFrame.new(x, 2, 0), Vector3.new(2, 0.3, 1))
	end
	Lots.lamp(P, frame * CFrame.new(size.X / 2 - 3, 0, -size.Y / 2 + 3), 12, "SodiumLamp", nil)
end

local function chainLink(P: Collector, frame: CFrame, length: number)
	P:box("ChainLink", frame * CFrame.new(0, 4, 0), Vector3.new(length, 8, 0.2))
	P:box("Steel", frame * CFrame.new(0, 8, 0), Vector3.new(length, 0.25, 0.25))
end

local function containerYard(P: Collector, frame: CFrame, size: Vector2, rng: Rng)
	P:box("Asphalt", frame * CFrame.new(0, 0.1, 0), Vector3.new(size.X, 0.2, size.Y))
	local rows = 3
	for row = 0, rows - 1 do
		local z = -size.Y / 2 + 14 + row * 14
		local tiers = rng:NextInteger(1, 3)
		for tier = 0, tiers - 1 do
			local box = P:box(
				rng:Pick(CONTAINERS),
				frame * CFrame.new(rng:Range(-4, 4), 4.3 + tier * 8.6, z),
				Vector3.new(40, 8.5, 8)
			)
			box.shadow = true
		end
		if rng:Chance(0.6) then
			P:box(rng:Pick(CONTAINERS), frame * CFrame.new(size.X / 2 - 14, 4.3, z), Vector3.new(20, 8.5, 8))
		end
	end
	chainLink(P, frame * CFrame.new(0, 0, -size.Y / 2 + 1), size.X - 14)
	local mast = frame * CFrame.new(-size.X / 2 + 4, 0, -size.Y / 2 + 4)
	P:vcyl("SteelDark", mast.Position, 34, 1.2)
	local head = P:box("SodiumLamp", mast * CFrame.new(0, 34.5, 1.5), Vector3.new(3, 0.8, 4))
	head.light = "YardSodium"
end

local function trailers(P: Collector, frame: CFrame, size: Vector2, rng: Rng)
	P:box("Asphalt", frame * CFrame.new(0, 0.1, 0), Vector3.new(size.X, 0.2, size.Y))
	for index = 0, 3 do
		if rng:Chance(0.75) then
			local x = -size.X / 2 + 14 + index * 22
			local t = frame * CFrame.new(x, 0, 2) * CFrame.Angles(0, rng:Range(-0.03, 0.03), 0)
			P:box(
				if index % 2 == 0 then "SteelWhite" else "ContainerGrey",
				t * CFrame.new(0, 7, 0),
				Vector3.new(8.4, 9, 40)
			)
			P:box("Black", t * CFrame.new(0, 1.4, 14), Vector3.new(7.6, 2.4, 8))
			P:box("SteelDark", t * CFrame.new(0, 1.6, -15), Vector3.new(0.6, 3.2, 0.6))
		end
	end
	chainLink(P, frame * CFrame.new(0, 0, -size.Y / 2 + 1), size.X - 14)
	local mast = frame * CFrame.new(size.X / 2 - 4, 0, -size.Y / 2 + 4)
	P:vcyl("SteelDark", mast.Position, 30, 1.2)
	local head = P:box("SodiumLamp", mast * CFrame.new(0, 30.5, 1.5), Vector3.new(3, 0.8, 4))
	head.light = "YardSodium"
end

local function farm(P: Collector, frame: CFrame, size: Vector2, rng: Rng)
	local barn = frame * CFrame.new(-18, 0, 0) * CFrame.Angles(0, rng:Range(-0.3, 0.3), 0)
	P:box("ContainerRust", barn * CFrame.new(0, 9, 0), Vector3.new(30, 18, 44))
	for _, side in { -1, 1 } do
		P:wedge(
			"ConcreteDark",
			barn * CFrame.new(side * 7.6, 23, 0) * CFrame.Angles(0, side * math.pi / 2, 0),
			Vector3.new(46, 10, 15.2)
		)
	end
	P:box("Wood", barn * CFrame.new(0, 7, -22.1), Vector3.new(10, 14, 0.3))
	local light = P:box("SodiumLamp", barn * CFrame.new(0, 15, -22.4), Vector3.new(1.2, 0.8, 0.8))
	light.light = "YardSodium"
	for index = 1, rng:NextInteger(1, 2) do
		local base = (frame * CFrame.new(14 + index * 15, 0, 12)).Position
		local height = rng:Range(38, 52)
		P:vcyl("SteelWhite", base, height, 13)
		P:ball("SteelWhite", base + Vector3.new(0, height, 0), 13)
	end
	P:box("Wood", frame * CFrame.new(0, 2, -size.Y / 2 + 2), Vector3.new(size.X - 10, 0.4, 0.3))
	P:box("Wood", frame * CFrame.new(0, 3.4, -size.Y / 2 + 2), Vector3.new(size.X - 10, 0.4, 0.3))
	for index = 1, 3 do
		local bale = frame
			* CFrame.new(rng:Range(-30, 30), 2.3, rng:Range(-30, -15))
			* CFrame.Angles(0, rng:Range(0, math.pi), 0)
		P:cyl("Hay", bale, 4, 4.6)
	end
end

-- Lot placement ----------------------------------------------------------------

local function districtAt(plan: PlanTypes.Plan, x: number, z: number): PlanTypes.District?
	for _, district in plan.districts do
		if x >= district.min.X and x <= district.max.X and z >= district.min.Z and z <= district.max.Z then
			return district
		end
	end
	return nil
end

local function placeLots(ctx: Ctx, half: number)
	local rng = ctx:rng(`districtKits{half}`)
	local clearance = ctx.clearance
	local step = KITS.scanStep
	local plan = ctx.plan
	local x0 = plan.min.X + step / 2
	local columns = math.floor((plan.max.X - step / 2 - x0) / step) + 1
	local first = if half == 1 then 0 else columns // 2
	local last = if half == 1 then columns // 2 - 1 else columns - 1
	for column = first, last do
		local x = x0 + column * step
		for z = plan.min.Z + step / 2, plan.max.Z - step / 2, step do
			local district = districtAt(plan, x, z)
			local kit = district and (DressingConfig.kitForDistrict :: any)[district.kind]
			local weights = kit and (KITS.weights :: any)[kit]
			local chance = kit and (KITS.chance :: any)[kit]
			if not weights or not chance or not rng:Chance(chance) then
				continue
			end
			local kind = pick(rng, weights)
			local size: Vector2 = (KITS.sizes :: any)[kind]
			local cx, cz = x + rng:Range(-step * 0.25, step * 0.25), z + rng:Range(-step * 0.25, step * 0.25)
			local toward, distance = DistrictKits.streetSide(clearance, cx, cz, KITS.streetReach)
			local frame
			if toward then
				-- front the street: slide the lot so its front edge sits just behind the band
				local shift = distance - size.Y / 2 - (clearance.cell + 4)
				local centre = Vector3.new(cx, 0, cz) + toward * shift
				frame = CFrame.lookAt(centre, centre + toward)
			elseif rng:Chance(KITS.inlandShare) then
				-- inland (between parcels, away from streets): face any axis
				local centre = Vector3.new(cx, 0, cz)
				frame = CFrame.lookAt(centre, centre + AXES[rng:NextInteger(1, 4)])
			else
				continue
			end
			if not clearance:rectFree(frame, size.X / 2, size.Y / 2, Clearance.LAND) then
				continue
			end
			local P = Pieces.new()
			local accents = (KITS.accent :: any)[kit] or KITS.accent.downtown
			local class: Dressing.Class = "medium"
			if kind == "lot" then
				lot(P, frame, size, rng, kit == "commercial")
			elseif kind == "spectacular" then
				spectacular(P, frame, size, rng)
				class = "large"
			elseif kind == "kiosk" then
				kiosk(P, frame, size, rng, accents)
			elseif kind == "plaza" then
				plaza(P, frame, size, rng)
			elseif kind == "park" then
				park(P, frame, size, rng)
			elseif kind == "containers" then
				containerYard(P, frame, size, rng)
			elseif kind == "trailers" then
				trailers(P, frame, size, rng)
			end
			ctx:addAll(class, "Kit:" .. kind, P.items)
			clearance:claimRect(frame, size.X / 2, size.Y / 2)
		end
	end
end

-- Farmsteads outside the loop, at least `beltwayGap` from any road.
local function placeFarms(ctx: Ctx)
	local rng = ctx:rng("farms")
	local cfg = KITS.rural
	local size = KITS.sizes.farm
	local clearance = ctx.clearance
	local plan = ctx.plan
	local H = WorldConfig.Highway
	for x = plan.min.X + cfg.step / 2, plan.max.X - cfg.step / 2, cfg.step do
		for z = plan.min.Z + cfg.step / 2, plan.max.Z - cfg.step / 2, cfg.step do
			local cx, cz =
				x + rng:Range(-cfg.step * 0.3, cfg.step * 0.3), z + rng:Range(-cfg.step * 0.3, cfg.step * 0.3)
			local outside = math.abs(cx) > H.halfX + cfg.beltwayGap or math.abs(cz) > H.halfZ + cfg.beltwayGap
			if not outside or not rng:Chance(cfg.chance) then
				continue
			end
			local frame = CFrame.new(cx, 0, cz) * CFrame.Angles(0, rng:Range(0, math.pi * 2), 0)
			local r = math.max(size.X, size.Y) / 2
			if
				not clearance:free(
					cx,
					cz,
					r + cfg.beltwayGap * 0.5,
					Clearance.HIGHWAY + Clearance.CITY + Clearance.TUNNEL
				)
			then
				continue
			end
			if not clearance:rectFree(frame, size.X / 2, size.Y / 2, Clearance.LAND) then
				continue
			end
			local P = Pieces.new()
			farm(P, frame, size, rng)
			ctx:addAll("large", "Kit:farm", P.items)
			clearance:claimRect(frame, size.X / 2, size.Y / 2)
		end
	end
end

-- True when no block rectangle contains a corner or the centre of the rect.
local function clearOfBlocks(clearance: Clearance.Clearance, frame: CFrame, halfX: number, halfZ: number): boolean
	for _, corner in
		{
			Vector3.zero,
			Vector3.new(halfX, 0, halfZ),
			Vector3.new(-halfX, 0, halfZ),
			Vector3.new(halfX, 0, -halfZ),
			Vector3.new(-halfX, 0, -halfZ),
		}
	do
		local p = frame * corner
		if clearance:blockAt(p.X, p.Z, 1) then
			return false
		end
	end
	return true
end

-- Houses: a car on a pad beside the house, a picket fence and a mailbox.
local function placeHouses(ctx: Ctx)
	local rng = ctx:rng("houses")
	local clearance = ctx.clearance
	local frontMask = Clearance.LAND - Clearance.BLOCK
	for _, block in ctx.plan.blocks do
		if block.kind ~= "House" or block.rotation ~= 0 then
			continue
		end
		local c = block.center
		local toward = DistrictKits.streetSide(clearance, c.X, c.Z, math.max(block.size.X, block.size.Z) / 2 + 40)
		if not toward then
			continue
		end
		local depth = if math.abs(toward.X) > 0.5 then block.size.X / 2 else block.size.Z / 2
		local width = if math.abs(toward.X) > 0.5 then block.size.Z / 2 else block.size.X / 2
		local centre = Vector3.new(c.X, 0, c.Z)
		local frame = CFrame.lookAt(centre, centre + toward)
		local P = Pieces.new()
		local small = Pieces.new()
		if rng:Chance(DressingConfig.parked.driveway) then
			local pad = DressingConfig.clearance.blockPad
			for _, side in { 1, -1 } do
				local spot = frame * CFrame.new(side * (width + pad + 6), 0, -(depth - 12))
				if clearance:rectFree(spot, 5, 11, frontMask) and clearOfBlocks(clearance, spot, 5, 11) then
					Lots.driveway(P, spot, rng)
					clearance:claimRect(spot, 5, 11)
					break
				end
			end
		end
		local front = frame * CFrame.new(0, 0, -(depth + 2.5))
		if rng:Chance(KITS.fenceChance) then
			for _, side in { -1, 1 } do
				local segment = front * CFrame.new(side * width * 0.55, 0, 0)
				if clearance:rectFree(segment, width * 0.4, 1, frontMask) then
					small:box("Picket", segment * CFrame.new(0, 1.6, 0), Vector3.new(width * 0.8, 3.2, 0.3))
				end
			end
		end
		if rng:Chance(KITS.mailboxChance) then
			local post = front * CFrame.new(width * 0.12, 0, -1)
			if clearance:free(post.Position.X, post.Position.Z, 1, frontMask) then
				small:box("Wood", post * CFrame.new(0, 1.8, 0), Vector3.new(0.3, 3.6, 0.3))
				small:box("SteelDark", post * CFrame.new(0, 3.9, 0), Vector3.new(0.9, 0.9, 1.6))
			end
		end
		ctx:addAll("medium", "Kit:driveway", P.items)
		ctx:addAll("small", "Kit:frontyard", small.items)
	end
end

-- Waterfront: railing and promenade lamps along both river banks.
local function placeWaterfront(ctx: Ctx)
	local River = WorldConfig.River
	local clearance = ctx.clearance
	local H = WorldConfig.Highway
	local mask = Clearance.LAND - Clearance.RIVER
	local P = Pieces.new()
	local lamps = Pieces.new()
	for _, side in { -1, 1 } do
		local x = River.x + side * (River.halfWidth + KITS.riverInset)
		local segment = KITS.riverRailSegment
		for z = -H.halfZ + 200, H.halfZ - 200 - segment, segment do
			local mid = z + segment / 2
			local ok = true
			for k = 0, 4 do
				if not clearance:free(x, z + segment * k / 4, 2, mask) then
					ok = false
					break
				end
			end
			if ok then
				P:box("SteelDark", CFrame.new(x, 3.4, mid), Vector3.new(0.3, 0.3, segment))
				P:box("SteelDark", CFrame.new(x, 1.9, mid), Vector3.new(0.2, 0.2, segment))
				for k = 0, 3 do
					P:box("SteelDark", CFrame.new(x, 1.75, z + (k + 0.5) * segment / 4), Vector3.new(0.3, 3.5, 0.3))
				end
			end
		end
		local every = KITS.waterfrontLampEvery
		for z = -H.halfZ + 200, H.halfZ - 200, every do
			local lx = x - side * 3
			if clearance:free(lx, z, 2, mask) then
				lamps:vcyl("SteelDark", Vector3.new(lx, 0, z), 12, 0.5)
				local head = lamps:ball("NeonTeal", Vector3.new(lx, 12.6, z), 1.4)
				if (z // every) % 4 == 0 then
					head.light = "WaterfrontLamp"
				end
			end
		end
	end
	ctx:addAll("small", "Waterfront", P.items)
	ctx:addAll("small", "Waterfront", lamps.items)
end

-- Generator phases (one per frame on the client).
DistrictKits.waterfront = placeWaterfront
DistrictKits.houses = placeHouses
function DistrictKits.lotsWest(ctx: Ctx)
	placeLots(ctx, 1)
end
function DistrictKits.lotsEast(ctx: Ctx)
	placeLots(ctx, 2)
end
DistrictKits.farms = placeFarms

return DistrictKits
