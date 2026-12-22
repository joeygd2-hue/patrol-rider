--!strict
--[[
	CityPlan — deterministic generator of Meridian City (pure: no Instances,
	no services).

		local plan = CityPlan.generate(GameConfig.WorldSeed)

	Layout (north = -Z, east = +X):
	  * the Meridian Beltway, a divided 4+4-lane loop (~42,000 studs) with two
	    river bridges, two tunnels, six diamond interchanges and two rest areas;
	  * inside it: Downtown (signalised grid), the Northgate and Eastgate
	    commercial strips, Old Town and Southside residential streets,
	    Harborside industry and port on the river, the Civic Center with the
	    Meridian Highway Patrol headquarters, and the Proving Grounds circuit.

	The street network is fixed by design; the seed varies buildings and
	signal offsets. `plan.spawns[1]` is the staging area's front bay.
]]

local CityLayout = require(script.Parent.Plan.CityLayout)
local Highway = require(script.Parent.Plan.Highway)
local Parcels = require(script.Parent.Plan.Parcels)
local PlanContext = require(script.Parent.Plan.PlanContext)
local PlanTypes = require(script.Parent.PlanTypes)
local Rng = require(script.Parent.Parent.Core.Rng)
local Staging = require(script.Parent.Build.Staging)
local WorldConfig = require(script.Parent.Parent.Config.WorldConfig)

type Plan = PlanTypes.Plan
type Rect = Parcels.Rect

local ROAD_Y = WorldConfig.RoadY

local CityPlan = {}

-- Headquarters hub (WorldConfig.Hub): two blocks facing each other across
-- Meridian Avenue just south of Exit 1, fronts on the avenue sidewalks; the
-- HQ spawns are in the northbound lanes between them, facing the gateway
-- and the Exit 1 on-ramp (right turn at the end of the avenue).
local HUB = WorldConfig.Hub
local hubLength = HUB.south - HUB.north
local hubZ = (HUB.north + HUB.south) / 2
CityPlan.Hq = {
	main = {
		center = Vector3.new(HUB.avenueX - HUB.curb - HUB.westDepth / 2, 0, hubZ),
		size = Vector3.new(hubLength, 54, HUB.westDepth), -- local X along the avenue
		rotation = -math.pi / 2, -- local -Z (front) faces east, onto the avenue
	},
	fleet = {
		center = Vector3.new(HUB.avenueX + HUB.curb + HUB.eastDepth / 2, 0, hubZ),
		size = Vector3.new(hubLength, 20, HUB.eastDepth),
		rotation = math.pi / 2, -- front faces west, onto the avenue
	},
	-- northbound lanes (east of the centre line): outer lane first
	laneX = { HUB.avenueX + WorldConfig.LaneWidth * 1.5, HUB.avenueX + WorldConfig.LaneWidth * 0.5 },
	spawnZ = HUB.spawnZ,
	heading = Vector3.new(0, 0, -1),
}

type DistrictDef = { id: string, name: string, kind: string, box: { number } }

local DISTRICTS: { DistrictDef } = {
	{ id = "proving", name = "Proving Grounds", kind = "Civic", box = { 3200, 5700, -4000, -2300 } },
	{ id = "civic", name = "Civic Center", kind = "Civic", box = { -3050, -560, -4300, -1440 } },
	{ id = "downtown", name = "Downtown", kind = "Downtown", box = { -600, 2840, -1440, 1440 } },
	{ id = "harborside", name = "Harborside", kind = "Industrial", box = { -5900, -3050, -4200, 4200 } },
	{ id = "oldtown", name = "Old Town", kind = "Residential", box = { -3050, -600, -1440, 1440 } },
	{ id = "northgate", name = "Northgate", kind = "Commercial", box = { -600, 3200, -4300, -1440 } },
	{ id = "eastgate", name = "Eastgate", kind = "Commercial", box = { 2840, 5900, -2300, 1440 } },
	{ id = "southside", name = "Southside", kind = "Residential", box = { -3050, 5900, 1440, 4300 } },
	{ id = "northshore", name = "North Shore", kind = "Highway", box = { -8000, 8000, -6400, -4300 } },
	{ id = "southbay", name = "South Bay", kind = "Highway", box = { -8000, 8000, 4300, 6400 } },
	{ id = "easthills", name = "East Hills", kind = "Highway", box = { 5700, 8000, -4300, 4300 } },
	{ id = "westfields", name = "West Fields", kind = "Highway", box = { -8000, -5900, -4300, 4300 } },
}

local function flat(x: number, z: number): Vector3
	return Vector3.new(x, ROAD_Y, z)
end

local function facing(position: Vector3, direction: Vector3): CFrame
	return CFrame.lookAt(position, position + Vector3.new(direction.X, 0, direction.Z))
end

