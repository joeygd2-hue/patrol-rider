--!strict
--[[
	VehicleCatalog — the 28 patrol vehicles in seven tiers (contract C1,
	docs/briefs/round3-contracts.md). The cars are written in Config/Vehicles,
	one file per tier; this module builds and indexes them.

	Each entry is a garage summary, a body (dimensions for VehicleBuilder) and
	a chassis tune. The tune is a short patch over ChassisSpec.DEFAULT (a
	full-size rear-drive patrol sedan); ChassisSpec.build expands it, places
	the wheels from the body and pre-computes the simulation constants.

	Garage-card numbers: `power` is read from the built torque curve (exact);
	`zeroToSixty` is the value measured by the offline rig at 60 FPS
	(tests/specs/vehicle/Dynamics.spec.luau asserts it still matches; the
	measured table is docs/reports/vehicle-dynamics.md).

	Speed, grip and braking rise with the tier, and every tier has an easy car
	and a wild one:
	  1 Cadet        dart, sentinel_pi (easy)       sentinel (loose, soft)
	  2 Patrol       outrider, vantage, bastion     patrolman
	  3 Highway      outrider_hp, bruiser           mustero, warden, rally_rs
	  4 Interceptor  stratos, regent, avanti_rs     fury, stingray
	  5 Elite        apex, kestrel                  fury_interceptor, warden_srx
	  6 Exotic       colossus, vantor               papilio
	  7 Legend       monarch                        tempest
]]

local Shared = script.Parent.Parent
local ChassisSpec = require(Shared.Vehicle.ChassisSpec)
local ChassisTypes = require(Shared.Vehicle.ChassisTypes)
local Sheet = require(script.Parent.Vehicles.Sheet)
local Types = require(Shared.Types)
local Units = require(Shared.Core.Units)

export type VehicleDef = Types.VehicleSummary & {
	power: number, -- peak horsepower, for the garage card
	drivetrain: string, -- "RWD" | "FWD" | "AWD"
	zeroToSixty: number, -- seconds, for the garage card (rig-measured)
	chassis: ChassisTypes.ChassisSpec,
	body: Types.BodySpec,
	audio: string, -- AudioManifest engine profile id
	slots: { string }, -- customization slots supported
}

local VehicleCatalog = {}

-- Every customization slot id. Each vehicle lists the subset it supports.
VehicleCatalog.ALL_SLOTS = Sheet.ALL_SLOTS

-- One file per tier; the position is the tier.
local TIERS: { { Sheet.Entry } } = {
	require(script.Parent.Vehicles.Tier1Cadet),
	require(script.Parent.Vehicles.Tier2Patrol),
	require(script.Parent.Vehicles.Tier3Highway),
	require(script.Parent.Vehicles.Tier4Interceptor),
	require(script.Parent.Vehicles.Tier5Elite),
	require(script.Parent.Vehicles.Tier6Exotic),
	require(script.Parent.Vehicles.Tier7Legend),
}

-- Tier names for the garage and the career file.
VehicleCatalog.TIER_NAMES = { "Cadet", "Patrol", "Highway", "Interceptor", "Elite", "Exotic", "Legend" }

local function bar(value: number, low: number, high: number): number
	return math.clamp(math.floor(1 + 9 * (value - low) / (high - low) + 0.5), 1, 10)
end

local defs: { VehicleDef } = {}
local byId: { [string]: VehicleDef } = {}

for tier, entries in TIERS do
	for _, entry in entries do
		local topSpeed = Units.fromMph(entry.topMph)
		local chassis = ChassisSpec.build(entry.tune, entry.body, topSpeed)
		local d = chassis.derived
		local tires = chassis.tires
		local grip = (tires.front.grip + tires.rear.grip) * 0.5
		local def: VehicleDef = {
			id = entry.id,
			name = entry.name,
			tier = tier,
			class = entry.class,
			price = entry.price,
			unlockRank = entry.unlockRank,
			description = entry.description,
			display = {
				speed = bar(entry.topMph, 125, 262),
				accel = bar(-entry.zeroToSixty, -8.2, -2.3),
				handling = bar(grip, 0.39, 0.565),
				braking = bar(math.min(chassis.brakes.force, grip * tires.front.longGrip), 0.42, 0.6),
			},
			topSpeed = topSpeed,
			power = math.floor(d.powerHp + 0.5),
			drivetrain = chassis.drivetrain.layout,
			zeroToSixty = entry.zeroToSixty,
			chassis = chassis,
			body = entry.body,
			audio = entry.audio,
			slots = entry.slots,
		}
		table.insert(defs, def)
		byId[def.id] = def
	end
end

table.sort(defs, function(a: VehicleDef, b: VehicleDef): boolean
	if a.tier ~= b.tier then
		return a.tier < b.tier
	end
	if a.price ~= b.price then
		return a.price < b.price
	end
	return a.id < b.id
end)

VehicleCatalog.starterIds = { "sentinel", "dart" }

-- Catalog entry by id, nil when unknown. Never yields.
function VehicleCatalog.get(id: string): VehicleDef?
	return byId[id]
end

-- Every vehicle, ordered by tier, then price. Do not mutate.
function VehicleCatalog.all(): { VehicleDef }
	return defs
end

return VehicleCatalog
