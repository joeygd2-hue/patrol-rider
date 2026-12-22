--!strict
--[[
	TuningService — performance parts and style options on the server.

	Remotes: PurchaseTuning (buys and fits a stage), SetTuning (fits owned
	stages), SetStyle (Config/VehicleStyle values, kits checked). Handlers
	answer (true) or (false, errorCode): "no_profile", "not_owned",
	"unknown_part", "owned", "insufficient_funds". A stage includes the ones
	below it; stage 4 is free once the car has the miles (Tuning.EARN_MILES).
	Credits only: no game pass or product is read here.

	The deployed car follows at once: any garage change (GarageService.Changed)
	re-dresses it and rewrites its Tune_<category> attributes. Underglow is a
	department-rules matter: lit only off duty, i.e. with the emergency lights
	off and no call or pursuit running; checked every GLOW_INTERVAL seconds.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tuning = require(Shared.Config.Tuning)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local VehicleStyle = require(Shared.Config.VehicleStyle)
local Net = require(Shared.Core.Net)
local StyleApply = require(Shared.Vehicle.StyleApply)
local AnalyticsService = require(script.Parent.AnalyticsService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local GarageService = require(script.Parent.GarageService)
local IncidentService = require(script.Parent.IncidentService)
local VehicleService = require(script.Parent.VehicleService)

local TuningService = { Priority = 60 }

TuningService.GLOW_INTERVAL = 0.5 -- seconds

local glowing: { [Player]: { model: Model, on: boolean } } = {}
local timer = 0

-- Buys `stage` of a category for an owned car and fits it.
function TuningService.purchase(
	player: Player,
	vehicleId: string,
	categoryId: string,
	stage: number
): (boolean, string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	local def = VehicleCatalog.get(vehicleId)
	local owned = profile.vehicles[vehicleId]
	if not def or not owned then
		return false, "not_owned"
	end
	if not Tuning.get(categoryId) or stage < 1 or stage > Tuning.MAX_STAGE or stage % 1 ~= 0 then
		return false, "unknown_part"
	end
	if (owned.parts[categoryId] or 0) >= stage then
		return false, "owned"
	end
	local earned = Tuning.earned(categoryId, stage, owned.odometer)
	local price = if earned then 0 else Tuning.price(categoryId, stage, def.tier)
	local sku = string.format("%s_%d", categoryId, stage)
	local code = EconomyService.purchase(player, price, "tuning", sku, function(target)
		local car = target.vehicles[vehicleId]
		car.parts[categoryId] = stage
		car.tuning[categoryId] = stage
	end)
	if code then
		return false, code
	end
	AnalyticsService.custom(player, "TuningFitted", price, { vehicle = vehicleId, part = sku })
	GarageService.Changed:Fire(player, vehicleId)
	return true, nil
end

-- Fits owned stages. Categories left out go back to stock; a stage above
-- the owned one is lowered to it.
function TuningService.fit(player: Player, vehicleId: string, stages: Tuning.Stages): (boolean, string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	if not profile.vehicles[vehicleId] then
		return false, "not_owned"
	end
	DataService.update(player, function(target)
		local car = target.vehicles[vehicleId]
		local fitted: Tuning.Stages = {}
		for id, stage in Tuning.sanitize(stages) do
			local best = math.min(stage, car.parts[id] or 0)
			if best > 0 then
				fitted[id] = best
			end
		end
		car.tuning = fitted
	end)
	GarageService.Changed:Fire(player, vehicleId)
	return true, nil
end

-- Saves the style of an owned car (values of kits not owned are dropped).
function TuningService.setStyle(player: Player, vehicleId: string, style: { [string]: string }): (boolean, string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	if not profile.vehicles[vehicleId] then
		return false, "not_owned"
	end
	DataService.update(player, function(target)
		target.vehicles[vehicleId].style = VehicleStyle.sanitize(style, function(kitId: string): boolean
			return target.items[kitId] == true
		end)
	end)
	GarageService.Changed:Fire(player, vehicleId)
	return true, nil
end

-- Brings the deployed car up to date when the change was made to it.
local function refresh(player: Player, vehicleId: string)
	local model = VehicleService.getVehicle(player)
	local def = VehicleCatalog.get(vehicleId)
	if not model or not def or VehicleService.getVehicleId(player) ~= vehicleId then
		return
	end
	local loadout = GarageService.getLoadout(player, vehicleId)
	StyleApply.dress(
		model,
		def,
		loadout,
		GarageService.getStyle(player, vehicleId),
		GarageService.getTuning(player, vehicleId)
	)
	glowing[player] = nil
end

-- True when department rules allow underglow: emergency lights off, no call.
function TuningService.isOffDuty(player: Player): boolean
	local stage = VehicleService.getEmergency(player)
	return stage == 0 and IncidentService.getActiveFor(player) == nil
end

-- Follows the duty state of every car with underglow.
function TuningService.step(dt: number)
	timer += dt
	if timer < TuningService.GLOW_INTERVAL then
		return
	end
	timer = 0
	for player, entry in glowing do
		if VehicleService.getVehicle(player) ~= entry.model then
			glowing[player] = nil
		end
	end
	for _, player in game:GetService("Players"):GetPlayers() do
		local model = VehicleService.getVehicle(player)
		if model and model:GetAttribute("Underglow") == true then
			local on = TuningService.isOffDuty(player)
			local entry = glowing[player]
			if not entry or entry.on ~= on then
				glowing[player] = { model = model, on = on }
				StyleApply.setUnderglow(model, on)
			end
		end
	end
end

function TuningService.Init(_self: any)
	Net.handle("PurchaseTuning", TuningService.purchase)
	Net.handle("SetTuning", TuningService.fit)
	Net.handle("SetStyle", TuningService.setStyle)
	GarageService.Changed:Connect(refresh)
end

function TuningService.Start(_self: any)
	RunService.Heartbeat:Connect(TuningService.step)
end

return TuningService
