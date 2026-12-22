--[[
	Scene export for tools/world/look.py: builds the whole city offline (server
	parts, client trees and dressing near the given spots, window grids), at
	night or by day, and writes one CSV row per visible part.

		tools/check.sh build && lune run tools/world/scene.luau out.csv night x,z x,z ...

	Row: shape, material, transparency, r, g, b, sx, sy, sz, 12 CFrame numbers, name.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local Env = require("../../tests/harness/Env")
require("../../tests/harness/ext/world").install(Env)
local env = Env.new({ side = "server" })
local Vector3, CFrame = env.roblox.Vector3, env.roblox.CFrame
local function shared(path: string): any
	return env.require("ReplicatedStorage/Shared/" .. path)
end

local out = process.args[1]
local night = process.args[2] ~= "day"
local spots = {}
for i = 3, #process.args do
	local x, z = string.match(process.args[i], "^(-?[%d%.]+),(-?[%d%.]+)$")
	table.insert(spots, Vector3.new(tonumber(x), 0, tonumber(z)))
end
local RADIUS, DRESSING_RADIUS = 1100, 1500

local WorldConfig = shared("Config/WorldConfig")
local Facades = shared("World/Build/Facades")
local Decor = shared("World/Build/Decor")
local Dressing = shared("World/Dressing/All")
local Instancer = shared("World/Dressing/Instancer")
local Environment = shared("World/Environment")
local plan = shared("World/CityPlan").generate(shared("Config/GameConfig").WorldSeed)

local folder = env.roblox.Instance.new("Folder")
folder.Name = "World"
folder.Parent = env.workspace
shared("World/WorldBuilder").new(plan, folder, env.workspace.Terrain):buildAll()

local rows: { string } = {}
local function near(p: Vector3, radius: number): boolean
	for _, s in spots do
		if (Vector3.new(p.X, 0, p.Z) - s).Magnitude < radius then
			return true
		end
	end
	return false
end
local function emit(
	shape: string,
	material: string,
	transparency: number,
	c: Color3,
	size: Vector3,
	cf: CFrame,
	name: string
)
	local n = { cf:GetComponents() }
	for i, v in n do
		n[i] = string.format("%.4g", v)
	end
	for i = 1, 3 do
		n[i] = string.format("%.2f", ({ cf.X, cf.Y, cf.Z })[i])
	end
	table.insert(
		rows,
		string.format(
			"%s,%s,%.2f,%d,%d,%d,%.3f,%.3f,%.3f,%s,%s",
			shape,
			material,
			transparency,
			c.R * 255,
			c.G * 255,
			c.B * 255,
			size.X,
			size.Y,
			size.Z,
			table.concat(n, ","),
			(string.gsub(name, "[,\n]", " "))
		)
	)
end

local tags, F = WorldConfig.Tags, WorldConfig.Facades
local function style(part: any): (string, Color3)
	local material, color = part.Material.Name, part.Color
	if part:HasTag(tags.Beacon) then
		return if night then "Neon" else "SmoothPlastic", if night then WorldConfig.Windows.beaconOn else color
	elseif part:HasTag(tags.Ground) and night then
		return material, WorldConfig.NightLook.groundNight
	elseif part:HasTag(tags.Window) then
		local lit, index = Environment.windowState(part.CFrame.Position, if night then 21.5 else 13)
		return if lit then "Neon" else "Glass",
			if lit then WorldConfig.Windows.colors[index] else WorldConfig.Colors.WindowDay
	elseif part:GetAttribute("CatsEye") or part:HasTag(tags.CatsEye) then
		local look = WorldConfig.CatsEyes[part:GetAttribute("CatsEye") or "white"] or WorldConfig.CatsEyes.white
		return if night then "Neon" else material, if night then look.night else look.day
	end
	return material, color
end
local function dump(part: any)
	if part.Transparency >= 0.98 then
		return
	end
	local shape = if part:IsA("WedgePart")
		then "Wedge"
		elseif part:IsA("CornerWedgePart") then "CornerWedge"
		elseif part:IsA("Part") then part.Shape.Name
		else "Block"
	local material, color = style(part)
	emit(shape, material, part.Transparency, color, part.Size, part.CFrame, part.Name)
	if part:HasTag(F.tag) then
		local st = F.styles[part:GetAttribute("Style") or "office"] or F.styles.office
		local cols, rws = part:GetAttribute("Cols") or 1, part:GetAttribute("Rows") or 1
		local flat = Vector3.new(part.CFrame.X, 0, part.CFrame.Z)
		local rects = if near(flat, F.overlayRadius)
			then Facades.overlay(cols, rws, part:GetAttribute("Seed") or 1, st)
			elseif near(flat, F.farRadius) then Facades.overlayFar(rws, st, F.farLines)
			else {}
		local frame = part:GetAttribute("Frame") or WorldConfig.Buildings.trimDark
		for _, r in rects do
			local x = part.Size.X * (0.5 - r.x - r.w / 2)
			local y = part.Size.Y * (0.5 - r.y - r.h / 2)
			emit(
				"Block",
				"SmoothPlastic",
				if r.dim then F.dimTransparency else 0,
				if r.dark or r.dim then st.darkColor else frame,
				Vector3.new(r.w * part.Size.X, r.h * part.Size.Y, 0.1),
				part.CFrame * CFrame.new(x, y, -part.Size.Z / 2 - (if r.dark or r.dim then 0.06 else 0.12)),
				"Grid"
			)
		end
	end
end
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		dump(d)
	end
end
local statics = #rows

-- trees, posts, cat's eyes
local set = Decor.build(plan)
local trees = {}
for _, cell in set.cells do
	for _, item in cell.items do
		if item.kind == "TreeTrunk" then
			table.insert(trees, item.cframe.Position)
		end
		if near(item.cframe.Position, RADIUS) then
			local kind = Decor.KINDS[item.kind]
			local color = kind.colors[math.clamp(item.variant, 1, #kind.colors)]
			local material = kind.material.Name
			if kind.tag == tags.CatsEye and kind.values then
				local look = WorldConfig.CatsEyes[kind.values[item.variant] or "white"] or WorldConfig.CatsEyes.white
				material, color = if night then "Neon" else material, if night then look.night else look.day
			end
			emit(if kind.shape then kind.shape.Name else "Block", material, 0, color, item.size, item.cframe, item.kind)
		end
	end
end
-- dressing
local dressed = env.roblox.Instance.new("Folder")
local instancer = Instancer.new(dressed)
local dset = Dressing.build(plan, trees)
local function place(items, radius: number)
	for _, item in items do
		if near(item.cframe.Position, radius) then
			instancer:build(item, night)
		end
	end
end
for _, cell in dset.cells do
	for key, value in cell do
		if type(value) == "table" and #value > 0 and type(value[1]) == "table" and value[1].cframe then
			place(value, if key == "skyline" then 2600 else DRESSING_RADIUS)
		end
	end
end
for _, landmark in dset.landmarks do
	for key, value in landmark do
		if type(value) == "table" and #value > 0 and type(value[1]) == "table" and value[1].cframe then
			for _, item in value do
				instancer:build(item, night)
			end
		end
	end
end
for _, d in dressed:GetDescendants() do
	if d:IsA("BasePart") then
		dump(d)
	end
end
fs.writeFile(out, table.concat(rows, "\n"))
print("static", statics, "total", #rows)
-- highway lane centres for the camera: lane id, x, y, z
local lanes = {}
for _, lane in plan.lanes do
	if lane.class == "Highway" and not lane.connector then
		for i, p in lane.points do
			table.insert(lanes, string.format("%d,%d,%.1f,%.2f,%.1f", lane.id, i, p.X, p.Y, p.Z))
		end
	end
end
fs.writeFile(out .. ".lanes", table.concat(lanes, "\n"))
