--!strict
--[[
	MapPlan — the Plan (World/PlanTypes) of the expressway network: lanes,
	roads, districts, the start lot, spawns and speed trap spots, made from
	Layout. Pure and deterministic; no Instances.

		local plan = MapPlan.generate(GameConfig.WorldSeed)

	  * Inner Loop: 13.7 km round the city centre, 2 lanes each way, tunnels;
	  * Bay Route: 17.8 km from the loop's east leg along the canal, down the
	    bay straight with the port tunnel and back up the south side, 3 lanes;
	  * Harbor Link: 2.7 km over the suspension bridge, 2 lanes;
	  * four interchanges join them, so every lane reaches every other lane;
	  * the start lot with the garage and the dealership lies beside the bay
	    straight and has its own way in and out.

	A road is cut into sections wherever its lanes, speed limit or structure
	change. `plan.spawns[1]` is the start lot's front bay.
]]

local Layout = require(script.Parent.Layout)
local PlanContext = require(script.Parent.Parent.Plan.PlanContext)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Staging = require(script.Parent.Parent.Build.Staging)
local Units = require(script.Parent.Parent.Parent.Core.Units)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)
local YardConfig = require(script.Parent.Parent.Parent.Config.YardConfig)

type Plan = PlanTypes.Plan
type Road = Layout.Road

local MARGIN = 60 -- sections shorter than this join the next one
local AUX_MPH = 50
local STEP = 25 -- studs between points where a lane swings sideways

local MapPlan = {}

-- Stretches of the roads with a name of their own; the first that fits counts.
local PLACES: { { road: string, from: number, to: number, name: string } } = {
	{ road = "inner", from = 0, to = 12800, name = "Westgate" },
	{ road = "inner", from = 12800, to = 21500, name = "Northbank" },
	{ road = "inner", from = 21500, to = 36000, name = "Market Row" },
	{ road = "inner", from = 36000, to = 1e9, name = "Southgate" },
	{ road = "outer", from = 0, to = 11500, name = "Canal Side" },
	{ road = "outer", from = 11500, to = 23500, name = "Eastbay" },
	{ road = "outer", from = 23500, to = 36000, name = "Bayfront" },
	{ road = "outer", from = 36000, to = 47500, name = "Port of Meridian" },
	{ road = "outer", from = 47500, to = 1e9, name = "Southline" },
	{ road = "bridge", from = 0, to = 1e9, name = "Meridian Harbor" },
}

function MapPlan.place(road: string, s: number): string
	for _, place in PLACES do
		if place.road == road and s >= place.from and s < place.to then
			return place.name
		end
	end
	return "Outskirts"
end

-- Boxes for the map page and for places off the road, from the stretches above.
local function districts(plan: Plan)
	for _, place in PLACES do
		local road = Layout.roads[place.road]
		local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
		for index, point in road.points do
			local s = road.stations[index]
			if s >= place.from and s < place.to then
				low, high = low:Min(point), high:Max(point)
			end
		end
		local grow = Vector3.new(400, 0, 400)
		table.insert(plan.districts, {
			id = string.gsub(string.lower(place.name), "%s+", "_"),
			name = place.name,
			kind = "Highway" :: any,
			min = Vector3.new(low.X, 0, low.Z) - grow,
			max = Vector3.new(high.X, 0, high.Z) + grow,
		})
	end
end

local LONGEST = 6000 -- studs of road in one section

type Section = {
	u0: number,
	u1: number,
	lanes: number,
	aux: Layout.Aux?,
	mph: number,
	tunnel: boolean,
	elevated: boolean,
}

