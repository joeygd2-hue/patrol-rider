--[[
	Walks every highway lane of the game's own road parts and lists where the
	surface has a height step or a sudden change of slope: the places a driver
	would feel as a bump.

		tools/check.sh build && lune run tools/vehicle/roadscan.luau [all] [selftest] [part=1/4]

	`all` builds the whole world, so anything solid lying on a lane counts too.
	`part=1/4` scans every fourth lane, so four runs side by side do them all.
	`selftest` first scans slabs with known 0.05-stud lips and must find them.

	Method: rays straight down every STEP studs at both wheel tracks. A height
	step is what is left of the change between two samples after the slope on
	either side is taken out. The kink is the change of slope over KINK studs.
]]

local Env = require("../../tests/harness/Env")
local HighSpeed = require("../../tests/sim/HighSpeed")
local RoadScene = require("../../tests/sim/RoadScene")

local STEP = 0.5
local KINK = 6
local LIP = 0.015 -- studs; smaller steps are lost in the suspension
local flags = {}
local part, parts = 0, 1
for _, name in require("@lune/process").args do
	flags[name] = true
	local a, b = string.match(name, "^part=(%d+)/(%d+)$")
	if a then
		part, parts = tonumber(a) :: number % tonumber(b) :: number, tonumber(b) :: number
	end
end

-- Steps in a list of heights taken every STEP studs: { index, size }.
local function lips(heights, n)
	local found = {}
	for i = 3, n - 3 do
		local before, after = heights[i - 1] - heights[i - 2], heights[i + 2] - heights[i + 1]
		local jump = heights[i + 1] - heights[i] - (before + after) / 2
		if math.abs(jump) > LIP then
			table.insert(found, { i, jump })
		end
	end
	return found
end

if flags.selftest then
	local pieces = {}
	for index = 1, 10 do
		table.insert(pieces, { length = 60, step = if index % 2 == 0 then 0.05 else -0.05 })
	end
	local slabs = RoadScene.slabs(pieces)
	local heights = {}
	for i = 0, 1000 do
		heights[i] = slabs:ground(0, 55 - i * STEP)
	end
	-- the four-sample window sees one lip up to three times in a row
	local distinct, last = 0, -10
	for _, lip in lips(heights, 1000) do
		if lip[1] - last > 4 then
			distinct += 1
		end
		last = lip[1]
	end
	print(string.format("selftest: %d of 8 known lips found", distinct))
end

local env = Env.new({ side = "server" })
local scene, graph = HighSpeed.network(env, RoadScene)
if flags.all then
	local WorldBuilder = env.require("ReplicatedStorage/Shared/World/WorldBuilder")
	local folder = env.roblox.Instance.new("Folder")
	folder.Parent = env.workspace
	WorldBuilder.new(graph.plan, folder, env.workspace.Terrain):buildAll()
	local parts = {}
	for _, part in folder:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	scene = RoadScene.fromParts(parts)
end

local steps, kinks, holes, total = {}, {}, {}, 0
for laneId, lane in graph.plan.lanes do
	if (lane.class ~= "Highway" and lane.class ~= "Ramp") or laneId % parts ~= part then
		continue
	end
	local length = graph:length(laneId)
	total += length
	for _, side in { -3, 3 } do
		local heights = {}
		local n = math.floor(length / STEP)
		for i = 0, n do
			local cf = graph:sampleCFrame(laneId, i * STEP, side)
			local p = cf.Position
			local y = scene:ground(p.X, p.Z, p.Y + 6)
			if y < p.Y - 6 then
				table.insert(holes, { lane = laneId, class = lane.class, s = i * STEP, x = p.X, z = p.Z })
				heights[i] = heights[i - 1] or p.Y
			else
				heights[i] = y
			end
		end
		for _, lip in lips(heights, n) do
			table.insert(steps, { lane = laneId, class = lane.class, s = lip[1] * STEP, size = lip[2] })
		end
		local k = KINK / STEP
		for i = k + 1, n - k - 1 do
			if i % 4 == 0 then
				local slope = ((heights[i + k] - heights[i]) - (heights[i] - heights[i - k])) / KINK
				if math.abs(slope) > 0.008 then
					table.insert(kinks, { lane = laneId, class = lane.class, s = i * STEP, size = slope })
				end
			end
		end
	end
end
print(string.format("scanned %.0f studs of lane, %d parts", total, #scene.boxes))
local function report(name, list)
	table.sort(list, function(a, b)
		return math.abs(a.size or 0) > math.abs(b.size or 0)
	end)
	print(string.format("%s: %d samples", name, #list))
	for i = 1, math.min(#list, 25) do
		local e = list[i]
		local p = graph:sample(e.lane, e.s)
		print(
			string.format(
				"  lane %d (%s) s=%.1f at (%.0f, %.1f, %.0f)  %.4f",
				e.lane,
				e.class,
				e.s,
				p.X,
				p.Y,
				p.Z,
				e.size or 0
			)
		)
	end
end
report("height steps over 0.015 studs", steps)
report("slope changes over 0.8 % within " .. KINK .. " studs", kinks)
report("no road under the wheel", holes)
