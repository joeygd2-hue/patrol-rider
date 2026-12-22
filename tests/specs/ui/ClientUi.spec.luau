-- The whole client boots with every UI and audio controller, on every input
-- device, without errors; every ScreenGui keeps ResetOnSpawn off; instance
-- counts per screen are measured for docs/reports/ui.md.

return function(t)
	local expect = t.expect

	local SCREENS = {
		"Hud",
		"Dispatch",
		"Pursuit",
		"Radar",
		"Minimap",
		"Notifications",
		"Menu",
		"MenuBackdrop",
		"Garage",
		"Settings",
		"Daily",
		"Map",
		"TouchControls",
	}

	local function boot(device: string): any
		local env = t.newEnv({ side = "client" })
		local roblox = env.roblox
		local RemoteDefs = env.require("ReplicatedStorage/Shared/Config/RemoteDefs")
		local folder = roblox.Instance.new("Folder")
		folder.Name = "Remotes"
		for name, def in RemoteDefs.defs do
			local className = if def.kind == "Function"
				then "RemoteFunction"
				elseif def.kind == "Unreliable" then "UnreliableRemoteEvent"
				else "RemoteEvent"
			local remote = roblox.Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
		folder.Parent = env.game:GetService("ReplicatedStorage")
		local camera = roblox.Instance.new("Camera")
		camera.Parent = env.workspace
		env.workspace.CurrentCamera = camera
		camera.ViewportSize = if device == "touch" then roblox.Vector2.new(844, 390) else roblox.Vector2.new(1920, 1080)
		env.boot()
		local UIS = env.game:GetService("UserInputService")
		local inputType = if device == "touch"
			then roblox.Enum.UserInputType.Touch
			elseif device == "gamepad" then roblox.Enum.UserInputType.Gamepad1
			else roblox.Enum.UserInputType.Keyboard
		local key = if device == "gamepad" then roblox.Enum.KeyCode.ButtonL3 else roblox.Enum.KeyCode.F10
		env.signal(UIS, "InputBegan")
			:Fire({ KeyCode = key, UserInputType = inputType, Position = roblox.Vector3.new() }, false)
		env.signal(UIS, "InputEnded")
			:Fire({ KeyCode = key, UserInputType = inputType, Position = roblox.Vector3.new() }, false)
		local Template = env.require("ReplicatedStorage/Shared/Progression/ProfileTemplate")
		local Schema = env.require("ReplicatedStorage/Shared/Progression/ProfileSchema")
		env.receive("ProfileSync", Schema.toPublic(Template.new(0)))
		env.advance(1 / 60, 30)
		return env
	end

	t.it("boots every UI and audio controller on keyboard, gamepad and touch without errors", function()
		for _, device in { "keyboard", "gamepad", "touch" } do
			local env = boot(device)
			expect(env.errors()).toEqual({})
			for _, line in env.warnings() do
				expect(line).never.toContain("failed")
			end
			local playerGui = env.game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
			for _, name in SCREENS do
				local gui = playerGui:FindFirstChild(name)
				expect(gui).toBeTruthy()
				expect(gui.ResetOnSpawn).toBe(false)
			end
			-- on join the main menu is up and the driving screens are not
			expect(playerGui.Menu.Enabled).toBe(true)
			expect(playerGui.Hud.Enabled).toBe(false)
			expect(playerGui.TouchControls.Enabled).toBe(false)
		end
	end)

	t.it("measures the instance count of every screen", function()
		local env = boot("keyboard")
		local playerGui = env.game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local total = 0
		local parts = {}
		for _, name in SCREENS do
			local count = #playerGui:FindFirstChild(name):GetDescendants()
			total += count
			table.insert(parts, string.format("%s=%d", name, count))
		end
		print(
			string.format("[measure] UI instances before the minimap build: %d (%s)", total, table.concat(parts, " "))
		)
		expect(total).toBeLessThan(4000)
	end)
end