-- Cuts one direction of a road into sections.
local function sectionsOf(road: Road, way: number): { Section }
	local L = road.length
	local function toU(s: number): number
		return if way > 0 then s else L - s
	end
	local auxes: { Layout.Aux } = {}
	for _, aux in road.aux do
		if aux.way == way then
			table.insert(auxes, aux)
		end
	end
	-- fixed cuts first: extra lanes and the narrow ends
	local cuts: { number } = { 0, L }
	for _, aux in auxes do
		table.insert(cuts, aux.u0)
		table.insert(cuts, aux.u1)
	end
	if road.zone > 0 then
		table.insert(cuts, road.zone)
		table.insert(cuts, L - road.zone)
	end
	-- speed limits and tunnels cut where there is room
	local function maybe(u: number)
		for _, cut in cuts do
			if math.abs(cut - u) < MARGIN then
				return
			end
		end
		for _, aux in auxes do
			if u > aux.u0 and u < aux.u1 then
				return
			end
		end
		table.insert(cuts, u)
	end
	for _, speed in road.speeds do
		maybe(toU(speed[1]))
	end
	for _, tunnel in road.tunnels do
		maybe(toU(tunnel[1]))
		maybe(toU(tunnel[2]))
	end
	table.sort(cuts)
	-- no lane longer than the traffic snapshots can address (TrafficCodec)
	for index = #cuts, 2, -1 do
		local from, length = cuts[index - 1], cuts[index] - cuts[index - 1]
		local pieces = math.ceil(length / LONGEST)
		for piece = pieces - 1, 1, -1 do
			table.insert(cuts, index, from + length * piece / pieces)
		end
	end
	local list: { Section } = {}
	for index = 2, #cuts do
		local u0, u1 = cuts[index - 1], cuts[index]
		if u1 - u0 < 1 then
			continue
		end
		local middle = Layout.station(road, way, (u0 + u1) / 2)
		local mph = road.mph
		for _, speed in road.speeds do
			if middle >= speed[1] and middle <= speed[2] then
				mph = speed[3]
			end
		end
		local here: Layout.Aux? = nil
		for _, aux in auxes do
			if math.abs(aux.u0 - u0) < 1 and math.abs(aux.u1 - u1) < 1 then
				here = aux
			end
		end
		local tunnel = Layout.inTunnel(road, middle)
		table.insert(list, {
			u0 = u0,
			u1 = u1,
			lanes = Layout.lanesAt(road, middle),
			aux = here,
			mph = mph,
			tunnel = tunnel,
			elevated = not tunnel and (Layout.at(road, middle, 0)).Y > WorldConfig.Expressway.elevatedFrom,
		})
	end
	return list
end

-- Lane ids of one direction by section, and the extra lanes by id.
type Built = { first: { number }, last: { number }, aux: { [string]: number } }

-- Extra lanes that lead only into the start lot.
local lotEntry: { [string]: boolean } = {}
for _, ramp in Layout.ramps do
	local from = ramp.from.aux
	if from and ramp.title == YardConfig.name then
		lotEntry[from :: string] = true
	end
end

