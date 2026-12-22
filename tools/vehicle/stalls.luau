--[[
	Which replication stalls does the server's MotionValidator mistake for a
	teleport? An honest car at constant speed whose position stands still for
	`stall` seconds once every second, then catches up; 60 s at 10 Hz.
	Prints the seconds until the false reset ("-" = none).

		tools/check.sh build && lune run tools/vehicle/stalls.luau
]]

local Env = require("../../tests/harness/Env")

local env = Env.new({ side = "server" })
local V = env.require("ReplicatedStorage/Shared/Vehicle/MotionValidator")
local STALLS = { 0.2, 0.3, 0.4, 0.5 }
print("| mph | " .. table.concat(STALLS, " s | ") .. " s |")
print("|---|" .. string.rep("---|", #STALLS))
for _, speed in { 160, 240, 320, 420 } do
	local row = { string.format("%d", speed * 0.6263) }
	for _, stall in STALLS do
		local track, config = V.newTrack(), V.config(speed)
		local tripped = "-"
		for i = 0, 600 do
			local now = i * 0.1
			local phase = now % 1
			local seen = if phase < stall then now - phase else now
			local reason = V.check(track, config, now, 0, 5, -speed * seen, 0, 0, -speed, 0)
			if reason then
				tripped = string.format("%.1f s", now)
				break
			end
		end
		table.insert(row, tripped)
	end
	print("| " .. table.concat(row, " | ") .. " |")
end
