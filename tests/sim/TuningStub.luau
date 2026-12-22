--[[
	TuningStub — a small stand-in for Config/Tuning (contract C2, owned by the
	garage) inside a harness environment: `engine` adds 30 % power and torque
	per stage with 0.3 s of boost lag, `tires` 10 % grip, `weight` takes off
	100 kg. Install it before the modules under test are required.
]]

local SOURCE = [[
local Tuning = {}
local IDS = { "engine", "tires", "weight" }
function Tuning.read(model)
	local stages = {}
	for _, id in IDS do
		local stage = model:GetAttribute("Tune_" .. id)
		if stage and stage > 0 then
			stages[id] = stage
		end
	end
	return stages
end
function Tuning.resolve(stages)
	local engine = stages.engine or 0
	return {
		power = 1 + 0.3 * engine,
		torque = 1 + 0.3 * engine,
		grip = 1 + 0.1 * (stages.tires or 0),
		mass = -100 * (stages.weight or 0),
		brake = 1,
		shiftTime = 1,
		boostLag = 0.3 * engine,
	}
end
function Tuning.write() end -- the garage calls it on deploy; specs set the attributes
return Tuning
]]

local TuningStub = {}

function TuningStub.install(env: any)
	local config = env.find("ReplicatedStorage/Shared/Config")
	local old = config:FindFirstChild("Tuning")
	if old then
		old:Destroy()
	end
	local module = env.roblox.Instance.new("ModuleScript")
	module.Name = "Tuning"
	module.Source = SOURCE
	module.Parent = config
end

return TuningStub
