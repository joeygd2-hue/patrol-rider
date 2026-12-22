--!nonstrict
--[[
	DevMeshTemplates (Studio only, never shipped): builds a car's mesh template from raw data when a
	playtest starts and puts it where the game looks for delivered meshes
	(ReplicatedStorage.Assets.vehicles.<id>), so a model from Blender runs through the game's real
	loader (MeshBody) before anything is uploaded. Nothing is uploaded or saved; the meshes exist only
	for this playtest.

	Data: one Folder per model under this script, each with Manifest + Data1..N, written by assets/blender/preview_export.py.
	Switch off: set the Workspace attribute DevMeshTemplates to false before pressing Play.
]]
local RunService = game:GetService("RunService")
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

if not RunService:IsStudio() or workspace:GetAttribute("DevMeshTemplates") == false then
	return
end

local started = os.clock()

local function decode(set: Instance, manifest): buffer
	local chunks = table.create(manifest.chunks)
	for i = 1, manifest.chunks do
		chunks[i] = require(set["Data" .. i])
	end
	local s = table.concat(chunks)
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local map = table.create(256, 0)
	for i = 1, 64 do
		map[string.byte(alphabet, i) + 1] = i - 1
	end
	local out = buffer.create(manifest.bytes + 4)
	local o = 0
	for i = 1, #s, 4 do
		local a, b, c, d = string.byte(s, i, i + 3)
		local n = map[a + 1] * 262144 + map[b + 1] * 4096 + map[(c or 61) + 1] * 64 + map[(d or 61) + 1]
		buffer.writeu8(out, o, bit32.rshift(n, 16))
		buffer.writeu8(out, o + 1, bit32.band(bit32.rshift(n, 8), 255))
		buffer.writeu8(out, o + 2, bit32.band(n, 255))
		o += 3
	end
	return out
end

local function editable(buf: buffer, p)
	local em = AssetService:CreateEditableMesh()
	local nv, nt, scale = p.verts, p.tris, p.scale
	local po, no, co, to = p.offset, p.offset + nv * 6, p.offset + nv * 9, p.offset + nv * 12
	local vid, nid, cid = table.create(nv), table.create(nv), table.create(nv)
	for i = 0, nv - 1 do
		local a = po + i * 6
		vid[i + 1] = em:AddVertex(Vector3.new(buffer.readi16(buf, a), buffer.readi16(buf, a + 2), buffer.readi16(buf, a + 4)) / scale)
		local b = no + i * 3
		local n = Vector3.new(buffer.readi8(buf, b), buffer.readi8(buf, b + 1), buffer.readi8(buf, b + 2))
		nid[i + 1] = em:AddNormal(if n.Magnitude > 0 then n.Unit else Vector3.yAxis)
		local c = co + i * 3
		cid[i + 1] = em:AddColor(Color3.fromRGB(buffer.readu8(buf, c), buffer.readu8(buf, c + 1), buffer.readu8(buf, c + 2)), 1)
	end
	for t = 0, nt - 1 do
		local a = to + t * 6
		local i1, i2, i3 = buffer.readu16(buf, a) + 1, buffer.readu16(buf, a + 2) + 1, buffer.readu16(buf, a + 4) + 1
		local ok, face = pcall(em.AddTriangle, em, vid[i1], vid[i2], vid[i3])
		if ok and face then
			em:SetFaceNormals(face, { nid[i1], nid[i2], nid[i3] })
			em:SetFaceColors(face, { cid[i1], cid[i2], cid[i3] })
		end
	end
	return em
end

local function style(part: MeshPart, name: string)
	part.Name = name
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic
	if name == "Glass" then
		part.Material = Enum.Material.Glass
		part.Reflectance = 0.2
	elseif name == "Trim" or name == "Wheel" then
		part.Reflectance = 0.08
	end
end

local function buildSet(set: Instance)
	local manifest = require(set.Manifest)
	local buf = decode(set, manifest)
	local model = Instance.new("Model")
	model.Name = manifest.id
	local threads, pending, opaque = {}, #manifest.parts, 0
	for _, p in manifest.parts do
		task.spawn(function()
			local em = editable(buf, p)
			local content = Content.fromObject(em)
			local okContent, result, dm = pcall(AssetService.CreateDataModelContentAsync, AssetService, content)
			if okContent and result == Enum.CreateContentResult.Success then
				content = dm
				opaque += 1
			end
			local part = AssetService:CreateMeshPartAsync(content)
			if content == dm then
				em:Destroy()
			end
			style(part, p.name)
			part.CFrame = CFrame.new(p.centre)
			part:SetAttribute("Centre", p.centre)
			part.Parent = model
			pending -= 1
		end)
	end
	while pending > 0 do
		task.wait()
	end
	for name, at in manifest.empties do
		local e = Instance.new("Part")
		e.Name = name
		e.Size = Vector3.new(0.2, 0.2, 0.2)
		e.Transparency = 1
		e.Anchored = false
		e.CanCollide = false
		e.Massless = true
		e.CFrame = CFrame.new(at)
		e.Parent = model
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
	assets.Name = "Assets"
	assets.Parent = ReplicatedStorage
	local category = manifest.category or "vehicles"
	local folder = assets:FindFirstChild(category) or Instance.new("Folder")
	folder.Name = category
	folder.Parent = assets
	local old = folder:FindFirstChild(manifest.id)
	if old then
		old:Destroy()
	end
	model.Parent = folder
	print(string.format("[DevMeshTemplates] %s: %d parts (%d replicated) ready in %.2f s, local only, nothing uploaded", manifest.id, #manifest.parts, opaque, os.clock() - started))
end

for _, set in script:GetChildren() do
	if set:IsA("Folder") and set:FindFirstChild("Manifest") then
		task.spawn(function()
			local ok, err = pcall(buildSet, set)
			if not ok then
				warn("[DevMeshTemplates] " .. set.Name .. " failed: " .. tostring(err))
			end
		end)
	end
end
