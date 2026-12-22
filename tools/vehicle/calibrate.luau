--[[
	Fits `drivetrain.launch` (the pull traction control lets through, real g) of
	every catalog car so the rig's 0-60 mph time at 60 FPS matches the car's
	`zeroToSixty`, and checks that the engine reaches the governed top speed.

		tools/check.sh build && lune run tools/vehicle/calibrate.luau

	Prints the value to write into Config/Vehicles/<Tier>.luau. "power" in the
	last column: even without a limit the car is slower than its target, so the
	power, weight or gearing has to change.
]]

local Env = require("../../tests/harness/Env")
local VehicleRig = require("../../tests/sim/VehicleRig")

local env = Env.new({ side = "server" })
local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
local ChassisSpec = env.require("ReplicatedStorage/Shared/Vehicle/ChassisSpec")
local MPH = VehicleRig.MPH_PER_SPS

local function measure(def: any, launch: number): number
	local spec = ChassisSpec.withGeometry(def.chassis, def.chassis.geometry)
	spec.drivetrain.launch = launch
	ChassisSpec.derive(spec)
	local rig = VehicleRig.new(env, def.id, { fps = 60, spec = spec })
	return (rig:launch(30)) or 99
end

print(
	"| id | target 0-60 | launch now | 0-60 now | launch fitted | 0-60 fitted | no limit | 0-100 | 0-150 | to 97 % of top | top mph (governed) | hp | |"
)
print("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
for _, def in Catalog.all() do
	local target = def.zeroToSixty
	local free = measure(def, 9)
	local low, high = 0.3, 4
	if free < target then
		for _ = 1, 11 do
			local middle = (low + high) / 2
			if measure(def, middle) > target then
				low = middle
			else
				high = middle
			end
		end
	end
	local fitted = math.round(high * 100) / 100
	local rig = VehicleRig.new(env, def.id, { fps = 60 })
	local t100, t150, tTop, best = nil, nil, nil, 0
	local speed97 = def.topSpeed * 0.97
	rig:run(90, function(input, time, r)
		input.throttle = 1
		local v = r:forwardSpeed()
		best = math.max(best, v)
		if not t100 and v * MPH >= 100 then
			t100 = time
		end
		if not t150 and v * MPH >= 150 then
			t150 = time
		end
		if not tTop and v >= speed97 then
			tTop = time
		end
		return false
	end)
	local function s(value: number?): string
		return if value then string.format("%.1f", value) else "-"
	end
	print(
		string.format(
			"| %s | %.1f | %.2f | %.2f | %.2f | %.2f | %.2f | %s | %s | %s | %.0f (%.0f) | %d | %s |",
			def.id,
			target,
			def.chassis.drivetrain.launch,
			measure(def, def.chassis.drivetrain.launch),
			fitted,
			measure(def, fitted),
			free,
			s(t100),
			s(t150),
			s(tTop),
			best * MPH,
			def.topSpeed * MPH,
			def.power,
			if free > target + 0.05 then "power" else ""
		)
	)
end
