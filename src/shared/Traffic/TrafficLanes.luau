--!strict
--[[
	TrafficLanes — static facts about a RoadGraph that the traffic model needs
	every step, computed once per graph (pure, no Instances):

	  preds[lane]            predecessor lanes
	  siblings[lane]         other options of the same predecessor (diverges),
	  siblingPrefix[lane]    with the distance along each sibling that still
	                         shares road space with `lane`
	  mergeOthers[lane]      for lanes with several predecessors: the
	                         predecessors and the length of each one's
	                         converging tail (mergeTail)
	  conflicts[connector]   connectors whose paths cross or touch it
	  rank[lane]             0 = priority, 1 = must yield at its end
	  highwayStyle[lane]     drives like a highway lane (keep right, move right
	                         for emergencies, shoulder pull-over)
	  exitLane / mergeLane   deceleration and acceleration lanes
	  divergeLane/Ahead      the next exit branch along the rightmost lane
	  spawnable              lanes the service may spawn ambient cars on
	  bend                   radius of each lane's tightest bend, studs
]]

local TrafficConfig = require(script.Parent.Parent.Config.TrafficConfig)

local TrafficLanes = {}

-- How far lane `to` at `sTo` lies to the right of lane `from` at `sFrom`
-- (negative: to the left). Not always a lane width: an exit lane starts on
-- top of the lane it leaves, an acceleration lane ends on the one it joins.
function TrafficLanes.sideGap(graph: any, from: number, sFrom: number, to: number, sTo: number): number
	local a = graph:sample(from, sFrom)
	local b, direction = graph:sample(to, sTo)
	local flat = math.sqrt(direction.X * direction.X + direction.Z * direction.Z)
	if flat < 1e-6 then
		return 0
	end
	return ((b.X - a.X) * -direction.Z + (b.Z - a.Z) * direction.X) / flat
end

export type LaneInfo = {
	preds: { { number } },
	siblings: { { number } },
	siblingPrefix: { { number } },
	mergeOthers: { { number } },
	mergeTail: { [number]: number }, -- per predecessor lane: converging tail length
	conflicts: { { number } },
	rank: { number },
	highwayStyle: { boolean },
	shoulder: { number }, -- lateral offset of a car standing on the shoulder
	exitLane: { boolean },
	mergeLane: { boolean },
	rightmost: { number },
	divergeLane: { number }, -- 0 when none within range
	divergeAhead: { number }, -- distance from the lane start to that branch point
	spawnable: { boolean },
	bend: { number },
	maxLength: number,
}

local SAMPLE_STEP = 3

-- Points every SAMPLE_STEP studs along a polyline, with their arc length.
local function samples(points: { Vector3 }): ({ Vector3 }, { number })
	local out: { Vector3 } = { points[1] }
	local dist: { number } = { 0 }
	local travelled = 0
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local length = (b - a).Magnitude
		if length > 1e-6 then
			local count = math.max(1, math.ceil(length / SAMPLE_STEP))
			for k = 1, count do
				local t = k / count
				table.insert(out, a + (b - a) * t)
				table.insert(dist, travelled + length * t)
			end
			travelled += length
		end
	end
	return out, dist
end

-- Horizontal distance from p to the polyline (ignores Y beyond a level check).
local function distanceToPolyline(p: Vector3, points: { Vector3 }): number
	local best = math.huge
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local abx, abz = b.X - a.X, b.Z - a.Z
		local lengthSquared = abx * abx + abz * abz
		local t = 0
		if lengthSquared > 1e-9 then
			t = math.clamp(((p.X - a.X) * abx + (p.Z - a.Z) * abz) / lengthSquared, 0, 1)
		end
		local qy = a.Y + (b.Y - a.Y) * t
		if math.abs(qy - p.Y) <= 10 then
			local dx, dz = p.X - (a.X + abx * t), p.Z - (a.Z + abz * t)
			local d = math.sqrt(dx * dx + dz * dz)
			if d < best then
				best = d
			end
		end
	end
	return best
end

local function bounds(points: { Vector3 }): { number }
	local box: { number } = { math.huge, -math.huge, math.huge, -math.huge }
	for _, p in points do
		if p.X < box[1] then
			box[1] = p.X
		end
		if p.X > box[2] then
			box[2] = p.X
		end
		if p.Z < box[3] then
			box[3] = p.Z
		end
		if p.Z > box[4] then
			box[4] = p.Z
		end
	end
	return box
end

