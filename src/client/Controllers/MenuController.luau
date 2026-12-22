--!strict
--[[
	MenuController — main menu, pause menu and the career file.

		main menu    on join (unless GameConfig.Debug.SkipMenu), over the live
		             car scene (UI/MenuScene: the active car on the staging
		             area, the skyline behind it): SETTINGS, CAREER, GARAGE
		             and the lime PATROL (deploys the active vehicle through
		             RequestDeploy) along the bottom; DAILY, MODES, SQUAD links
		             and the officer card (rank, XP, credits, vehicle) top right
		pause menu   the Menu action (Tab) while driving: STATION (RequestDespawn),
		             SETTINGS, CAREER, GARAGE, RESUME; the same links

	The loading screen (src/first) stays up until the menu's picture is
	complete (UI/SceneReady), and every trip between menu and road goes through
	black (UI/Transition): the player never sees a car, a camera or a street
	jump into place.

	The menu camera skips its writes while the Workspace attribute
	DebugFreeCamera is true (Studio screenshots).
		modes/squad  ActivityUiController's Modes page and SquadUiController's
		             Squad page (owner: modes)
		career file  rank ladder, service record, daily orders with CLAIM
		controls     every key and gamepad button (UI/ControlsView)
		             (ClaimDaily), commendations

	While any menu page is open the driving HUD, dispatch column, radar and
	minimap are hidden ("menu" reason). Gamepad: the first button is selected
	on open (GuiService.SelectedObject), Back buttons on every page, the Menu
	action steps back. Garage and settings are their own controllers' screens.

		MenuController.open(state?)    -- "main" | "pause"
		MenuController.close()
		MenuController.getState(): string   -- "hidden" | "main" | "pause" | "career" | "controls" | "garage" | "settings" | "modes" | "squad"
		MenuController.deploy()        -- Patrol
]]

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Customization = require(Shared.Config.Customization)
local GameConfig = require(Shared.Config.GameConfig)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local RankMath = require(Shared.Progression.RankMath)
local Types = require(Shared.Types)
local Staging = require(Shared.World.Build.Staging)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local WorldData = require(Shared.World.WorldData)

local UI = script.Parent.Parent:WaitForChild("UI")
local CareerView = require(UI.CareerView)
local Components = require(UI.Components)
local ControlsView = require(UI.ControlsView)
local Format = require(UI.Format)
local MenuScene = require(UI.MenuScene)
local MenuViews = require(UI.MenuViews)
local RoadEntry = require(UI.RoadEntry)
local SceneReady = require(UI.SceneReady)
local Theme = require(UI.Theme)
local Transition = require(UI.Transition)

local ActivityUiController = require(script.Parent.ActivityUiController)
local AudioController = require(script.Parent.AudioController)
local DispatchUiController = require(script.Parent.DispatchUiController)
local BayController = require(script.Parent.BayController)
local DailyUiController = require(script.Parent.DailyUiController)
local GarageUiController = require(script.Parent.GarageUiController)
local HudController = require(script.Parent.HudController)
local InputController = require(script.Parent.InputController)
local MinimapController = require(script.Parent.MinimapController)
local ProfileController = require(script.Parent.ProfileController)
local RadarUiController = require(script.Parent.RadarUiController)
local SettingsUiController = require(script.Parent.SettingsUiController)
local SquadUiController = require(script.Parent.SquadUiController)
local VehicleController = require(script.Parent.VehicleController)

local MenuController = { Priority = 90 }
local log = Log.scope("MenuController")

MenuController.CAMERA_BINDING = "PatrolriderMenuCamera"
MenuController.READY_ATTRIBUTE = "PatrolriderUiReady" -- read by src/first/LoadingScreen
MenuController.READY_TIMEOUT = 16 -- seconds after the city is built before the menu shows whatever there is
MenuController.STATION_TIMEOUT = 8 -- seconds of black on the way back to the menu, at most

local Color = Theme.Color

local gui: ScreenGui? = nil
local backdropGui: ScreenGui? = nil
local main: MenuViews.Main? = nil
local career: MenuViews.Shell? = nil
local careerView: CareerView.View? = nil
local controlsPage: MenuViews.Shell? = nil
local state = "hidden"
local deploying = false
local cameraBound = false
local orbitAngle = 0

