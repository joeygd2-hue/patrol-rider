--!strict
--[[
	Lever — where the gear lever is, for the three shifter kinds of
	Config/CockpitConfig. Pure, no instances.

		local lever = Lever.new("manual")
		local fore, side = Lever.step(lever, selector, gear, dt)   -- degrees

	fore > 0: toward the driver, side > 0: to the right.
	  auto        rests at P, R, N or D (M counts as D)
	  sequential  rests upright (P, R, N like auto) and is nudged on each change
	  manual      H pattern, first gear left and forward, reverse right and
	              back; the path always goes through the neutral plane
]]

local CockpitConfig = require(script.Parent.Parent.Parent.Config.CockpitConfig)

export type Lever = {
	kind: string,
	fromFore: number,
	fromSide: number,
	toFore: number,
	toSide: number,
	fore: number,
	side: number,
	t: number, -- 0..1 progress of the current move
	gear: number,
	nudge: number, -- seconds left of a sequential nudge
	nudgeSign: number,
}

local Lever = {}

local MOVING = CockpitConfig.Moving

-- Rest position (fore, side) in degrees of a gear in the H pattern. Pure.
function Lever.gate(gear: number, parked: boolean): (number, number)
	if gear == 0 or parked then
		return 0, 0
	elseif gear < 0 then
		return MOVING.gateFore, 2 * MOVING.gateSide
	end
	local column = math.min((gear - 1) // 2, 3) - 1 -- 1-2 left, 3-4 middle, 5-6 right, 7-8 far right
	return if gear % 2 == 1 then -MOVING.gateFore else MOVING.gateFore, column * MOVING.gateSide
end

local function target(kind: string, selector: string, gear: number): (number, number)
	if kind == "manual" then
		return Lever.gate(gear, selector == "P")
	end
	local stop = if selector == "M" then "D" else selector
	return MOVING.auto[stop] or 0, 0
end

function Lever.new(kind: string): Lever
	local fore, side = target(kind, "P", 0)
	return {
		kind = kind,
		fromFore = fore,
		fromSide = side,
		toFore = fore,
		toSide = side,
		fore = fore,
		side = side,
		t = 1,
		gear = 0,
		nudge = 0,
		nudgeSign = 0,
	}
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Advances the lever by dt seconds; returns its angles in degrees and
-- whether a hand would be moving it now.
function Lever.step(lever: Lever, selector: string, gear: number, dt: number): (number, number, boolean)
	local fore, side = target(lever.kind, selector, gear)
	if fore ~= lever.toFore or side ~= lever.toSide then
		lever.fromFore, lever.fromSide = lever.fore, lever.side
		lever.toFore, lever.toSide = fore, side
		lever.t = 0
	end
	if lever.kind == "sequential" and gear ~= lever.gear and gear > 0 and lever.gear > 0 then
		lever.nudge = MOVING.nudgeSeconds
		lever.nudgeSign = if gear > lever.gear then 1 else -1
	end
	lever.gear = gear

	local seconds = if lever.kind == "manual" then MOVING.gateSeconds else MOVING.autoSeconds
	lever.t = math.min(lever.t + dt / seconds, 1)
	if lever.kind == "manual" then
		-- out of the old gear, across, into the new one
		local out = smooth(lever.t / 0.38)
		local across = smooth((lever.t - 0.3) / 0.4)
		local into = smooth((lever.t - 0.62) / 0.38)
		lever.side = lever.fromSide + (lever.toSide - lever.fromSide) * across
		lever.fore = lever.fromFore * (1 - out) + lever.toFore * into
	else
		local k = smooth(lever.t)
		lever.fore = lever.fromFore + (lever.toFore - lever.fromFore) * k
		lever.side = 0
	end
	local shownFore = lever.fore
	if lever.nudge > 0 then
		lever.nudge = math.max(lever.nudge - dt, 0)
		local phase = 1 - lever.nudge / MOVING.nudgeSeconds
		shownFore += lever.nudgeSign * MOVING.nudgeDegrees * math.sin(math.pi * phase)
	end
	return shownFore, lever.side, lever.t < 1 or lever.nudge > 0
end

return Lever
