--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local Types = require(script.Parent.Parent.Types)
local Units = require(script.Parent.Parent.Core.Units)

export type VehicleDef = {
	id: string,
	name: string,
	tier: number,
	class: string,
	price: number,
	unlockRank: number,
	description: string,
	display: { speed: number, accel: number, handling: number, braking: number },
	topSpeed: number, -- studs/s
	power: number, -- horsepower, for the garage card
	drivetrain: string, -- "RWD" | "FWD" | "AWD"
	zeroToSixty: number, -- seconds, for the garage card
	chassis: any, -- ChassisTypes.ChassisSpec (owner: vehicle)
	body: Types.BodySpec,
	audio: string, -- AudioManifest engine profile id
	slots: { string }, -- customization slots supported
}

local VehicleCatalog = {}

local defs: { VehicleDef } = {
	{
		id = "sentinel",
		name = "Halberd Sentinel",
		tier = 1,
		class = "Sedan",
		price = 0,
		unlockRank = 1,
		description = "Full-size rear-drive patrol sedan. Soft, forgiving, everywhere.",
		display = { speed = 4, accel = 3, handling = 4, braking = 4 },
		topSpeed = Units.fromMph(142),
		power = 255,
		drivetrain = "RWD",
		zeroToSixty = 7.4,
		chassis = {},
		body = {
			style = "sedan",
			length = 18.6,
			width = 6.8,
			height = 5.2,
			wheelbase = 10.6,
			trackFront = 5.7,
			trackRear = 5.7,
			wheelRadius = 1.2,
			wheelWidth = 0.9,
			rideHeight = 0.75,
		},
		audio = "v8_sedan",
		slots = { "paint" },
	},
}

local byId: { [string]: VehicleDef } = {}
for _, def in defs do
	byId[def.id] = def
end

VehicleCatalog.starterIds = { "sentinel" }

function VehicleCatalog.get(id: string): VehicleDef?
	return byId[id]
end

-- Ordered by tier, then price.
function VehicleCatalog.all(): { VehicleDef }
	return defs
end

return VehicleCatalog
