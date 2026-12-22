--!strict
--[[
	HighwayController — the client side of the highway run: keeps the state the
	server sends (points, speed, closeness, combo), reports the player's own
	hits while a run is on (traffic hits are reported by TrafficController) and
	announces the result. Decides nothing; HudController draws the strip.

		HighwayController.getRun(): HighwayRun.View?   nil when no run is on
		HighwayController.Passed: Signal<points, precision>
		HighwayController.Ended: Signal<Result>
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HighwayRun = require(Shared.Highway.HighwayRun)
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local AudioController = require(script.Parent.AudioController)
local VehicleController = require(script.Parent.VehicleController)

export type Result = {
	crashed: boolean,
	shown: boolean, -- false: too short to mention
	points: number,
	passes: number,
	credits: number,
	best: boolean, -- the player's best run so far
}

local HighwayController = {
	Passed = Signal.new() :: Signal.Signal<number, boolean>,
	Ended = Signal.new() :: Signal.Signal<Result>,
}

local STALE_SECONDS = 2 -- no news for this long: the run is over
local CONTACT_SPEED = 12 -- studs/s of impact worth reporting
local CONTACT_GAP = 0.6 -- seconds between reports

local run: HighwayRun.View? = nil
local heardAt = -math.huge
local lastContactAt = -math.huge

function HighwayController.getRun(): HighwayRun.View?
	if run and os.clock() - heardAt > STALE_SECONDS then
		run = nil
	end
	return run
end

local function onImpact(relativeSpeed: number, _position: Vector3)
	local time = os.clock()
	if HighwayController.getRun() and relativeSpeed >= CONTACT_SPEED and time - lastContactAt >= CONTACT_GAP then
		lastContactAt = time
		Net.fire("ReportContact", "world", nil, math.min(relativeSpeed, 1000))
	end
end

function HighwayController.Init(_self: any)
	Net.on("HighwayRun", function(state: HighwayRun.View?)
		run = state
		heardAt = os.clock()
	end)
	Net.on("HighwayPass", function(points: number, precision: boolean)
		AudioController.playUi("combo")
		HighwayController.Passed:Fire(points, precision)
	end)
	Net.on("HighwayEnd", function(result: Result)
		run = nil
		if result.shown then
			AudioController.playUi(if result.crashed then "error" else "reward")
		end
		HighwayController.Ended:Fire(result)
	end)
end

function HighwayController.Start(_self: any)
	VehicleController.Impact:Connect(onImpact)
	VehicleController.Exited:Connect(function()
		run = nil
	end)
end

return HighwayController
