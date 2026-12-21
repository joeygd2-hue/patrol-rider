--!strict
--[[
	PursuitPressure — how much "Pressure" officers put on a suspect. Helper
	of PursuitLogic; pure.

	An officer presses when they hold the pressure zone: line of sight, close
	behind or alongside, and roughly matching the suspect's speed. Sitting
	far back, flying past and blocking from far ahead all count as nothing.
	More officers press harder, with diminishing returns.
]]

local PursuitTypes = require(script.Parent.PursuitTypes)

type Config = PursuitTypes.Config

-- One presser: an officer id (0 = the AI unit), its weight and, after
-- team(), the share of the team total it accounts for.
export type Entry = { id: number, weight: number, share: number }

local PursuitPressure = {}

-- 1 up to `near`, falling linearly to `floor` at `far`.
local function band(value: number, near: number, far: number, floor: number): number
	if value <= near then
		return 1
	end
	if far <= near then
		return floor
	end
	return 1 - (1 - floor) * math.clamp((value - near) / (far - near), 0, 1)
end

-- Pressure weight 0..1 of one officer. `along` > 0 means behind the suspect.
function PursuitPressure.weight(
	config: Config,
	along: number,
	lateral: number,
	relativeSpeed: number,
	lineOfSight: boolean
): number
	local zone = config.Pressure
	if not lineOfSight then
		return 0
	end
	if along > zone.behindMax or along < -zone.aheadMax then
		return 0
	end
	local side = math.abs(lateral)
	if side > zone.lateralMax then
		return 0
	end
	local speedGap = math.abs(relativeSpeed)
	if speedGap > zone.speedMargin then
		return 0
	end
	return band(math.max(along, 0), zone.behindNear, zone.behindMax, zone.distanceFloor)
		* band(side, zone.lateralNear, zone.lateralMax, zone.lateralFloor)
		* band(speedGap, zone.speedNear, zone.speedMargin, zone.speedFloor)
end

-- Sorts `entries` by weight (descending), fills each entry's `share` (the
-- n-th best counts falloff^(n-1)) and returns the team total.
function PursuitPressure.team(config: Config, entries: { Entry }): number
	table.sort(entries, function(a: Entry, b: Entry): boolean
		if a.weight == b.weight then
			return a.id < b.id
		end
		return a.weight > b.weight
	end)
	local falloff = config.Pressure.teamFalloff
	local total = 0
	local scale = 1
	for _, entry in entries do
		entry.share = entry.weight * scale
		total += entry.share
		scale *= falloff
	end
	return total
end

return PursuitPressure
