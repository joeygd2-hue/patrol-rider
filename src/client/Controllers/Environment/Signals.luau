--!strict
--[[
	Signals — traffic-light lamps (models tagged TrafficLight with attributes
	SignalId / SignalGroup) follow RoadGraph:signalState(id, group, server
	time), a pure function of server time, so every client agrees.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldConfig = require(Shared.Config.WorldConfig)
local WorldData = require(Shared.World.WorldData)

type SignalLight = { model: Instance, signalId: number, group: number, lamps: { [string]: BasePart }, shown: string? }

local LAMP_ON: { [string]: string } = { green = "Green", yellow = "Yellow", red = "Red" }

local Signals = {}

local signalLights: { [Instance]: SignalLight } = {}

local function apply(light: SignalLight, state: string)
	if light.shown == state then
		return
	end
	light.shown = state
	local active = LAMP_ON[state]
	for name, lamp in light.lamps do
		local look = WorldConfig.SignalLamps[name]
		local on = name == active
		lamp.Color = if on then look.on else look.off
		lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

function Signals.track(model: Instance)
	local signalId = model:GetAttribute("SignalId")
	local group = model:GetAttribute("SignalGroup")
	if typeof(signalId) ~= "number" or typeof(group) ~= "number" then
		return
	end
	local lamps: { [string]: BasePart } = {}
	for _, name in { "Red", "Yellow", "Green" } do
		local lamp = model:FindFirstChild(name)
		if lamp and lamp:IsA("BasePart") then
			lamps[name] = lamp
		end
	end
	local light: SignalLight = { model = model, signalId = signalId, group = group, lamps = lamps, shown = nil }
	signalLights[model] = light
	local graph = WorldData.get().graph
	apply(light, graph:signalState(signalId, group, workspace:GetServerTimeNow()))
end

function Signals.untrack(model: Instance)
	signalLights[model] = nil
end

-- Shows every tracked light's state at server time `now`.
function Signals.update(now: number)
	local graph = WorldData.get().graph
	for model, light in signalLights do
		if model.Parent == nil then
			continue
		end
		apply(light, graph:signalState(light.signalId, light.group, now))
	end
end

return Signals
