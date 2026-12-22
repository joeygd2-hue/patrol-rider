-- ReplicatedFirst loading screen (src/first/LoadingScreen.client.luau):
-- never blank, the status line changes per stage, the bar only moves
-- forward, every stage ends on its event or its timeout, and the screen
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

	t.it("builds a full-screen logo, tip, thin bar and status line without a blank frame", function()
		local env, roblox, first = newEnv()
		local Loading = module(env, roblox, first)
		local player = env.game:GetService("Players").LocalPlayer
		local view = Loading.build(player:FindFirstChildOfClass("PlayerGui"), 3)
		expect(view.gui.ScreenInsets).toBe(roblox.Enum.ScreenInsets.None)
		expect(view.gui.DisplayOrder).toBeGreaterOrEqual(1000)
		expect(view.backdrop.BackgroundTransparency).toBe(0)
		expect(view.backdrop.Size).toEqual(roblox.UDim2.fromScale(1, 1))
		expect(view.gui:FindFirstChild("Logo", true).Text).toBe("PATROLRIDER")
		expect(view.tip.Text).toContain(Loading.TIPS[3])
		expect(view.status.Text).toBe(Loading.STAGES[1].text)
		-- thin bar
		expect(view.fill.Parent.Size.Y.Offset).toBeLessOrEqual(6)
		expect(#view.gui:GetDescendants()).toBeLessThan(40)
	end)

	t.it("moves the bar forward inside each stage and never past the stage's share", function()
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
		end
	end)

	t.it("walks the stages on their events, then fades out once the client UI is ready", function()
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
		local seen = { [status.Text] = true }
		-- the city folder appears, then the menu reports ready
		local world = roblox.Instance.new("Folder")
		world.Name = "World"
		world.Parent = env.workspace
		for _ = 1, 40 do
			env.advance(0.05, 1)
			seen[status.Text] = true
		end
		expect(seen["Starting your shift..."]).toBe(true)
		expect(playerGui:FindFirstChild("PatrolriderLoading")).toBeTruthy() -- still waiting for the UI
		player:SetAttribute("PatrolriderUiReady", true)
		env.advance(0.1, 20)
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

	t.it("is the menu's ready signal that MenuController sets", function()
		local env, roblox, first = newEnv()
		local Loading = module(env, roblox, first)
		local Menu = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/MenuController")
		expect(Menu.READY_ATTRIBUTE).toBe(Loading.READY_ATTRIBUTE)
	end)
end
