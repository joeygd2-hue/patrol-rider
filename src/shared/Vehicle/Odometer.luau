--!strict
--[[
	Odometer — how far one car has really been driven. Pure.

	Distances are kept in studs (the profile field `vehicles[id].odometer`);
	miles are for display, tuning rewards and the model attribute
	`OdometerMiles`. The server feeds it the travel MotionValidator accepted
	(Track.moved), so a teleport, a reset or a fake speed adds nothing.
]]

local Units = require(script.Parent.Parent.Core.Units)

export type State = {
	total: number, -- studs over the car's whole life
	trip: number, -- studs since the trip was reset (the server: since deployment)
}

local Odometer = {}

Odometer.STUDS_PER_MILE = Units.metersToStuds(1609.344)
local JITTER = 0.05 -- studs per sample; a parked car's noise is not a journey

-- `total`: studs already on the car.
function Odometer.new(total: number?): State
	return { total = if total and total == total then math.max(total, 0) else 0, trip = 0 }
end

-- Adds driven studs. Returns what was added: 0 for noise and bad numbers.
function Odometer.add(state: State, studs: number): number
	if studs ~= studs or studs < JITTER or studs == math.huge then
		return 0
	end
	state.total += studs
	state.trip += studs
	return studs
end

function Odometer.resetTrip(state: State)
	state.trip = 0
end

function Odometer.miles(studs: number): number
	return studs / Odometer.STUDS_PER_MILE
end

-- Miles as the attribute shows them: cut to hundredths, never rounded up.
function Odometer.attribute(studs: number): number
	return math.floor(Odometer.miles(studs) * 100 + 1e-6) / 100
end

return Odometer
