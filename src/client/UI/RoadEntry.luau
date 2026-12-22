--!strict
--[[
	RoadEntry — from a menu onto the road without seeing how it is done: the
	screen goes black while the server puts the car on its bay and the player
	in the seat, and opens again behind the car, with the place and the time
	of day for a few seconds.

		RoadEntry.go(request, arrive): (boolean, any)
			request()  asks the server; returns ok, detail
			arrive()   closes the menus (called behind black, only on success)
		Yields. When the request fails the menu comes back as it was.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldConfig = require(Shared.Config.WorldConfig)

local Controllers = script.Parent.Parent:WaitForChild("Controllers")
local VehicleController = require(Controllers.VehicleController)
local Transition = require(script.Parent.Transition)

local RoadEntry = {}

RoadEntry.SEAT_TIMEOUT = 6 -- seconds to wait behind black for the player to sit in the car
RoadEntry.SETTLE = 0.4 -- seconds behind black for the car and the chase camera to settle

-- "9:42 PM" for a clock time in hours. Pure.
function RoadEntry.clock(hours: number): string
	local minutes = math.floor(hours * 60) % 1440
	local hour = math.floor(minutes / 60)
	return string.format("%d:%02d %s", (hour + 11) % 12 + 1, minutes % 60, if hour < 12 then "AM" else "PM")
end

function RoadEntry.go(request: () -> (boolean, any), arrive: () -> ()): (boolean, any)
	local dark = false
	task.spawn(function()
		Transition.cover()
		dark = true
	end)
	local ok, detail = request()
	while not dark do
		task.wait()
	end
	if not ok then
		Transition.reveal()
		return false, detail
	end
	arrive()
	local waited = 0
	while not VehicleController.getModel() and waited < RoadEntry.SEAT_TIMEOUT do
		waited += task.wait(0.05)
	end
	task.wait(RoadEntry.SETTLE)
	Transition.reveal(WorldConfig.Staging.name, RoadEntry.clock(Lighting.ClockTime))
	return true, detail
end

return RoadEntry
