--[[
	UiEnv — shared fixture for the UI and audio specs (a Lune module, loaded
	with `t.load("specs/ui/support/UiEnv")` at the top of a spec).

		local ui = UiEnv.new(t, { controllers = { "InputController", "HudController" } })
		ui.profile(function(p) p.credits = 9000 end)   -- ProfileSync from a template profile
		ui.device("touch")                               -- switch the preferred input
		local gui = ui.gui("Hud")                        -- a ScreenGui under the local PlayerGui
		ui.env.advance(1 / 60, 10)

	`options.controllers` are required, Init'ed (in the given order) and
	Start'ed, like the Loader would. `options.drive = vehicleId` builds a
	vehicle with tests/sim/ClientScene and seats the local player in it.
]]

local UiEnv = {}

local CONTROLLERS = "StarterPlayer/StarterPlayerScripts/Client/Controllers/"
local SHARED = "ReplicatedStorage/Shared/"
local UI = "StarterPlayer/StarterPlayerScripts/Client/UI/"

local function makeRemotes(env: any)
	local roblox = env.roblox
	local RemoteDefs = env.require(SHARED .. "Config/RemoteDefs")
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
end

function UiEnv.new(t: any, options: { [string]: any }?): any
	local opts = options or {}
	local ui: any = {}
	local env
	if opts.drive then
		local ClientScene = t.load("sim/ClientScene")
		local scene = ClientScene.new(t, { vehicleId = opts.drive, controllers = {} })
		env = scene.env
		ui.scene = scene
	else
		env = t.newEnv({ side = "client" })
		env.addPlayer(opts.name or "Officer", opts.userId or 900)
		makeRemotes(env)
		if not env.workspace.CurrentCamera then
			local camera = env.roblox.Instance.new("Camera")
			camera.Parent = env.workspace
			env.workspace.CurrentCamera = camera
		end
	end
	ui.env = env
	local roblox = env.roblox
	local camera = env.workspace.CurrentCamera
	camera.ViewportSize = opts.viewport or roblox.Vector2.new(1920, 1080)
	if opts.reducedMotion ~= nil then
		env.game:GetService("GuiService").ReducedMotionEnabled = opts.reducedMotion
	end

	ui.controllers = {}
	function ui.controller(name: string): any
		local found = ui.controllers[name]
		if found then
			return found
		end
		found = env.require(CONTROLLERS .. name)
		ui.controllers[name] = found
		return found
	end
	function ui.module(path: string): any
		if string.sub(path, 1, 3) == "UI/" then
			return env.require(UI .. string.sub(path, 4))
		end
		return env.require(SHARED .. path)
	end

	-- Init + Start a list of controllers (in order), like Loader.loadFolder.
	function ui.start(names: { string })
		local list = {}
		for _, name in names do
			table.insert(list, ui.controller(name))
		end
		for _, controller in list do
			if controller.Init then
				controller:Init()
			end
		end
		for _, controller in list do
			if controller.Start then
				controller:Start()
			end
		end
		env.flush()
	end

	-- Sends a ProfileSync built from the profile template (+ edit).
	function ui.profile(edit: ((profile: any) -> ())?): any
		local Template = env.require(SHARED .. "Progression/ProfileTemplate")
		local Schema = env.require(SHARED .. "Progression/ProfileSchema")
		local profile = Template.new(0)
		if edit then
			edit(profile)
		end
		local public = Schema.toPublic(profile)
		env.receive("ProfileSync", public)
		env.flush()
		return public
	end

	-- Switches the preferred input device the way InputController sees it.
	function ui.device(device: string)
		local Enum = roblox.Enum
		local inputType = if device == "touch"
			then Enum.UserInputType.Touch
			elseif device == "gamepad" then Enum.UserInputType.Gamepad1
			else Enum.UserInputType.Keyboard
		local key = if device == "gamepad" then Enum.KeyCode.ButtonL3 else Enum.KeyCode.Unknown
		local UIS = env.game:GetService("UserInputService")
		local input = { KeyCode = key, UserInputType = inputType, Position = roblox.Vector3.new(0, 0, 0) }
		env.signal(UIS, "InputBegan"):Fire(input, false)
		env.signal(UIS, "InputEnded"):Fire(input, false)
		env.flush()
	end

	-- Presses an InputController action (pressed then released).
	function ui.press(actionId: string)
		local Input = ui.controller("InputController")
		Input.press(actionId, true)
		Input.press(actionId, false)
		env.flush()
	end

	function ui.playerGui(): any
		local player = env.game:GetService("Players").LocalPlayer
		return player and player:FindFirstChildOfClass("PlayerGui")
	end

	function ui.gui(name: string): any
		local playerGui = ui.playerGui()
		return playerGui and playerGui:FindFirstChild(name)
	end

	-- Recursive find by name under `root`.
	function ui.find(root: any, name: string): any
		return root and root:FindFirstChild(name, true)
	end

	-- Every TextLabel / TextButton text under root, in tree order.
	function ui.texts(root: any): { string }
		local out = {}
		for _, item in root:GetDescendants() do
			if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
				if item.Text ~= "" then
					table.insert(out, item.Text)
				end
			end
		end
		return out
	end

	function ui.hasText(root: any, text: string): boolean
		for _, value in ui.texts(root) do
			if value == text or string.find(value, text, 1, true) then
				return true
			end
		end
		return false
	end

	-- True when the instance and all its GuiObject/LayerCollector ancestors are visible.
	function ui.shown(instance: any): boolean
		local current = instance
		while current do
			if current:IsA("GuiObject") and not current.Visible then
				return false
			end
			if current:IsA("LayerCollector") then
				return current.Enabled
			end
			current = current.Parent
		end
		return false
	end

	-- Fires a GuiButton's Activated event.
	function ui.click(button: any)
		env.signal(button, "Activated"):Fire(nil, 1)
		env.flush()
	end

	-- Seats the local player in the scene vehicle (options.drive only).
	function ui.sit()
		ui.scene:sit()
	end

	if opts.controllers then
		ui.start(opts.controllers)
	end
	return ui
end

return UiEnv
