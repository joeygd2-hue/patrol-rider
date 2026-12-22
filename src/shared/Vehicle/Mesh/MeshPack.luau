--!strict
--[[
	MeshPack — pure decoder and mesh maths for car mesh packs
	(docs/briefs/round3-contracts.md, C3; written by tools/vehicle/meshpack.py).

	A pack is a ModuleScript (`Shared/CarMeshes/<id>`) returning the part list
	and empties; its children D1.. return base64 text. `open` checks the
	header, `read` joins and decodes one part into plain arrays:

		Mesh = { vertices, normals, colors?, triangles }   -- 1-based, three
		                                                       indices per triangle

	in build space (studs, ground y = 0, origin at the centre of the
	wheelbase, forward -Z, right +X), the mirrored half already added.

	Long loops call `pace` every PACE_STEP elements so the caller can spread
	the work over frames; without it nothing here yields. No engine service is
	touched: `MeshPack.base64` may be replaced with a faster decoder.
]]

export type Mesh = {
	vertices: { Vector3 },
	normals: { Vector3 },
	colors: { Color3 }?,
	triangles: { number },
}

export type PartInfo = { name: string, verts: number, tris: number, flags: number, chunks: { string } }
export type PackData = {
	version: number,
	triangles: number,
	parts: { PartInfo },
	empties: { [string]: { number } },
}
export type Pack = {
	id: string,
	data: PackData,
	byName: { [string]: PartInfo },
	chunk: (name: string) -> string,
}
export type Pace = () -> ()
export type Empty = { position: Vector3, axis: Vector3? }

local MeshPack = {}

MeshPack.VERSION = 1
MeshPack.FLAG_COLOR = 1
MeshPack.FLAG_MIRROR = 2
MeshPack.FLAG_RED = 4 -- turn signal behind a red lens (American rear lamps)
-- Limits of one engine EditableMesh (class reference): larger parts are split.
MeshPack.MAX_MESH_VERTICES = 60000
MeshPack.MAX_MESH_TRIANGLES = 20000
MeshPack.PACE_STEP = 512

local HEADER = 24 -- bytes: min and max corner as f32
local WHITE = Color3.new(1, 1, 1)

--------------------------------------------------------------------------
-- Base64
--------------------------------------------------------------------------

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local SEXTET = buffer.create(256)
buffer.fill(SEXTET, 0, 255)
for index = 1, 64 do
	buffer.writeu8(SEXTET, string.byte(ALPHABET, index), index - 1)
end

