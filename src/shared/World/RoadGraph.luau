--!strict
--[[
	RoadGraph — queries over a Plan's directed lanes. Pure (no Instances, no
	services), so the server, every client and the offline tests build the
	identical graph from the same Plan.

		local graph = RoadGraph.new(plan)
		local position, direction = graph:sample(laneId, s)
		local hit = graph:nearest(position, 60, travelDirection)
		local path = graph:route(fromLaneId, toLaneId)
		local where = graph:describe(position)        -- road / cross / district / heading
		local light = graph:laneSignal(laneId, serverTime)

	`s` is always distance along a lane in studs, 0 at its first point.
	`lateral` is signed distance from the lane centre line, positive to the
	right of the travel direction.
]]

local PlanTypes = require(script.Parent.PlanTypes)

type Plan = PlanTypes.Plan
type Lane = PlanTypes.Lane

export type SignalState = "green" | "yellow" | "red"

export type Nearest = {
	laneId: number,
	s: number,
	lateral: number,
	distance: number, -- horizontal distance from the lane centre line
}

export type Location = {
	road: string,
	cross: string?,
	district: string,
	heading: string, -- "northbound" | "eastbound" | "southbound" | "westbound"
}

export type RoadGraph = {
	plan: Plan,
	laneCount: number,
	lane: (self: RoadGraph, laneId: number) -> Lane,
	length: (self: RoadGraph, laneId: number) -> number,
	sample: (self: RoadGraph, laneId: number, s: number) -> (Vector3, Vector3),
	sampleCFrame: (self: RoadGraph, laneId: number, s: number, lateral: number?) -> CFrame,
	nearest: (self: RoadGraph, position: Vector3, maxDistance: number?, direction: Vector3?) -> Nearest?,
	advance: (
		self: RoadGraph,
		laneId: number,
		s: number,
		distance: number,
		choose: ((from: Lane, options: { number }) -> number)?
	) -> (number, number, boolean),
	mapToNeighbour: (self: RoadGraph, fromLaneId: number, s: number, toLaneId: number) -> number,
	route: (self: RoadGraph, fromLaneId: number, toLaneId: number) -> { number }?,
	routeLength: (self: RoadGraph, path: { number }) -> number,
	signalState: (self: RoadGraph, signalId: number, group: number, serverTime: number) -> SignalState,
	laneSignal: (self: RoadGraph, laneId: number, serverTime: number) -> SignalState,
	districtAt: (self: RoadGraph, position: Vector3) -> string,
	describe: (self: RoadGraph, position: Vector3) -> Location,
	randomLane: (self: RoadGraph, roll: number, predicate: ((lane: Lane) -> boolean)?) -> number?,
}

local RoadGraph = {}
RoadGraph.__index = RoadGraph

local CELL_SIZE = 96
local KEY_OFFSET = 32768
local SEGMENT_STRIDE = 8192 -- encoded entry = laneId * SEGMENT_STRIDE + segmentIndex
local MAX_VERTICAL_GAP = 14 -- lanes further above/below than this are another level
local WRONG_WAY_PENALTY = 14 -- studs added to lanes facing against the query direction
local LANE_CHANGE_SECONDS = 2.5

local function cellKey(cx: number, cz: number): number
	return (cx + KEY_OFFSET) * 65536 + (cz + KEY_OFFSET)
end

function RoadGraph.headingName(direction: Vector3): string
	if math.abs(direction.Z) >= math.abs(direction.X) then
		return if direction.Z < 0 then "northbound" else "southbound"
	end
	return if direction.X > 0 then "eastbound" else "westbound"
end

