--[[
	Vehicle dynamics, every catalog vehicle, on the offline rig
	(tests/sim/VehicleRig): the real ChassisSim output is held for a whole
	rendered frame while a 240 Hz rigid body integrates, as in the engine.

	These numbers validate the model's maths, not Roblox physics.
	Set PR_VEHICLE_REPORT=1 to print the measured table.
]]

return function(t)
	local VehicleRig = t.load("sim/VehicleRig")
	local expect = t.expect

	local MPH = VehicleRig.MPH_PER_SPS
	local REAL_G = 9.81 / 0.28 -- studs/s² per real-world g
	local FPS_LIST = { 20, 30, 60, 144, 240 }

	local env = t.newEnv({ side = "server" })
	local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")

	local function rig(id: string, options: { [string]: any }?)
		return VehicleRig.new(env, id, options)
	end

	local function moved(r: any, x0: number, y0: number, z0: number): number
		local b = r.body
		return math.sqrt((b.px - x0) ^ 2 + (b.py - y0) ^ 2 + (b.pz - z0) ^ 2)
	end

	for _, def in Catalog.all() do
		local id = def.id
		t.describe(id, function()
			t.it("sits motionless at ride height at 20/30/60/144/240 FPS", function()
				for _, fps in FPS_LIST do
					local r = rig(id, { fps = fps })
					r:run(1)
					local b = r.body
					local x0, y0, z0 = b.px, b.py, b.pz
					local heights = {}
					r:run(4, function(_, _, rr)
						table.insert(heights, rr:rideHeight())
						return false
					end)
					expect(r:isFinite()).toBe(true)
					expect(moved(r, x0, y0, z0)).toBeLessThan(0.01)
					expect(r:speed()).toBeLessThan(0.01)
					expect(math.abs(b.wx) + math.abs(b.wy) + math.abs(b.wz)).toBeLessThan(0.005)
					local low, high = math.huge, -math.huge
					for _, h in heights do
						low, high = math.min(low, h), math.max(high, h)
					end
					expect(high - low).toBeLessThan(0.01) -- no oscillation
					expect(r:rideHeight()).toBeNear(r.spec.geometry.comHeight, 0.05)
					expect(b.hullContacts).toBe(0)
				end
			end)

			t.it("settles from a drop without bottoming on the hull at 20 FPS", function()
				local r = rig(id, { fps = 20, drop = 1.5 })
				r:run(2)
				expect(r:isFinite()).toBe(true)
				expect(r.body.hullContacts).toBe(0)
				expect(r:rideHeight()).toBeNear(r.spec.geometry.comHeight, 0.03)
				expect(r:speed()).toBeLessThan(0.05)
			end)

			t.it("launches to 60 mph in its garage-card time and reaches its governed top speed", function()
				local r = rig(id, { fps = 60 })
				local t60, t100 = r:launch(30)
				expect(t60).toBeTruthy()
				expect(t100).toBeTruthy()
				expect(t60 :: number).toBeNear(def.zeroToSixty, 0.1)
				local best = r:flatOut(80)
				expect(best).toBeBetween(def.topSpeed * 0.97, def.topSpeed * 1.03)
				expect(r:isFinite()).toBe(true)
			end)

			t.it("upshifts in order without hunting; cruising holds its gear", function()
				local r = rig(id, { fps = 60 })
				local last, downs = 1, 0
				r:run(40, function(input, _, rr)
					input.throttle = 1
					if rr.out.gear < last then
						downs += 1
					end
					last = rr.out.gear
					return false
				end)
				expect(downs).toBe(0)
				expect(r.shifts).toBeLessOrEqual(r.spec.derived.gearCount - 1)
				for _, mph in { 35, 55, 75, 95, 120 } do
					local c = rig(id, { fps = 60 })
					local target = mph / MPH
					c:setSpeed(target)
					c:run(2, function(input, _, rr)
						VehicleRig.holdSpeed(rr, input, target)
						return false
					end)
					local before = c.shifts
					c:run(6, function(input, _, rr)
						VehicleRig.holdSpeed(rr, input, target)
						return false
					end)
					expect(c.shifts - before).toBe(0)
				end
			end)

			t.it("manual gearbox holds its gear and runs into the limiter", function()
				local r = rig(id, { fps = 60, manual = true })
				local peak = 0
				r:run(8, function(input, _, rr)
					input.throttle = 1
					peak = math.max(peak, rr.out.rpm)
					return false
				end)
				local redline = r.spec.engine.redline
				expect(r.out.gear).toBe(1)
				expect(peak).toBeBetween(redline, redline * 1.035)
				-- the limiter caps road speed at first gear's redline speed
				local capped = redline / r.spec.derived.gearTotal[1] * 2 * math.pi / 60 * r.spec.geometry.radius[3]
				expect(r:forwardSpeed()).toBeLessThan(capped * 1.06)
				-- and an upshift request is honoured
				r.input.shiftUp = true
				r:run(1, function(input)
					input.throttle = 1
					return false
				end)
				expect(r.out.gear).toBe(2)
			end)

			t.it("brakes from 60 mph to a stop in a short, straight line", function()
				local r = rig(id, { fps = 60 })
				local distance = r:brakeFrom(60 / MPH)
				expect(distance).toBeBetween(30, 75)
				expect(math.abs(r:yaw())).toBeLessThan(math.rad(1))
				expect(r:isFinite()).toBe(true)
			end)

			t.it("holds a steady skidpad at 80 mph", function()
				local r = rig(id, { fps = 60 })
				local lateral, slip = r:skidpad(80 / MPH)
				expect(lateral / REAL_G).toBeGreaterThan(1.7)
				expect(slip).toBeLessThan(math.rad(10))
			end)

			t.it("changes lanes at 100 mph without losing the car", function()
				local r = rig(id, { fps = 60 })
				-- 0.4 of the stick (was 0.25): on the highway the stick now asks
				-- for a share of the grip instead of a wheel angle, of which a
				-- quarter already used more than half the grip
				local slip, yawRate, heading, offset = r:laneChange(100 / MPH, 0.4, 1.6)
				expect(offset).toBeGreaterThan(14)
				expect(slip).toBeLessThan(math.rad(8))
				expect(heading).toBeLessThan(math.rad(3))
				expect(yawRate).toBeLessThan(0.02)
				-- a violent full-stick swerve (open loop, heading swings ~30°;
				-- half stick before the highway steering law) does not spin
				-- the car: it ends settled and driving straight
				local s = rig(id, { fps = 30 })
				local swerveSlip, swerveYawRate = s:laneChange(100 / MPH, 1, 1.6)
				expect(swerveSlip).toBeLessThan(math.rad(8))
				expect(math.abs(s:sideslip())).toBeLessThan(math.rad(2))
				expect(swerveYawRate).toBeLessThan(0.05)
				expect(s:isFinite()).toBe(true)
			end)

			t.it("rotates on the handbrake", function()
				local r = rig(id, { fps = 60 })
				local heading = r:handbrakeTurn(40 / MPH, 1.5)
				expect(heading).toBeGreaterThan(math.rad(60))
				expect(r:isFinite()).toBe(true)
			end)

			t.it("behaves the same at 30 and 20 FPS as at 60 FPS", function()
				local results = {}
				for _, fps in { 20, 30, 60 } do
					local a = rig(id, { fps = fps })
					local t60 = a:launch(30) :: number
					local b = rig(id, { fps = fps })
					local lateral = b:skidpad(80 / MPH)
					local c = rig(id, { fps = fps })
					local distance = c:brakeFrom(60 / MPH)
					results[fps] = { t60, lateral, distance }
				end
				-- stated tolerances: 30 FPS within 2 % (0-60, braking) and 3 %
				-- (skidpad) of 60 FPS; 20 FPS within 3 % and 5 %
				local tolerance = { [30] = { 0.02, 0.03, 0.02 }, [20] = { 0.03, 0.05, 0.03 } }
				for _, fps in { 20, 30 } do
					for index = 1, 3 do
						local reference = results[60][index]
						expect(results[fps][index]).toBeNear(reference, reference * tolerance[fps][index])
					end
				end
			end)

			t.it("holds still on a 15 degree slope facing up or down, and starts uphill", function()
				for _, heading in { 0, math.pi } do
					local r = rig(id, { fps = 30, ground = { slope = 15 }, heading = heading })
					r:run(2)
					local b = r.body
					local x0, y0, z0 = b.px, b.py, b.pz
					r:run(8)
					expect(moved(r, x0, y0, z0)).toBeLessThan(0.01)
					expect(r.body.hullContacts).toBe(0)
				end
				local up = rig(id, { fps = 30, ground = { slope = 15 } })
				up:run(1)
				up:run(4, function(input)
					input.throttle = 1
					return false
				end)
				expect(up:forwardSpeed()).toBeGreaterThan(30)
			end)

			t.it("reverses when the brake is held at a standstill", function()
				local r = rig(id, { fps = 60 })
				r:run(4, function(input)
					input.brake = 1
					return false
				end)
				expect(r.out.gear).toBe(-1)
				expect(r:forwardSpeed()).toBeLessThan(-20)
				expect(r:forwardSpeed()).toBeGreaterThan(-r.spec.limits.reverseSpeed * 1.05)
				-- throttle stops it and selects first again
				r:run(4, function(input)
					input.brake = 0
					input.throttle = 1
					return false
				end)
				expect(r.out.gear).toBeGreaterOrEqual(1)
				expect(r:forwardSpeed()).toBeGreaterThan(0)
			end)

			t.it("crosses a bump and a banked road at speed", function()
				local r = rig(id, { fps = 30, ground = { bump = { z = -150, length = 12, height = 0.6 } } })
				r:setSpeed(80 / MPH)
				r:run(3, function(input, _, rr)
					VehicleRig.holdSpeed(rr, input, 80 / MPH)
					return false
				end)
				expect(r:isFinite()).toBe(true)
				expect(math.abs(r:yaw())).toBeLessThan(math.rad(2))
				local bank = rig(id, { fps = 30, ground = { bank = 10 } })
				bank:run(3)
				expect(bank:isFinite()).toBe(true)
				expect(bank:speed()).toBeLessThan(0.05)
			end)
		end)
	end
end
