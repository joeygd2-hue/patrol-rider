--[[
	World report: generates Meridian City through the offline harness,
	builds its geometry, prints statistics and writes the overview map.

		tools/check.sh build && lune run tools/world/report.luau

	Writes docs/reports/world-map.svg. Statistics go to stdout (they are
	copied into docs/reports/world.md).
]]

local fs = require("@lune/fs")

local Env = require("../../tests/harness/Env")
local worldShims = require("../../tests/harness/ext/world")
worldShims.install(Env)

local env = Env.new({ side = "server" })
local CityPlan = env.require("ReplicatedStorage/Shared/World/CityPlan")
local RoadGraph = env.require("ReplicatedStorage/Shared/World/RoadGraph")
local WorldBuilder = env.require("ReplicatedStorage/Shared/World/WorldBuilder")
local GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
local Units = env.require("ReplicatedStorage/Shared/Core/Units")

-- generation (first call includes nothing but generation; modules are loaded)
local t0 = os.clock()
local plan = CityPlan.generate(GameConfig.WorldSeed)
local generateSeconds = os.clock() - t0
local runs = {}
for _ = 1, 5 do
	local t = os.clock()
	CityPlan.generate(GameConfig.WorldSeed)
	table.insert(runs, os.clock() - t)
end
table.sort(runs)
t0 = os.clock()
local graph = RoadGraph.new(plan)
local graphSeconds = os.clock() - t0
local problems = RoadGraph.validate(plan)

local folder = env.roblox.Instance.new("Folder")
folder.Name = "World"
folder.Parent = env.workspace
t0 = os.clock()
local builder = WorldBuilder.new(plan, folder, env.workspace.Terrain)
builder:buildAll()
local buildSeconds = os.clock() - t0

-- statistics ------------------------------------------------------------
local classes, connectors, turns = {}, 0, { straight = 0, left = 0, right = 0 }
local controls = { signal = 0, stop = 0, yield = 0 }
local points = 0
for _, lane in plan.lanes do
	classes[lane.class] = (classes[lane.class] or 0) + 1
	points += #lane.points
	if lane.connector then
		connectors += 1
		if lane.turn and turns[lane.turn] then
			turns[lane.turn] += 1
		end
	end
	if lane.control then
		controls[lane.control] += 1
	end
end
-- loop length per carriageway (lane 1 chain)
local loops = {}
local seen = {}
for _, lane in plan.lanes do
	if lane.class == "Highway" and not lane.left and not seen[lane.id] then
		local total, cursor = 0, lane.id
		repeat
			seen[cursor] = true
			total += graph:length(cursor)
			cursor = plan.lanes[cursor].next[1]
		until cursor == lane.id
		table.insert(loops, total)
	end
end
local blockKinds = {}
for _, block in plan.blocks do
	blockKinds[block.kind] = (blockKinds[block.kind] or 0) + 1
end

local function sortedKeys(map)
	local keys = {}
	for key in map do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

