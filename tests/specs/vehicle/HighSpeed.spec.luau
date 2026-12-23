--[[
	Driving at 100 to 263 mph, the range the game is about: the road's own part
	seams, the river bridge, a lane change with a full key, a tap, hands off.
	Exact sphere casts over boxes (tests/sim/RoadScene), 240 Hz body.

	These numbers validate the model's maths, not Roblox physics. The full
	tables: tools/vehicle/highspeed.luau and tools/vehicle/roadrun.luau.
]]

return function(t)
	local HighSpeed = t.load("sim/HighSpeed")
	local RoadScene = t.load("sim/RoadScene")
	local VehicleRig = t.load("sim/VehicleRig")
	local expect = t.expect

	local MPH = VehicleRig.MPH_PER_SPS
	local env = t.newEnv({ side = "server" })
	-- one car per character: soft sedan, tall SUV, muscle, supercar
	local CARS = { "sentinel", "outrider", "warden", "apex", "monarch" }

	local function profile(name: string): any
		for _, entry in HighSpeed.profiles(RoadScene) do
			if entry.name == name then
				return entry.scene
			end
		end
		error("no profile " .. name)
	end

	t.describe("road seams", function()
		-- before 2026-12-22 a 0.05-stud lip gave 3 to 4 times the car's weight
		-- in one frame, and at 263 mph and 30 FPS threw the car off the road
		t.it("0.05-stud lips every 60 studs stay a rattle at every frame rate", function()
			local scene = profile("seams 0.05")
			for _, id in CARS do
				for _, mph in { 150, 200, 263 } do
					for _, fps in { 30, 60, 144 } do
						local r = HighSpeed.straight(env, VehicleRig, id, scene, mph / MPH, fps, 5)
						expect(r.contact).toBe(1)
						expect(r.hull).toBe(0)
						expect(r.peak).toBeLessThan(0.45)
						expect(r.lost).toBeLessThan(0.03)
					end
				end
			end
		end)

		t.it("the faceted bridge ramps keep all wheels on the road", function()
			local scene = profile("bridge ramps, 60-stud facets")
			for _, id in CARS do
				for _, fps in { 30, 60, 144 } do
					local r = HighSpeed.straight(env, VehicleRig, id, scene, 263 / MPH, fps, 6)
					expect(r.contact).toBe(1)
					expect(r.hull).toBe(0)
					expect(r.peak).toBeLessThan(0.9)
				end
			end
		end)
	end)

	t.describe("handling at speed", function()
		for _, id in CARS do
			t.it(id .. " changes lanes with a full key at 150 and 200 mph and settles at once", function()
				for _, mph in { 100, 150, 200, 260 } do
					local h = HighSpeed.handling(env, VehicleRig, id, mph / MPH, 60)
					expect(h.laneTime).toBeLessThan(1)
					-- lanes are 14 studs wide; keys are released on a frame, and one
					-- frame of steering is worth up to 4 studs at 260 mph
					expect(h.laneError).toBeLessThan(if mph > 200 then 2.5 else 2)
					expect(h.settle).toBeLessThan(0.8)
					expect(h.yawOvershoot).toBeLessThan(0.35) -- 0.7 to 1.1 before
					expect(math.deg(h.peakSlip)).toBeLessThan(6) -- 14 to 45 before
					expect(h.drift).toBeLessThan(0.5)
					expect(h.brakeYaw).toBeLessThan(math.rad(1))
					expect(h.tap).toBeBetween(3, 14) -- a tap is a correction, not a swerve
				end
			end)

			t.it(id .. " feels the same at 30 and 144 FPS", function()
				local slow = HighSpeed.handling(env, VehicleRig, id, 200 / MPH, 30)
				local fast = HighSpeed.handling(env, VehicleRig, id, 200 / MPH, 144)
				expect(slow.grip).toBeNear(fast.grip, fast.grip * 0.05)
				expect(slow.brake).toBeNear(fast.brake, fast.brake * 0.03)
				expect(slow.tap).toBeNear(fast.tap, fast.tap * 0.3)
				expect(math.deg(slow.peakSlip)).toBeLessThan(7)
			end)
		end

		t.it("still slides when asked: the handbrake breaks the rear loose at 90 mph", function()
			for _, id in CARS do
				local rig = VehicleRig.new(env, id, { fps = 60 })
				local heading = rig:handbrakeTurn(90 / MPH, 1.5)
				expect(heading).toBeGreaterThan(math.rad(45))
				expect(rig:isFinite()).toBe(true)
			end
		end)
	end)
end
