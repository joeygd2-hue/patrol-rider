--[[
	Step 1 of the garage pictures (README.md here): dresses each police car
	that has a mesh pack exactly as the client does (VehicleBuilder,
	MeshFactory, CarRig, police equipment) and writes its visible parts.

		tools/check.sh build && lune run tools/vehicle/pictures/dump.luau <out folder> [car ids...]

	<out>/<id>.json   parts: name, size, cframe, colour, material, transparency, mesh
	<out>/<id>.bin    float32 vertices, normals, colours, then uint32 triangles, per mesh
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Env = require("../../../tests/harness/Env")

require("../../../tests/harness/Services").install(Env)
require("../../../tests/harness/ext/mesh").install(Env)

local out = process.args[1] or error("usage: dump.luau <out folder> [car ids...]")
local only = {}
for index = 2, #process.args do
	only[process.args[index]] = true
end
if not fs.isDir(out) then
	fs.writeDir(out)
end

local SHARED = "ReplicatedStorage/Shared/"
local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

local function dump(id: string): string?
	local env = Env.new({ side = "client" })
	local PackLibrary = env.require(SHARED .. "Vehicle/Mesh/PackLibrary")
	if not PackLibrary.get(id) then
		return "no mesh pack"
	end
	env.addPlayer("Viewer", 1)
	local meshes = {}
	local Engine = env.require(CLIENT .. "CarMesh/MeshEngine")
	local real = Engine.build
	Engine.build = function(mesh, size, pace)
		local part, problem = real(mesh, size, pace)
		if part then
			table.insert(meshes, { mesh = mesh, size = size })
			part:SetAttribute("Dump", #meshes)
		end
		return part, problem
	end
	local Controller = env.require(CLIENT .. "Controllers/CarMeshController")
	Controller.Start(Controller)
	local def = env.require(SHARED .. "Config/VehicleCatalog").get(id)
	local worn = env.require(SHARED .. "Config/Customization").defaultLoadout(def)
	local model = env.require(SHARED .. "Vehicle/VehicleBuilder")
		.build(def, worn, { display = true, plate = "", unit = "" })
	model:PivotTo(env.roblox.CFrame.new(0, 3, 0))
	model.Parent = env.workspace
	env.game:GetService("CollectionService"):GetInstanceAddedSignal("VehicleModel"):Fire(model)
	for _ = 1, 4000 do
		env.advance(1 / 60)
		Controller.update(1 / 60)
		local rig = Controller.get(model)
		if rig and rig.kit then
			break
		end
	end
	for _ = 1, 60 do
		env.advance(1 / 60)
		Controller.update(1 / 60)
	end
	if not Controller.get(model) then
		return "the car was not dressed: " .. table.concat(env.warnings(), "; ")
	end
	local parts = {}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part.Transparency >= 0.99 then
			continue
		end
		local ok, hidden = pcall(function()
			return part.LocalTransparencyModifier
		end)
		if ok and hidden and hidden >= 1 then
			continue
		end
		table.insert(parts, {
			name = part.Name,
			class = part.ClassName,
			shape = if part:IsA("Part") then part.Shape.Name else nil,
			size = { part.Size.X, part.Size.Y, part.Size.Z },
			cframe = { part.CFrame:GetComponents() },
			color = { part.Color.R, part.Color.G, part.Color.B },
			material = part.Material.Name,
			reflectance = part.Reflectance,
			transparency = part.Transparency,
			mesh = part:GetAttribute("Dump"),
		})
	end
	local index, length = {}, 0
	for _, entry in meshes do
		local m = entry.mesh
		length += #m.vertices * 24 + (if m.colors then #m.vertices * 12 else 0) + #m.triangles * 4
	end
	local blob, at = buffer.create(length), 0
	local function put(x, y, z)
		buffer.writef32(blob, at, x)
		buffer.writef32(blob, at + 4, y)
		buffer.writef32(blob, at + 8, z)
		at += 12
	end
	for _, entry in meshes do
		local m = entry.mesh
		table.insert(index, {
			at = at,
			verts = #m.vertices,
			tris = #m.triangles // 3,
			colors = m.colors ~= nil,
			size = { entry.size.X, entry.size.Y, entry.size.Z },
		})
		for _, v in m.vertices do
			put(v.X, v.Y, v.Z)
		end
		for _, v in m.normals do
			put(v.X, v.Y, v.Z)
		end
		for _, c in m.colors or {} do
			put(c.R, c.G, c.B)
		end
		for _, i in m.triangles do
			buffer.writeu32(blob, at, i - 1)
			at += 4
		end
	end
	fs.writeFile(`{out}/{id}.bin`, blob)
	fs.writeFile(`{out}/{id}.json`, serde.encode("json", { id = id, name = def.name, parts = parts, meshes = index }))
	print(id, #parts, "parts", #meshes, "meshes")
	return nil
end

local catalog = Env.new({ side = "server" }).require(SHARED .. "Config/VehicleCatalog")
for _, def in catalog.all() do
	if next(only) == nil or only[def.id] then
		local problem = dump(def.id)
		if problem then
			print(def.id, problem)
		end
	end
end