function RoadGraph.new(plan: Plan): RoadGraph
	local laneCount = #plan.lanes
	local cumulative: { { number } } = {}
	local lengths: { number } = {}
	local cells: { [number]: { number } } = {}

	for laneId, lane in plan.lanes do
		local points = lane.points
		local sums: { number } = {}
		sums[1] = 0
		local total = 0
		for index = 2, #points do
			local a, b = points[index - 1], points[index]
			total += (b - a).Magnitude
			sums[index] = total

			local pad = lane.width * 0.5 + 4
			local minX = math.floor((math.min(a.X, b.X) - pad) / CELL_SIZE)
			local maxX = math.floor((math.max(a.X, b.X) + pad) / CELL_SIZE)
			local minZ = math.floor((math.min(a.Z, b.Z) - pad) / CELL_SIZE)
			local maxZ = math.floor((math.max(a.Z, b.Z) + pad) / CELL_SIZE)
			local encoded = laneId * SEGMENT_STRIDE + (index - 1)
			for cx = minX, maxX do
				for cz = minZ, maxZ do
					local key = cellKey(cx, cz)
					local bucket = cells[key]
					if not bucket then
						bucket = {}
						cells[key] = bucket
					end
					table.insert(bucket, encoded)
				end
			end
		end
		cumulative[laneId] = sums
		lengths[laneId] = total
	end

	-- Weighted pick table over ordinary (non-connector) lanes.
	local pickLanes: { number } = {}
	local pickSums: { number } = {}
	local pickTotal = 0
	for laneId, lane in plan.lanes do
		if not lane.connector then
			pickTotal += lengths[laneId]
			table.insert(pickLanes, laneId)
			table.insert(pickSums, pickTotal)
		end
	end

	local self = setmetatable({
		plan = plan,
		laneCount = laneCount,
		_cumulative = cumulative,
		_lengths = lengths,
		_cells = cells,
		_pickLanes = pickLanes,
		_pickSums = pickSums,
		_pickTotal = pickTotal,
	}, RoadGraph)
	return (self :: any) :: RoadGraph
end

function RoadGraph.lane(self: any, laneId: number): Lane
	return self.plan.lanes[laneId]
end

function RoadGraph.length(self: any, laneId: number): number
	return self._lengths[laneId]
end

-- Segment index i such that sums[i] <= s <= sums[i + 1].
local function findSegment(sums: { number }, s: number): number
	local low, high = 1, #sums - 1
	while low < high do
		local mid = (low + high + 1) // 2
		if sums[mid] <= s then
			low = mid
		else
			high = mid - 1
		end
	end
	return low
end

function RoadGraph.sample(self: any, laneId: number, s: number): (Vector3, Vector3)
	local lane: Lane = self.plan.lanes[laneId]
	local sums: { number } = self._cumulative[laneId]
	local points = lane.points
	local clamped = math.clamp(s, 0, self._lengths[laneId])
	local index = findSegment(sums, clamped)
	local a, b = points[index], points[index + 1]
	local segmentLength = sums[index + 1] - sums[index]
	if segmentLength <= 1e-6 then
		return a, Vector3.new(0, 0, -1)
	end
	local t = (clamped - sums[index]) / segmentLength
	local delta = b - a
	return a + delta * t, delta / segmentLength
end

function RoadGraph.sampleCFrame(self: any, laneId: number, s: number, lateral: number?): CFrame
	local position, direction = self:sample(laneId, s)
	if lateral and lateral ~= 0 then
		-- right of travel, in the ground plane
		local right = Vector3.new(-direction.Z, 0, direction.X)
		if right.Magnitude > 1e-6 then
			position += right.Unit * lateral
		end
	end
	return CFrame.lookAt(position, position + direction)
end

function RoadGraph.nearest(self: any, position: Vector3, maxDistance: number?, direction: Vector3?): Nearest?
	local limit = maxDistance or 60
	local lanes: { Lane } = self.plan.lanes
	local cells: { [number]: { number } } = self._cells
	local px, py, pz = position.X, position.Y, position.Z
	local reach = math.ceil(limit / CELL_SIZE)
	local cx0 = math.floor(px / CELL_SIZE)
	local cz0 = math.floor(pz / CELL_SIZE)

	local bestScore = math.huge
	local bestLane, bestSegment, bestT, bestDistance, bestLateral = 0, 0, 0, 0, 0

	local dirX, dirZ = 0, 0
	if direction then
		local flat = math.sqrt(direction.X * direction.X + direction.Z * direction.Z)
		if flat > 1e-6 then
			dirX, dirZ = direction.X / flat, direction.Z / flat
		end
	end

	for cx = cx0 - reach, cx0 + reach do
		for cz = cz0 - reach, cz0 + reach do
			local bucket = cells[cellKey(cx, cz)]
			if bucket then
				for _, encoded in bucket do
					local laneId = encoded // SEGMENT_STRIDE
					local segment = encoded % SEGMENT_STRIDE
					local points = lanes[laneId].points
					local a, b = points[segment], points[segment + 1]
					local abx, abz = b.X - a.X, b.Z - a.Z
					local lengthSquared = abx * abx + abz * abz
					local t = 0
					if lengthSquared > 1e-9 then
						t = math.clamp(((px - a.X) * abx + (pz - a.Z) * abz) / lengthSquared, 0, 1)
					end
					local qy = a.Y + (b.Y - a.Y) * t
					if math.abs(py - qy) <= MAX_VERTICAL_GAP then
						local ox, oz = px - (a.X + abx * t), pz - (a.Z + abz * t)
						local distance = math.sqrt(ox * ox + oz * oz)
						if distance <= limit then
							local score = distance
							local length = math.sqrt(lengthSquared)
							if length > 1e-6 and (dirX ~= 0 or dirZ ~= 0) then
								local alignment = (abx * dirX + abz * dirZ) / length
								if alignment < 0.2 then
									score += WRONG_WAY_PENALTY
								end
							end
							if score < bestScore then
								bestScore = score
								bestLane, bestSegment, bestT, bestDistance = laneId, segment, t, distance
								if length > 1e-6 then
									bestLateral = (ox * -abz + oz * abx) / length
								else
									bestLateral = 0
								end
							end
						end
					end
				end
			end
		end
	end

	if bestLane == 0 then
		return nil
	end
	local sums: { number } = self._cumulative[bestLane]
	return {
		laneId = bestLane,
		s = sums[bestSegment] + (sums[bestSegment + 1] - sums[bestSegment]) * bestT,
		lateral = bestLateral,
		distance = bestDistance,
	}
