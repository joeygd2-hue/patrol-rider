--!strict
--[[
	ParkedMeshes — mesh versions of the parked cars in the scenery.

	`template(plain, spec)` is the hook World/Dressing/Instancer calls for its
	nearest parked cars (`Instancer.meshCar`): it returns a new model with the
	part-built car's collider and the meshes of the traffic pack, or nil while
	the pack is missing or still being built (it asks for it, and the next
	pass tries again). Never yields.

	A parked patrol car uses the pack `civ_police`: white doors, and the two
	roof lights of the part-built one moved onto its light bar.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CivilianVehicles = require(Shared.Config.CivilianVehicles)
local Pieces = require(Shared.World.Dressing.Pieces)
local MeshFactory = require(script.Parent.MeshFactory)
local TrafficMeshes = require(script.Parent.TrafficMeshes)

local ParkedMeshes = {}

ParkedMeshes.PRIORITY = 1 -- after everything that moves
ParkedMeshes.POLICE = MeshFactory.TRAFFIC_PREFIX .. "police"

local BLACK = Color3.fromRGB(20, 21, 24)
local WHITE = Color3.fromRGB(236, 237, 240)
local BAR = Vector3.new(1.95, 0.32, 0.95) -- one half of the light bar

local function policeRoof(model: Model, pivot: CFrame, mount: Vector3?)
	local at = mount or Vector3.new(0, 5.4, 0)
	for side, name in { [-1] = "L1", [1] = "R1" } do
		local module = model:FindFirstChild(name)
		if module and module:IsA("BasePart") then
			module.Size = BAR
			module.CFrame = pivot * CFrame.new(at + Vector3.new(side * (BAR.X / 2 + 0.02), BAR.Y / 2 + 0.16, 0))
		end
	end
	local base = Instance.new("Part")
	base.Name = "LightbarBase"
	base.Size = Vector3.new(BAR.X * 2 + 0.2, 0.14, BAR.Z + 0.1)
	base.CFrame = pivot * CFrame.new(at + Vector3.new(0, 0.09, 0))
	base.Color = Color3.fromRGB(26, 27, 30)
	base.Material = Enum.Material.SmoothPlastic
	base.Anchored = true
	base.CanCollide = false
	base.CanQuery = false
	base.CanTouch = false
	base.Parent = model
end

function ParkedMeshes.template(plain: Model, spec: Pieces.CarSpec): Model?
	local id = if spec.police then ParkedMeshes.POLICE else MeshFactory.TRAFFIC_PREFIX .. spec.body
	local set = MeshFactory.get(id)
	if not set then
		if MeshFactory.has(id) then
			MeshFactory.request(id, ParkedMeshes.PRIORITY, function() end)
		end
		return nil
	end
	local model = plain:Clone()
	local collider = model.PrimaryPart
	if not collider then
		return nil
	end
	local pivot = model:GetPivot()
	for _, child in model:GetChildren() do
		local roofLight = spec.police and (child.Name == "L1" or child.Name == "R1")
		if child ~= collider and not roofLight then
			child:Destroy()
		end
	end
	collider.Transparency = 1
	collider.CastShadow = false
	local paint = CivilianVehicles.colors[spec.color]
	local color = if spec.police then BLACK elseif paint then paint.color else WHITE
	local variant = TrafficMeshes.dress(set, color, "", collider, pivot:ToObjectSpace(collider.CFrame))
	for index, part in variant.parts do
		if part ~= collider then
			part.CFrame = pivot * variant.offsets[index]
			if part.Name == "Body_door" and spec.police then
				part.Color = WHITE
			end
			if part.Name == "Body" then
				part.Name = "Shell" -- "Body" is the collider
			end
			for _, child in part:GetChildren() do
				if child:IsA("SurfaceGui") then
					child:Destroy()
				end
			end
			part.Parent = model
		end
	end
	if spec.police then
		policeRoof(model, pivot, set.empties.LightbarMount)
	end
	return model
end

return ParkedMeshes
