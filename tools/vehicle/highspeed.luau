--[[
	High-speed report: drives the real ChassisSim over box-built road profiles
	(tests/sim/RoadScene: exact sphere casts, seams, facets, banks) and over
	the game's own Beltway parts, at 150 / 200 / 263 mph and 30 / 60 / 144 FPS.

		tools/check.sh build && lune run tools/vehicle/highspeed.luau [quick]

	Columns: peak and RMS vertical load change (multiple of the car's weight:
	0 = smooth, 1 = momentarily weightless or doubled), share of wheel-frames
	on the ground, hull strikes, speed lost, worst roll / yaw-rate jitter.
	These numbers validate the model's maths, not Roblox physics.
]]

local process = require("@lune/process")
local Env = require("../../tests/harness/Env")
local RoadScene = require("../../tests/sim/RoadScene")
local VehicleRig = require("../../tests/sim/VehicleRig")
local HighSpeed = require("../../tests/sim/HighSpeed")

local env = Env.new({ side = "server" })
local quick = process.args[1] == "quick"
local MPH = VehicleRig.MPH_PER_SPS
local cars = if quick then { "apex" } else { "sentinel", "warden", "apex" }

local profiles = HighSpeed.profiles(RoadScene)
print("| Profile | Car | mph | FPS | peak load change | RMS | contact % | hull | speed lost % | yaw jitter °/s |")
print("|---|---|---|---|---|---|---|---|---|---|")
for _, profile in profiles do
	for _, id in cars do
		for _, mph in { 200, 263 } do
			for _, fps in { 30, 60, 144 } do
				local r = HighSpeed.straight(env, VehicleRig, id, profile.scene, mph / MPH, fps, 9)
				print(
					string.format(
						"| %s | %s | %d | %d | %.2f | %.3f | %.1f | %d | %.1f | %.2f |",
						profile.name,
						id,
						mph,
						fps,
						r.peak,
						r.rms,
						r.contact * 100,
						r.hull,
						r.lost * 100,
						math.deg(r.yawJitter)
					)
				)
			end
		end
	end
end

print()
print("Handling on a flat road (60 FPS)")
print(
	"| Car | mph | lane change s | lane error studs | yaw overshoot % | settle s | peak slip ° | tap studs/s | grip real g | drift studs / 5 s | brake studs | brake yaw ° |"
)
print("|---|---|---|---|---|---|---|---|---|---|---|---|")
for _, id in
	if quick then cars else { "sentinel", "outrider", "warden", "stratos", "apex", "vantor", "fury_interceptor" }
do
	for _, mph in { 100, 150, 200, 260 } do
		local h = HighSpeed.handling(env, VehicleRig, id, mph / MPH, 60)
		print(
			string.format(
				"| %s | %d | %.2f | %.1f | %.0f | %.2f | %.1f | %.1f | %.2f | %.2f | %.0f | %.2f |",
				id,
				mph,
				h.laneTime,
				h.laneError,
				h.yawOvershoot * 100,
				h.settle,
				math.deg(h.peakSlip),
				h.tap,
				h.grip,
				h.drift,
				h.brake,
				math.deg(h.brakeYaw)
			)
		)
	end
end