local function unit(): Format.SpeedUnit
	return Format.unit(ProfileController.getSetting("speedUnit"))
end

local function driving(): boolean
	return VehicleController.getModel() ~= nil
end

local function setGameplayHidden(hidden: boolean)
	HudController.setHidden("menu", hidden)
	DispatchUiController.setHidden("menu", hidden)
	RadarUiController.setHidden("menu", hidden)
	MinimapController.setHidden("menu", hidden)
	ActivityUiController.setHidden("menu", hidden)
end

local function selectButton(button: GuiObject?)
	if InputController.getDevice() == "gamepad" then
		GuiService.SelectedObject = button
	end
end

--------------------------------------------------------------------------
-- Cinematic camera
--------------------------------------------------------------------------

-- Where the menu's car stands.
local function showSpot(): CFrame
	local plan = WorldData.get().plan
	local spot = Staging.show(plan)
	local first = plan.spawns[1]
	return spot or (if first then first.cframe else CFrame.new())
end

local orbitCentre: Vector3? = nil

-- Studio's free camera for screenshots (GameConfig.DebugAttributes.FreeCamera on main).
local debugAttributes = (GameConfig :: any).DebugAttributes
MenuController.FREE_CAMERA_ATTRIBUTE = if type(debugAttributes) == "table" and debugAttributes.FreeCamera
	then debugAttributes.FreeCamera :: string
	else "DebugFreeCamera"

-- Camera pose of the fallback orbit (no car to show) at `angle` radians
-- around `centre`. Pure.
function MenuController.orbitPose(centre: Vector3, angle: number): CFrame
	local eye = centre + Vector3.new(math.cos(angle) * 110, 38, math.sin(angle) * 110)
	return CFrame.lookAt(eye, centre + Vector3.new(0, 6, 0))
end

local sceneTried = ""

-- Builds the showcased car for the active vehicle (once per vehicle / plate / loadout).
local function showScene()
	local profile = ProfileController.get()
	if not profile or driving() then
		return
	end
	local id = profile.activeVehicle
	local owned = profile.vehicles[id]
	local def = VehicleCatalog.get(id)
	if not def or not owned then
		return
	end
	local key = id .. "|" .. owned.plate .. "|" .. tostring(owned.loadout) .. tostring(owned.style)
	if key == sceneTried and MenuScene.getCar() then
		return
	end
	sceneTried = key
	MenuScene.show(def, Customization.worn(def, owned.loadout), owned.plate, showSpot(), owned.style)
end

local PAGES =
	{ career = true, controls = true, garage = true, settings = true, modes = true, squad = true, daily = true }

local function renderCamera(dt: number)
	local camera = workspace.CurrentCamera
	if not camera or driving() then
		return
	end
	if not MenuScene.getCar() then
		showScene()
	end
	orbitAngle += dt * 2 * math.pi / MenuScene.PERIOD
	if workspace:GetAttribute(MenuController.FREE_CAMERA_ATTRIBUTE) == true then
		return -- Studio free camera: leave the camera to the screenshot tool
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local carCentre, view = MenuScene.centre(), MenuScene.view(orbitAngle)
	if carCentre and view then
		camera.CFrame = view
		camera.Focus = CFrame.new(carCentre)
		return
	end
	local centre = orbitCentre
	if not centre then
		centre = showSpot().Position
		orbitCentre = centre
	end
	camera.CFrame = MenuController.orbitPose(centre :: Vector3, orbitAngle)
	camera.Focus = CFrame.new(centre :: Vector3)
end

-- The character waits on the staging area while the menu is open: without
-- this, WASD and Space walk it into the picture.
local HOLD = "PatrolriderMenuHold"
local MOVES = {
	Enum.PlayerActions.CharacterForward,
	Enum.PlayerActions.CharacterBackward,
	Enum.PlayerActions.CharacterLeft,
	Enum.PlayerActions.CharacterRight,
	Enum.PlayerActions.CharacterJump,
}
local function holdCharacter(hold: boolean)
	if hold then
		ContextActionService:BindActionAtPriority(HOLD, function()
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, table.unpack(MOVES))
	else
		ContextActionService:UnbindAction(HOLD)
	end
end

