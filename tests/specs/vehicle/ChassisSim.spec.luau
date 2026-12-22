--[[
	ChassisSim, Drivetrain, Tires and ChassisSpec as pure functions:
	purity, input sanitising, mass/gravity scaling, statics, assists.
]]

return function(t)
	local VehicleRig = t.load("sim/VehicleRig")
	local expect = t.expect
	local env = t.newEnv({ side = "server" })
	local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
	local ChassisSim = env.require("ReplicatedStorage/Shared/Vehicle/ChassisSim")
	local ChassisSpec = env.require("ReplicatedStorage/Shared/Vehicle/ChassisSpec")
	local Drivetrain = env.require("ReplicatedStorage/Shared/Vehicle/Drivetrain")

	local MPH = VehicleRig.MPH_PER_SPS

	local function restingBody(spec: any, mass: number, gravity: number)
		local g = spec.geometry
		return {
			px = 0,
			py = g.comHeight,
			pz = 0,
			r00 = 1,
			r01 = 0,
			r02 = 0,
			r10 = 0,
			r11 = 1,
			r12 = 0,
			r20 = 0,
			r21 = 0,
			r22 = 1,
			vx = 0,
			vy = 0,
			vz = 0,
			wx = 0,
			wy = 0,
			wz = 0,
			mass = mass,
			gravity = gravity,
			inertiaX = mass * 30,
			inertiaY = mass * 32,
			inertiaZ = mass * 6,
		}
	end

	local function groundContacts(spec: any)
		-- sphere cast reaching the ground at ride height: castUp of travel
		local contacts = {}
		for index = 1, 4 do
			contacts[index] = { hit = true, distance = spec.geometry.castUp, nx = 0, ny = 1, nz = 0, grip = 1 }
		end
		return contacts
	end

	local function idleInput()
		return {
			throttle = 0,
			brake = 0,
			steer = 0,
			handbrake = false,
			shiftUp = false,
			shiftDown = false,
			boost = false,
			manual = false,
		}
	end

	t.describe("purity", function()
		t.it("the simulation modules use no Instances, services or Roblox datatypes", function()
			for _, name in { "ChassisSim", "Drivetrain", "Tires", "ChassisTypes" } do
				local source = env.find("ReplicatedStorage/Shared/Vehicle/" .. name).Source
				-- code only: drop block and line comments
				source = string.gsub(source, "%-%-%[%[.-%]%]", "")
				source = string.gsub(source, "%-%-[^\n]*", "")
				for _, banned in { "game", "workspace", "Instance", "Vector3", "CFrame", "task%.", "tick", "os%.clock" } do
					expect(string.find(source, "[^%w_]" .. banned .. "[^%w_]") == nil).toBe(true)
				end
			end
		end)
	end)

	t.describe("ChassisSim.step", function()
		t.it("supports exactly its weight at ride height with no torque", function()
			local spec = Catalog.get("sentinel").chassis
			local state = ChassisSim.newState(spec)
			local body = restingBody(spec, 50, 196.2)
			local out = ChassisSim.step(spec, state, idleInput(), body, groundContacts(spec), 1 / 60)
			expect(out.fy).toBeNear(50 * 196.2, 0.5)
			expect(math.abs(out.fx) + math.abs(out.fz)).toBeLessThan(0.01)
			expect(math.abs(out.tx) + math.abs(out.ty) + math.abs(out.tz)).toBeLessThan(0.5)
			expect(out.groundedWheels).toBe(4)
			expect(out.grounded).toBe(true)
		end)

		t.it("scales with body mass and gravity (no mass units in the tune)", function()
			local spec = Catalog.get("warden").chassis
			local results = {}
			for _, mass in { 10, 400 } do
				local state = ChassisSim.newState(spec)
				local body = restingBody(spec, mass, 196.2)
				body.vz = -80
				for index = 1, 4 do
					state.wheelOmega[index] = 80 / spec.geometry.radius[index]
				end
				local input = idleInput()
				input.throttle, input.steer = 1, 0.4
				local out = ChassisSim.step(spec, state, input, body, groundContacts(spec), 1 / 30)
				results[mass] = { out.fx / mass, out.fy / mass, out.fz / mass, out.ty / mass }
			end
			for index = 1, 4 do
				expect(results[400][index]).toBeNear(results[10][index], 1e-6 + math.abs(results[10][index]) * 1e-6)
			end
		end)

		t.it("returns zero force instead of NaN for bad input", function()
			local spec = Catalog.get("dart").chassis
			local state = ChassisSim.newState(spec)
			local body = restingBody(spec, 20, 196.2)
			local out = ChassisSim.step(spec, state, idleInput(), body, groundContacts(spec), 0 / 0)
			expect(out.fx).toBe(0)
			expect(out.fy).toBe(0)
			body.vx = 0 / 0
			out = ChassisSim.step(spec, state, idleInput(), body, groundContacts(spec), 1 / 60)
			expect(out.fy).toBe(0)
			body.vx = 0
			local input = idleInput()
			input.steer = 0 / 0
			input.throttle = 0 / 0
			out = ChassisSim.step(spec, state, input, body, groundContacts(spec), 1 / 60)
			for _, key in { "fx", "fy", "fz", "tx", "ty", "tz", "rpm" } do
				expect(out[key]).toBeFinite()
			end
			expect(state.steer).toBe(0)
		end)

		t.it("is airborne without contacts: no ground force, wheels at full droop", function()
			local spec = Catalog.get("sentinel").chassis
			local state = ChassisSim.newState(spec)
			local contacts = groundContacts(spec)
			for _, contact in contacts do
				contact.hit = false
			end
			local out = ChassisSim.step(spec, state, idleInput(), restingBody(spec, 30, 196.2), contacts, 1 / 60)
			expect(out.grounded).toBe(false)
			expect(math.abs(out.fy)).toBeLessThan(0.01 * 30) -- only drag on the predicted fall
			expect(out.wheels[1].offset).toBeNear(spec.suspension.front.travelDroop, 1e-6)
		end)

		t.it("steers at the same rate whatever the frame rate", function()
			local spec = Catalog.get("sentinel").chassis
			local angles = {}
			for _, fps in { 20, 60, 240 } do
				local state = ChassisSim.newState(spec)
				local body = restingBody(spec, 30, 196.2)
				local input = idleInput()
				input.steer = 1
				for _ = 1, math.floor(fps * 0.1 + 0.5) do
					ChassisSim.step(spec, state, input, body, groundContacts(spec), 1 / fps)
				end
				angles[fps] = state.steer
			end
			expect(angles[20]).toBeNear(angles[240], 1e-3)
			expect(angles[60]).toBeNear(angles[240], 1e-3)
			expect(angles[240]).toBeNear(math.rad(spec.steering.rate) * 0.1, 1e-3)
		end)

		t.it("ABS keeps the wheels turning; without it they lock", function()
			for _, abs in { true, false } do
				local r = VehicleRig.new(env, "sentinel", { fps = 60, abs = abs })
				r:setSpeed(70 / MPH)
				local active, locked = false, false
				r:run(1, function(input, _, rr)
					input.brake = 1
					active = active or rr.out.absActive
					locked = locked or (rr.state.wheelOmega[1] == 0 and rr:forwardSpeed() > 20)
					return false
				end)
				expect(active).toBe(abs)
				expect(locked).toBe(not abs)
			end
		end)

		t.it("traction control limits wheelspin on a slippery launch", function()
			local spins = {}
			for _, tcs in { true, false } do
				local r = VehicleRig.new(env, "warden_srx", { fps = 60, tcs = tcs, ground = { grip = 0.35 } })
				local worst, active = 0, false
				r:run(1.5, function(input, _, rr)
					input.throttle = 1
					active = active or rr.out.tcsActive
					local rim = rr.state.wheelOmega[3] * rr.spec.geometry.radius[3]
					worst = math.max(worst, rim - rr:forwardSpeed())
					return false
				end)
				spins[tcs] = worst
				expect(active).toBe(tcs)
			end
			expect(spins[true]).toBeLessThan(spins[false] * 0.5)
		end)

		t.it("Focus boost adds power while charge lasts, then recharges", function()
			local plain = VehicleRig.new(env, "sentinel_pi", { fps = 60 })
			plain:setSpeed(60 / MPH)
			plain:run(3, function(input)
				input.throttle = 1
				return false
			end)
			local boosted = VehicleRig.new(env, "sentinel_pi", { fps = 60 })
			boosted:setSpeed(60 / MPH)
			boosted:run(3, function(input)
				input.throttle = 1
				input.boost = true
				return false
			end)
			expect(boosted:forwardSpeed()).toBeGreaterThan(plain:forwardSpeed() + 4) -- 3 s: both have done the 3-4 shift
			expect(boosted.out.boost).toBeLessThan(1)
			local spec = boosted.spec
			-- held until empty: it runs dry, then stays off while still held
			local emptied, reengaged = false, false
			boosted:run(spec.boost.duration + 2, function(input, _, rr)
				input.boost = true
				if rr.out.boost == 0 then
					emptied = true
				elseif emptied and rr.out.boosting then
					reengaged = true
				end
				return false
			end)
			expect(emptied).toBe(true)
			expect(reengaged).toBe(false)
			expect(boosted.out.boosting).toBe(false)
			-- released, it recharges at 1/recharge per second and works again
			local before = boosted.out.boost
			boosted:run(2, function(input)
				input.boost = false
				return false
			end)
			expect(boosted.out.boost).toBeNear(before + 2 / spec.boost.recharge, 0.02)
			boosted:run(0.2, function(input)
				input.boost = true
				return false
			end)
			expect(boosted.out.boosting).toBe(true)
		end)

		t.it("reports per-wheel visuals and telemetry", function()
			local r = VehicleRig.new(env, "vantage", { fps = 60 })
			r:run(2, function(input)
				input.throttle = 1
				input.steer = 0.5
				return false
			end)
			local out = r.out
			expect(#out.wheels).toBe(4)
			expect(out.wheels[1].steer).toBeGreaterThan(0)
			expect(out.wheels[3].steer).toBe(0)
			expect(out.wheels[3].spin).toBeGreaterThan(1)
			expect(out.wheels[1].load).toBeGreaterThan(0)
			expect(out.speed).toBeGreaterThan(10)
			expect(out.rpm).toBeGreaterThan(r.spec.engine.idle)
			expect(out.substeps).toBe(2)
		end)
	end)

	t.describe("Drivetrain and ChassisSpec", function()
		t.it("builds a torque curve that peaks where it was asked to", function()
			local curve =
				ChassisSpec.engineCurve({ torque = 500, torqueRpm = 4000, powerRpm = 5800, low = 0.7 }, 800, 6500)
			local bestTorque, bestTorqueRpm, bestPower, bestPowerRpm = 0, 0, 0, 0
			for _, point in curve do
				if point[2] > bestTorque then
					bestTorque, bestTorqueRpm = point[2], point[1]
				end
				if point[1] * point[2] > bestPower then
					bestPower, bestPowerRpm = point[1] * point[2], point[1]
				end
			end
			expect(bestTorque).toBeNear(500, 25)
			expect(bestTorqueRpm).toBeNear(4000, 500)
			expect(bestPowerRpm).toBeNear(5800, 500)
		end)

		t.it("spaces gears so top gear meets the governed speed at topRpm", function()
			for _, def in Catalog.all() do
				local d = def.chassis.derived
				for gear = 2, d.gearCount do
					expect(d.gearTotal[gear]).toBeLessThan(d.gearTotal[gear - 1])
				end
				local rpm = Drivetrain.roadRpm(d, d.gearCount, def.topSpeed, def.chassis.geometry.radius[3])
				expect(rpm).toBeLessThan(def.chassis.engine.redline)
			end
		end)

		t.it("refuses a manual downshift that would over-rev", function()
			local spec = Catalog.get("sentinel").chassis
			local state = ChassisSim.newState(spec)
			state.gear = 4
			local input = idleInput()
			input.manual = true
			input.shiftDown = true
			Drivetrain.update(spec.derived, state, input, spec.limits.topSpeed * 0.8, spec.geometry.radius[3], 1 / 60)
			expect(state.gear).toBe(4)
			Drivetrain.update(spec.derived, state, input, 20, spec.geometry.radius[3], 1 / 60)
			expect(state.gear).toBe(3)
		end)
	end)
end