-- Length of the prefix of `a` that stays within `threshold` of polyline `b`.
local function sharedPrefix(a: { Vector3 }, b: { Vector3 }, threshold: number): number
	local pts, dist = samples(a)
	local shared = 0
	for index, p in pts do
		if distanceToPolyline(p, b) <= threshold then
			shared = dist[index]
		else
			break
		end
	end
	return shared
end

-- Length of the suffix of `a` that stays within `threshold` of polyline `b`.
local function sharedSuffix(a: { Vector3 }, b: { Vector3 }, threshold: number): number
	local pts, dist = samples(a)
	local total = dist[#dist]
	local shared = 0
	for index = #pts, 1, -1 do
		if distanceToPolyline(pts[index], b) <= threshold then
			shared = total - dist[index]
		else
			break
		end
	end
	return shared
end

local function anyClose(a: { Vector3 }, b: { Vector3 }, threshold: number): boolean
	local pts = samples(a)
	for _, p in pts do
		if distanceToPolyline(p, b) <= threshold then
			return true
		end
	end
	return false
end

local BEND_WINDOW = 10 -- samples (30 studs) a bend is measured over

-- Radius of the tightest bend of a polyline (math.huge when straight).
local function tightestBend(points: { Vector3 }): number
	local pts, dist = samples(points)
	local window = math.min(BEND_WINDOW, (#pts - 1) // 2)
	if window < 1 then
		return math.huge
	end
	local best = math.huge
	for index = 1 + window, #pts - window do
		local a, b, c = pts[index - window], pts[index], pts[index + window]
		local ax, az, bx, bz = b.X - a.X, b.Z - a.Z, c.X - b.X, c.Z - b.Z
		local turn = math.abs(math.atan2(ax * bz - az * bx, ax * bx + az * bz))
		if turn > 0.01 then
			best = math.min(best, (dist[index + window] - dist[index - window]) * 0.5 / turn)
		end
	end
	return best
end

-- Builds the LaneInfo for a graph. Pure; ~0.1-0.3 s on the full city.
function TrafficLanes.build(graph: any): LaneInfo
	local lanes = graph.plan.lanes
	local count = #lanes
	local cfg = TrafficConfig.Model

	local preds: { { number } } = {}
	for id = 1, count do
		preds[id] = {}
	end
	for id, lane in lanes do
		for _, nextId in lane.next do
			table.insert(preds[nextId], id)
		end
	end

	local rank: { number } = {}
	local highwayStyle: { boolean } = {}
	local shoulder: { number } = {}
	local exitLane: { boolean } = {}
	local mergeLane: { boolean } = {}
	local rightmost: { number } = {}
	local spawnable: { boolean } = {}
	local bend: { number } = {}
	local maxLength = 0
	for id, lane in lanes do
		local yielding = lane.control == "yield" or lane.control == "stop" or lane.turn == "merge"
		rank[id] = if yielding then 1 else 0
		highwayStyle[id] = not lane.connector
			and (lane.class == "Highway" or (lane.class == "Ramp" and lane.speedLimit >= cfg.HighwayStyleMinLimit))
		-- a narrow shoulder: as far over as the wall allows, partly in the lane
		shoulder[id] = math.min(cfg.ShoulderOffset, lane.width / 2 + (lane.shoulder or 8) - cfg.ShoulderReach)
		mergeLane[id] = lane.turn == "merge"
		local fromHighway = false
		for _, p in preds[id] do
			if lanes[p].class == "Highway" then
				fromHighway = true
			end
		end
		exitLane[id] = lane.class == "Ramp"
			and not lane.connector
			and fromHighway
			and lane.left ~= nil
			and not mergeLane[id]
	end
	for id, lane in lanes do -- needs the flags of every lane
		local r = id
		for _ = 1, 8 do
			local right = lanes[r].right
			if right == nil or exitLane[right] or mergeLane[right] then
				break
			end
			r = right
		end
		rightmost[id] = r
		spawnable[id] = not lane.connector
			and lane.district ~= "Proving Grounds"
			and string.find(lane.roadName, "Rest Area", 1, true) == nil
			and graph:length(id) >= 60
			and not exitLane[id]
			and not mergeLane[id]
			and not lane.private
		bend[id] = tightestBend(lane.points)
		maxLength = math.max(maxLength, graph:length(id))
	end

	-- Diverges: siblings sharing a predecessor, with the shared prefix.
	local siblings: { { number } } = {}
	local siblingPrefix: { { number } } = {}
	for id = 1, count do
		siblings[id] = {}
		siblingPrefix[id] = {}
	end
	for _, lane in lanes do
		if #lane.next > 1 then
			for _, a in lane.next do
				for _, b in lane.next do
					if a ~= b then
						table.insert(siblings[a], b)
						-- distance along b that still overlaps a
						table.insert(
							siblingPrefix[a],
							sharedPrefix(lanes[b].points, lanes[a].points, cfg.DivergeDistance)
						)
					end
				end
			end
		end
	end

	-- Merges: predecessors converging into the same lane.
	local mergeOthers: { { number } } = {}
	local mergeTail: { [number]: number } = {}
	for id = 1, count do
		mergeOthers[id] = {}
	end
	for id = 1, count do
		local list = preds[id]
		if #list > 1 then
			for _, p in list do
				table.insert(mergeOthers[id], p)
				local tail = 0
				for _, q in list do
					if q ~= p then
						tail = math.max(tail, sharedSuffix(lanes[p].points, lanes[q].points, cfg.DivergeDistance))
					end
				end
				mergeTail[p] = math.max(mergeTail[p] or 0, tail)
			end
		end
	end

	-- Crossing conflicts between connectors (spatial hash on bounding boxes).
	local conflicts: { { number } } = {}
	for id = 1, count do
		conflicts[id] = {}
	end
	local CELL = 160
	local cells: { [number]: { number } } = {}
	local boxes: { [number]: { number } } = {}
	local function key(cx: number, cz: number): number
		return (cx + 32768) * 65536 + (cz + 32768)
	end
	for id, lane in lanes do
		if lane.connector then
			local box = bounds(lane.points)
			boxes[id] = box
			local minX, maxX, minZ, maxZ = box[1], box[2], box[3], box[4]
			for cx = math.floor(minX / CELL), math.floor(maxX / CELL) do
				for cz = math.floor(minZ / CELL), math.floor(maxZ / CELL) do
					local k = key(cx, cz)
					local bucket = cells[k]
					if not bucket then
						bucket = {}
						cells[k] = bucket
					end
					table.insert(bucket, id)
				end
			end
		end
	end
	local checked: { [number]: boolean } = {}
	local pad = cfg.ConflictDistance
	for _, bucket in cells do
		for i = 1, #bucket do
			for j = i + 1, #bucket do
				local a, b = bucket[i], bucket[j]
				if a > b then
					a, b = b, a
				end
				local pairKey = a * 65536 + b
				if not checked[pairKey] then
					checked[pairKey] = true
					local ba, bb = boxes[a], boxes[b]
					local overlap = ba[1] - pad <= bb[2]
						and bb[1] - pad <= ba[2]
						and ba[3] - pad <= bb[4]
						and bb[3] - pad <= ba[4]
					-- siblings (same predecessor) are handled by the diverge rule
					local sameStart = preds[a][1] ~= nil and preds[a][1] == preds[b][1]
					if overlap and not sameStart and anyClose(lanes[a].points, lanes[b].points, pad) then
						table.insert(conflicts[a], b)
						table.insert(conflicts[b], a)
					end
				end
			end
		end
	end

	-- Next exit branch along each lane's rightmost lane.
	local divergeLane: { number } = {}
	local divergeAhead: { number } = {}
	for id = 1, count do
		divergeLane[id] = 0
		divergeAhead[id] = math.huge
	end
	for id, lane in lanes do
		if highwayStyle[id] and rightmost[id] == id then
			local travelled = 0
			local cursor = id
			for _ = 1, 24 do
				travelled += graph:length(cursor)
				local cursorLane = lanes[cursor]
				local hasExit = false
				for _, option in cursorLane.next do
					if exitLane[option] and not lanes[option].private then
						hasExit = true
					end
				end
				if hasExit then
					divergeLane[id] = cursor
					divergeAhead[id] = travelled
					break
				end
				if travelled > cfg.ExitPlanDistance + 3000 or #cursorLane.next == 0 then
					break
				end
				cursor = cursorLane.next[1]
			end
		end
		local _ = lane
	end
	for id = 1, count do
		local r = rightmost[id]
		if r ~= id and highwayStyle[id] then
			divergeLane[id] = divergeLane[r]
			divergeAhead[id] = divergeAhead[r]
		end
	end

	return {
		preds = preds,
		siblings = siblings,
		siblingPrefix = siblingPrefix,
		mergeOthers = mergeOthers,
		mergeTail = mergeTail,
		conflicts = conflicts,
		rank = rank,
		highwayStyle = highwayStyle,
		shoulder = shoulder,
		exitLane = exitLane,
		mergeLane = mergeLane,
		rightmost = rightmost,
		divergeLane = divergeLane,
		divergeAhead = divergeAhead,
		spawnable = spawnable,
		bend = bend,
		maxLength = maxLength,
	}
end

return TrafficLanes
