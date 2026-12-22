--!strict
--[[
	CarPicture — ready-made pictures of the police cars for lists.

	The pictures (Shared/CarPictures, rendered offline from the very meshes the
	game shows: tools/vehicle/pictures) are drawn into EditableImages, so they
	need no upload and appear at once, where a live 3D model would first have
	to build its meshes for seconds and keep them in memory.

		CarPicture.has(id)            a picture exists and images work here
		CarPicture.apply(label, id)   puts it on an ImageLabel; false when it
		                              cannot be shown (the caller keeps its model)
		CarPicture.decode(data)       RGBA bytes of a picture module. Pure.

	Each picture is decoded once and shared by every label. Where the engine
	refuses images (setting "Allow Mesh / Image APIs" off, memory budget used
	up) this is logged once and callers fall back to 3D models.
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Core.Log)
local MeshPack = require(Shared.Vehicle.Mesh.MeshPack)

export type Picture = { version: number, width: number, height: number, palette: string, pixels: string }

local CarPicture = {}

CarPicture.VERSION = 1
CarPicture.FOLDER = "CarPictures"
CarPicture.stopped = nil :: string? -- why no more pictures are made

local log = Log.scope("CarPictures")
local contents: { [string]: any } = {}
local images: { any } = {} -- keeps the EditableImages alive

local function moduleOf(id: string): ModuleScript?
	local folder = Shared:FindFirstChild(CarPicture.FOLDER)
	local found = folder and folder:FindFirstChild(id)
	return if found and found:IsA("ModuleScript") then found else nil
end

-- RGBA bytes, row by row. Throws on a damaged picture. Pure.
function CarPicture.decode(data: Picture): buffer
	if data.version ~= CarPicture.VERSION then
		error("unsupported picture version " .. tostring(data.version), 2)
	end
	local palette = MeshPack.base64(data.palette)
	local pixels = MeshPack.base64(data.pixels)
	local out = buffer.create(data.width * data.height * 4) -- starts clear
	local colours = buffer.len(palette) // 4
	local at, read, last = 0, 0, buffer.len(pixels)
	while read < last do
		local index = buffer.readu8(pixels, read)
		if index == 0 then
			at += buffer.readu8(pixels, read + 1) * 4
			read += 2
		else
			if index > colours then
				error("colour outside the palette", 2)
			end
			buffer.writeu32(out, at, buffer.readu32(palette, index * 4 - 4))
			at += 4
			read += 1
		end
	end
	if at ~= buffer.len(out) then
		error("picture has the wrong size", 2)
	end
	return out
end

function CarPicture.has(id: string): boolean
	return CarPicture.stopped == nil and moduleOf(id) ~= nil
end

-- The picture as image content, nil when it cannot be made.
local function contentOf(id: string): any
	local module = moduleOf(id)
	if contents[id] or not module or CarPicture.stopped then
		return contents[id]
	end
	local ok, problem = pcall(function()
		local data: Picture = (require)(module) :: any
		local size = Vector2.new(data.width, data.height)
		local image = (AssetService :: any):CreateEditableImage({ Size = size })
		if not image then
			error("the memory budget for images is used up", 0)
		end
		image:WritePixelsBuffer(Vector2.zero, size, CarPicture.decode(data))
		table.insert(images, image)
		contents[id] = (Content :: any).fromObject(image)
	end)
	if not ok then
		CarPicture.stopped = tostring(problem)
		log.warn("car pictures are off, lists show 3D models (stopped at %s): %s", id, tostring(problem))
	end
	return contents[id]
end

function CarPicture.apply(label: ImageLabel, id: string): boolean
	local content = contentOf(id)
	if not content then
		return false
	end
	return (pcall(function()
		(label :: any).ImageContent = content
	end))
end

return CarPicture
