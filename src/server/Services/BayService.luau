--!strict
--[[
	BayService — the server side of the customisation bay and test drives.

	EnterBay parks the player's deployed car (VehicleService.hold) and its
	driver under the bay; the bay itself is drawn on the player's own client
	(BayController), so several players can use it at once and nobody sees
	half-chosen parts. LeaveBay puts car and driver back outside the door.
	Entering works from anywhere (menu, terminal, driving in), but not during
	a call or a pursuit.

	TestDrive deploys any catalogue car for TEST_SECONDS, one per
	TEST_COOLDOWN; afterwards the car goes away and the player's own car is
	brought back. Rank and price stay what they were. Dispatch sends no calls
	meanwhile, and duty done in a borrowed car earns nothing
	(EconomyService.setUnpaid).

	Error codes: "no_vehicle", "on_call", "no_bay", "in_bay", "cooldown" and
	those of VehicleService.deploy.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Core.Net)
local BaySpot = require(Shared.Garage.BaySpot)
local PackLibrary = require(Shared.Vehicle.Mesh.PackLibrary)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local DataService = require(script.Parent.DataService)
local DispatchService = require(script.Parent.DispatchService)
local EconomyService = require(script.Parent.EconomyService)
local IncidentService = require(script.Parent.IncidentService)
local VehicleService = require(script.Parent.VehicleService)

local BayService = { Priority = 60 }

BayService.TEST_SECONDS = 90
BayService.TEST_COOLDOWN = 60 -- after a test drive ends

local anchored: { [Player]: BasePart } = {} -- root parts of parked characters
local testUntil: { [Player]: number } = {} -- os.clock when the next test may start
local testing: { [Player]: Model } = {}

local function freeCharacter(player: Player)
	local root = anchored[player]
	anchored[player] = nil
	if root and root.Parent then
		root.Anchored = false
	end
end

-- Parks the player's car for the bay. Returns ok, errorCode?.
function BayService.enter(player: Player): (boolean, string?)
	local spot = BaySpot.get()
	if not spot then
		return false, "no_bay"
	elseif not VehicleService.getVehicle(player) or testing[player] then
		return false, "no_vehicle"
	elseif IncidentService.getActiveFor(player) then
		return false, "on_call"
	elseif VehicleService.isHeld(player) then
		return true, nil
	end
	local parked = spot * CFrame.new(0, -BaySpot.PARK_DEPTH, 0)
	if not VehicleService.hold(player, parked) then
		return false, "no_vehicle"
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and root and root:IsA("BasePart") then
		root.Anchored = true
		character:PivotTo(parked * CFrame.new(9, 0, 0))
		anchored[player] = root
	end
	return true, nil
end

-- Puts a parked car and its driver back on the apron.
function BayService.leave(player: Player)
	if not VehicleService.isHeld(player) then
		return
	end
	freeCharacter(player)
	local spot = BaySpot.get()
	if not spot or not VehicleService.release(player, BaySpot.exit(spot)) then
		VehicleService.despawn(player)
	end
end

local function endTest(player: Player)
	testing[player] = nil
	EconomyService.setUnpaid(player, nil)
end

-- Starts a timed drive. Yields like a deploy. Returns ok and the seconds.
function BayService.testDrive(player: Player, vehicleId: string): (boolean, any)
	if IncidentService.getActiveFor(player) then
		return false, "on_call"
	elseif os.clock() < (testUntil[player] or 0) then
		return false, "cooldown"
	elseif VehicleCatalog.get(vehicleId) and not PackLibrary.modelled(vehicleId) then
		return false, "coming_soon"
	end
	freeCharacter(player)
	local seconds = BayService.TEST_SECONDS
	testUntil[player] = os.clock() + seconds + BayService.TEST_COOLDOWN
	local ok, code = VehicleService.deploy(player, vehicleId, nil, true)
	local model = VehicleService.getVehicle(player)
	if not ok or not model then
		testUntil[player] = nil
		return false, code
	end
	model:SetAttribute("TestDrive", true)
	testing[player] = model
	EconomyService.setUnpaid(player, "Test drive: no pay")
	DispatchService.setStatus(player, "Busy", seconds)
	task.delay(seconds, function()
		if testing[player] ~= model then
			return
		end
		endTest(player)
		if VehicleService.getVehicle(player) == model then
			local profile = DataService.getProfile(player)
			VehicleService.despawn(player)
			Net.send(player, "Notify", { kind = "info", title = "Test drive over" })
			if profile and player.Parent then
				VehicleService.deploy(player, profile.activeVehicle, nil)
			end
		end
	end)
	return true, seconds
end

function BayService.Init(_self: any)
	Net.handle("EnterBay", BayService.enter)
	Net.handle("TestDrive", BayService.testDrive)
	Net.on("LeaveBay", BayService.leave)
	VehicleService.Removed:Connect(function(player: Player)
		endTest(player)
		freeCharacter(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		endTest(player)
		testUntil[player] = nil
		anchored[player] = nil
	end)
end

return BayService
