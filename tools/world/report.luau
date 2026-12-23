--[[
	World report: builds the whole expressway offline, prints statistics and
	draws the overview map.

		tools/check.sh build && lune run tools/world/report.luau

	Writes docs/reports/world-map.svg. The numbers go to stdout (they are copied
	into docs/reports/world.md).
]]

local fs = require("@lune/fs")

local Env = require("../../tests/harness/Env")
require("../../tests/harness/ext/world").install(Env)

local env = Env.new({ side = "server" })
local function shared(path: string): any
	return env.require("ReplicatedStorage/Shared/" .. path)
end
local Layout = shared("World/Map/Layout")
local Land = shared("World/Map/Land")
local WorldConfig = shared("Config/WorldConfig")
local STUD = 0.28

local started = os.clock()
local data = shared("World/WorldData").get()
local plan, graph = data.plan, data.graph
print(string.format("plan and lane graph: %.2f s, problems: %d", os.clock() - started, #graph.validate(plan)))

print("| Road | Length studs | km | Lanes each way | Lane width | Limit mph |")
print("|---|---|---|---|---|---|")
for _, road in Layout.list do
	print(
		string.format(
			"| %s | %.0f | %.1f | %d | %.1f | %d |",
			road.title,
			road.length,
			road.length * STUD / 1000,
			road.lanes,
			road.laneWidth,
			road.mph
		)
	)
end

local lanes, studs = {}, {}
for id, lane in plan.lanes do
	lanes[lane.class] = (lanes[lane.class] or 0) + 1
	studs[lane.class] = (studs[lane.class] or 0) + graph:length(id)
end
for class, count in lanes do
	print(string.format("lanes %s: %d, %.0f studs", class, count, studs[class]))
end
print(string.format("ramps %d, spawns %d, districts %d", #Layout.ramps, #plan.spawns, #plan.districts))

started = os.clock()
local folder = env.roblox.Instance.new("Folder")
folder.Parent = env.workspace
shared("World/WorldBuilder").new(plan, folder, nil):buildAll()
print(string.format("built in %.2f s (budget %d parts)", os.clock() - started, WorldConfig.Build.partBudget))
local total = 0
local rows = {}
for _, category in folder:GetChildren() do
	local count = 0
	for _, item in category:GetDescendants() do
		if item:IsA("BasePart") then
			count += 1
		end
	end
	total += count
	table.insert(rows, { category.Name, count })
end
table.sort(rows, function(a, b)
	return a[2] > b[2]
end)
print("| Server parts | Count |")
print("|---|---|")
for _, entry in rows do
	print(string.format("| %s | %d |", entry[1], entry[2]))
end
print(string.format("| **Total** | **%d** |", total))

-- the map: water, roads by corridor, ramps, tunnels, start lot. 1 px = 25 studs
local bounds = WorldConfig.Bounds
local SCALE = 25
local function px(x: number, z: number): string
	return string.format("%.1f,%.1f", (x - bounds.minX) / SCALE, (z - bounds.minZ) / SCALE)
end
local width, height = (bounds.maxX - bounds.minX) / SCALE, (bounds.maxZ - bounds.minZ) / SCALE
local out = {
	string.format(
		'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %.0f %.0f" font-family="sans-serif">',
		width,
		height
	),
	'<rect width="100%" height="100%" fill="#2b2f33"/>',
}
for _, tile in Land.tiles() do
	if tile.water then
		local x0, x1 = math.max(tile.x0, bounds.minX), math.min(tile.x1, bounds.maxX)
		local z0, z1 = math.max(tile.z0, bounds.minZ), math.min(tile.z1, bounds.maxZ)
		if x1 > x0 and z1 > z0 then
			table.insert(
				out,
				string.format(
					'<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#1c3a52"/>',
					(x0 - bounds.minX) / SCALE,
					(z0 - bounds.minZ) / SCALE,
					(x1 - x0) / SCALE + 0.3,
					(z1 - z0) / SCALE + 0.3
				)
			)
		end
	end
end
local function line(points: { any }, color: string, thick: number, dash: string?)
	local list = {}
	for _, p in points do
		table.insert(list, px(p.X, p.Z))
	end
	table.insert(
		out,
		string.format(
			'<polyline points="%s" fill="none" stroke="%s" stroke-width="%.1f"%s/>',
			table.concat(list, " "),
			color,
			thick,
			if dash then ` stroke-dasharray="{dash}"` else ""
		)
	)
end
for _, ramp in Layout.ramps do
	line(ramp.points, "#c9b27a", 1.6)
end
local COLORS = { inner = "#f2c14e", outer = "#7fc8f8", bridge = "#f78154" }
for _, road in Layout.list do
	line(Layout.line(road, 0, road.length, 0), COLORS[road.name], if road.lanes > 2 then 4 else 3)
	for _, tunnel in road.tunnels do
		line(Layout.line(road, tunnel[1], tunnel[2], 0), "#111418", 1.4, "4 3")
	end
	local at = Layout.at(road, road.length * 0.3, 0)
	table.insert(
		out,
		string.format(
			'<text x="%.0f" y="%.0f" font-size="20" fill="%s">%s</text>',
			(at.X - bounds.minX) / SCALE + 14,
			(at.Z - bounds.minZ) / SCALE - 8,
			COLORS[road.name],
			road.title
		)
	)
end
local lot = Layout.lot.centre
table.insert(
	out,
	string.format(
		'<circle cx="%.1f" cy="%.1f" r="7" fill="#5cd66e"/><text x="%.0f" y="%.0f" font-size="20" fill="#5cd66e">Patrol Yard (start)</text>',
		(lot.X - bounds.minX) / SCALE,
		(lot.Z - bounds.minZ) / SCALE,
		(lot.X - bounds.minX) / SCALE - 190,
		(lot.Z - bounds.minZ) / SCALE - 12
	)
)
table.insert(
	out,
	string.format(
		'<text x="10" y="%.0f" font-size="14" fill="#dddddd">North up, 1 px = %d studs, dashed = tunnel. Road layout: © OpenStreetMap contributors (ODbL)</text></svg>',
		height - 10,
		SCALE
	)
)
fs.writeFile("docs/reports/world-map.svg", table.concat(out, "\n"))
print("docs/reports/world-map.svg written")
