--[[
	Scene export for tools/world/look.py: builds the whole map offline (server
	parts, client decor and dressing near the given spots, window grids), at
	night or by day, and writes one CSV row per visible part.

		tools/check.sh build && lune run tools/world/scene.luau out.csv night x,z x,z ...

	The modelled pieces (road kit, start lot) go into `out.csv.pieces` (name,
	material, transparency, r, g, b, 3 scales, 12 CFrame numbers) and their
	triangles into `out.csv.shapes`; `PLAIN=1` in the environment exports the
	blocks shown without them. `out.csv.lights` and `out.csv.texts` list the lamps and the words on signs within 300 studs of the spots. The run prints where the bay's ring is.
	Row: shape, material, transparency, r, g, b, sx, sy, sz, 12 CFrame numbers, name.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local Env = require("../../tests/harness/Env")
require("../../tests/harness/ext/world").install(Env)
local env = Env.new({ side = "server" })
local Vector3, CFrame, Color3 = env.roblox.Vector3, env.roblox.CFrame, env.roblox.Color3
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
local Pieces = shared("World/Dressing/Pieces")
local Environment = shared("World/Environment")
local plan = shared("World/WorldData").get().plan

local folder = env.roblox.Instance.new("Folder")
folder.Name = "World"
folder.Parent = env.workspace
shared("World/WorldBuilder").new(plan, folder):buildAll()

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
	elseif part:HasTag("StreetLight") and night then
		return "Neon", WorldConfig.Colors.StreetLight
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
	if d:IsA("BasePart") and (d.Size.Magnitude > 600 or near(d.CFrame.Position, 3200)) then
		dump(d)
	end
end
local statics = #rows

-- words on signs near the spots: text, colour, frame of the face (x along the line, z out of it), size
local texts: { string } = {}
local FACES: { [string]: { any } } = {
	Front = { CFrame.new(), "X", "Y", "Z" },
	Back = { CFrame.Angles(0, math.pi, 0), "X", "Y", "Z" },
	Right = { CFrame.Angles(0, -math.pi / 2, 0), "Z", "Y", "X" },
	Left = { CFrame.Angles(0, math.pi / 2, 0), "Z", "Y", "X" },
}
local function words(root: any)
	for _, gui in root:GetDescendants() do
		local host = gui.Parent
		local face = if gui:IsA("SurfaceGui") then FACES[gui.Face.Name] else nil
		if not face or not host:IsA("BasePart") or not near(host.CFrame.Position, 300) then
			continue
		end
		local w, h, d = host.Size[face[2]], host.Size[face[3]], host.Size[face[4]]
		for _, label in gui:GetDescendants() do
			if label:IsA("TextLabel") and label.Text ~= "" then
				local p, z = label.Position, label.Size
				local x, y = p.X.Scale + z.X.Scale / 2, p.Y.Scale + z.Y.Scale / 2
				local cf = host.CFrame * face[1] * CFrame.new(w * (0.5 - x), h * (0.5 - y), -d / 2 - 0.05)
				local n = { cf:GetComponents() }
				local c = label.TextColor3
				table.insert(n, w * z.X.Scale)
				table.insert(n, h * z.Y.Scale)
				table.insert(n, c.R)
				table.insert(n, c.G)
				table.insert(n, c.B)
				for i, v in n do
					n[i] = string.format("%.4f", v)
				end
				table.insert(texts, table.concat(n, ",") .. "," .. string.gsub(label.Text, "[,\n]", " "))
			end
		end
	end
end
words(folder)

-- lamps near the spots: kind, brightness, range, angle, r, g, b, x, y, z, direction, size of a surface lamp
local LAMPS = { PointLight = true, SpotLight = true, SurfaceLight = true } -- on or off: the clients switch them at dusk
local NORMALS: { [string]: Vector3 } = {
	Front = Vector3.new(0, 0, -1),
	Back = Vector3.new(0, 0, 1),
	Top = Vector3.new(0, 1, 0),
	Bottom = Vector3.new(0, -1, 0),
	Right = Vector3.new(1, 0, 0),
	Left = Vector3.new(-1, 0, 0),
}
local lights: { string } = {}
for _, d in folder:GetDescendants() do
	if not LAMPS[d.ClassName] or not d.Parent then
		continue
	end
	local host = if d.Parent:IsA("Attachment") then d.Parent.Parent else d.Parent
	local at = if d.Parent:IsA("Attachment") then host.CFrame * d.Parent.CFrame else host.CFrame
	if not near(at.Position, 300) then
		continue
	end
	local dir, w, h = Vector3.yAxis * -1, 0, 0
	if not d:IsA("PointLight") then
		local face = NORMALS[d.Face.Name]
		dir = at:VectorToWorldSpace(face)
		if d:IsA("SurfaceLight") then
			at += dir * (math.abs(face:Dot(host.Size)) / 2)
			local flat = host.Size - host.Size * Vector3.new(math.abs(face.X), math.abs(face.Y), math.abs(face.Z))
			w, h = math.max(flat.X, flat.Y), if flat.X > flat.Y then math.max(flat.Y, flat.Z) else flat.Z
		end
	end
	local angle = if d:IsA("PointLight") then 360 else d.Angle
	table.insert(
		lights,
		string.format(
			"%s,%.2f,%.1f,%.0f,%.3f,%.3f,%.3f,%.2f,%.2f,%.2f,%.3f,%.3f,%.3f,%.2f,%.2f,%s",
			d.ClassName,
			d.Brightness,
			d.Range,
			angle,
			d.Color.R,
			d.Color.G,
			d.Color.B,
			at.X,
			at.Y,
			at.Z,
			dir.X,
			dir.Y,
			dir.Z,
			w,
			h,
			host.Name
		)
	)
end
fs.writeFile(out .. ".lights", table.concat(lights, "\n"))
local bay = shared("Garage/BaySpot").get()
if bay then
	print("bay ring", bay.Position, "nose", bay.LookVector)
end

-- modelled pieces
local KIT = process.env.PLAIN ~= "1"
local RoadKitConfig = shared("Config/RoadKitConfig")
local pieces: { string } = {}
local used: { [string]: boolean } = {}
local function emitPiece(name: string, cf: CFrame, scale: Vector3, color: Color3, material: string)
	local n = { cf:GetComponents() }
	for i, v in n do
		n[i] = string.format(if i <= 3 then "%.3f" else "%.6f", v)
	end
	local look = RoadKitConfig.looks[name]
	used[name] = true
	table.insert(
		pieces,
		string.format(
			"%s,%s,%.2f,%.3f,%.3f,%.3f,%.4f,%.4f,%.4f,%s",
			name,
			material,
			look.transparency or 0,
			color.R,
			color.G,
			color.B,
			scale.X,
			scale.Y,
			scale.Z,
			table.concat(n, ",")
		)
	)
end

-- paint, rails, cat's eyes
local set = Decor.build(plan)
Decor.choose(set, KIT)
for _, cell in set.cells do
	for _, item in cell.items do
		if near(item.cframe.Position, RADIUS) then
			local kind = Decor.KINDS[item.kind]
			local color = kind.colors[math.clamp(item.variant, 1, #kind.colors)]
			local material = kind.material.Name
			if kind.mesh then
				emitPiece(kind.mesh, item.cframe, item.size, color, material)
				continue
			end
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
local dset = Dressing.build(plan)
local function place(items, radius: number)
	for _, item in Pieces.version(items, KIT) do
		if near(item.cframe.Position, radius) then
			local look = item.mesh and RoadKitConfig.looks[item.mesh]
			if look then
				local glow = shared("Config/DressingConfig").Looks[item.look]
				local lit = night and glow and glow.glow
				local color = if lit then glow.glow elseif glow and glow.glow then glow.color else item.tint or look.color
				emitPiece(item.mesh, item.cframe, item.size, color, if lit then "Neon" else look.material.Name)
			else
				instancer:build(item, night)
			end
		end
	end
end
for _, cell in dset.cells do
	for key, value in cell do
		if type(value) == "table" and #value > 0 and type(value[1]) == "table" and value[1].cframe then
			place(value, if key == "skyline" then 3200 else DRESSING_RADIUS)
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
words(dressed)
fs.writeFile(out .. ".texts", table.concat(texts, "\n"))
fs.writeFile(out, table.concat(rows, "\n"))
fs.writeFile(out .. ".pieces", table.concat(pieces, "\n"))
-- p name / v x y z r g b / f a b c (1-based)
local shapes: { string } = {}
for _, id in RoadKitConfig.packs do
	local pack = shared("Vehicle/Mesh/PackLibrary").get(id)
	for name in used do
		if pack.byName[name] then
			local mesh = shared("Vehicle/Mesh/MeshPack").read(pack, name)
			table.insert(shapes, "p " .. name)
			for i, v in mesh.vertices do
				local c = if mesh.colors then mesh.colors[i] else Color3.new(1, 1, 1)
				table.insert(shapes, string.format("v %.4f %.4f %.4f %.3f %.3f %.3f", v.X, v.Y, v.Z, c.R, c.G, c.B))
			end
			for i = 1, #mesh.triangles, 3 do
				table.insert(
					shapes,
					string.format("f %d %d %d", mesh.triangles[i], mesh.triangles[i + 1], mesh.triangles[i + 2])
				)
			end
		end
	end
end
fs.writeFile(out .. ".shapes", table.concat(shapes, "\n"))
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
