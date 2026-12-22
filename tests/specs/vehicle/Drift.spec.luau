--[[
	Slides with traction control switched off (ChassisDrift): a keyboard driver
	must be able to hold one, steer it, swing it over and leave it. The model's
	maths in the offline rig, not Roblox physics.
]]

return function(t)
	local VehicleRig = t.load("sim/VehicleRig")
	local expect = t.expect
	local MPH = VehicleRig.MPH_PER_SPS
	local env = t.newEnv({ side = "server" })
	local Drift = env.require("ReplicatedStorage/Shared/Vehicle/ChassisDrift")
	local CARS = { "sentinel", "outrider", "warden", "stratos", "rally_rs", "apex", "monarch" }

	local function new(id: string, mph: number, fps: number?, tcs: boolean?): any
		local rig = VehicleRig.new(env, id, { fps = fps or 60, tcs = tcs == true, stability = tcs == true })
		rig:setSpeed(mph / MPH)
		return rig
	end

	-- nose to the right of the direction of travel, degrees
	local function angle(rig: any): number
		local b = rig.body
		local side = b.r00 * b.vx + b.r10 * b.vy + b.r20 * b.vz
		return math.deg(math.atan2(-side, rig:forwardSpeed()))
	end

	-- Drives `seconds`; `keys(time)` gives steer (-1, 0, 1), throttle, handbrake.
	local function drive(
		rig: any,
		seconds: number,
		keys: (time: number) -> (number, number, boolean?)
	): (number, number)
		local steer, least, most = 0, math.huge, -math.huge
		rig:run(seconds, function(input, time)
			local want, throttle, handbrake = keys(time)
			steer += (want - steer) * (1 - math.exp(-(if want == 0 then 14 else 9) / rig.fps))
			input.steer, input.throttle, input.handbrake = steer, throttle, handbrake == true
			local now = angle(rig)
			least, most = math.min(least, now), math.max(most, now)
			return false
		end)
		return least, most
	end

	local function flick(rig: any)
		drive(rig, 0.55, function(time)
			return 1, 0, time > 0.15
		end)
	end

	t.it("holds the angle on the throttle without steering, for every car, 45 to 110 mph, 30 to 144 FPS", function()
		for _, id in CARS do
			for _, mph in { 45, 75, 110 } do
				for _, fps in { 30, 60, 144 } do
					local rig = new(id, mph, fps)
					flick(rig)
					drive(rig, 1, function()
						return 0, 1
					end)
					local least, most = drive(rig, 3, function()
						return 0, 1
					end)
					if least <= 15 then
						error(string.format("%s at %d mph, %d FPS: %.1f degrees", id, mph, fps, least))
					end
					expect(most).toBeLessThan(35)
					expect(rig.out.drift).toBeGreaterThan(0.9)
					expect(rig:speed() * MPH).toBeGreaterThan(mph * 0.5) -- it does not eat the speed
					expect(rig:speed() * MPH).toBeLessThan(mph + 15) -- the strong cars pull through it
				end
			end
		end
	end)

	t.it("steering into the slide opens it, against it swings to the other side, a tap ends it", function()
		for _, id in CARS do
			local rig = new(id, 75)
			flick(rig)
			drive(rig, 1.5, function()
				return 1, 1
			end)
			expect(angle(rig)).toBeBetween(33, 52)
			drive(rig, 2, function()
				return -1, 1
			end)
			expect(angle(rig)).toBeBetween(-52, -33)
			drive(rig, 2, function(time)
				return if time < 0.45 then 1 else 0, 1
			end)
			expect(math.abs(angle(rig))).toBeLessThan(30)
			-- off the throttle with the wheel straight the car comes back to grip
			drive(rig, 2.5, function()
				return 0, 0
			end)
			expect(math.abs(angle(rig))).toBeLessThan(3)
			expect(rig.out.drift).toBeLessThan(0.1)
		end
	end)

	t.it("without a slide the car drives as before: same lane change at 100 to 200 mph", function()
		for _, id in CARS do
			for _, mph in { 100, 150, 200 } do
				if VehicleRig.new(env, id).spec.limits.topSpeed * MPH < mph then
					continue
				end
				local function change(tcs: boolean): (number, number)
					local rig = new(id, mph, 60, tcs)
					local least, most = drive(rig, 2.5, function(time)
						return if time < 0.4 then 1 elseif time < 0.8 then -1 else 0, 0.5
					end)
					return rig.body.px, math.max(-least, most)
				end
				local on = change(true)
				local off, slip = change(false)
				expect(off).toBeNear(on, math.max(2, math.abs(on) * 0.2))
				expect(slip).toBeLessThan(8)
			end
		end
	end)

	t.it("lifting off catches the car, and so does traction control after a pull of the handbrake", function()
		for _, id in CARS do
			for _, tcs in { true, false } do
				for _, fps in { 30, 60 } do
					local rig = new(id, 75, fps, tcs)
					flick(rig)
					if not tcs then
						drive(rig, 1, function()
							return 0, 1
						end)
					end
					local before = rig:speed()
					local least = drive(rig, 1.5, function()
						return 0, if tcs then 1 else 0
					end)
					expect(math.abs(angle(rig))).toBeLessThan(3)
					expect(least).toBeGreaterThan(-12) -- no snap to the other side
					expect(rig:speed()).toBeGreaterThan(before * 0.7)
				end
			end
		end
	end)

	t.it("holding the handbrake still turns the car right round", function()
		local rig = new("warden", 60, 60, true)
		local _, most = drive(rig, 2.2, function()
			return 1, 0, true
		end)
		expect(most).toBeGreaterThan(90)
		expect(rig.out.drift).toBe(0)
	end)

	t.it("is a pure rule: no aid when slow, spinning, too fast or not sliding", function()
		local one = math.rad(30)
		expect(Drift.engage(0, true, one, 100, 1)).toBe(1)
		expect(Drift.engage(0, false, one, 100, 1)).toBe(0)
		expect(Drift.engage(0, true, one, 5, 1)).toBe(0)
		expect(Drift.engage(0, true, math.rad(3), 100, 1)).toBe(0)
		expect(Drift.engage(0, true, math.rad(120), 100, 1)).toBe(0)
		expect(Drift.engage(0, true, one, Drift.FADE_TO + 1, 1)).toBe(0)
		expect(Drift.hold(0)).toBe(0)
		expect(Drift.hold(1)).toBe(1)
		expect(Drift.target(one, 1, 0)).toBe(0)
		expect(Drift.target(one, 0, 1)).toBeNear(Drift.HOLD, 1e-6)
		expect(Drift.target(one, 1, 1)).toBeNear(Drift.FULL, 1e-6)
		expect(Drift.target(one, -1, 1)).toBeNear(-Drift.FULL, 1e-6)
		-- the force it gives back never pushes a car that is not being slowed
		local _, x, z = Drift.aid(1, 0, 1, -40, -80, 0, 0, -10, 100, 6, 20)
		expect(math.abs(x) + math.abs(z)).toBe(0)
	end)
end
