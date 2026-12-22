--!strict
--[[
	MeshEngine — the only file that talks to the engine's mesh API: turns one
	decoded mesh (Shared/Vehicle/Mesh/MeshPack) into a MeshPart.

		local part, problem = MeshEngine.build(mesh, size, pace)

	Steps: AssetService:CreateEditableMesh (nil when the client's memory
	budget is used up, an error where the experience setting "Allow Mesh /
	Image APIs" is off), filling it in batches, then CreateMeshPartAsync. In
	between the mesh is converted with CreateDataModelContentAsync: opaque
	content costs less memory than a live EditableMesh. That step is optional:
	when it fails once it is not tried again and the live mesh is used.

	Yields; never throws. Nothing is uploaded to an account and nothing
	replicates. Offline-tested only (tests/harness/ext/mesh.luau).
]]

local AssetService = game:GetService("AssetService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeshPack = require(Shared.Vehicle.Mesh.MeshPack)

type Mesh = MeshPack.Mesh
type Pace = MeshPack.Pace

local MeshEngine = {}

MeshEngine.BATCH = 1024 -- elements per batch call; lower it if one call stalls a frame

-- nil: not tried yet, true/false: opaque content works here or not
MeshEngine.opaque = nil :: boolean?
MeshEngine.opaqueProblem = ""

local PART_OPTIONS = {
	CollisionFidelity = Enum.CollisionFidelity.Box, -- never collides: cheapest
	RenderFidelity = Enum.RenderFidelity.Automatic,
}

local function addAll(editable: any, attribute: Enum.MeshAttribute, values: { any }, pace: Pace): { number }
	local ids: { number } = {}
	for first = 1, #values, MeshEngine.BATCH do
		local slice = table.move(values, first, math.min(first + MeshEngine.BATCH - 1, #values), 1, {})
		local added: { number }
		if attribute == Enum.MeshAttribute.Color then
			added = editable:BatchAdd(attribute, slice, table.create(#slice, 1))
		else
			added = editable:BatchAdd(attribute, slice)
		end
		if #added ~= #slice then
			error(`BatchAdd({attribute.Name}) returned {#added} ids for {#slice} values`, 0)
		end
		table.move(added, 1, #added, first, ids)
		pace()
	end
	return ids
end

local function fill(editable: any, mesh: Mesh, pace: Pace)
	local vertexIds = addAll(editable, Enum.MeshAttribute.Vertex, mesh.vertices, pace)
	local normalIds = addAll(editable, Enum.MeshAttribute.Normal, mesh.normals, pace)
	local colorIds = if mesh.colors then addAll(editable, Enum.MeshAttribute.Color, mesh.colors, pace) else nil
	local triangles = mesh.triangles
	local faces: { { number } }, normals: { { number } }, colors: { { number } } = {}, {}, {}
	local function flush()
		if #faces == 0 then
			return
		end
		local faceIds = editable:BatchAdd(Enum.MeshAttribute.Face, faces)
		editable:BatchSetFaceAttributes(faceIds, normals)
		if colorIds then
			editable:BatchSetFaceAttributes(faceIds, colors)
		end
		faces, normals, colors = {}, {}, {}
		pace()
	end
	for index = 1, #triangles, 3 do
		local a, b, c = triangles[index], triangles[index + 1], triangles[index + 2]
		if a ~= b and b ~= c and a ~= c then -- the engine rejects a face using a vertex twice
			table.insert(faces, { vertexIds[a], vertexIds[b], vertexIds[c] })
			table.insert(normals, { normalIds[a], normalIds[b], normalIds[c] })
			if colorIds then
				table.insert(colors, { colorIds[a], colorIds[b], colorIds[c] })
			end
			if #faces >= MeshEngine.BATCH then
				flush()
			end
		end
	end
	flush()
end

-- Opaque content for an EditableMesh, nil when this client cannot make it.
local function toOpaque(content: Content): Content?
	if MeshEngine.opaque == false then
		return nil
	end
	local ok, result, opaque = pcall(function(): (any, any)
		return AssetService:CreateDataModelContentAsync(content)
	end)
	if ok and result == Enum.CreateContentResult.Success and opaque then
		MeshEngine.opaque = true
		return opaque
	end
	MeshEngine.opaque = false
	MeshEngine.opaqueProblem = tostring(if ok and typeof(result) == "EnumItem" then result.Name else result)
	return nil
end

-- A MeshPart of `mesh` (already centred on its bounding box, `size` studs),
-- or nil and the problem. The part owns whatever memory it needs.
function MeshEngine.build(mesh: Mesh, size: Vector3, pace: Pace): (MeshPart?, string?)
	local created, editable = pcall(function(): any
		return AssetService:CreateEditableMesh()
	end)
	if not created then
		return nil, "EditableMesh is not available: " .. tostring(editable)
	elseif not editable then
		return nil, "the EditableMesh memory budget of this device is used up"
	end
	local filled, problem = pcall(fill, editable, mesh, pace)
	if not filled then
		editable:Destroy()
		return nil, "EditableMesh rejected the geometry: " .. tostring(problem)
	end
	local function make(content: Content): (boolean, any)
		return pcall(function(): any
			return AssetService:CreateMeshPartAsync(content, PART_OPTIONS)
		end)
	end
	local live = Content.fromObject(editable)
	local opaque = toOpaque(live)
	if opaque then
		local ok, part = make(opaque)
		if ok and part then
			editable:Destroy()
			part.Size = size
			return part, nil
		end
		MeshEngine.opaque = false
		MeshEngine.opaqueProblem = tostring(part)
	end
	local ok, part = make(live)
	if not ok or not part then
		editable:Destroy()
		return nil, "CreateMeshPartAsync failed: " .. tostring(part)
	end
	part.Size = size
	return part, nil
end

return MeshEngine
