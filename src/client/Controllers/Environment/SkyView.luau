--!strict
--[[
	SkyView — the clock and weather this client shows: the player's pick
	(setting "sky", World/SkyChoice) or the live day. Everything on the client
	that asks "what time is it" for its looks asks here, not Environment.

	In Studio a pinned clock or weather (GameConfig.DebugAttributes) wins over
	the pick, so test pictures show what was pinned.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Environment = require(Shared.World.Environment)
local GameConfig = require(Shared.Config.GameConfig)
local SkyChoice = require(Shared.World.SkyChoice)

local ProfileController = require(script.Parent.Parent.ProfileController)

local IS_STUDIO = RunService:IsStudio()
local PINS = GameConfig.DebugAttributes

local SkyView = {}

-- The pick in force: "live" follows the server.
function SkyView.choice(): string
	if IS_STUDIO and (workspace:GetAttribute(PINS.Clock) ~= nil or workspace:GetAttribute(PINS.Weather) ~= nil) then
		return "live"
	end
	return ProfileController.getSetting("sky")
end

-- Clock (hours) shown at server time `now`.
function SkyView.clock(now: number): number
	return SkyChoice.clock(SkyView.choice(), Environment.clockAt(now))
end

function SkyView.isNight(now: number): boolean
	return Environment.isNight(SkyView.clock(now))
end

-- Writes the lighting preset shown at server time `now` into `out`.
function SkyView.lightingInto(out: Environment.LightingPreset, now: number)
	local state = workspace:GetAttribute("Weather")
	SkyChoice.into(out, SkyView.choice(), Environment.clockAt(now), if type(state) == "string" then state else "clear")
end

return SkyView
