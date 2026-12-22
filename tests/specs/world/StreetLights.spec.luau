-- Street lights: no road without one, no pole in a lane, housings and arms on the client.

return function(t)
	local expect = t.expect

	t.it("puts a lamp near every stretch of every road, and no pole in a lane", function()
		local env = t.newEnv({ side = "server" })
		local function shared(path)
			return env.require("ReplicatedStorage/Shared/" .. path)
		end
		local plan = shared("World/CityPlan").generate(shared("Config/GameConfig").WorldSeed)
		local Kit = shared("World/Build/Kit")
		local folder = env.roblox.Instance.new("Folder")
		folder.Parent = env.workspace
		local jobs = {}
		shared("World/Props/StreetLights").jobs(Kit.new(folder), plan, jobs)
		for _, job in jobs do
			job()
		end
		local CELL = 200
		local lamps, poles = {}, {}
		local function put(grid, p)
			local key = math.floor(p.X / CELL) * 10000 + math.floor(p.Z / CELL)
			grid[key] = grid[key] or {}
			table.insert(grid[key], p)
		end
		for _, part in folder:GetDescendants() do
			if part.Name == "LampHead" then
				put(lamps, part.CFrame.Position)
			elseif part.Name == "LightPole" then
				put(poles, part.CFrame.Position - env.roblox.Vector3.new(0, part.Size.Y / 2, 0))
			end
		end
		local function nearest(grid, p, height)
			local best = math.huge
			local cx, cz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
			for dx = -1, 1 do
				for dz = -1, 1 do
					for _, q in grid[(cx + dx) * 10000 + cz + dz] or {} do
						if math.abs(q.Y - p.Y) < height then
							best = math.min(best, math.sqrt((q.X - p.X) ^ 2 + (q.Z - p.Z) ^ 2))
						end
					end
				end
			end
			return best
		end
		local dark, samples, closest = 0, 0, math.huge
		for _, lane in plan.lanes do
			if lane.tunnel then
				continue
			end
			for index = 2, #lane.points do
				local a, b = lane.points[index - 1], lane.points[index]
				local steps = math.max(1, math.ceil((b - a).Magnitude / 10))
				for step = 0, steps do
					local p = a + (b - a) * (step / steps)
					samples += 1
					if nearest(lamps, p, 45) > 150 then
						dark += 1
					end
					closest = math.min(closest, nearest(poles, p, 6))
				end
			end
		end
		print(string.format("road samples further than 150 studs from a lamp: %d of %d", dark, samples))
		print(string.format("closest pole to a lane centre: %.1f studs", closest))
		expect(dark / samples).toBeLessThan(0.01)
		expect(closest).toBeGreaterThan(5)
	end)

	t.it("gives each lens its housing and arm on the client, once", function()
		local env = t.newEnv({ side = "client" })
		local Lamps = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/Environment/Lamps")
		local roblox = env.roblox
		local head = roblox.Instance.new("Part")
		head.Name = "LampHead"
		head.Size = roblox.Vector3.new(1.6, 0.35, 3.2)
		head.CFrame = roblox.CFrame.new(5, 17.5, 0)
		head:SetAttribute("Lamp", "sodium")
		head:SetAttribute("Arm", roblox.Vector3.new(-5, 0.5, 0))
		head.Parent = env.workspace
		Lamps.track(head)
		Lamps.untrack(head)
		Lamps.track(head)
		expect(#head:GetChildren()).toBe(2)
		expect(head:FindFirstChild("LightArm").Size.Z).toBeNear(5, 1e-3)
		expect(head:FindFirstChild("LampHousing").CanCollide).toBe(false)
	end)

	t.it("switches the yard's wide lights with the lamps, and leaves their carrier invisible", function()
		local env = t.newEnv({ side = "client" })
		local Lamps = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/Environment/Lamps")
		local roblox = env.roblox
		local eye = roblox.Vector3.new(0, 8, 0)
		local head = roblox.Instance.new("Part")
		head.Name = "WashLight"
		head.Transparency = 1
		head.CFrame = roblox.CFrame.new(5, 46, 0)
		head:SetAttribute("Lamp", "wash")
		local light = roblox.Instance.new("SurfaceLight")
		light.Enabled = false
		light.Parent = head
		head.Parent = env.workspace
		Lamps.track(head)
		expect(Lamps.all()[1].light).toBe(light)
		Lamps.setNight(true)
		Lamps.cull(eye, false)
		expect(light.Enabled).toBe(true)
		expect(head.Transparency).toBe(1)
		Lamps.setNight(false)
		Lamps.cull(eye, false)
		expect(light.Enabled).toBe(false)
	end)
end