-- Base64 text (padded, no line breaks) to bytes. Throws on other text. Pure.
function MeshPack.decodeBase64(text: string, pace: Pace?): buffer
	local length = #text
	if length % 4 ~= 0 then
		error("base64 text length is not a multiple of 4", 2)
	end
	local padding = if string.sub(text, -2) == "==" then 2 elseif string.sub(text, -1) == "=" then 1 else 0
	local size = length // 4 * 3 - padding
	local source = buffer.fromstring(text)
	local out = buffer.create(length // 4 * 3)
	local write = 0
	for read = 0, length - 4, 4 do
		local a = buffer.readu8(SEXTET, buffer.readu8(source, read))
		local b = buffer.readu8(SEXTET, buffer.readu8(source, read + 1))
		local c = buffer.readu8(SEXTET, buffer.readu8(source, read + 2))
		local d = buffer.readu8(SEXTET, buffer.readu8(source, read + 3))
		if read + 4 >= length and padding > 0 then
			d = 0
			if padding == 2 then
				c = 0
			end
		end
		if a > 63 or b > 63 or c > 63 or d > 63 then
			error("invalid base64 character near " .. read, 2)
		end
		buffer.writeu8(out, write, a * 4 + b // 16)
		buffer.writeu8(out, write + 1, b % 16 * 16 + c // 4)
		buffer.writeu8(out, write + 2, c % 4 * 64 + d)
		write += 3
		if pace and read % 16384 == 0 then
			pace()
		end
	end
	if padding == 0 then
		return out
	end
	local exact = buffer.create(size)
	buffer.copy(exact, 0, out, 0, size)
	return exact
end

-- The decoder `read` uses; the client controller installs EncodingService here.
MeshPack.base64 = MeshPack.decodeBase64 :: (text: string, pace: Pace?) -> buffer

--------------------------------------------------------------------------
-- Pack header
--------------------------------------------------------------------------

local function isCount(value: any): boolean
	return type(value) == "number" and value >= 1 and value % 1 == 0
end

-- Problems in a pack table (empty when it can be decoded). Pure.
function MeshPack.problems(data: any): { string }
	local found: { string } = {}
	if type(data) ~= "table" then
		return { "the pack module does not return a table" }
	end
	if data.version ~= MeshPack.VERSION then
		return { "unsupported pack version " .. tostring(data.version) }
	end
	if type(data.parts) ~= "table" or #data.parts == 0 then
		return { "the pack has no parts" }
	end
	local seen: { [string]: boolean } = {}
	for index, info in data.parts do
		if type(info) ~= "table" or type(info.name) ~= "string" then
			table.insert(found, "part " .. index .. " has no name")
			continue
		end
		if seen[info.name] then
			table.insert(found, "duplicate part " .. info.name)
		end
		seen[info.name] = true
		if not isCount(info.verts) or not isCount(info.tris) or type(info.flags) ~= "number" then
			table.insert(found, info.name .. " has a bad vertex, triangle or flag count")
		elseif info.verts > 65536 then
			table.insert(found, info.name .. " has more than 65536 vertices")
		end
		if type(info.chunks) ~= "table" or #info.chunks == 0 then
			table.insert(found, info.name .. " has no data chunks")
		end
	end
	if type(data.empties) ~= "table" then
		table.insert(found, "the pack has no empties table")
	else
		for name, value in data.empties do
			if type(value) ~= "table" or type(value[1]) ~= "number" or type(value[3]) ~= "number" then
				table.insert(found, "empty " .. tostring(name) .. " is not a position")
			end
		end
	end
	return found
end

-- A pack from its table and a chunk reader; nil and the problems when the
-- header is wrong. Pure apart from `chunk`, which is called by `read`.
function MeshPack.fromData(id: string, data: any, chunk: (name: string) -> string): (Pack?, { string })
	local found = MeshPack.problems(data)
	if #found > 0 then
		return nil, found
	end
	local byName: { [string]: PartInfo } = {}
	for _, info in (data :: PackData).parts do
		byName[info.name] = info
	end
	return { id = id, data = data, byName = byName, chunk = chunk }, {}
end

-- Opens a pack ModuleScript (requires it; chunks are required on demand).
function MeshPack.open(module: ModuleScript): (Pack?, { string })
	local ok, data = pcall(function(): any
		return (require :: any)(module)
	end)
	if not ok then
		return nil, { "the pack module failed to load: " .. tostring(data) }
	end
	return MeshPack.fromData(module.Name, data, function(name: string): string
		local child = module:FindFirstChild(name)
		if not child or not child:IsA("ModuleScript") then
			error("missing data chunk " .. name, 0)
		end
		local text = (require :: any)(child)
		if type(text) ~= "string" then
			error("data chunk " .. name .. " is not text", 0)
		end
		return text
	end)
end

-- The named empty in build space (axis nil when the pack has none). Pure.
function MeshPack.empty(pack: Pack, name: string): Empty?
	local value = pack.data.empties[name]
	if not value then
		return nil
	end
	local axis = Vector3.new(value[4] or 0, value[5] or 0, value[6] or 0)
	return {
		position = Vector3.new(value[1], value[2], value[3]),
		axis = if axis.Magnitude > 1e-3 then axis.Unit else nil,
	}
end

--------------------------------------------------------------------------
-- Decoding
--------------------------------------------------------------------------

-- Decodes one part blob (see C3) with the mirrored half added. Throws when
-- the blob does not match the counts. Pure.
function MeshPack.decode(blob: buffer, verts: number, tris: number, flags: number, pace: Pace?): Mesh
	local colored = flags % 2 >= 1
	local mirrored = flags % 4 >= 2
	local stride = if colored then 15 else 12
	local expected = HEADER + verts * stride + tris * 6
	if buffer.len(blob) ~= expected then
		error(string.format("mesh data is %d bytes, expected %d", buffer.len(blob), expected), 2)
	end
	local minX, minY, minZ = buffer.readf32(blob, 0), buffer.readf32(blob, 4), buffer.readf32(blob, 8)
	local scaleX = (buffer.readf32(blob, 12) - minX) / 65535
	local scaleY = (buffer.readf32(blob, 16) - minY) / 65535
	local scaleZ = (buffer.readf32(blob, 20) - minZ) / 65535
	local vertices: { Vector3 } = table.create(if mirrored then verts * 2 else verts) :: any
	local normals: { Vector3 } = table.create(if mirrored then verts * 2 else verts) :: any
	local colors: { Color3 }? = if colored then {} else nil
	local step = MeshPack.PACE_STEP
	for index = 1, verts do
		local at = HEADER + (index - 1) * stride
		local x = minX + buffer.readu16(blob, at) * scaleX
		local y = minY + buffer.readu16(blob, at + 2) * scaleY
		local z = minZ + buffer.readu16(blob, at + 4) * scaleZ
		local nx = buffer.readi16(blob, at + 6) / 32767
		local ny = buffer.readi16(blob, at + 8) / 32767
		local nz = buffer.readi16(blob, at + 10) / 32767
		vertices[index] = Vector3.new(x, y, z)
		normals[index] = Vector3.new(nx, ny, nz)
		if mirrored then
			vertices[verts + index] = Vector3.new(-x, y, z)
			normals[verts + index] = Vector3.new(-nx, ny, nz)
		end
		if colors then
			local color =
				Color3.fromRGB(buffer.readu8(blob, at + 12), buffer.readu8(blob, at + 13), buffer.readu8(blob, at + 14))
			colors[index] = color
		end
		if pace and index % step == 0 then
			pace()
		end
	end
	if colors and mirrored then
		table.move(colors, 1, verts, verts + 1)
	end
	local triangles: { number } = table.create(if mirrored then tris * 6 else tris * 3) :: any
	local start = HEADER + verts * stride
	local mirrorAt = tris * 3
	for index = 0, tris - 1 do
		local at = start + index * 6
		local a = buffer.readu16(blob, at) + 1
		local b = buffer.readu16(blob, at + 2) + 1
		local c = buffer.readu16(blob, at + 4) + 1
		if a > verts or b > verts or c > verts then
			error("triangle " .. (index + 1) .. " points past the last vertex", 2)
		end
		local to = index * 3
		triangles[to + 1], triangles[to + 2], triangles[to + 3] = a, b, c
		if mirrored then
			-- reversed winding: the mirror image turns the face around
			triangles[mirrorAt + to + 1] = a + verts
			triangles[mirrorAt + to + 2] = c + verts
			triangles[mirrorAt + to + 3] = b + verts
		end
		if pace and index % step == 0 then
			pace()
		end
	end
	return { vertices = vertices, normals = normals, colors = colors, triangles = triangles }
end

-- Reads the named part of a pack; nil when the pack has no such part.
-- Throws when its data is damaged. Yields only through `pace`.
function MeshPack.read(pack: Pack, name: string, pace: Pace?): Mesh?
	local info = pack.byName[name]
	if not info then
		return nil
	end
	local texts: { string } = {}
	for _, chunk in info.chunks do
		table.insert(texts, pack.chunk(chunk))
	end
	local blob = MeshPack.base64(table.concat(texts), pace)
	return MeshPack.decode(blob, info.verts, info.tris, info.flags, pace)
end

-- Triangles a pack's named parts draw (mirror halves counted). Pure.
function MeshPack.triangleCount(info: PartInfo): number
	return info.tris * (if info.flags % 4 >= 2 then 2 else 1)
end

--------------------------------------------------------------------------
-- Mesh maths (pure)
--------------------------------------------------------------------------

-- Lowest and highest corner of a mesh.
function MeshPack.bounds(mesh: Mesh): (Vector3, Vector3)
	local lo, hi = mesh.vertices[1], mesh.vertices[1]
	for _, v in mesh.vertices do
		lo = lo:Min(v)
		hi = hi:Max(v)
	end
	return lo, hi
end

-- Moves a mesh so its bounding box is centred on the origin (a MeshPart's
-- CFrame is the centre of its box); returns the old centre and the size.
function MeshPack.centre(mesh: Mesh): (Vector3, Vector3)
	local lo, hi = MeshPack.bounds(mesh)
	local middle = (lo + hi) / 2
	for index, v in mesh.vertices do
		mesh.vertices[index] = v - middle
	end
	return middle, hi - lo
end

-- The mirror image across x = 0 (new tables; the source is unchanged).
function MeshPack.mirror(mesh: Mesh): Mesh
	local vertices: { Vector3 }, normals: { Vector3 }, triangles: { number } = {}, {}, {}
	for index, v in mesh.vertices do
		vertices[index] = Vector3.new(-v.X, v.Y, v.Z)
		local n = mesh.normals[index]
		normals[index] = Vector3.new(-n.X, n.Y, n.Z)
	end
	for index = 1, #mesh.triangles, 3 do
		triangles[index] = mesh.triangles[index]
		triangles[index + 1] = mesh.triangles[index + 2]
		triangles[index + 2] = mesh.triangles[index + 1]
	end
	return {
		vertices = vertices,
		normals = normals,
		colors = if mesh.colors then table.clone(mesh.colors) else nil,
		triangles = triangles,
	}
end

export type MergeItem = { mesh: Mesh, color: Color3? } -- color: for meshes without vertex colours

-- Joins meshes into one with vertex colours (traffic cars: fewer parts).
function MeshPack.merge(items: { MergeItem }): Mesh
	local vertices: { Vector3 }, normals: { Vector3 }, triangles: { number } = {}, {}, {}
	local colors: { Color3 } = {}
	for _, item in items do
		local mesh = item.mesh
		local base = #vertices
		table.move(mesh.vertices, 1, #mesh.vertices, base + 1, vertices)
		table.move(mesh.normals, 1, #mesh.normals, base + 1, normals)
		for index = 1, #mesh.vertices do
			colors[base + index] = if mesh.colors then mesh.colors[index] else (item.color or WHITE)
		end
		for _, vertex in mesh.triangles do
			table.insert(triangles, vertex + base)
		end
	end
	return { vertices = vertices, normals = normals, colors = colors, triangles = triangles }
end

-- Cuts a mesh into pieces inside the engine's per-mesh limits. Returns
-- { mesh } itself when it already fits.
function MeshPack.split(mesh: Mesh, maxTriangles: number?, maxVertices: number?, pace: Pace?): { Mesh }
	local triLimit = maxTriangles or MeshPack.MAX_MESH_TRIANGLES
	local vertLimit = math.max(maxVertices or MeshPack.MAX_MESH_VERTICES, 3)
	if #mesh.triangles / 3 <= triLimit and #mesh.vertices <= vertLimit then
		return { mesh }
	end
	local pieces: { Mesh } = {}
	local piece: Mesh? = nil
	local remap: { [number]: number } = {}
	for index = 1, #mesh.triangles, 3 do
		local current = piece
		if current == nil or #current.triangles / 3 >= triLimit or #current.vertices + 3 > vertLimit then
			current = { vertices = {}, normals = {}, colors = if mesh.colors then {} else nil, triangles = {} }
			piece = current
			remap = {}
			table.insert(pieces, current :: Mesh)
		end
		local into = current :: Mesh
		for corner = index, index + 2 do
			local vertex = mesh.triangles[corner]
			local at: number = remap[vertex] or 0
			if at == 0 then
				at = #into.vertices + 1
				remap[vertex] = at
				into.vertices[at] = mesh.vertices[vertex]
				into.normals[at] = mesh.normals[vertex]
				if into.colors and mesh.colors then
					into.colors[at] = mesh.colors[vertex]
				end
			end
			table.insert(into.triangles, at)
		end
		if pace and index % (MeshPack.PACE_STEP * 3) == 1 then
			pace()
		end
	end
	return pieces
end

export type Quad = { cframe: CFrame, width: number, height: number }

-- The frame of a flat quad part (plate, screen): LookVector = the side it is
-- seen from, UpVector = up along the surface, plus its width and height.
function MeshPack.quad(mesh: Mesh): Quad
	local normal, middle = Vector3.zero, Vector3.zero
	for _, n in mesh.normals do
		normal += n
	end
	for _, v in mesh.vertices do
		middle += v
	end
	middle /= #mesh.vertices
	normal = if normal.Magnitude > 1e-3 then normal.Unit else Vector3.zAxis
	local up = Vector3.yAxis - normal * normal.Y
	up = if up.Magnitude > 1e-3 then up.Unit else -Vector3.zAxis
	local frame = CFrame.lookAt(middle, middle + normal, up)
	local loX: number, hiX: number = math.huge, -math.huge
	local loY: number, hiY: number = math.huge, -math.huge
	for _, v in mesh.vertices do
		local p = frame:PointToObjectSpace(v)
		loX = math.min(loX, p.X)
		hiX = math.max(hiX, p.X)
		loY = math.min(loY, p.Y)
		hiY = math.max(hiY, p.Y)
	end
	return {
		cframe = frame * CFrame.new((loX + hiX) / 2, (loY + hiY) / 2, 0),
		width = hiX - loX,
		height = hiY - loY,
	}
end

--[[
	Probe: "which surface is seen looking at the car along one axis?"
	  axis  "X" | "Y" | "Z", sign  the side the eye is on (+1: from +axis)
	  at    the point looked at; its `axis` component is ignored
	The mesh is searched for the outermost triangle under that line; `point`
	and `normal` (geometric, toward the eye) are filled when one is found.
]]
export type Probe = { axis: string, sign: number, at: Vector3, point: Vector3?, normal: Vector3? }

-- Fills every probe from one pass over the mesh; keeps better hits already
-- there, so several meshes can be searched one after the other.
function MeshPack.probe(mesh: Mesh, probes: { Probe }, pace: Pace?)
	local vertices, triangles = mesh.vertices, mesh.triangles
	for index = 1, #triangles, 3 do
		local a, b, c = vertices[triangles[index]], vertices[triangles[index + 1]], vertices[triangles[index + 2]]
		local lo, hi = a:Min(b):Min(c), a:Max(b):Max(c)
		for _, probe in probes do
			local axis, p = probe.axis, probe.at
			if axis ~= "X" and (p.X < lo.X or p.X > hi.X) then
				continue
			elseif axis ~= "Y" and (p.Y < lo.Y or p.Y > hi.Y) then
				continue
			elseif axis ~= "Z" and (p.Z < lo.Z or p.Z > hi.Z) then
				continue
			end
			local ray = if axis == "X" then Vector3.xAxis elseif axis == "Y" then Vector3.yAxis else Vector3.zAxis
			local normal = (b - a):Cross(c - a)
			local facing = normal:Dot(ray)
			if math.abs(facing) < 1e-9 then
				continue
			end
			-- point of the triangle's plane on the line, then the inside test
			local hit = p + ray * ((a - p):Dot(normal) / facing)
			local s1 = (b - a):Cross(hit - a):Dot(normal)
			local s2 = (c - b):Cross(hit - b):Dot(normal)
			local s3 = (a - c):Cross(hit - c):Dot(normal)
			local slack = -1e-6 * normal:Dot(normal)
			if s1 < slack or s2 < slack or s3 < slack then
				continue
			end
			local best = probe.point
			if best == nil or (hit - best):Dot(ray) * probe.sign > 0 then
				probe.point = hit
				probe.normal = normal.Unit * (if facing * probe.sign > 0 then 1 else -1)
			end
		end
		if pace and index % (MeshPack.PACE_STEP * 3) == 1 then
			pace()
		end
	end
end

return MeshPack
