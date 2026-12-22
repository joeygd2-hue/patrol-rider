-- Pure radar maths: beam edges per antenna, moving-mode speed, cross
-- traffic, target / fast selection, auto-lock and lock hold.

return function(t)
	local expect = t.expect
	local RadarMath, RadarConfig, Units
	local CFrame, Vector3

	t.beforeEach(function()
		local env = t.newEnv({ side = "client" })
		RadarMath = env.require("ReplicatedStorage/Shared/Radar/RadarMath")
		RadarConfig = env.require("ReplicatedStorage/Shared/Config/RadarConfig")
		Units = env.require("ReplicatedStorage/Shared/Core/Units")
		CFrame, Vector3 = env.roblox.CFrame, env.roblox.Vector3
	end)

	-- Patrol car at the origin facing -Z (north).
	local function patrol(): any
		return CFrame.lookAt(Vector3.new(0, 1, 0), Vector3.new(0, 1, -10))
	end

	local function target(id: number, x: number, z: number, vz: number, limit: number?): any
		return { id = id, position = Vector3.new(x, 1, z), velocity = Vector3.new(0, 0, vz), speedLimit = limit or 100 }
	end

	t.describe("beam", function()
		t.it("covers the corridor ahead (front) and behind (rear) up to each range", function()
			local front = RadarConfig.Antennas.front
			local rear = RadarConfig.Antennas.rear
			expect((RadarMath.inBeam(patrol(), "front", Vector3.new(0, 1, -front.range + 1)))).toBe(true)
			expect((RadarMath.inBeam(patrol(), "front", Vector3.new(0, 1, -front.range - 1)))).toBe(false)
			expect((RadarMath.inBeam(patrol(), "front", Vector3.new(0, 1, 50)))).toBe(false)
			expect((RadarMath.inBeam(patrol(), "rear", Vector3.new(0, 1, rear.range - 1)))).toBe(true)
			expect((RadarMath.inBeam(patrol(), "rear", Vector3.new(0, 1, rear.range + 1)))).toBe(false)
			expect((RadarMath.inBeam(patrol(), "rear", Vector3.new(0, 1, -50)))).toBe(false)
			-- width: the corridor edge, widening with range
			local near = front.halfWidth + 10 * math.tan(front.spread)
			expect((RadarMath.inBeam(patrol(), "front", Vector3.new(near - 0.5, 1, -10)))).toBe(true)
			expect((RadarMath.inBeam(patrol(), "front", Vector3.new(near + 0.5, 1, -10)))).toBe(false)
			local far = front.halfWidth + 500 * math.tan(front.spread)
			expect((RadarMath.inBeam(patrol(), "front", Vector3.new(far - 0.5, 1, -500)))).toBe(true)
			-- another level (overpass) is out of the beam
			expect((RadarMath.inBeam(patrol(), "front", Vector3.new(0, 40, -100)))).toBe(false)
			-- tolerance widens it (server verification)
			expect((RadarMath.inBeam(patrol(), "front", Vector3.new(0, 1, -front.range - 50), { rangeFactor = 1.2 }))).toBe(
				true
			)
		end)
	end)

	t.describe("measurement", function()
		t.it("measures ground speed in moving mode for same-direction and oncoming cars", function()
			-- patrol at 100 studs/s north; a car ahead at 130 north (pulling away)
			local v = Vector3.new(0, 0, -100)
			local away = RadarMath.measure(patrol(), v, "front", target(1, 4, -200, -130, 105))
			expect(away.speed).toBeNear(130, 0.5)
			expect(away.direction).toBe("receding")
			expect(away.overLimit).toBeNear(25, 0.5)
			-- a slower car ahead: closing
			local slow = RadarMath.measure(patrol(), v, "front", target(2, -4, -150, -60))
			expect(slow.speed).toBeNear(60, 0.5)
			expect(slow.direction).toBe("approaching")
			-- an oncoming car on the left: closing fast, speed is its own
			local oncoming = RadarMath.measure(patrol(), v, "front", target(3, -20, -300, 90))
			expect(oncoming.speed).toBeNear(90, 1.5)
			expect(oncoming.direction).toBe("approaching")
			-- rear antenna: a car catching up from behind
			local behind = RadarMath.measure(patrol(), v, "rear", target(4, 0, 120, -150))
			expect(behind.speed).toBeNear(150, 0.5)
			expect(behind.direction).toBe("approaching")
			-- strength falls with range
			expect(slow.strength).toBeGreaterThan(away.strength)
			expect(away.strength).toBeBetween(0, 1)
		end)

		t.it("ignores parked cars and cross traffic", function()
			local v = Vector3.new(0, 0, -100)
			expect(RadarMath.measure(patrol(), v, "front", target(1, 0, -100, 0))).toBeNil()
			local cross =
				{ id = 2, position = Vector3.new(0, 1, -100), velocity = Vector3.new(80, 0, 0), speedLimit = 50 }
			expect(RadarMath.measure(patrol(), v, "front", cross)).toBeNil()
			local diagonal =
				{ id = 3, position = Vector3.new(0, 1, -100), velocity = Vector3.new(60, 0, -80), speedLimit = 50 }
			expect(RadarMath.measure(patrol(), v, "front", diagonal)).toBeTruthy() -- 37° is still parallel enough
		end)
	end)

	t.describe("selection and locks", function()
		t.it("picks TARGET = nearest and FAST = fastest other car faster than it", function()
			local v = Vector3.new(0, 0, -100)
			local targets = {
				target(1, 0, -120, -90),
				target(2, 14, -300, -150),
				target(3, -14, -400, -120),
				target(4, 0, 200, -200), -- behind: not in the front beam
			}
			local t1, fast = RadarMath.scan(patrol(), v, "front", targets)
			expect(t1.carId).toBe(1)
			expect(fast.carId).toBe(2)
			-- the nearest is also the fastest: no FAST
			local t2, fast2 =
				RadarMath.scan(patrol(), v, "front", { target(1, 0, -120, -200), target(2, 0, -300, -90) })
			expect(t2.carId).toBe(1)
			expect(fast2).toBeNil()
			-- nothing in the beam
			local none, noFast = RadarMath.scan(patrol(), v, "front", { target(1, 0, 200, -90) })
			expect(none).toBeNil()
			expect(noFast).toBeNil()
			-- manual lock prefers FAST
			expect(RadarMath.manualChoice(t1, fast).carId).toBe(2)
			expect(RadarMath.manualChoice(t1, nil).carId).toBe(1)
		end)

		t.it("auto-locks only over the threshold and holds a lock briefly after the car leaves", function()
			local threshold = Units.fromMph(15)
			local v = Vector3.new(0, 0, -100)
			local limit = 100
			local legal = RadarMath.measure(patrol(), v, "front", target(1, 0, -100, -(limit + threshold - 1), limit))
			expect(RadarMath.autoLockChoice(legal, nil, threshold)).toBeNil()
			local speeder = RadarMath.measure(patrol(), v, "front", target(2, 0, -300, -(limit + threshold + 1), limit))
			expect(RadarMath.autoLockChoice(legal, speeder, threshold).carId).toBe(2)
			expect(RadarMath.autoLockChoice(speeder, nil, threshold).carId).toBe(2)

			local lock = RadarMath.newLock(speeder, 10)
			expect(RadarMath.updateLock(lock, speeder, 10.5)).toBe(true)
			expect(lock.lastSeen).toBe(10.5)
			-- out of the beam: held for LockHold seconds, then cleared
			expect(RadarMath.updateLock(lock, nil, 10.5 + RadarConfig.LockHold - 0.1)).toBe(true)
			expect(RadarMath.updateLock(lock, nil, 10.5 + RadarConfig.LockHold + 0.1)).toBe(false)
			-- a different car does not refresh the lock
			local fresh = RadarMath.newLock(speeder, 0)
			expect(RadarMath.updateLock(fresh, legal, RadarConfig.LockHold + 1)).toBe(false)
		end)
	end)
end
