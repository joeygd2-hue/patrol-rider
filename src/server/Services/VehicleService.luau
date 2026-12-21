--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local VehicleBuilder = require(Shared.Vehicle.VehicleBuilder)
local GarageService = require(script.Parent.GarageService)
local WorldService = require(script.Parent.WorldService)

local Attr = GameConfig.VehicleAttributes

local VehicleService = {
	Priority = 30,
	Deployed = Signal.new() :: Signal.Signal<Player, Model, string>,
	Removed = Signal.new() :: Signal.Signal<Player>,
	Violation = Signal.new() :: Signal.Signal<Player, string>,
}

local vehicles: { [Player]: Model } = {}

function VehicleService.getVehicle(player: Player): Model?
	return vehicles[player]
end

function VehicleService.getVehicleId(player: Player): string?
	local model = vehicles[player]
	return if model then model:GetAttribute(Attr.VehicleId) :: string? else nil
end

-- Server-observed pose and velocity of the car the player is driving.
function VehicleService.getPose(player: Player): (CFrame?, Vector3?)
	local model = vehicles[player]
	local root = model and model.PrimaryPart
	if not root then
		return nil, nil
	end
	return root.CFrame, root.AssemblyLinearVelocity
end

-- Light stage (GameConfig.LightStage) and siren tone id of the player's car.
function VehicleService.getEmergency(player: Player): (number, string)
	local model = vehicles[player]
	if not model then
		return 0, "off"
	end
	return (model:GetAttribute(Attr.LightStage) :: number?) or 0, (model:GetAttribute(Attr.SirenTone) :: string?) or "off"
end

function VehicleService.despawn(player: Player)
	local model = vehicles[player]
	if model then
		vehicles[player] = nil
		model:Destroy()
		VehicleService.Removed:Fire(player)
	end
end

-- Spawns the player's vehicle at a spawn point. Returns ok, errorCode.
function VehicleService.deploy(player: Player, vehicleId: string, spawnId: string?): (boolean, string?)
	local def = VehicleCatalog.get(vehicleId)
	if not def then
		return false, "unknown_vehicle"
	end
	if not GarageService.ownsVehicle(player, vehicleId) then
		return false, "not_owned"
	end
	VehicleService.despawn(player)
	local loadout, plate = GarageService.getLoadout(player, vehicleId)
	local model = VehicleBuilder.build(def, loadout, { plate = plate })
	model:SetAttribute(Attr.OwnerUserId, player.UserId)
	model:SetAttribute(Attr.VehicleId, vehicleId)
	model:SetAttribute(Attr.LightStage, 0)
	model:SetAttribute(Attr.SirenTone, "off")
	model:SetAttribute(Attr.Horn, false)
	model:AddTag(GameConfig.Tags.PlayerVehicle)
	local spawn = WorldService.getSpawn(spawnId)
	model:PivotTo(spawn.cframe * CFrame.new(0, model:GetPivot().Position.Y, 0))
	model.Parent = workspace:FindFirstChild(GameConfig.Folders.Vehicles) or workspace
	local root = model.PrimaryPart
	if root then
		root:SetNetworkOwner(player)
	end
	vehicles[player] = model
	VehicleService.Deployed:Fire(player, model, vehicleId)
	return true, nil
end

function VehicleService.Init(_self: any)
	Net.handle("RequestDeploy", function(player: Player, vehicleId: string, spawnId: string?)
		return VehicleService.deploy(player, vehicleId, spawnId)
	end)
	Net.on("RequestDespawn", function(player: Player)
		VehicleService.despawn(player)
	end)
	Net.on("SetEmergency", function(player: Player, stage: number, tone: string)
		local model = vehicles[player]
		if model then
			model:SetAttribute(Attr.LightStage, stage)
			model:SetAttribute(Attr.SirenTone, if stage >= GameConfig.LightStage.Code3 then tone else "off")
		end
	end)
	Players.PlayerRemoving:Connect(VehicleService.despawn)
end

return VehicleService