local function build(ctx: PlanContext.Context, road: Road, way: number): Built
	local sections = sectionsOf(road, way)
	local ids: { { number } } = {}
	local extra: { number? } = {}
	local aux: { [string]: number } = {}
	for index, section in sections do
		local place = MapPlan.place(road.name, Layout.station(road, way, (section.u0 + section.u1) / 2))
		local speed = Units.fromMph(section.mph)
		local here: { number } = {}
		for lane = 1, section.lanes do
			local offset = Layout.offset(road, lane)
			here[lane] = ctx:addLane({
				class = "Highway",
				points = Layout.lane(road, way, section.u0, section.u1, function(_u: number): number
					return offset
				end),
				speedLimit = speed,
				roadName = road.title,
				district = place,
				width = road.laneWidth,
				shoulder = road.shoulder,
				elevated = if section.elevated then true else nil,
				tunnel = if section.tunnel then true else nil,
			}).id
			if lane > 1 then
				ctx:neighbours(here[lane - 1], here[lane])
			end
		end
		ids[index] = here
		local all = table.clone(here)
		local entry = section.aux
		if entry then
			local lane = ctx:addLane({
				class = if entry.drop then "Highway" else "Ramp",
				points = Layout.lane(road, way, section.u0, section.u1, function(u: number): number
					return Layout.auxOffset(road, entry, u)
				end, STEP),
				speedLimit = if entry.drop then speed else math.min(speed, Units.fromMph(AUX_MPH)),
				roadName = road.title,
				district = place,
				width = road.laneWidth,
				shoulder = road.shoulder,
				turn = if entry.kind == "on" then "merge" else nil,
				private = if lotEntry[entry.id] then true else nil,
				elevated = if section.elevated then true else nil,
			})
			ctx:neighbours(here[section.lanes], lane.id)
			extra[index] = lane.id
			aux[entry.id] = lane.id
			table.insert(all, lane.id)
		end
		local width = road.median + #all * road.laneWidth + road.shoulder
		ctx:addRoad({
			id = 0,
			name = road.title,
			class = "Highway",
			points = Layout.lane(road, way, section.u0, section.u1, function(_u: number): number
				return width / 2
			end),
			width = width,
			lanesPerDirection = section.lanes,
			oneWay = true,
			speedLimit = speed,
			district = place,
			laneIds = all,
			elevated = if section.elevated then true else nil,
			tunnel = if section.tunnel then true else nil,
		})
	end
	-- successors: lane to lane; an extra lane begins out of the lane beside it
	-- and ends in it; where a road widens or narrows, the outer lane follows
	-- the extra lane that stands for it
	local count = #sections
	for index = 1, count do
		local nextIndex = index % count + 1
		if nextIndex == 1 and not road.closed then
			break
		end
		local here, there = ids[index], ids[nextIndex]
		for lane = 1, math.min(#here, #there) do
			ctx:link(here[lane], there[lane])
		end
		local entry, following = sections[index].aux, sections[nextIndex].aux
		if following and following.kind == "off" then
			ctx:link(here[following.lane], extra[nextIndex] :: number)
		end
		if entry and entry.kind == "on" then
			ctx:link(extra[index] :: number, there[entry.lane])
		end
		if #there > #here and entry then -- the new lane has grown out
			ctx:link(extra[index] :: number, there[#there])
		elseif #here > #there and following then
			ctx:link(here[#here], extra[nextIndex] :: number)
		end
	end
	return { first = ids[1], last = ids[count], aux = aux }
end

local function facing(position: Vector3, direction: Vector3): CFrame
	return CFrame.lookAt(position, position + Vector3.new(direction.X, 0, direction.Z))
end

-- Spots on the right shoulder: spawns of the modes, and speed traps.
local SPOTS = {
	{ id = "loop_north", name = "Inner Loop North", road = "inner", way = 1, u = 17000 },
	{ id = "loop_south", name = "Inner Loop South", road = "inner", way = -1, u = 9500 },
	{ id = "bay_east", name = "Bay Route East", road = "outer", way = 1, u = 16000 },
	{ id = "tunnel_east", name = "Harbor Tunnel East", road = "outer", way = 1, u = 34600 },
	{ id = "bay_straight", name = "Bay Straight", road = "outer", way = -1, u = 31800 },
	{ id = "bay_south", name = "Bay Route South", road = "outer", way = 1, u = 50500 },
	{ id = "bridge_west", name = "Harbor Bridge", road = "bridge", way = 1, u = 260 },
}
local TRAPS = {
	{ id = "trap_loop", name = "Inner Loop Shoulder", road = "inner", way = -1, u = 32500 },
	{ id = "trap_canal", name = "Canal Side Shoulder", road = "outer", way = -1, u = 55200 },
	{ id = "trap_bay", name = "Bayfront Straight", road = "outer", way = 1, u = 25200 },
	{ id = "trap_south", name = "Southline Shoulder", road = "outer", way = 1, u = 53000 },
}

function MapPlan.generate(seed: number): Plan
	local bounds = WorldConfig.Bounds
	local ctx = PlanContext.new(seed, WorldConfig.LaneWidth, bounds)
	local plan = ctx.plan
	districts(plan)

	local ways: { [string]: { [number]: Built } } = {}
	local auxLane: { [string]: number } = {}
	for _, road in Layout.list do
		ways[road.name] = {}
		for _, way in { 1, -1 } do
			local built = build(ctx, road, way)
			ways[road.name][way] = built
			for id, laneId in built.aux do
				auxLane[id] = laneId
			end
		end
	end

	-- ramps and the lane through the start lot
	local rampLane: { [string]: number } = {}
	for _, ramp in Layout.ramps do
		local middle = ramp.points[(#ramp.points + 1) // 2]
		local lane = ctx:addLane({
			class = "Ramp",
			points = ramp.points,
			speedLimit = Units.fromMph(ramp.mph),
			roadName = ramp.title,
			district = if ramp.title == YardConfig.name then YardConfig.name else ctx:districtAt(middle),
			width = WorldConfig.LaneWidth,
			shoulder = Layout.RAMP_RIGHT - WorldConfig.LaneWidth / 2,
			elevated = if middle.Y > WorldConfig.Expressway.elevatedFrom then true else nil,
			private = if ramp.title == YardConfig.name then true else nil,
		})
		rampLane[ramp.name] = lane.id
		ctx:addRoad({
			id = 0,
			name = ramp.title,
			class = "Ramp",
			points = ramp.points,
			width = Layout.RAMP_LEFT + Layout.RAMP_RIGHT,
			lanesPerDirection = 1,
			oneWay = true,
			speedLimit = lane.speedLimit,
			district = lane.district,
			laneIds = { lane.id },
			elevated = lane.elevated,
		})
	end
	-- `place` names an extra lane, a ramp or lane n at the end of a road;
	-- `leaving`: the lane that arrives there, else the one that sets off
	local function laneOf(place: { [string]: any }, leaving: boolean): number
		if place.aux then
			return auxLane[place.aux]
		elseif place.ramp then
			return rampLane[place.ramp]
		end
		local parts = string.split(place.road, ":")
		local way = if (parts[2] == "end") == leaving then 1 else -1
		local built = ways[parts[1]][way]
		return (if leaving then built.last else built.first)[place.lane]
	end
	for _, ramp in Layout.ramps do
		local id = rampLane[ramp.name]
		ctx:link(laneOf(ramp.from, true), id)
		ctx:link(id, laneOf(ramp.to, false))
	end

	-- interchanges, for "near ..." in the radio and on the HUD
	for _, junction in Layout.junctions do
		local road, branch = Layout.roads[junction.road], Layout.roads[junction.branch]
		ctx:addIntersection((Layout.at(road, junction.s, 0)), 0, { road.title, branch.title })
	end

	-- start lot
	local lot = Layout.lot
	local block: PlanTypes.Block = {
		id = 1,
		district = YardConfig.name,
		kind = Staging.KIND,
		center = lot.centre,
		size = Vector3.new(lot.length, 0, lot.depth),
		rotation = math.atan2(-lot.forward.Z, lot.forward.X),
	}
	table.insert(plan.blocks, block)
	local function spawn(id: string, name: string, kind: string, cframe: CFrame)
		table.insert(plan.spawns, { id = id, name = name, kind = kind :: any, cframe = cframe })
	end
	local function poi(id: string, kind: string, name: string, cframe: CFrame, district: string)
		table.insert(plan.pois, { id = id, kind = kind :: any, name = name, cframe = cframe, district = district })
	end
	for index, start in Staging.starts(block) do
		spawn(
			if index == 1 then "start" else `start_{index}`,
			if index == 1 then YardConfig.name else `{YardConfig.name} {index}`,
			Staging.KIND,
			start
		)
	end
	poi("staging", "Parking", YardConfig.name, Staging.exit(block), YardConfig.name)

	local function shoulder(spot: any): (Vector3, Vector3, string)
		local road = Layout.roads[spot.road]
		local s = Layout.station(road, spot.way, spot.u)
		local position, direction = Layout.pose(road, spot.way, spot.u, Layout.half(road, s) - 5)
		return position, direction, MapPlan.place(road.name, s)
	end
	for _, spot in SPOTS do
		local position, direction = shoulder(spot)
		spawn(spot.id, spot.name, "Highway", facing(position, direction))
	end
	for _, spot in TRAPS do
		local position, direction, place = shoulder(spot)
		poi(spot.id, "SpeedTrap", spot.name, facing(position, -direction), place)
	end
	return ctx:finalize()
end

return MapPlan