print(string.format("seed %d, RoadGraph.validate problems: %d", plan.seed, #problems))
print(
	string.format(
		"generation: %.3f s (first), %.3f s median of 5; RoadGraph.new %.3f s",
		generateSeconds,
		runs[3],
		graphSeconds
	)
)
print(
	string.format(
		"lanes %d (connectors %d, points %d), roads %d, intersections %d, signals %d",
		#plan.lanes,
		connectors,
		points,
		#plan.roads,
		#plan.intersections,
		#plan.signals
	)
)
for _, key in sortedKeys(classes) do
	print(string.format("  lanes %-8s %d", key, classes[key]))
end
print(string.format("turn connectors: straight %d, left %d, right %d", turns.straight, turns.left, turns.right))
print(
	string.format("controlled approaches: signal %d, stop %d, yield %d", controls.signal, controls.stop, controls.yield)
)
for index, total in loops do
	print(
		string.format(
			"Beltway carriageway %d (lane 1 chain): %.0f studs = %.2f km = %.2f mi",
			index,
			total,
			total * 0.28 / 1000,
			total * 0.28 / 1609.34
		)
	)
end
print(
	string.format(
		"districts %d, blocks %d, POIs %d, spawns %d",
		#plan.districts,
		#plan.blocks,
		#plan.pois,
		#plan.spawns
	)
)
for _, key in sortedKeys(blockKinds) do
	print(string.format("  blocks %-12s %d", key, blockKinds[key]))
end
print(string.format("build: %d parts in %.3f s", builder.kit.total, buildSeconds))
for _, key in sortedKeys(builder.kit.counts) do
	print(string.format("  %-13s %d", key, builder.kit.counts[key]))
end

-- SVG map ----------------------------------------------------------------
local scale = 0.1
local minX, minZ = plan.min.X, plan.min.Z
local width, height = (plan.max.X - minX) * scale, (plan.max.Z - minZ) * scale
local out = {}
local function emit(line)
	table.insert(out, line)
end
local function px(x)
	return string.format("%.1f", (x - minX) * scale)
end
local function pz(z)
	return string.format("%.1f", (z - minZ) * scale)
end
local function escape(text)
	return (string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end
emit(
	string.format(
		'<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d" font-family="sans-serif">',
		width,
		height + 40,
		width,
		height + 40
	)
)
emit(string.format('<rect width="%d" height="%d" fill="#3f5a36"/>', width, height + 40))
local districtFill = {
	Downtown = "#59606b",
	Commercial = "#6b6352",
	Residential = "#55684a",
	Industrial = "#5e5a55",
	Civic = "#4d5f72",
	Highway = "none",
}
for _, district in plan.districts do
	local fill = districtFill[district.kind] or "none"
	emit(
		string.format(
			'<rect x="%s" y="%s" width="%.1f" height="%.1f" fill="%s" fill-opacity="0.55" stroke="#ffffff" stroke-opacity="0.15"/>',
			px(district.min.X),
			pz(district.min.Z),
			(district.max.X - district.min.X) * scale,
			(district.max.Z - district.min.Z) * scale,
			fill
		)
	)
end
local river = env.require("ReplicatedStorage/Shared/Config/WorldConfig").River
emit(
	string.format(
		'<rect x="%s" y="0" width="%.1f" height="%.1f" fill="#2b5d7c"/>',
		px(river.x - river.halfWidth),
		river.halfWidth * 2 * scale,
		height
	)
)
for _, block in plan.blocks do
	emit(
		string.format(
			'<rect x="%s" y="%s" width="%.1f" height="%.1f" fill="#c9c4b8" fill-opacity="0.5"/>',
			px(block.center.X - block.size.X / 2),
			pz(block.center.Z - block.size.Z / 2),
			block.size.X * scale,
			block.size.Z * scale
		)
	)
end
local roadColor = { Highway = "#f2c14e", Ramp = "#e8e2d0", Arterial = "#ffffff", Street = "#d8d8d8" }
local order = { Street = 1, Ramp = 2, Arterial = 3, Highway = 4 }
local roads = table.clone(plan.roads)
table.sort(roads, function(a, b)
	return order[a.class] < order[b.class]
end)
for _, road in roads do
	local coords = {}
	for _, point in road.points do
		table.insert(coords, px(point.X) .. "," .. pz(point.Z))
	end
	local dash = if road.tunnel then ' stroke-dasharray="6,4"' else ""
	local strokeWidth = math.max(road.width * scale, 1.2)
	emit(
		string.format(
			'<polyline points="%s" fill="none" stroke="%s" stroke-width="%.1f"%s/>',
			table.concat(coords, " "),
			roadColor[road.class] or "#ffffff",
			strokeWidth,
			dash
		)
	)
	if road.elevated then
		emit(
			string.format(
				'<polyline points="%s" fill="none" stroke="#000000" stroke-opacity="0.35" stroke-width="%.1f"/>',
				table.concat(coords, " "),
				strokeWidth + 2.5
			)
		)
	end
end
for _, signal in plan.signals do
	emit(string.format('<circle cx="%s" cy="%s" r="3" fill="#e04040"/>', px(signal.position.X), pz(signal.position.Z)))
end
for _, poi in plan.pois do
	local p = poi.cframe.Position
	emit(string.format('<circle cx="%s" cy="%s" r="4" fill="#4fc3f7" stroke="#002"/>', px(p.X), pz(p.Z)))
	emit(
		string.format(
			'<text x="%.1f" y="%s" font-size="9" fill="#ffffff">%s</text>',
			(p.X - minX) * scale + 5,
			pz(p.Z),
			escape(poi.name)
		)
	)
end
for _, spawn in plan.spawns do
	local p = spawn.cframe.Position
	emit(
		string.format(
			'<rect x="%.1f" y="%.1f" width="5" height="5" fill="#7cfc00"/>',
			(p.X - minX) * scale - 2.5,
			(p.Z - minZ) * scale - 2.5
		)
	)
end
for _, district in plan.districts do
	if district.kind ~= "Highway" then
		emit(
			string.format(
				'<text x="%.1f" y="%.1f" font-size="13" font-weight="bold" fill="#ffffff" fill-opacity="0.8">%s</text>',
				(district.min.X - minX) * scale + 4,
				(district.min.Z - minZ) * scale + 15,
				escape(district.name)
			)
		)
	end
end
emit(
	string.format(
		'<text x="8" y="%.1f" font-size="13" fill="#ffffff">Meridian City (seed %d): Beltway yellow, ramps cream, arterials white, streets grey; tunnels dashed; red = signals; blue = POIs; green = spawns. 1 px = 10 studs, north up.</text>',
		height + 26,
		plan.seed
	)
)
emit("</svg>")
fs.writeFile("docs/reports/world-map.svg", table.concat(out, "\n"))
print("wrote docs/reports/world-map.svg")
