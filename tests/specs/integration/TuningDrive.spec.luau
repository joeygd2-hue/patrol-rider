--[[
	The garage's real tuning table in the real physics (contract C2): parts
	written by Tuning.write change how a car drives. ChassisTuning.spec covers
	the physics side with a stand-in table.
]]

return function(t)
	local expect = t.expect
	local VehicleRig = t.load("sim/VehicleRig")
	local MPH = VehicleRig.MPH_PER_SPS
	local env = t.newEnv({ side = "server" })
	local Tuning = env.require("ReplicatedStorage/Shared/Config/Tuning")
	local ChassisTuning = env.require("ReplicatedStorage/Shared/Vehicle/ChassisTuning")
	local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")

	local function fitted(id, stages)
		local model = env.roblox.Instance.new("Model")
		Tuning.write(model, stages)
		return VehicleRig.new(env, id, { fps = 60, spec = ChassisTuning.apply(Catalog.get(id).chassis, model) })
	end

	local function every(stage)
		local stages = {}
		for _, category in Tuning.categories do
			stages[category.id] = stage
		end
		return stages
	end

	t.it("a car without parts is the stock car", function()
		local model = env.roblox.Instance.new("Model")
		Tuning.write(model, {})
		local spec = Catalog.get("stratos").chassis
		expect(ChassisTuning.apply(spec, model)).toBe(spec)
	end)

	t.it("each stage makes a car faster, up to the last one", function()
		for _, id in { "sentinel", "stratos", "monarch" } do
			local sixty, top = math.huge, 0
			for _, stage in { 0, 2, 4 } do
				local time = fitted(id, every(stage)):launch(30)
				local best = fitted(id, every(stage)):flatOut(90) * MPH
				expect(time).toBeLessThan(sixty)
				expect(best).toBeGreaterThan(top + (if stage == 0 then 0 else 5))
				sixty, top = time, best
			end
			print(string.format("[measure] %s fully tuned: %.0f mph, 0-60 %.2f s", id, top, sixty))
		end
	end)

	t.it("brakes and tires stop the car shorter without the engine", function()
		local stock = fitted("warden", {}):brakeFrom(100 / MPH)
		expect(fitted("warden", { brakes = 4, tires = 4 }):brakeFrom(100 / MPH)).toBeLessThan(stock * 0.95)
	end)
end
