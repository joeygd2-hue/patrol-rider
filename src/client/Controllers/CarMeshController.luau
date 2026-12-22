--!strict
--[[
	CarMeshController — dresses every player-style car in its mesh pack.

	VehicleBuilder tags each car it builds (`VehicleModel`) and names its
	catalog id (`CarId`) and loadout (`Loadout`) in attributes; that covers
	deployed cars of all players, the garage preview and thumbnails and the
	menu car. For ids with a pack in Shared/CarMeshes this controller asks
	MeshFactory for the meshes (own car first) and puts a CarRig on the model
	when they are ready. Until then, and whenever anything fails, the
	part-built car stays visible.

	Distance levels are re-checked every LOD_INTERVAL seconds with a margin so
	a car at a boundary does not flicker. An uploaded template
	(Assets.vehicles.<id>, attribute BodySource "mesh") wins: such cars are
	left alone. Everything here is local to this client.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Core.Log)
local VehicleBuilder = require(Shared.Vehicle.VehicleBuilder)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local CarRig = require(script.Parent.Parent.CarMesh.CarRig)
local Equipment = require(script.Parent.Parent.CarMesh.Equipment)
local MeshFactory = require(script.Parent.Parent.CarMesh.MeshFactory)
local VehicleController = require(script.Parent.VehicleController)

local CarMeshController = { Priority = 50 }

CarMeshController.NEAR = 160 -- studs: interior, discs, calipers
CarMeshController.FAR = 900 -- studs: beyond this the part-built car is drawn
CarMeshController.MARGIN = 0.1 -- share of a distance a car must pass before it switches back
CarMeshController.LOD_INTERVAL = 0.25 -- seconds
-- Build order of packs: deployed cars, the big garage/menu car, thumbnails.
CarMeshController.PRIORITY = { own = 4, equipment = 3.5, deployed = 3, display = 2, thumbnail = 1 }
CarMeshController.THUMBNAIL_HEIGHT = 260 -- pixels: smaller viewports are thumbnails

local log = Log.scope("CarMeshes")

type Entry = {
	model: Model,
	id: string,
	display: boolean,
	rig: CarRig.CarRig?,
	dirty: boolean,
	connections: { RBXScriptConnection },
}

local entries: { [Model]: Entry } = {}
local lodTimer = 0
local kit: MeshFactory.Set? = nil -- police equipment, shared by all cars
local kitAsked = false

local function priorityOf(model: Model): number
	local order = CarMeshController.PRIORITY
	if model:GetAttribute("Backdrop") == true then
		return order.thumbnail
	elseif model:GetAttribute("Display") == true then
		local viewport = model:FindFirstAncestorWhichIsA("ViewportFrame")
		if viewport and viewport.AbsoluteSize.Y < CarMeshController.THUMBNAIL_HEIGHT then
			return order.thumbnail
		end
		return order.display
	end
	return if model == VehicleController.getModel() then order.own else order.deployed
end

local function levelFor(entry: Entry, eye: Vector3?): string
	local root = entry.model.PrimaryPart
	if entry.display or not eye or not root or entry.model == VehicleController.getModel() then
		return "near"
	end
	local distance = (root.CFrame.Position - eye).Magnitude
	local current = entry.rig and entry.rig.level or "off"
	local slack = 1 + CarMeshController.MARGIN
	local near = CarMeshController.NEAR * (if current == "near" then slack else 1)
	local far = CarMeshController.FAR * (if current == "off" then 1 else slack)
	return if distance <= near then "near" elseif distance <= far then "mid" else "off"
end

local function eyePosition(): Vector3?
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else nil
end

-- Runs a rig operation; a failure removes the rig so the part-built car shows.
local function guarded(entry: Entry, what: string, action: () -> ())
	local ok, problem = pcall(action)
	if not ok then
		log.warn("mesh car %s: %s failed, showing the part-built car: %s", entry.id, what, tostring(problem))
		local rig = entry.rig
		entry.rig = nil
		if rig then
			pcall(rig.destroy, rig)
		end
	end
end

-- Asks for the equipment pack once; cars dressed before it arrives change over.
local function wantKit()
	if kitAsked then
		return
	end
	kitAsked = true
	MeshFactory.request(Equipment.PACK, CarMeshController.PRIORITY.equipment, function(set: MeshFactory.Set)
		kit = set
		for _, entry in entries do
			guarded(entry, "equipment", function()
				if entry.rig then
					entry.rig:setKit(set)
				end
			end)
		end
	end)
end

local function dress(entry: Entry, set: MeshFactory.Set)
	if entries[entry.model] ~= entry or entry.rig then
		return
	end
	local def = VehicleCatalog.get(entry.id)
	if not def then
		return
	end
	guarded(entry, "dressing", function()
		local rig = CarRig.new(entry.model, set, def)
		if rig then
			entry.rig = rig
			if kit then
				rig:setKit(kit)
			end
			rig:setLevel(levelFor(entry, eyePosition()))
		end
	end)
end

local function untrack(instance: Instance)
	local entry = entries[instance :: Model]
	if not entry then
		return
	end
	entries[instance :: Model] = nil
	for _, connection in entry.connections do
		connection:Disconnect()
	end
	local rig = entry.rig
	if rig then
		pcall(rig.destroy, rig)
	end
end

local function track(instance: Instance)
	if not instance:IsA("Model") or entries[instance] then
		return
	end
	local id = instance:GetAttribute("CarId")
	if type(id) ~= "string" or instance:GetAttribute("BodySource") == "mesh" or not MeshFactory.has(id) then
		return
	end
	local entry: Entry = {
		model = instance,
		id = id,
		display = instance:GetAttribute("Display") == true,
		rig = nil,
		dirty = false,
		connections = {},
	}
	entries[instance] = entry
	-- applyLoadout writes `Loadout` last; replicated parts may still arrive
	-- after it, so both mark the car and the next frame refreshes once
	for _, attribute in { "Loadout", "Dressed" } do
		table.insert(
			entry.connections,
			instance:GetAttributeChangedSignal(attribute):Connect(function()
				if entry.display and entry.rig then
					guarded(entry, "loadout", function()
						local rig = entry.rig
						if rig then
							rig:refresh()
						end
					end)
				else
					entry.dirty = true
				end
			end)
		)
	end
	table.insert(
		entry.connections,
		instance.DescendantAdded:Connect(function(added: Instance)
			local rig = entry.rig
			if rig and added:IsA("BasePart") and not rig.own[added] then
				entry.dirty = true
			end
		end)
	)
	MeshFactory.request(id, priorityOf(instance), function(set: MeshFactory.Set)
		dress(entry, set)
	end)
	wantKit()
end

-- True while the modelled body of a car is still on its way.
function CarMeshController.isPending(model: Model): boolean
	local entry = entries[model]
	local id = if entry then entry.id else model:GetAttribute("CarId") -- built this frame, not tracked yet
	if type(id) ~= "string" or model:GetAttribute("BodySource") == "mesh" or (entry and entry.rig) then
		return false
	end
	return MeshFactory.get(id) == nil and MeshFactory.has(id)
end

-- Per-frame work: refreshes, calipers, distance levels. Never yields.
function CarMeshController.update(dt: number)
	lodTimer -= dt
	local checkLevels = lodTimer <= 0
	if checkLevels then
		lodTimer = CarMeshController.LOD_INTERVAL
	end
	local eye = eyePosition()
	for _, entry in entries do
		local rig = entry.rig
		if not rig or (not entry.dirty and not checkLevels and rig.level ~= "near") then
			continue
		end
		guarded(entry, "update", function()
			if entry.dirty then
				entry.dirty = false
				rig:refresh()
			end
			if checkLevels then
				rig:setLevel(levelFor(entry, eye))
			end
			rig:step()
		end)
	end
end

-- The rig on a model, nil while it is part-built (tests, CockpitController).
function CarMeshController.get(model: Model): CarRig.CarRig?
	local entry = entries[model]
	return entry and entry.rig
end

-- Cars tracked and cars wearing meshes (diagnostics).
function CarMeshController.getStats(): { tracked: number, dressed: number }
	local tracked, dressed = 0, 0
	for _, entry in entries do
		tracked += 1
		if entry.rig then
			dressed += 1
		end
	end
	return { tracked = tracked, dressed = dressed }
end

function CarMeshController.Init(_self: any) end

function CarMeshController.Start(_self: any)
	local tag = VehicleBuilder.MODEL_TAG
	CollectionService:GetInstanceAddedSignal(tag):Connect(track)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(untrack)
	for _, instance in CollectionService:GetTagged(tag) do
		track(instance)
	end
	-- after the wheel welds are written (VehicleController, RemoteVehicleController)
	RunService:BindToRenderStep("PatrolriderCarMeshes", Enum.RenderPriority.Camera.Value + 5, function(dt: number)
		CarMeshController.update(dt)
	end)
end

return CarMeshController