end

-- Moves `distance` studs forward from (laneId, s), following successors.
-- Returns the new lane, the new s and whether a dead end stopped the move.
function RoadGraph.advance(
	self: any,
	laneId: number,
	s: number,
	distance: number,
	choose: ((from: Lane, options: { number }) -> number)?
): (number, number, boolean)
	local lanes: { Lane } = self.plan.lanes
	local lengths: { number } = self._lengths
	local remaining = distance
	local current, position = laneId, s
	for _ = 1, 64 do
		local room = lengths[current] - position
		if remaining <= room then
			return current, position + remaining, false
		end
		remaining -= room
		local lane = lanes[current]
		local options = lane.next
		if #options == 0 then
			return current, lengths[current], true
		end
		local pick = options[1]
		if choose and #options > 1 then
			pick = choose(lane, options)
		end
		current, position = pick, 0
	end
	return current, position, false
end

function RoadGraph.mapToNeighbour(self: any, fromLaneId: number, s: number, toLaneId: number): number
	local fromLength: number = self._lengths[fromLaneId]
	local toLength: number = self._lengths[toLaneId]
	if fromLength <= 1e-6 then
		return 0
	end
	return math.clamp(s / fromLength, 0, 1) * toLength
end

--------------------------------------------------------------------------
-- Routing (Dijkstra over lanes; cost = travel time)
--------------------------------------------------------------------------

local function heapPush(heap: { number }, costs: { [number]: number }, node: number)
	table.insert(heap, node)
	local index = #heap
	while index > 1 do
		local parent = index // 2
		if costs[heap[parent]] <= costs[heap[index]] then
			break
		end
		heap[parent], heap[index] = heap[index], heap[parent]
		index = parent
	end
end

local function heapPop(heap: { number }, costs: { [number]: number }): number
	local top = heap[1]
	local last = table.remove(heap) :: number
	local size = #heap
	if size > 0 then
		heap[1] = last
		local index = 1
		while true do
			local left, right = index * 2, index * 2 + 1
			local smallest = index
			if left <= size and costs[heap[left]] < costs[heap[smallest]] then
				smallest = left
			end
			if right <= size and costs[heap[right]] < costs[heap[smallest]] then
				smallest = right
			end
			if smallest == index then
				break
			end
			heap[smallest], heap[index] = heap[index], heap[smallest]
			index = smallest
		end
	end
	return top
end

-- Lane ids from `fromLaneId` to `toLaneId` inclusive, or nil if unreachable.
-- Consecutive ids are either successors or side-by-side neighbours (a lane
-- change).
function RoadGraph.route(self: any, fromLaneId: number, toLaneId: number): { number }?
	local lanes: { Lane } = self.plan.lanes
	local lengths: { number } = self._lengths
	if not lanes[fromLaneId] or not lanes[toLaneId] then
		return nil
	end
	local costs: { [number]: number } = { [fromLaneId] = 0 }
	local previous: { [number]: number } = {}
	local done: { [number]: boolean } = {}
	local heap: { number } = {}
	heapPush(heap, costs, fromLaneId)

	while #heap > 0 do
		local current = heapPop(heap, costs)
		if current == toLaneId then
			break
		end
		if done[current] then
			continue
		end
		done[current] = true
		local lane = lanes[current]
		local base = costs[current]

		local function relax(neighbour: number, cost: number)
			local total = base + cost
			local known = costs[neighbour]
			if known == nil or total < known then
				costs[neighbour] = total
				previous[neighbour] = current
				heapPush(heap, costs, neighbour)
			end
		end

		for _, nextId in lane.next do
			local nextLane = lanes[nextId]
			relax(nextId, lengths[nextId] / math.max(nextLane.speedLimit, 1))
		end
		if lane.left then
			relax(lane.left, LANE_CHANGE_SECONDS)
		end
		if lane.right then
			relax(lane.right, LANE_CHANGE_SECONDS)
		end
	end

	if costs[toLaneId] == nil then
		return nil
	end
	local path = { toLaneId }
	local cursor = toLaneId
	while cursor ~= fromLaneId do
		cursor = previous[cursor]
		table.insert(path, 1, cursor)
	end
	return path
