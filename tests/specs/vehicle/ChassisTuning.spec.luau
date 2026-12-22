--[[
	Performance parts in physics (contract C2): ChassisSpec.applyTuning is
	pure, moves the car in the right direction and stays driveable at the
	limit; ChassisTuning reads the model attributes.
]]

return function(t)
	local expect = t.expect
	local VehicleRig = t.load("sim/VehicleRig")
	local TuningStub = t.load("sim/TuningStub")
	local MPH = VehicleRig.MPH_PER_SPS
	local env = t.newEnv({ side = "server" })
	TuningStub.install(env)
	local ChassisSpec = env.require("ReplicatedStorage/Shared/Vehicle/ChassisSpec")
	local ChassisTuning = env.require("ReplicatedStorage/Shared/Vehicle/ChassisTuning")
	local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")

	-- every category at stage 4, from the garage's table (C2)
	local FULL =
		{ power = 1.84, torque = 1.82, mass = -213, grip = 1.23, brake = 1.41, shiftTime = 0.42, boostLag = 0.22 }

	local function rig(id: string, effects: any?, fps: number?): any
		local spec = Catalog.get(id).chassis
		if effects then
			spec = ChassisSpec.applyTuning(spec, effects)
		end
		return VehicleRig.new(env, id, { fps = fps or 60, spec = spec })
	end

	t.describe("ChassisSpec.applyTuning", function()
		t.it("does not touch the spec it is given, and neutral effects change nothing", function()
			local spec = Catalog.get("stratos").chassis
			local kg, top, grip = spec.mass.kg, spec.limits.topSpeed, spec.tires.front.grip
			ChassisSpec.applyTuning(spec, FULL)
			expect(spec.mass.kg).toBe(kg)
			expect(spec.limits.topSpeed).toBe(top)
			expect(spec.tires.front.grip).toBe(grip)
			expect(spec.engine.extra).toBeNil()
			local same =
				ChassisSpec.applyTuning(spec, { power = 1, torque = 1, mass = 0, grip = 1, brake = 1, shiftTime = 1 })
			expect(same.derived.powerHp).toBeNear(spec.derived.powerHp, 0.01)
			expect(same.limits.topSpeed).toBeNear(top, 1e-6)
			local a, b = rig("stratos"):launch(30), VehicleRig.new(env, "stratos", { fps = 60, spec = same }):launch(30)
			expect(b).toBeNear(a, 1e-6)
		end)

		t.it("multiplies power and torque and adds the kilograms", function()
			local spec = Catalog.get("warden").chassis
			local tuned = ChassisSpec.applyTuning(spec, { power = 1.3, torque = 1.2, mass = -120 })
			expect(tuned.derived.powerHp).toBeNear(spec.derived.powerHp * 1.3, spec.derived.powerHp * 0.02)
			expect(ChassisSpec.torqueNm(tuned, 4200)).toBeNear(ChassisSpec.torqueNm(spec, 4200) * 1.2, 2)
			expect(tuned.mass.kg).toBe(spec.mass.kg - 120)
			expect(tuned.limits.topSpeed).toBeNear(spec.limits.topSpeed * 1.3 ^ (1 / 3), 0.01)
		end)

		t.it("makes every car quicker, faster and shorter to stop", function()
			for _, def in Catalog.all() do
				local stock60 = rig(def.id):launch(30)
				local tuned60 = rig(def.id, FULL):launch(30)
				expect(tuned60).toBeLessThan(stock60 * 0.9)
				expect(rig(def.id, FULL):brakeFrom(100 / MPH)).toBeLessThan(rig(def.id):brakeFrom(100 / MPH) * 0.93)
				local r = rig(def.id, FULL)
				local best = r:flatOut(90)
				expect(best).toBeBetween(r.spec.limits.topSpeed * 0.96, r.spec.limits.topSpeed * 1.03)
				expect(best).toBeGreaterThan(def.topSpeed * 1.15)
				expect(r:isFinite()).toBe(true)
			end
		end)

		t.it("a fully tuned car still changes lanes cleanly near its top speed", function()
			for _, id in { "sentinel", "mustero", "bruiser", "monarch" } do
				local spec = ChassisSpec.applyTuning(Catalog.get(id).chassis, FULL)
				local r = VehicleRig.new(env, id, { fps = 60, spec = spec })
				r:setSpeed(spec.limits.topSpeed * 0.95)
				r:run(1.5, function(input, time, rr)
					VehicleRig.holdSpeed(rr, input, spec.limits.topSpeed * 0.95)
					input.steer = if time < 0.25 then 1 elseif time < 0.5 then -1 else 0
					return false
				end)
				expect(math.abs(r:yawRate())).toBeLessThan(0.05)
				expect(math.abs(math.deg(r:sideslip()))).toBeLessThan(2)
			end
		end)

		t.it("the added torque arrives with the boost lag", function()
			local function speedAfter(lag: number, seconds: number): number
				local r = rig("stratos", { power = 1.5, torque = 1.5, boostLag = lag })
				r:setSpeed(100 / MPH)
				r:run(0.5) -- off the throttle: the turbo stops
				r:run(seconds, function(input)
					input.throttle = 1
					return false
				end)
				return r:forwardSpeed()
			end
			expect(speedAfter(1, 1)).toBeLessThan(speedAfter(0, 1) - 3)
		end)

		t.it("a broken effects table cannot break the car", function()
			local spec = Catalog.get("dart").chassis
			for _, bad in
				{
					{ power = 0 / 0, torque = math.huge, mass = 0 / 0, grip = -3, boostLag = 0 / 0 },
					{ power = -5, torque = 0, mass = -1e9, grip = 1e9, brake = -1, shiftTime = 0 },
					{ power = "x", mass = {}, grip = false },
					{},
				}
			do
				local r = VehicleRig.new(env, "dart", { fps = 60, spec = ChassisSpec.applyTuning(spec, bad :: any) })
				r:run(3, function(input)
					input.throttle = 1
					return false
				end)
				expect(r:isFinite()).toBe(true)
				expect(r.spec.mass.kg).toBeGreaterOrEqual(spec.mass.kg * 0.6)
			end
		end)
	end)

	t.describe("ChassisTuning", function()
		t.it("reads the parts from the model's attributes", function()
			local model = env.roblox.Instance.new("Model")
			local spec = Catalog.get("dart").chassis
			expect(ChassisTuning.apply(spec, model)).toBe(spec) -- stock: the very same spec
			expect(ChassisTuning.topSpeed(spec, model)).toBe(spec.limits.topSpeed)
			model:SetAttribute("Tune_engine", 2)
			model:SetAttribute("Tune_weight", 1)
			local tuned = ChassisTuning.apply(spec, model)
			expect(tuned.mass.kg).toBe(spec.mass.kg - 100)
			expect(tuned.derived.powerHp).toBeNear(spec.derived.powerHp * 1.6, 6)
			expect(ChassisTuning.topSpeed(spec, model)).toBeNear(tuned.limits.topSpeed, 1e-6)
			expect(ChassisTuning.isAttribute("Tune_engine")).toBe(true)
			expect(ChassisTuning.isAttribute("LightStage")).toBe(false)
		end)

		t.it("without the garage's Tuning module every car is stock", function()
			local bare = t.newEnv({ side = "server" })
			local module = bare.find("ReplicatedStorage/Shared/Config"):FindFirstChild("Tuning")
			if module then
				module:Destroy()
			end
			local Bare = bare.require("ReplicatedStorage/Shared/Vehicle/ChassisTuning")
			local model = bare.roblox.Instance.new("Model")
			model:SetAttribute("Tune_engine", 4)
			expect(Bare.effects(model)).toBeNil()
		end)
	end)
end
