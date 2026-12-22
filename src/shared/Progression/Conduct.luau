--!strict
--[[
	Conduct — the 0..100 score that keeps the fantasy on the right side
	(GAME_DESIGN §6). It rises with clean arrests and warnings, falls with
	civilian collisions, and maps to a tier that gives a small duty-pay bonus
	(Rewards.conductTier). Pure; the deltas are in Config/Economy.
]]

local Economy = require(script.Parent.Parent.Config.Economy)

local Conduct = {}

local deltas = Economy.Conduct.deltas :: { [string]: number }

-- Clamps any number into the valid Conduct range (NaN becomes the starting value).
function Conduct.clamp(conduct: number): number
	if conduct ~= conduct then
		return Economy.StartingConduct
	end
	return math.clamp(conduct, Economy.Conduct.min, Economy.Conduct.max)
end

-- The Conduct change a progress event causes (0 for events that do not matter).
-- `amount` multiplies it (two civilian hits reported at once count twice).
-- A "stop" is a warning when context.outcome == "warning" or context.warning == true.
function Conduct.delta(eventName: string, amount: number?, context: { [string]: any }?): number
	local key = eventName
	if eventName == "stop" then
		local warned = context ~= nil and (context.outcome == "warning" or context.warning == true)
		key = if warned then "stop_warning" else "stop_citation"
	end
	local delta = deltas[key]
	if not delta then
		return 0
	end
	local count = amount or 1
	if count ~= count or count <= 0 then
		return 0
	end
	return delta * math.min(count, 10)
end

-- New Conduct after an event.
function Conduct.apply(conduct: number, eventName: string, amount: number?, context: { [string]: any }?): number
	return Conduct.clamp(Conduct.clamp(conduct) + Conduct.delta(eventName, amount, context))
end

return Conduct