-- Generates the full plan for `seed`. Pure and deterministic; does not yield.
function CityPlan.generate(seed: number): Plan
	local rng = Rng.new(seed)
	local ctx = PlanContext.new(seed, WorldConfig.LaneWidth, WorldConfig.Bounds)
	local plan = ctx.plan

	for _, def in DISTRICTS do
		local district: PlanTypes.District = {
			id = def.id,
			name = def.name,
			kind = def.kind :: any,
			min = Vector3.new(def.box[1], 0, def.box[3]),
			max = Vector3.new(def.box[2], 0, def.box[4]),
		}
		table.insert(plan.districts, district)
	end

	local highway = Highway.build(ctx)
	CityLayout.describe(ctx, highway)

	-- Seeded signal offsets (green waves stay roughly intact: +-4 s).
	local signalRng = rng:Fork("signals")
	for _, signal in plan.signals do
		local cycle = (signal.green + signal.yellow + signal.allRed) * signal.groups
		signal.offset = (signal.offset + signalRng:Range(-4, 4)) % cycle
	end

	local reserved: { Rect } = {}
	local function block(kind: string, district: string, center: Vector3, size: Vector3, rotation: number?)
		local entry: PlanTypes.Block = {
			id = #plan.blocks + 1,
			district = district,
			kind = kind,
			center = Vector3.new(center.X, 0, center.Z),
			size = size,
			rotation = rotation or 0,
		}
		table.insert(plan.blocks, entry)
		local turns = (rotation or 0) / (math.pi / 2)
		if math.abs(turns - math.floor(turns + 0.5)) < 1e-6 then
			-- axis-aligned (any multiple of 90 degrees): the exact footprint
			local swap = math.floor(turns + 0.5) % 2 == 1
			local extent = if swap then Vector3.new(size.Z, size.Y, size.X) else size
			table.insert(reserved, Parcels.rectOf(center, extent))
		else
			local radius = math.max(size.X, size.Z) / 2
			table.insert(reserved, {
				minX = center.X - radius,
				maxX = center.X + radius,
				minZ = center.Z - radius,
				maxZ = center.Z + radius,
			})
		end
	end
	local function poi(id: string, kind: string, name: string, cframe: CFrame)
		local entry: PlanTypes.Poi = {
			id = id,
			kind = kind :: any,
			name = name,
			cframe = cframe,
			district = ctx:districtAt(cframe.Position),
		}
		table.insert(plan.pois, entry)
	end
	local function spawn(id: string, name: string, kind: string, cframe: CFrame)
		local entry: PlanTypes.SpawnPoint = { id = id, name = name, kind = kind :: any, cframe = cframe }
		table.insert(plan.spawns, entry)
	end

	-- Staging area: every player's start -----------------------------------
	local padCentre, padSize, padTurn = Staging.place(highway.positionAt)
	block(Staging.KIND, ctx:districtAt(padCentre), padCentre, padSize, padTurn)
	for index, start in Staging.starts(plan.blocks[#plan.blocks]) do
		local name = WorldConfig.Staging.name
		spawn(
			if index == 1 then "start" else `start_{index}`,
			if index == 1 then name else `{name} {index}`,
			Staging.KIND,
			start
		)
	end
	poi("staging", "Parking", WorldConfig.Staging.name, Staging.exit(assert(Staging.find(plan))))

	-- Headquarters, civic landmarks --------------------------------------
	local hq = CityPlan.Hq
	block("HQ", "Civic Center", hq.main.center, hq.main.size, hq.main.rotation)
	block("HQFleet", "Northgate", hq.fleet.center, hq.fleet.size, hq.fleet.rotation)
	-- the entrance canopy (Hub: local (75, -77) in the HQ block frame)
	local entrance = flat(hq.main.center.X + 77, hubZ + 75)
	poi("mhp_hq", "PoliceStation", "Meridian Highway Patrol Headquarters", facing(entrance, Vector3.new(1, 0, 0)))
	poi("mhp_apron", "Parking", "MHP Fleet Lot", facing(flat(hq.fleet.center.X, hubZ), Vector3.new(-1, 0, 0)))
	local hqIndex = 0
	for _, z in hq.spawnZ do
		for _, x in hq.laneX do
			hqIndex += 1
			spawn(
				if hqIndex == 1 then "hq" else `hq_{hqIndex}`,
				if hqIndex == 1 then "MHP Headquarters" else `MHP Headquarters {hqIndex}`,
				"HQ",
				facing(flat(x, z), hq.heading)
			)
		end
	end
	-- southbound at the hub's south end, toward Downtown (time attack circuit)
	spawn(
		"hq_downtown",
		"MHP Headquarters (Downtown)",
		"HQ",
		facing(flat(HUB.avenueX - WorldConfig.LaneWidth * 1.5, HUB.south - 20), -hq.heading)
	)
	block("CityHall", "Civic Center", Vector3.new(-1650, 0, -1600), Vector3.new(300, 60, 200))
	poi("city_hall", "Landmark", "Meridian City Hall", facing(flat(-1650, -1520), Vector3.new(0, 0, 1)))
	block("Tower", "Downtown", Vector3.new(1050, 0, -350), Vector3.new(220, 520, 220))
	poi("meridian_tower", "Landmark", "Meridian Tower", facing(flat(1050, -100), Vector3.new(0, 0, 1)))
	poi("port", "Landmark", "Port of Meridian", facing(flat(-3600, -1500), Vector3.new(1, 0, 0)))

	-- Substation (east)
	block("Substation", "Southside", Vector3.new(4340, 0, 2600), Vector3.new(200, 30, 160))
	poi("substation", "Substation", "MHP Eastgate Substation", facing(flat(4300, 2600), Vector3.new(-1, 0, 0)))
	spawn(
		"substation",
		"Eastgate Substation",
		"Substation",
		facing(flat(4200 + WorldConfig.LaneWidth / 2, 2560), Vector3.new(0, 0, -1))
	)

	-- City gas stations
	block("GasStation", "Eastgate", Vector3.new(5000, 0, -110), Vector3.new(150, 0, 120))
	poi("gas_eastgate", "GasStation", "Eastgate Fuel", facing(flat(5000, -60), Vector3.new(0, 0, 1)))
	block("GasStation", "Harborside", Vector3.new(-4710, 0, 1000), Vector3.new(120, 0, 150))
	poi("gas_harbor", "GasStation", "Harbor Fuel", facing(flat(-4660, 1000), Vector3.new(1, 0, 0)))

	-- Proving Grounds: skidpad, slalom, circuit spawn
	local track = CityLayout.track
	block("Skidpad", "Proving Grounds", Vector3.new(4100, 0, track.z), Vector3.new(300, 0, 300))
	block("Slalom", "Proving Grounds", Vector3.new(4800, 0, track.z), Vector3.new(560, 0, 140))
	table.insert(reserved, { minX = 3300, maxX = 5600, minZ = -3560, maxZ = -2640 })
	poi("proving_grounds", "Landmark", "Meridian Proving Grounds", facing(flat(3420, -3160), Vector3.new(1, 0, 0)))
	local trackLaneZ = track.z - track.radius + WorldConfig.LaneWidth / 2 -- right lane of the north straight
	spawn("proving_grounds", "Proving Grounds", "TestTrack", facing(flat(4200, trackLaneZ), Vector3.new(1, 0, 0)))

	-- Highway: rest areas, shoulder spawns, speed trap spots -------------
	local L = highway.length
	local laneCount = WorldConfig.Highway.lanes
	local shoulderOffset = WorldConfig.Highway.medianHalf + laneCount * WorldConfig.Highway.laneWidth + 4
	for index, rest in highway.restAreas do
		local mid = (rest.u0 + rest.u1) / 2
		local lotOffset = WorldConfig.Highway.restOffset + 70
		local lotCentre, direction = highway.positionAt(rest.carriageway, mid, lotOffset)
		local rotation = math.atan2(-direction.X, -direction.Z)
		block("RestStopLot", ctx:districtAt(lotCentre), lotCentre, Vector3.new(90, 0, 700), rotation)
		poi(`rest_{index}`, "RestStop", rest.name, facing(lotCentre, direction))
		local gasCentre, gasDirection = highway.positionAt(rest.carriageway, rest.u1 - 40, lotOffset)
		block(
			"GasStation",
			ctx:districtAt(gasCentre),
			gasCentre,
			Vector3.new(120, 0, 150),
			math.atan2(-gasDirection.X, -gasDirection.Z)
		)
		poi(`gas_rest_{index}`, "GasStation", `{rest.name} Fuel`, facing(gasCentre, gasDirection))
	end
	type ShoulderSpot = { id: string, name: string, carriageway: Highway.Carriageway, s: number }
	local spawnSpots: { ShoulderSpot } = {
		{ id = "beltway_north", name = "Beltway North", carriageway = "cw", s = 5900 },
		{ id = "beltway_east", name = "Beltway East", carriageway = "ccw", s = 13300 },
		{ id = "beltway_south", name = "Beltway South", carriageway = "cw", s = 24600 },
		{ id = "beltway_west", name = "Beltway West", carriageway = "ccw", s = 38100 },
	}
	for _, spot in spawnSpots do
		local u = if spot.carriageway == "cw" then spot.s else L - spot.s
		local position, direction = highway.positionAt(spot.carriageway, u, shoulderOffset)
		spawn(spot.id, spot.name, "Highway", facing(position, direction))
	end
	local trapSpots: { ShoulderSpot } = {
		{ id = "trap_north", name = "Beltway North Shoulder", carriageway = "ccw", s = 5950 },
		{ id = "trap_east", name = "Eastridge Approach", carriageway = "cw", s = 12700 },
		{ id = "trap_south", name = "Southport Straight", carriageway = "ccw", s = 24700 },
		{ id = "trap_west", name = "West Fields Straight", carriageway = "cw", s = 34000 },
	}
	for _, spot in trapSpots do
		local u = if spot.carriageway == "cw" then spot.s else L - spot.s
		local position, direction = highway.positionAt(spot.carriageway, u, shoulderOffset)
		poi(spot.id, "SpeedTrap", spot.name, facing(position, -direction))
	end

	-- Buildings -----------------------------------------------------------
	Parcels.fill(plan, rng:Fork("blocks"), reserved)

	return ctx:finalize()
end

return CityPlan
