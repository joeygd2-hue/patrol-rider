--!strict
--[[
	Sheet — helpers for writing one car of the VehicleCatalog from the real
	car's data sheet. Used by the Tier files next to it; pure.

	  Sheet.body(style, mm)   millimetres -> a BodySpec in studs (1 stud = 280 mm)
	  Sheet.springs(...)      both axles of the suspension
	  Sheet.tyres(...)        both axles of the tyres
	  Sheet.slotsWithout(ids) customization slots minus some
]]

local Shared = script.Parent.Parent.Parent
local ChassisTypes = require(Shared.Vehicle.ChassisTypes)
local Types = require(Shared.Types)

-- One car. `tune` is a patch over ChassisSpec.DEFAULT.
export type Entry = {
	id: string,
	name: string,
	class: string,
	price: number,
	unlockRank: number,
	description: string,
	topMph: number,
	zeroToSixty: number, -- seconds, measured by the rig (tools/vehicle/calibrate.luau)
	body: Types.BodySpec,
	audio: string,
	slots: { string },
	tune: { [string]: any },
}

local Sheet = {}

local MM_PER_STUD = ChassisTypes.METERS_PER_STUD * 1000

-- Every customization slot id. Each vehicle lists the subset it supports.
Sheet.ALL_SLOTS = {
	"paint",
	"finish",
	"rims",
	"tires",
	"tint",
	"livery",
	"spoiler",
	"pushbar",
	"lightbar",
	"pattern",
	"lightcolor",
	"aux",
	"siren",
	"horn",
	"interior",
	"dash",
	"seats",
	"wheel",
	"plate",
	"setup",
}

-- Every slot except the ones listed.
function Sheet.slotsWithout(excluded: { string }): { string }
	local list = {}
	for _, slot in Sheet.ALL_SLOTS do
		if not table.find(excluded, slot) then
			table.insert(list, slot)
		end
	end
	return list
end

-- Outside dimensions in millimetres, as on the data sheet: length, width
-- (without mirrors), height, wheelbase, front and rear track, tyre radius
-- (mean of the axles), tyre width, ground clearance.
export type Millimetres = {
	length: number,
	width: number,
	height: number,
	wheelbase: number,
	trackFront: number,
	trackRear: number,
	tyre: number,
	tyreWidth: number,
	clearance: number,
}

-- The data sheet's clearance is that of the lowest lip or pipe. The solid
-- floor of the car sits higher, or a nose digs into every ramp and kerb.
local FLOOR_ABOVE_LIP = 45

-- BodySpec in studs (to 0.01) from a data sheet in millimetres.
function Sheet.body(style: Types.BodyStyle, mm: Millimetres): Types.BodySpec
	local function studs(value: number): number
		return math.round(value / MM_PER_STUD * 100) / 100
	end
	return {
		style = style,
		length = studs(mm.length),
		width = studs(mm.width),
		height = studs(mm.height),
		wheelbase = studs(mm.wheelbase),
		trackFront = studs(mm.trackFront),
		trackRear = studs(mm.trackRear),
		wheelRadius = studs(mm.tyre),
		wheelWidth = studs(mm.tyreWidth),
		rideHeight = studs(mm.clearance + FLOOR_ABOVE_LIP),
	}
end

-- Suspension of both axles: ride frequencies (Hz), anti-roll bars, damping
-- (bump, rebound: share of critical) and travel (up, down: studs).
function Sheet.springs(
	front: number,
	rear: number,
	barFront: number,
	barRear: number,
	damping: { number }?,
	travel: { number }?
): { [string]: any }
	local bump = if damping then damping[1] else 0.55
	local rebound = if damping then damping[2] else 0.85
	local up = if travel then travel[1] else 0.55
	local down = if travel then travel[2] else 0.7
	local function axle(frequency: number, bar: number): { [string]: number }
		return {
			frequency = frequency,
			dampingBump = bump,
			dampingRebound = rebound,
			antiRoll = bar,
			travelBump = up,
			travelDroop = down,
		}
	end
	return { front = axle(front, barFront), rear = axle(rear, barRear) }
end

-- Tyres of both axles: grip, the slip angle of the peak (degrees) and how
-- much grip is left when the rear slides (lower = wilder).
function Sheet.tyres(front: number, rear: number, peakSlipAngle: number, slideRear: number?): { [string]: any }
	return {
		front = { grip = front, peakSlipAngle = peakSlipAngle },
		rear = { grip = rear, peakSlipAngle = peakSlipAngle, slideGrip = slideRear or 0.86 },
	}
end

return Sheet