local function setCamera(active: boolean)
	if active == cameraBound then
		return
	end
	cameraBound = active
	holdCharacter(active)
	if active then
		RunService:BindToRenderStep(MenuController.CAMERA_BINDING, Enum.RenderPriority.Camera.Value + 2, renderCamera)
	else
		RunService:UnbindFromRenderStep(MenuController.CAMERA_BINDING)
		MenuScene.clear()
		sceneTried = ""
		local camera = workspace.CurrentCamera
		if camera and not driving() and workspace:GetAttribute(MenuController.FREE_CAMERA_ATTRIBUTE) ~= true then
			camera.CameraType = Enum.CameraType.Custom
		end
	end
end

--------------------------------------------------------------------------
-- Officer card / buttons
--------------------------------------------------------------------------

local function refreshCard()
	local view = main
	local profile = ProfileController.get()
	if not view then
		return
	end
	if not profile then
		view.rank.Text = "CONNECTING..."
		view.credits.Text = ""
		view.vehicle.Text = ""
		view.xpText.Text = ""
		return
	end
	view.rank.Text = string.upper(profile.rankTitle ~= "" and profile.rankTitle or RankMath.title(profile.rank))
	local nextXp = profile.xpForNextRank
	view.xp.set(if nextXp > 0 then profile.xpIntoRank / nextXp else 1)
	view.xpText.Text = if nextXp > 0
		then string.format("%s / %s XP", Format.thousands(profile.xpIntoRank), Format.thousands(nextXp))
		else "TOP RANK"
	view.credits.Text = Format.credits(profile.credits)
	local def = VehicleCatalog.get(profile.activeVehicle)
	view.vehicle.Text = if def then string.upper(def.name) else ""
	local view2 = careerView
	if view2 and state == "career" then
		view2.update(profile, unit())
	end
end

local function layoutButtons()
	local view = main
	if not view then
		return
	end
	local pause = state == "pause"
	view.buttons.Resume.Visible = pause
	view.buttons.Station.Visible = pause
	view.buttons.Patrol.Visible = not pause
	Components.setButton(view.buttons.Patrol, if deploying then "DEPLOYING..." else "PATROL")
	view.buttons.Patrol.Active = not deploying and ProfileController.get() ~= nil
	-- unclaimed finished daily orders
	local profile = ProfileController.get()
	local ready = 0
	if profile then
		for _, challenge in profile.daily.challenges do
			if not challenge.claimed and challenge.progress >= challenge.goal then
				ready += 1
			end
		end
	end
	view.dailyBadge.Visible = ready > 0
	view.dailyBadge.Text = tostring(ready)
end

local function firstButton(): TextButton?
	local view = main
	if not view then
		return nil
	end
	for _, id in view.order do
		local button = view.buttons[id]
		if button.Visible then
			return button
		end
	end
	return nil
end

--------------------------------------------------------------------------
-- State machine
--------------------------------------------------------------------------

local function apply()
	local screen = gui
	local view = main
	local backdrop = backdropGui
	if not screen or not view or not backdrop then
		return
	end
	local visible = state ~= "hidden"
	screen.Enabled = visible
	backdrop.Enabled = state == "main"
		or state == "pause"
		or state == "career"
		or state == "controls"
		or state == "daily"
	view.frame.Visible = state == "main" or state == "pause"
	local page = career
	if page then
		page.frame.Visible = state == "career"
	end
	if controlsPage then
		controlsPage.frame.Visible = state == "controls"
	end
	setGameplayHidden(visible)
	setCamera(visible and not driving())
	-- depth of field on the showroom car; a blur behind pages and the pause menu
	MenuScene.setBlur(visible, PAGES[state] == true or state == "pause")
	layoutButtons()
	refreshCard()
end

-- Current menu state.
function MenuController.getState(): string
	return state
end

-- Opens the menu ("main" before deploying, "pause" while driving).
function MenuController.open(which: string?)
	state = which or (if driving() then "pause" else "main")
	apply()
	selectButton(firstButton())
	AudioController.playUi("open")
end

-- Closes every menu page and returns to the road (only while driving).
function MenuController.close()
	GarageUiController.close()
	SettingsUiController.close()
	ActivityUiController.closeModes()
	SquadUiController.close()
	state = "hidden"
	apply()
	selectButton(nil)
