--!strict
--[[
	FixturePlans — tiny hand-shaped Plans. Used by unit tests (traffic, radar,
	routing) and by the vehicle test track, where a full city is unnecessary.

	FixturePlans.ring()
		A one-way, two-lane rectangular loop driven clockwise (east along the
		north side). Lane ids:
		  sides      1..8   (per side: outer lane, then inner lane; N, E, S, W)
		  corners    9..16  (per corner: outer, inner; NE, SE, SW, NW)
		The north side ends at a traffic signal (signal 1, group 1).
]]

local PlanTypes = require(script.Parent.PlanTypes)

type Plan = PlanTypes.Plan
type Lane = PlanTypes.Lane
type Side = { dir: Vector3, inward: Vector3, half: number, offset: number }

local FixturePlans = {}

export type RingOptions = {
	width: number?, -- outer lane centre-line extent along X
	height: number?, -- along Z
	laneWidth: number?,
	cornerRadius: number?,
	speedLimit: number?, -- studs/second
	y: number?,
}

function FixturePlans.ring(options: RingOptions?): Plan
	local opts: RingOptions = options or {}
	local width = opts.width or 1200
	local height = opts.height or 800
	local laneWidth = opts.laneWidth or 14
	local radius = opts.cornerRadius or 60
	local speedLimit = opts.speedLimit or 90
	local y = opts.y or 0

	local halfW, halfH = width / 2, height / 2
	local lanes: { Lane } = {}

	local function addLane(points: { Vector3 }, connector: boolean): Lane
		local lane: Lane = {
			id = #lanes + 1,
			roadId = 1,
			class = "Arterial",
			points = points,
			width = laneWidth,
			speedLimit = speedLimit,
			roadName = "Ring Road",
			district = "Test Grounds",
			next = {},
			left = nil,
			right = nil,
			connector = connector,
			turn = if connector then "right" else nil,
			control = nil,
			signalId = nil,
			signalGroup = nil,
		}
		table.insert(lanes, lane)
		return lane
	end

	-- Unit travel direction per side (clockwise seen from above, north = -Z)
	-- and the inward normal (to the right of travel).
	local sides: { Side } = {
		{ dir = Vector3.new(1, 0, 0), inward = Vector3.new(0, 0, 1), half = halfW, offset = halfH }, -- north, heading east
		{ dir = Vector3.new(0, 0, 1), inward = Vector3.new(-1, 0, 0), half = halfH, offset = halfW }, -- east, heading south
		{ dir = Vector3.new(-1, 0, 0), inward = Vector3.new(0, 0, -1), half = halfW, offset = halfH }, -- south, heading west
		{ dir = Vector3.new(0, 0, -1), inward = Vector3.new(1, 0, 0), half = halfH, offset = halfW }, -- west, heading north
	}

	-- Straight sides: lane 0 = outer, lane 1 = inner.
	for _, side in sides do
		for laneIndex = 0, 1 do
			local inset = laneIndex * laneWidth
			local base = side.inward * (-side.offset + inset) + Vector3.new(0, y, 0)
			local from = base - side.dir * (side.half - radius)
			local to = base + side.dir * (side.half - radius)
			addLane({ from, (from + to) / 2, to }, false)
		end
	end

	-- Corner arcs joining side i to side i + 1.
	for sideIndex, side in sides do
		local nextSide = sides[sideIndex % 4 + 1]
		-- Arc centre: `radius` inside both outer lane centre lines.
		local centre = side.dir * (side.half - radius)
			+ side.inward * (-side.offset + radius)
			+ Vector3.new(0, y, 0)
		for laneIndex = 0, 1 do
			local arcRadius = radius - laneIndex * laneWidth
			local points = {}
			local steps = 6
			for step = 0, steps do
				local angle = (step / steps) * (math.pi / 2)
				-- starts pointing outward (-inward of this side), sweeps toward this side's travel direction
				local outward = side.inward * -1
				local offset = outward * math.cos(angle) + side.dir * math.sin(angle)
				table.insert(points, centre + offset * arcRadius)
			end
			local connector = addLane(points, true)
			local fromLane = lanes[(sideIndex - 1) * 2 + laneIndex + 1]
			local toLane = lanes[((sideIndex % 4 + 1) - 1) * 2 + laneIndex + 1]
			table.insert(fromLane.next, connector.id)
			table.insert(connector.next, toLane.id)
			-- keep `nextSide` referenced for readers; geometry is symmetric
			assert(nextSide ~= nil)
		end
	end

	-- Side-by-side neighbours (outer lane is on the left of the inner lane).
	for sideIndex = 1, 4 do
		local outer = lanes[(sideIndex - 1) * 2 + 1]
		local inner = lanes[(sideIndex - 1) * 2 + 2]
		outer.right = inner.id
		inner.left = outer.id
	end
	for cornerIndex = 1, 4 do
		local outer = lanes[8 + (cornerIndex - 1) * 2 + 1]
		local inner = lanes[8 + (cornerIndex - 1) * 2 + 2]
		outer.right = inner.id
		inner.left = outer.id
	end

	-- The north side ends at a signal.
	for laneId = 1, 2 do
		lanes[laneId].control = "signal"
		lanes[laneId].signalId = 1
		lanes[laneId].signalGroup = 1
	end

	local laneIds: { number } = {}
	for index = 1, #lanes do
		laneIds[index] = index
	end

	local signalPosition = Vector3.new(halfW - radius, y, -halfH)
	local plan: Plan = {
		seed = 0,
		min = Vector3.new(-halfW - 100, y - 50, -halfH - 100),
		max = Vector3.new(halfW + 100, y + 200, halfH + 100),
		roads = {
			{
				id = 1,
				name = "Ring Road",
				class = "Arterial",
				points = {
					Vector3.new(-halfW, y, -halfH),
					Vector3.new(halfW, y, -halfH),
					Vector3.new(halfW, y, halfH),
					Vector3.new(-halfW, y, halfH),
					Vector3.new(-halfW, y, -halfH),
				},
				width = laneWidth * 2 + 8,
				lanesPerDirection = 2,
				oneWay = true,
				speedLimit = speedLimit,
				district = "Test Grounds",
				laneIds = laneIds,
			},
		},
		lanes = lanes,
		intersections = {
			{
				id = 1,
				position = signalPosition,
				radius = radius,
				roadNames = { "Ring Road", "Test Avenue" },
				signalId = 1,
			},
		},
		signals = {
			{ id = 1, position = signalPosition, groups = 2, green = 10, yellow = 3, allRed = 1, offset = 0 },
		},
		districts = {
			{
				id = "test",
				name = "Test Grounds",
				kind = "Civic",
				min = Vector3.new(-halfW - 100, 0, -halfH - 100),
				max = Vector3.new(halfW + 100, 0, halfH + 100),
			},
		},
		blocks = {},
		pois = {},
		spawns = {
			{
				id = "ring_start",
				name = "Ring Start",
				kind = "TestTrack",
				cframe = CFrame.lookAt(
					Vector3.new(-halfW + radius + 40, y, -halfH),
					Vector3.new(halfW, y, -halfH)
				),
			},
		},
	}
	return plan
end

return FixturePlans
