--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Customization = require(Shared.Config.Customization)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Types = require(Shared.Types)
local DataService = require(script.Parent.DataService)

local GarageService = {}

function GarageService.ownsVehicle(player: Player, vehicleId: string): boolean
	local profile = DataService.getProfile(player)
	return profile ~= nil and profile.vehicles[vehicleId] ~= nil
end

-- The sanitized loadout and plate text the player has saved for a vehicle.
function GarageService.getLoadout(player: Player, vehicleId: string): (Types.Loadout, string)
	local def = VehicleCatalog.get(vehicleId)
	local profile = DataService.getProfile(player)
	if not def or not profile then
		return {}, ""
	end
	local owned = profile.vehicles[vehicleId]
	if not owned then
		return Customization.defaultLoadout(def), ""
	end
	local loadout = Customization.sanitize(def, owned.loadout, function(itemId: string): boolean
		return profile.items[itemId] == true
	end)
	return loadout, owned.plate
end

return GarageService