end

local function backToMenu()
	state = if driving() then "pause" else "main"
	apply()
	selectButton(firstButton())
end

local function openCareer()
	state = "career"
	apply()
	local profile = ProfileController.get()
	local view = careerView
	if profile and view then
		view.update(profile, unit())
	end
	local page = career
	selectButton(if page then page.back else nil)
end

local function openControls()
	state = "controls"
	apply()
	local page = controlsPage
	selectButton(if page then page.back else nil)
end

local function openDaily()
	state = "daily"
	apply()
	DailyUiController.open(backToMenu)
end

-- `toRoad`: opened from the driver's seat, so "back" returns there.
local function openGarage(toRoad: boolean?)
	state = "garage"
	apply()
	GarageUiController.open(if toRoad == true then MenuController.close else backToMenu, function()
		-- a car was spawned from the garage: straight onto the road
		state = "hidden"
		MenuScene.clear()
		apply()
	end)
end

local function openSettings()
	state = "settings"
	apply()
	SettingsUiController.open(backToMenu)
end

local function openSquad()
	state = "squad"
	apply()
	SquadUiController.open(backToMenu)
end

local function openModes()
	state = "modes"
	apply()
	ActivityUiController.openModes(backToMenu, function()
		state = "hidden"
		apply()
	end)
end

-- Opens one page straight from the road (the showroom in the yard); "back"
-- leads back to the road. False when the menu is already in use.
function MenuController.openPage(page: string): boolean
	if state ~= "hidden" or page ~= "garage" then
		return false
	end
	openGarage(true)
	AudioController.playUi("open")
	return true
end

-- Deploys the active vehicle (the Patrol button). Yields in its own thread.
function MenuController.deploy()
	local profile = ProfileController.get()
	if deploying or not profile then
		return
	end
	deploying = true
	layoutButtons()
	local view = main
	if view then
		local bootError = ReplicatedStorage:GetAttribute(GameConfig.BootErrorAttribute)
		view.status.Text = if type(bootError) == "string"
			then "Server error (" .. bootError .. "): the deploy may not finish."
			else "Heading out..."
	end
	AudioController.playUi("confirm")
	task.spawn(function()
		local accepted, errorCode = RoadEntry.go(function()
			local ok, answer, problem = Net.call("RequestDeploy", profile.activeVehicle)
			return ok and answer == true, problem
		end, function()
			deploying = false
			if main then
				main.status.Text = ""
			end
			MenuScene.clear()
			state = "hidden"
			apply()
		end)
		deploying = false
		local statusView = main
		if not accepted then
			AudioController.playUi("error")
			if statusView then
				local bootError = ReplicatedStorage:GetAttribute(GameConfig.BootErrorAttribute)
				statusView.status.Text = if type(bootError) == "string"
					then "Server failed to start (" .. bootError .. "). Please report this."
					else "Could not deploy (" .. tostring(errorCode or "no response") .. "). Try again."
				statusView.status.TextColor3 = Color.Warning
			end
			layoutButtons()
		end
	end)
end

-- Back from the road to the menu, behind black until its picture stands.
local function returnToStation()
	Transition.cover()
	Net.fire("RequestDespawn")
	state = "main"
	apply()
	local waited = 0
	while (driving() or SceneReady.missing()) and waited < MenuController.STATION_TIMEOUT do
		waited += task.wait(0.1)
	end
	Transition.reveal()
end

-- Tells the loading screen (src/first) when the menu's picture is complete.
local function announceReady(player: Player)
	local built: number? = nil
	while state == "main" and not driving() do
		local missing = SceneReady.missing()
		if not missing then
			break
		end
		if not built and workspace:GetAttribute(GameConfig.WorldAttributes.Ready) == true then
			built = os.clock()
		end
		if built and os.clock() - built > MenuController.READY_TIMEOUT then
			log.warn("menu shown without its %s after %d s", missing, MenuController.READY_TIMEOUT)
			break
		end
		task.wait(0.1)
	end
	player:SetAttribute(MenuController.READY_ATTRIBUTE, true)
end

local function ownVehicleExists(): boolean
	local player = Players.LocalPlayer
	if not player then
		return false
	end
	for _, model in CollectionService:GetTagged(GameConfig.Tags.PlayerVehicle) do
		if model:GetAttribute(GameConfig.VehicleAttributes.OwnerUserId) == player.UserId and model.Parent then
			return true
		end
	end
	return false