end

function RoadGraph.routeLength(self: any, path: { number }): number
	local lanes: { Lane } = self.plan.lanes
	local lengths: { number } = self._lengths
	local total = 0
	for index, laneId in path do
		local previousId = path[index - 1]
		local isLaneChange = false
		if previousId then
			local previousLane = lanes[previousId]
			isLaneChange = previousLane.left == laneId or previousLane.right == laneId
		end
		if not isLaneChange then
			total += lengths[laneId]
		end
	end
	return total
end

--------------------------------------------------------------------------
-- Signals
--------------------------------------------------------------------------

function RoadGraph.signalState(self: any, signalId: number, group: number, serverTime: number): SignalState
	local signal = self.plan.signals[signalId]
	if not signal then
		return "green"
	end
	local slot = signal.green + signal.yellow + signal.allRed
	local cycle = slot * signal.groups
	if cycle <= 0 then
		return "green"
	end
	local phase = (serverTime + signal.offset) % cycle
	local active = math.floor(phase / slot) + 1
	if active ~= group then
		return "red"
	end
	local within = phase - (active - 1) * slot
	if within < signal.green then
		return "green"
	elseif within < signal.green + signal.yellow then
		return "yellow"
	end
	return "red"
end

-- State of the signal controlling the end of a lane ("green" when the lane
-- is not signal controlled).
function RoadGraph.laneSignal(self: any, laneId: number, serverTime: number): SignalState
	local lane: Lane = self.plan.lanes[laneId]
	if lane.control ~= "signal" or not lane.signalId or not lane.signalGroup then
		return "green"
	end
	return self:signalState(lane.signalId, lane.signalGroup, serverTime)
end

--------------------------------------------------------------------------
-- Naming
--------------------------------------------------------------------------

function RoadGraph.districtAt(self: any, position: Vector3): string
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

function RoadGraph.describe(self: any, position: Vector3): Location
	local hit: Nearest? = self:nearest(position, 240)
	if not hit then
		return {
			road = "open ground",
			cross = nil,
			district = self:districtAt(position),
			heading = "northbound",
		}
	end
	local lane: Lane = self.plan.lanes[hit.laneId]
	local _, direction = self:sample(hit.laneId, hit.s)

	local cross: string? = nil
	local bestDistance = 520
	for _, intersection in self.plan.intersections do
		local offset = intersection.position - position
		local distance = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
		if distance < bestDistance then
			for _, name in intersection.roadNames do
				if name ~= lane.roadName then
					bestDistance = distance
					cross = name
					break
				end
			end
		end
	end

	return {
		road = lane.roadName,
		cross = cross,
		district = if lane.district ~= "" then lane.district else self:districtAt(position),
		heading = RoadGraph.headingName(direction),
	}
end

-- Picks an ordinary lane with probability proportional to its length.
-- `roll` is a uniform number in [0, 1) (pass rng:NextNumber()). When a
-- predicate is given, up to 24 picks are tried, scanning deterministically
-- from the roll.
function RoadGraph.randomLane(self: any, roll: number, predicate: ((lane: Lane) -> boolean)?): number?
	local pickLanes: { number } = self._pickLanes
	local pickSums: { number } = self._pickSums
	local count = #pickLanes
	if count == 0 then
		return nil
	end
	local lanes: { Lane } = self.plan.lanes
	local fraction = roll % 1
	for attempt = 0, 23 do
		local target = ((fraction + attempt * 0.6180339887) % 1) * self._pickTotal
		local low, high = 1, count
		while low < high do
			local mid = (low + high) // 2
			if pickSums[mid] > target then
				high = mid
			else
				low = mid + 1
			end
		end
		local laneId = pickLanes[low]
		if not predicate or predicate(lanes[laneId]) then
			return laneId
		end
	end
	return nil
end

--------------------------------------------------------------------------
-- Validation (used by tests and by WorldService at boot in Studio)
--------------------------------------------------------------------------

