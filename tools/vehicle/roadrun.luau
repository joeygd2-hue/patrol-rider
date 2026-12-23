--[[
	Drives the real ChassisSim over the game's own expressway parts (built by
	World/Build/Expressway, exact sphere casts) at 100 to 280 mph.

		tools/check.sh build && lune run tools/vehicle/roadrun.luau [stretch number]

	Not Roblox physics: see tests/sim/RoadScene.luau for what is copied.
]]

local process = require("@lune/process")
local Env = require("../../tests/harness/Env")
local HighSpeed = require("../../tests/sim/HighSpeed")
local RoadScene = require("../../tests/sim/RoadScene")
local VehicleRig = require("../../tests/sim/VehicleRig")

local env = Env.new({ side = "server" })
local started = os.clock()
local scene, graph = HighSpeed.network(env, RoadScene)
print(string.format("road scene: %d collidable parts in %.1f s", #scene.boxes, os.clock() - started))

local MPH = VehicleRig.MPH_PER_SPS
-- corridor, way, studs along it, lane (1 = beside the median)
local stretches = {
	{ name = "inner loop, straight", from = { "inner", 1, 22500, 1 }, length = 2400 },
	{ name = "inner loop, tight bend", from = { "inner", 1, 19000, 2 }, length = 1700, mph = { 60, 80, 100 } },
	{ name = "bay straight", from = { "outer", 1, 20500, 2 }, length = 3000 },
	{ name = "bay tunnel", from = { "outer", 1, 36800, 2 }, length = 3000 },
	{ name = "harbour bridge", from = { "bridge", 1, 1500, 1 }, length = 3000 },
}
local only = tonumber(process.args[1])
print(
	"| Stretch | Car | mph | FPS | peak load change | RMS | contact % | hull | speed lost % | max off lane | max yaw °/s | drove s |"
)
print("|---|---|---|---|---|---|---|---|---|---|---|---|")
for index, stretch in stretches do
	if only and only ~= index then
		continue
	end
	for _, id in { "sentinel", "warden", "apex" } do
		for _, mph in stretch.mph or { 100, 200, 280 } do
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