end

local function onExited()
	task.delay(0.5, function()
		if not driving() and not ownVehicleExists() and not GameConfig.Debug.SkipMenu then
			MenuController.open("main")
		end
	end)
end

function MenuController.Init(_self: any)
	local backdrop, backdropRoot = Components.screen("MenuBackdrop", {
		order = 49,
		insets = Enum.ScreenInsets.None,
		scaled = false,
		enabled = false,
	})
	backdropGui = backdrop
	MenuViews.backdrop(backdropRoot)
	local screen, root = Components.screen("Menu", { order = 50, enabled = false })
	gui = screen
	main = MenuViews.main(root)
	local page = MenuViews.screenShell(root, "CareerPage", "CAREER FILE")
	career = page
	careerView = CareerView.build(page.content)
	local keys = MenuViews.screenShell(root, "ControlsPage", "CONTROLS")
	controlsPage = keys
	ControlsView.build(keys.content, InputController.describe)
end

function MenuController.Start(_self: any)
	local view = main :: MenuViews.Main
	view.buttons.Patrol.Activated:Connect(MenuController.deploy)
	view.buttons.Resume.Activated:Connect(MenuController.close)
	view.buttons.Garage.Activated:Connect(function()
		openGarage()
	end)
	view.buttons.Career.Activated:Connect(openCareer)
	view.buttons.Daily.Activated:Connect(openDaily)
	view.buttons.Settings.Activated:Connect(openSettings)
	view.buttons.Modes.Activated:Connect(openModes)
	view.buttons.Squad.Activated:Connect(openSquad)
	view.buttons.Station.Activated:Connect(function()
		AudioController.playUi("confirm")
		task.spawn(returnToStation)
	end)
	local page = career :: MenuViews.Shell
	page.back.Activated:Connect(backToMenu)
	local keys = controlsPage :: MenuViews.Shell
	keys.back.Activated:Connect(backToMenu)
	view.buttons.Controls.Activated:Connect(openControls)
	local cv = careerView :: CareerView.View
	for index, row in cv.daily do
		row.claim.Activated:Connect(function()
			task.spawn(function()
				local ok, accepted = Net.call("ClaimDaily", index)
				AudioController.playUi(if ok and accepted == true then "reward" else "error")
			end)
		end)
	end

	InputController.Action:Connect(function(actionId: string, pressed: boolean)
		if not pressed or actionId ~= "Menu" then
			return
		elseif BayController.isOpen() then
			BayController.back()
			return
		end
		if state == "hidden" then
			if driving() then
				MenuController.open("pause")
			end
		elseif state == "pause" then
			MenuController.close()
		elseif
			state == "career"
			or state == "controls"
			or state == "garage"
			or state == "settings"
			or state == "modes"
			or state == "squad"
			or state == "daily"
		then
			DailyUiController.close()
			GarageUiController.close()
			SettingsUiController.close()
			ActivityUiController.closeModes()
			SquadUiController.close()
			backToMenu()
		end
	end)
	InputController.DeviceChanged:Connect(function(device: string)
		-- picking up a gamepad while a menu page is open: give it a focus
		if device == "gamepad" and GuiService.SelectedObject == nil then
			if state == "main" or state == "pause" then
				selectButton(firstButton())
			elseif state == "career" or state == "controls" then
				local shellPage = if state == "career" then career else controlsPage
				selectButton(if shellPage then shellPage.back else nil)
			end
		end
	end)
	ProfileController.Changed:Connect(function(_profile: Types.PublicProfile)
		refreshCard()
		layoutButtons()
		if cameraBound then
			showScene() -- the active car or its loadout may have changed in the garage
		end
	end)
	VehicleController.Entered:Connect(function()
		deploying = false
		if state == "main" or state == "hidden" then
			state = "hidden"
		end
		apply()
	end)
	VehicleController.Exited:Connect(onExited)

	if not GameConfig.Debug.SkipMenu and not driving() then
		MenuController.open("main")
	end
	local player = Players.LocalPlayer
	if player then
		task.spawn(announceReady, player)
	end
end

return MenuController
