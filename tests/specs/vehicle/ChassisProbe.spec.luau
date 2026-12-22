--[[
	ChassisProbe: the contact plane under each wheel from two sphere casts.
	Exact casts over box roads (tests/sim/RoadScene).
]]

return function(t)
	local RoadScene = t.load("sim/RoadScene")
	local expect = t.expect
	local env = t.newEnv({ side = "server" })
	local Probe = env.require("ReplicatedStorage/Shared/Vehicle/ChassisProbe")
	local Bridge = env.require("ReplicatedStorage/Shared/Vehicle/ChassisBridge")
	local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
	local spec = Catalog.get("apex").chassis
	local radius = spec.geometry.radius[1]

	-- A car at ride height at z, driving forward (-Z) at `speed`, probed once.
	local function probe(scene: any, z: number, speed: number, dt: number, tweak: ((any) -> ())?): { any }
		local body = Bridge.newBody()
		body.pz = z
		body.py = scene:ground(0, z, 50) + spec.geometry.comHeight
		body.vz = -speed
		if tweak then
			tweak(body)
		end
		local contacts = Bridge.newContacts()
		Probe.update(spec, body, contacts, dt, function(...)
			local hit, distance, nx, ny, nz = scene:cast(...)
			return hit, distance, nx, ny, nz, 0.9
		end)
		return contacts
	end

	local function slopeOf(contact: any): number -- rise per stud of forward travel
		return contact.nz / contact.ny
	end

	t.it("flat road: vertical normal, distance to ride height, the surface's grip", function()
		local scene = RoadScene.slabs({ { length = 200 }, { length = 200 } })
		for _, contact in probe(scene, -100, 300, 1 / 60) do
			expect(contact.hit).toBe(true)
			expect(contact.ny).toBeNear(1, 1e-9)
			expect(contact.distance).toBeNear(spec.geometry.castUp, 1e-6)
			expect(contact.grip).toBe(0.9)
		end
	end)

	t.it("a lip in the road is its height, not a steep face", function()
		local scene = RoadScene.slabs({ { length = 160 }, { length = 200, step = 0.05 } })
		-- the raw cast on the edge reports a tilted normal
		local steepest = 0
		for back = 0.02, radius, 0.02 do
			local hit, _, _, _, nz = scene:cast(0, 0.05 + radius + 0.5, -100 + back, 0, -3, 0, radius)
			if hit then
				steepest = math.max(steepest, math.abs(nz))
			end
		end
		expect(steepest).toBeGreaterThan(0.2)
		-- the probed plane never exceeds the lip spread over the travel
		local speed, dt = 300, 1 / 60
		for z = -90, -110, -0.13 do
			for _, contact in probe(scene, z, speed, dt) do
				expect(contact.hit).toBe(true)
				expect(math.abs(slopeOf(contact))).toBeLessThan(0.05 / (speed * dt) + 1e-3)
			end
		end
	end)

	t.it("follows a ramp's slope and a bank's tilt", function()
		local ramp = RoadScene.slabs({ { length = 400, slope = 0.08 } })
		local body = function(b)
			b.vy = 0.08 * 200
		end
		for _, contact in probe(ramp, -150, 200, 1 / 60, body) do
			expect(slopeOf(contact)).toBeNear(0.08, 0.004)
		end
	end)

	t.it("standing still it still knows the slope", function()
		local ramp = RoadScene.slabs({ { length = 400, slope = 0.1 } })
		for _, contact in probe(ramp, -150, 0, 1 / 60) do
			expect(slopeOf(contact)).toBeNear(0.1, 0.004)
		end
	end)

	t.it("a wheel in the air is a miss; one about to land gets the road ahead", function()
		local scene = RoadScene.slabs({ { length = 400 } })
		for _, contact in
			probe(scene, -100, 300, 1 / 60, function(b)
				b.py += 6
			end)
		do
			expect(contact.hit).toBe(false)
		end
		-- just above the reach of the suspension, sinking at 60 studs/s: found
		-- already now, at its real distance (the sim leaves it unloaded until
		-- it arrives inside the frame)
		local contacts = probe(scene, -100, 300, 1 / 30, function(b)
			b.py += 1.5
			b.vy = -60
		end)
		for _, contact in contacts do
			expect(contact.hit).toBe(true)
			expect(contact.distance).toBeNear(spec.geometry.castUp + 1.5, 1e-6)
			expect(contact.ny).toBeNear(1, 1e-6)
		end
	end)

	t.it("sliding sideways or backwards keeps an upright, finite plane", function()
		local scene = RoadScene.slabs({ { length = 160 }, { length = 200, step = 0.05 } })
		for _, velocity in { { 200, 0 }, { -200, 30 }, { 0, 200 }, { 140, -140 } } do
			for _, contact in
				probe(scene, -101, 0, 1 / 60, function(b)
					b.vx, b.vz = velocity[1], velocity[2]
				end)
			do
				expect(contact.hit).toBe(true)
				expect(contact.ny).toBeGreaterThan(0.99)
				expect(contact.nx ^ 2 + contact.ny ^ 2 + contact.nz ^ 2).toBeNear(1, 1e-9)
			end
		end
	end)
end
