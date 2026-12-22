--[[
	Vehicle dynamics report: drives every catalog vehicle through the offline
	rig (tests/sim/VehicleRig) and prints the measured table as Markdown.

		tools/check.sh build && lune run tools/vehicle/report.luau

	The output is copied into docs/reports/vehicle-dynamics.md. These numbers
	validate the model's maths against a 240 Hz rigid body, not Roblox physics.
]]

local Env = require("../../tests/harness/Env")
local VehicleRig = require("../../tests/sim/VehicleRig")

local env = Env.new({ side = "server" })
local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
local ChassisSim = env.require("ReplicatedStorage/Shared/Vehicle/ChassisSim")

local MPH = VehicleRig.MPH_PER_SPS
local REAL_G = 9.81 / 0.28

local function fmt(value: number?, pattern: string): string
	return if value then string.format(pattern, value) else "—"
end

print(
	"| Vehicle | Tier | Drive | hp | 0–60 s | 0–100 s | Top mph (gov.) | 60–0 studs (m) | Skidpad g @80 | Lane chg slip ° | Swerve slip ° | Handbrake ° (1.5 s) | 0–60 @30/20 FPS |"
)
print("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
local stepTime, stepCount = 0, 0
for _, def in Catalog.all() do
	local id = def.id
	local a = VehicleRig.new(env, id, { fps = 60 })
	local t60, t100 = a:launch(30)
	local top = a:flatOut(80)
	local b = VehicleRig.new(env, id, { fps = 60 })
	local stop = b:brakeFrom(60 / MPH)
	local c = VehicleRig.new(env, id, { fps = 60 })
	local lateral = c:skidpad(80 / MPH)
	local d = VehicleRig.new(env, id, { fps = 60 })
	local laneSlip = d:laneChange(100 / MPH, 0.4, 1.6)
	local e = VehicleRig.new(env, id, { fps = 30 })
	local swerveSlip = e:laneChange(100 / MPH, 1, 1.6)
	local f = VehicleRig.new(env, id, { fps = 60 })
	local handbrake = f:handbrakeTurn(40 / MPH, 1.5)
	local g30 = VehicleRig.new(env, id, { fps = 30 }):launch(30)
	local g20 = VehicleRig.new(env, id, { fps = 20 }):launch(30)
	print(
		string.format(
			"| %s | %d | %s | %d | %s | %s | %.1f (%d) | %.1f (%.1f) | %.2f | %.1f | %.1f | %.0f | %s / %s |",
			def.name,
			def.tier,
			def.drivetrain,
			def.power,
			fmt(t60, "%.2f"),
			fmt(t100, "%.2f"),
			top * MPH,
			math.floor(def.topSpeed * MPH + 0.5),
			stop,
			stop * 0.28,
			lateral / REAL_G,
			math.deg(laneSlip),
			math.deg(swerveSlip),
			math.deg(handbrake),
			fmt(g30, "%.2f"),
			fmt(g20, "%.2f")
		)
	)

	-- chassis step cost at 60 FPS (Lune interpreter, not the Roblox VM)
	local rig = VehicleRig.new(env, id, { fps = 60 })
	rig:setSpeed(100 / MPH)
	rig:cast()
	local started = os.clock()
	for _ = 1, 600 do
		ChassisSim.step(rig.spec, rig.state, rig.input, rig.body, rig.contacts, 1 / 60)
	end
	stepTime += os.clock() - started
	stepCount += 600
end
print()
print(
	string.format(
		"ChassisSim.step at 60 FPS (2 sub-steps): %.3f ms average over %d calls (Lune)",
		stepTime / stepCount * 1000,
		stepCount
	)
)
