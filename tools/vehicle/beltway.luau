--[[
	Drives the real ChassisSim over the game's own Beltway parts (built by
	World/Build/Roads, exact sphere casts) at 100 to 280 mph.

		tools/check.sh build && lune run tools/vehicle/beltway.luau

	Not Roblox physics: see tests/sim/RoadScene.luau for what is copied.
]]

local Env = require("../../tests/harness/Env")
local HighSpeed = require("../../tests/sim/HighSpeed")
local RoadScene = require("../../tests/sim/RoadScene")
local VehicleRig = require("../../tests/sim/VehicleRig")

local env = Env.new({ side = "server" })
local started = os.clock()
local scene, graph = HighSpeed.beltway(env, RoadScene)
print(string.format("Beltway scene: %d collidable parts in %.1f s", #scene.boxes, os.clock() - started))

local MPH = VehicleRig.MPH_PER_SPS
-- distance from the start of the loop, seconds
local stretches = {
	{ name = "straight + river bridge", from = 500, length = 2400 },
	{ name = "north-east curve", from = 8600, length = 3400 },
	{ name = "south-east curve", from = 17500, length = 3000 },
	{ name = "crest at 12,696", from = 11900, length = 1700 },
}
print(
	"| Stretch | Car | mph | FPS | peak load change | RMS | contact % | hull | speed lost % | max off lane | max yaw °/s | drove s |"
)
print("|---|---|---|---|---|---|---|---|---|---|---|---|")
for _, stretch in stretches do
	for _, id in { "sentinel", "warden", "apex" } do
		for _, mph in { 100, 200, 263, 280 } do
			for _, fps in { 30, 60, 144 } do
				local r = HighSpeed.lap(
					env,
					VehicleRig,
					id,
					scene,
					graph,
					stretch.from,
					mph / MPH,
					fps,
					stretch.length / (mph / MPH)
				)
				print(
					string.format(
						"| %s | %s | %d | %d | %.2f | %.3f | %.1f | %d | %.1f | %.1f | %.1f | %.1f |",
						stretch.name,
						id,
						mph,
						fps,
						r.peak,
						r.rms,
						r.contact * 100,
						r.hull,
						r.lost * 100,
						r.off,
						math.deg(r.yawJitter),
						r.time
					)
				)
			end
		end
	end
end
