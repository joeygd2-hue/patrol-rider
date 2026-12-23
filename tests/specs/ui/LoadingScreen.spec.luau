-- ReplicatedFirst loading screen (src/first/LoadingScreen.client.luau):
-- never blank, the lap follows the real build progress and only moves
-- forward, it waits for the finished city and the menu, every stage ends on its event or its timeout, and the screen
-- removes itself once the client UI reports ready.
--
-- The script is read from disk here (collection time) so the spec works
-- before default.project.json maps src/first into ReplicatedFirst.

local fs = require("@lune/fs")

local SOURCE = fs.readFile("src/first/LoadingScreen.client.luau")

return function(t)
	local expect = t.expect

	local function newEnv()
		local env = t.newEnv({ side = "client" })
		env.addPlayer("LocalTester", 1)
		local roblox = env.roblox
		env.workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(1920, 1080)
		local first = env.game:GetService("ReplicatedFirst")
		return env, roblox, first
	end

	local function module(env, roblox, first)
		local script = roblox.Instance.new("ModuleScript")
		script.Name = "LoadingScreenModule"
		script.Source = SOURCE
		script.Parent = first
		return env.require(script)
	end

	t.it("draws a lap of the game's own roads, starting at the start lot", function()
		local env, roblox, first = newEnv()
		local Loading = module(env, roblox, first)
		local plan = env.require("ReplicatedStorage/Shared/World/WorldData").get().plan
		local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		local loop = Loading.LOOP
		local count = #loop / 2
		local off = 0 -- points inside the two interchanges
		for index = 1, count do
			local x, z = loop[index * 2 - 1] * 10, loop[index * 2] * 10
			local nearest = math.huge
			for _, road in plan.roads do
				if road.class == "Highway" then
					for i = 2, #road.points do
						local a, b = road.points[i - 1], road.points[i]
						local dx, dz = b.X - a.X, b.Z - a.Z
						local t = math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / (dx * dx + dz * dz), 0, 1)
						nearest = math.min(nearest, math.sqrt((a.X + dx * t - x) ^ 2 + (a.Z + dz * t - z) ^ 2))
					end
				end
			end
			expect(nearest).toBeLessThan(400)
			off += if nearest > 45 then 1 else 0 -- (road points sit beside the middle line)
			-- equal steps, no gaps
			local k = index % count + 1
			local step = math.sqrt((loop[k * 2 - 1] * 10 - x) ^ 2 + (loop[k * 2] * 10 - z) ^ 2)
			expect(step).toBeGreaterThan(700)
			expect(step).toBeLessThan(1290)
		end
		expect(off).toBeLessOrEqual(4)
		local start = plan.spawns[1].cframe.Position
		expect(plan.spawns[1].kind).toBe("Staging")
		expect((roblox.Vector3.new(loop[1] * 10, start.Y, loop[2] * 10) - start).Magnitude).toBeLessThan(600)
	end)

	t.it("builds a full-screen page with name, tip, percent and status without a blank frame", function()
		local env, roblox, first = newEnv()
		local Loading = module(env, roblox, first)
		local player = env.game:GetService("Players").LocalPlayer
		local view = Loading.build(player:FindFirstChildOfClass("PlayerGui"), 3)
		expect(view.gui.ScreenInsets).toBe(roblox.Enum.ScreenInsets.None)
		expect(view.gui.DisplayOrder).toBeGreaterOrEqual(1000)
		expect(view.backdrop.BackgroundTransparency).toBe(0)
		expect(view.backdrop.Size).toEqual(roblox.UDim2.fromScale(1, 1))
		expect(view.gui:FindFirstChild("Logo", true).Text).toBe("PATROLRIDER")
		expect(view.tip.Text).toBe(Loading.TIPS[3])
		expect(view.status.Text).toBe(Loading.STAGES[1].text)
		expect(#view.gui:GetDescendants()).toBeLessThan(100)
		expect(view.gui:FindFirstChildWhichIsA("UIScale", true).Scale).toBe(1.5)
		expect(Loading.scaleFor(roblox.Vector2.new(1, 1))).toBe(1) -- before the first frame
		expect(Loading.scaleFor(roblox.Vector2.new(844, 390))).toBeNear(390 / 720, 1e-3)
		-- the lap: the dot runs along the loop, the road behind it is lit
		local function lit()
			local n = 0
			for _, piece in view.road do
				n += if piece.BackgroundColor3 == view.percent.TextColor3 then 1 else 0
			end
			return n
		end
		for _, share in { 0, 0.25, 0.5, 1 } do
			Loading.draw(view, share, 0)
			expect(math.abs(lit() / #view.road - share)).toBeLessThan(0.02)
			expect(view.percent.Text).toBe(tostring(share * 100))
			local at = Loading.point(share)
			expect(view.dot.Position).toEqual(roblox.UDim2.fromScale(at.X, at.Y))
		end
	end)

	t.it("moves forward inside each stage, by the real build progress when there is one", function()
		local env, roblox, first = newEnv()
		local Loading = module(env, roblox, first)
		local previous = 0
		for index, stage in Loading.STAGES do
			local from = if index > 1 then Loading.STAGES[index - 1].share else 0
			for _, elapsed in { 0, 0.5, 2, 8, 60 } do
				local share = Loading.progress(index, elapsed)
				expect(share).toBeGreaterOrEqual(previous)
				expect(share).toBeGreaterOrEqual(from)
				expect(share).toBeLessThan(stage.share)
				previous = share
			end
			expect(Loading.progress(index, 60, 0)).toBe(from)
			expect(Loading.progress(index, 0, 1)).toBeLessThan(stage.share)
			expect(Loading.progress(index, 0, 1)).toBeGreaterThan(Loading.progress(index, 0, 0.5))
		end
	end)

	t.it("stays up until the city is finished AND the first picture is ready", function()
		local env, roblox, first = newEnv()
		local script = roblox.Instance.new("LocalScript")
		script.Name = "LoadingScreen"
		script.Source = SOURCE
		script.Parent = first
		local player = env.game:GetService("Players").LocalPlayer
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		env.runScript(script)
		env.advance(0.1, 2)
		local gui = playerGui:FindFirstChild("PatrolriderLoading")
		expect(gui).toBeTruthy()
		local status = gui:FindFirstChild("Status", true)
		local percent = gui:FindFirstChild("Percent", true)
		-- the city folder exists from the first frame: that is not a city yet
		local world = roblox.Instance.new("Folder")
		world.Name = "World"
		world.Parent = env.workspace
		env.workspace:SetAttribute("WorldReady", false)
		local last = 0
		for _, share in { 0, 0.3, 0.6, 1 } do
			env.workspace:SetAttribute("WorldProgress", share)
			env.advance(0.05, 40)
			expect(status.Text).toBe("Building the expressway")
			expect(tonumber(percent.Text)).toBeGreaterOrEqual(last)
			last = tonumber(percent.Text)
		end
		expect(last).toBeGreaterThan(65)
		env.workspace:SetAttribute("WorldReady", true)
		env.advance(0.05, 60)
		expect(status.Text).toBe("Bringing your car round")
		expect(playerGui:FindFirstChild("PatrolriderLoading")).toBeTruthy() -- still waiting for the menu
		player:SetAttribute("PatrolriderUiReady", true)
		env.advance(0.05, 40)
		expect(playerGui:FindFirstChild("PatrolriderLoading")).toBeNil()
		expect(env.errors()).toEqual({})
	end)

	t.it("never hangs: every stage times out, all within a minute and a half", function()
		local env, roblox, first = newEnv()
		local script = roblox.Instance.new("LocalScript")
		script.Name = "LoadingScreen"
		script.Source = SOURCE
		script.Parent = first
		local playerGui = env.game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
		env.runScript(script)
		local Loading = module(env, roblox, first)
		local total = 0
		for _, stage in Loading.STAGES do
			total += stage.timeout
		end
		expect(total).toBeLessOrEqual(90)
		env.advance(0.5, (total + 3) * 2)
		expect(playerGui:FindFirstChild("PatrolriderLoading")).toBeNil()
	end)

	t.it("waits for the names the server and the menu really use", function()
		local env, roblox, first = newEnv()
		local Loading = module(env, roblox, first)
		local Menu = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/MenuController")
		expect(Menu.READY_ATTRIBUTE).toBe(Loading.READY_ATTRIBUTE)
		local names = env.require("ReplicatedStorage/Shared/Config/GameConfig").WorldAttributes
		expect(names).toEqual({ Progress = Loading.WORLD_PROGRESS, Ready = Loading.WORLD_READY })
	end)
end