-- Returns a list of human-readable problems; empty means the plan is a
-- well-formed, fully connected lane graph.
function RoadGraph.validate(plan: Plan): { string }
	local problems: { string } = {}
	local function problem(format: string, ...: any)
		if #problems < 60 then
			table.insert(problems, string.format(format, ...))
		end
	end

	local lanes = plan.lanes
	local count = #lanes
	if count == 0 then
		problem("plan has no lanes")
		return problems
	end
	if count >= 65536 then
		problem("too many lanes (%d); ids must fit in 16 bits", count)
	end

	for index, lane in lanes do
		if lane.id ~= index then
			problem("lane at index %d has id %s", index, tostring(lane.id))
		end
		if #lane.points < 2 then
			problem("lane %d has fewer than 2 points", index)
			continue
		end
		if #lane.points >= SEGMENT_STRIDE then
			problem("lane %d has too many points (%d)", index, #lane.points)
		end
		if lane.speedLimit <= 0 then
			problem("lane %d has a non-positive speed limit", index)
		end
		if lane.width <= 0 then
			problem("lane %d has a non-positive width", index)
		end
		for pointIndex = 2, #lane.points do
			if (lane.points[pointIndex] - lane.points[pointIndex - 1]).Magnitude < 0.05 then
				problem("lane %d has a zero-length segment at point %d", index, pointIndex)
				break
			end
		end
		if #lane.next == 0 then
			problem("lane %d (%s) is a dead end", index, lane.roadName)
		end
		local finish = lane.points[#lane.points]
		for _, nextId in lane.next do
			local nextLane = lanes[nextId]
			if not nextLane then
				problem("lane %d lists missing successor %s", index, tostring(nextId))
			elseif #nextLane.points >= 2 then
				local gap = (nextLane.points[1] - finish).Magnitude
				if gap > 6 then
					problem("lane %d -> %d: successor starts %.1f studs from the lane end", index, nextId, gap)
				end
			end
		end
		for _, side in { "left", "right" } do
			local neighbourId: number? = (lane :: any)[side]
			if neighbourId then
				local neighbour = lanes[neighbourId]
				if not neighbour then
					problem("lane %d lists missing %s neighbour %d", index, side, neighbourId)
				else
					local opposite = if side == "left" then "right" else "left"
					if (neighbour :: any)[opposite] ~= index then
						problem("lane %d %s neighbour %d does not point back", index, side, neighbourId)
					end
				end
			end
		end
		if lane.control == "signal" then
			local signal = lane.signalId and plan.signals[lane.signalId]
			if not signal then
				problem("lane %d is signal controlled but its signal is missing", index)
			elseif not lane.signalGroup or lane.signalGroup < 1 or lane.signalGroup > signal.groups then
				problem("lane %d has an invalid signal group", index)
			end
		end
	end

	for index, signal in plan.signals do
		if signal.id ~= index then
			problem("signal at index %d has id %s", index, tostring(signal.id))
		end
		if signal.groups < 1 or signal.green <= 0 or signal.yellow < 0 or signal.allRed < 0 then
			problem("signal %d has invalid timing", index)
		end
	end

	-- Strong connectivity: every lane must be reachable from lane 1 and able
	-- to reach lane 1, otherwise traffic can strand itself.
	local function reach(forward: boolean): number
		local edges: { { number } } = {}
		for index = 1, count do
			edges[index] = {}
		end
		for index, lane in lanes do
			local function link(target: number?)
				if target and lanes[target] then
					if forward then
						table.insert(edges[index], target)
					else
						table.insert(edges[target], index)
					end
				end
			end
			for _, nextId in lane.next do
				link(nextId)
			end
			link(lane.left)
			link(lane.right)
		end
		local seen: { [number]: boolean } = { [1] = true }
		local stack = { 1 }
		local visited = 1
		while #stack > 0 do
			local current = table.remove(stack) :: number
			for _, target in edges[current] do
				if not seen[target] then
					seen[target] = true
					visited += 1
					table.insert(stack, target)
				end
			end
		end
		if visited < count then
			for index = 1, count do
				if not seen[index] then
					problem(
						"lane %d (%s) %s lane 1",
						index,
						lanes[index].roadName,
						if forward then "is not reachable from" else "cannot reach"
					)
					break
				end
			end
		end
		return visited
	end
	local forwardCount = reach(true)
	local backwardCount = reach(false)
	if forwardCount < count or backwardCount < count then
		problem(
			"graph is not strongly connected (%d/%d forward, %d/%d backward)",
			forwardCount,
			count,
			backwardCount,
			count
		)
	end

	return problems
end

return RoadGraph
