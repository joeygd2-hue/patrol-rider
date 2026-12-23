--!strict
--[[
	PlanContext — the mutable Plan under construction plus the helpers every
	generator stage uses to append lanes, roads, signals and intersections
	with dense, 1-based ids.
]]

local PlanTypes = require(script.Parent.Parent.PlanTypes)

type Plan = PlanTypes.Plan
type Lane = PlanTypes.Lane
type Road = PlanTypes.Road

export type LaneSpec = {
	class: PlanTypes.RoadClass,
	points: { Vector3 },
	speedLimit: number,
	roadName: string,
	district: string?,
	connector: boolean?,
	turn: ("straight" | "left" | "right" | "merge")?,
	elevated: boolean?,
	tunnel: boolean?,
	private: boolean?,
	width: number?,
	shoulder: number?,
}

export type SignalTiming = { green: number, yellow: number, allRed: number }

export type Context = {
	plan: Plan,
	laneWidth: number,
	addLane: (self: Context, spec: LaneSpec) -> Lane,
	addRoad: (self: Context, road: Road) -> Road,
	link: (self: Context, fromId: number, toId: number) -> (),
	neighbours: (self: Context, leftId: number, rightId: number) -> (),
	addSignal: (self: Context, position: Vector3, offset: number, timing: SignalTiming) -> PlanTypes.Signal,
	addIntersection: (
		self: Context,
		position: Vector3,
		radius: number,
		roadNames: { string },
		signalId: number?
	) -> PlanTypes.Intersection,
	districtAt: (self: Context, position: Vector3) -> string,
	finalize: (self: Context) -> Plan,
}

local PlanContext = {}
PlanContext.__index = PlanContext

function PlanContext.new(
	seed: number,
	laneWidth: number,
	bounds: { minX: number, maxX: number, minZ: number, maxZ: number }
): Context
	local plan: Plan = {
		seed = seed,
		min = Vector3.new(bounds.minX, -60, bounds.minZ),
		max = Vector3.new(bounds.maxX, 600, bounds.maxZ),
		roads = {},
		lanes = {},
		intersections = {},
		signals = {},
		districts = {},
		blocks = {},
		pois = {},
		spawns = {},
	}
	local self = setmetatable({ plan = plan, laneWidth = laneWidth }, PlanContext)
	return (self :: any) :: Context
end

-- Appends a lane; `district` defaults to the district at the lane midpoint.
function PlanContext.addLane(self: Context, spec: LaneSpec): Lane
	local plan = self.plan
	local points = spec.points
	local district = spec.district
	if district == nil then
		district = self:districtAt(points[(#points + 1) // 2])
	end
	local lane: Lane = {
		id = #plan.lanes + 1,
		roadId = 0,
		class = spec.class,
		points = points,
		width = spec.width or self.laneWidth,
		shoulder = spec.shoulder,
		speedLimit = spec.speedLimit,
		roadName = spec.roadName,
		district = district :: string,
		next = {},
		left = nil,
		right = nil,
		connector = spec.connector == true,
		turn = spec.turn,
		control = nil,
		signalId = nil,
		signalGroup = nil,
		elevated = spec.elevated,
		tunnel = spec.tunnel,
		private = spec.private,
	}
	table.insert(plan.lanes, lane)
	return lane
end

-- Appends a road; assigns its id and stamps roadId on its lanes.
function PlanContext.addRoad(self: Context, road: Road): Road
	road.id = #self.plan.roads + 1
	for _, laneId in road.laneIds do
		self.plan.lanes[laneId].roadId = road.id
	end
	table.insert(self.plan.roads, road)
	return road
end

function PlanContext.link(self: Context, fromId: number, toId: number)
	local nextList = self.plan.lanes[fromId].next
	if not table.find(nextList, toId) then
		table.insert(nextList, toId)
	end
end

-- Marks two same-direction lanes as side by side (left, right).
function PlanContext.neighbours(self: Context, leftId: number, rightId: number)
	self.plan.lanes[leftId].right = rightId
	self.plan.lanes[rightId].left = leftId
end

function PlanContext.addSignal(self: Context, position: Vector3, offset: number, timing: SignalTiming): PlanTypes.Signal
	local signal: PlanTypes.Signal = {
		id = #self.plan.signals + 1,
		position = position,
		groups = 2,
		green = timing.green,
		yellow = timing.yellow,
		allRed = timing.allRed,
		offset = offset,
	}
	table.insert(self.plan.signals, signal)
	return signal
end

function PlanContext.addIntersection(
	self: Context,
	position: Vector3,
	radius: number,
	roadNames: { string },
	signalId: number?
): PlanTypes.Intersection
	local intersection: PlanTypes.Intersection = {
		id = #self.plan.intersections + 1,
		position = position,
		radius = radius,
		roadNames = roadNames,
		signalId = signalId,
	}
	table.insert(self.plan.intersections, intersection)
	return intersection
end

-- First district (in plan order) containing the position; "Outskirts" if none.
function PlanContext.districtAt(self: Context, position: Vector3): string
	for _, district in self.plan.districts do
		if
			position.X >= district.min.X
			and position.X <= district.max.X
			and position.Z >= district.min.Z
			and position.Z <= district.max.Z
		then
			return district.name
		end
	end
	return "Outskirts"
end

function PlanContext.finalize(self: Context): Plan
	return self.plan
end

return PlanContext
