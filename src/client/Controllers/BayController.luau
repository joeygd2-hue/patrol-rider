--!strict
--[[
	BayController — opens and closes the customisation bay (docs in the
	modules it drives: Bay/BayScene, BayCamera, BayEditor, UI/Bay/BayView).

	Ways in: driving slowly onto the ring (Garage/BaySpot), or `open` from the
	garage screen. With a car out, the server parks it first (EnterBay) and
	may refuse (a call is running); without one the bay opens at once. One
	button leads out (red X, or B / Menu on the first page): the car then
	stands outside the door, or the garage screen comes back.

	The bay owns the camera (one binding after the driving and menu cameras),
	hides the driving HUD with the reason "bay" and gives everything back on
	close. Drag on the car orbits, wheel or right stick up/down zooms.

		BayController.open(vehicleId?, onClose?) -> boolean
		BayController.close(); .isOpen(); .getEditor()
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Net = require(Shared.Core.Net)
local BaySpot = require(Shared.Garage.BaySpot)

local Client = script.Parent.Parent
local UI = Client:WaitForChild("UI")
local Components = require(UI.Components)
local Layout = require(UI.Layout)
local MenuScene = require(UI.MenuScene)
local Motion = require(UI.Motion)
local BayMenu = require(UI.Bay.BayMenu)
local BayView = require(UI.Bay.BayView)
local Bay = Client:WaitForChild("Bay")
local BayCamera = require(Bay.BayCamera)
local BayEditor = require(Bay.BayEditor)
local BayScene = require(Bay.BayScene)

local ActivityUiController = require(script.Parent.ActivityUiController)
local AudioController = require(script.Parent.AudioController)
local DispatchUiController = require(script.Parent.DispatchUiController)
local HudController = require(script.Parent.HudController)
local InputController = require(script.Parent.InputController)
local MinimapController = require(script.Parent.MinimapController)
local NotificationController = require(script.Parent.NotificationController)
local ProfileController = require(script.Parent.ProfileController)
local RadarUiController = require(script.Parent.RadarUiController)
local TouchControlsController = require(script.Parent.TouchControlsController)
local VehicleController = require(script.Parent.VehicleController)

local BayController = { Priority = 86 }

BayController.CAMERA_BINDING = "PatrolriderBayCamera"
BayController.FADE = 0.22 -- seconds to black and back
BayController.STICK_RATE = 320 -- pixels of drag per second at full stick
BayController.PHONE_HEIGHT = 900 -- root units below this use the compact layout

type Session = {
	editor: BayEditor.Editor,
	scene: BayScene.Scene,
	rig: BayCamera.Rig,
	view: BayView.View,
	onClose: (() -> ())?,
	parked: boolean, -- the server holds the car
	fieldOfView: number,
	cameraType: Enum.CameraType,
}

local gui: ScreenGui? = nil
local root: Frame? = nil
local fade: Frame? = nil
local session: Session? = nil
local opening = false
local closing = false
local armed = true -- drive-in: re-armed once the car has left the ring
local spotCache: CFrame? = nil
local spotCheck = 0
local dragging: InputObject? = nil
local dragFrom = Vector2.zero
local pinch = 0
local stick = Vector2.zero

function BayController.isOpen(): boolean
	return session ~= nil
end

-- The editor of the running visit (tests, tutorial), nil when closed.
function BayController.getEditor(): BayEditor.Editor?
	return if session then session.editor else nil
end

function BayController.getSession(): Session?
	return session
end

local function setGameplayHidden(hidden: boolean)
	HudController.setHidden("bay", hidden)
	DispatchUiController.setHidden("bay", hidden)
	RadarUiController.setHidden("bay", hidden)
	MinimapController.setHidden("bay", hidden)
	ActivityUiController.setHidden("bay", hidden)
	TouchControlsController.setHidden("bay", hidden)
end

local function aspect(): number
	local size = Layout.viewport()
	return size.X / math.max(size.Y, 1)
end

local function renderCamera(dt: number)
	local s = session
	local camera = workspace.CurrentCamera
	if not s or not camera then
		return
	end
	if stick.Magnitude > 0.15 then
		s.rig.drag(-stick.X * BayController.STICK_RATE * dt, -stick.Y * BayController.STICK_RATE * dt)
	end
	s.scene.step(dt)
	s.editor.step(dt)
	local pose, fieldOfView = s.rig.step(dt)
	s.scene.look((s.scene.spot:Inverse() * pose).Position)
	if workspace:GetAttribute(GameConfig.DebugAttributes.FreeCamera) == true then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = pose
	camera.FieldOfView = fieldOfView
	camera.Focus = s.scene.car:GetPivot()
end

-- Black over the whole screen while the picture changes; then `work`.
local function throughBlack(work: () -> ())
	local cover = fade
	if not cover or Motion.reduced() then
		work()
		return
	end
	cover.Visible = true
	Motion.tween(cover, { BackgroundTransparency = 0 }, BayController.FADE)
	task.delay(BayController.FADE, function()
		work()
		Motion.tween(cover, { BackgroundTransparency = 1 }, BayController.FADE * 1.6)
		task.delay(BayController.FADE * 1.6, function()
			cover.Visible = false
		end)
	end)
end

local function focusFirst()
	local s = session
	if s and InputController.getDevice() == "gamepad" then
		GuiService.SelectedObject = s.view.firstTile()
	end
end

local function start(def: VehicleCatalog.VehicleDef, onClose: (() -> ())?, parked: boolean)
	local screen, frame = gui, root
	local profile = ProfileController.get()
	local camera = workspace.CurrentCamera
	if not screen or not frame or not profile or session then
		return
	end
	local editor: BayEditor.Editor
	local owned = profile.vehicles[def.id]
	local scene = BayScene.new(def, {
		plate = if owned then owned.plate else nil,
		guest = ProfileController.getSetting("graphicsLow") ~= true,
		onSpot = function(id: string)
			editor.spot(id)
		end,
	})
	if not scene then
		if parked then
			Net.fire("LeaveBay")
		end
		NotificationController.toast({ kind = "error", title = "BAY", body = "The car could not be loaded." })
		return
	end
	local rig = BayCamera.new(def, scene.spot, aspect)
	editor = BayEditor.new({
		def = def,
		scene = scene,
		rig = rig,
		exit = function()
			BayController.leave()
		end,
	})
	local units = Layout.viewport().Y / math.max(Layout.current(), 1e-3)
	local view = BayView.build(frame, units < BayController.PHONE_HEIGHT, editor.handlers)
	editor.attach(view)
	session = {
		editor = editor,
		scene = scene,
		rig = rig,
		view = view,
		onClose = onClose,
		parked = parked,
		fieldOfView = if camera then camera.FieldOfView else 70,
		cameraType = if camera then camera.CameraType else Enum.CameraType.Custom,
	}
	MenuScene.setBlur(false)
	setGameplayHidden(true)
	screen.Enabled = true
	editor.setPage("performance")
	rig.snap()
	RunService:BindToRenderStep(BayController.CAMERA_BINDING, Enum.RenderPriority.Camera.Value + 3, renderCamera)
	view.slideIn()
	AudioController.playUi("open")
	focusFirst()
end

-- Opens the bay with an owned car (default: the active one). `onClose` runs
-- after leaving. Returns false when it cannot open; a server refusal comes
-- later as a toast.
function BayController.open(vehicleId: string?, onClose: (() -> ())?): boolean
	local profile = ProfileController.get()
	local id = vehicleId or (if profile then profile.activeVehicle else "")
	local def = VehicleCatalog.get(id)
	if session or opening or closing or not profile or not def or not profile.vehicles[id] then
		return false
	end
	local function begin(parked: boolean)
		throughBlack(function()
			opening = false
			start(def, onClose, parked)
		end)
	end
	opening = true
	if not VehicleController.getModel() then
		begin(false)
		return true
	end
	task.spawn(function()
		local ok, accepted, code = Net.call("EnterBay")
		if ok and accepted == true then
			begin(true)
			return
		end
		opening = false
		AudioController.playUi("error")
		NotificationController.toast({
			kind = "warning",
			title = "CUSTOMIZATION BAY",
			body = BayEditor.errorText(code),
		})
		if onClose then
			onClose()
		end
	end)
	return true
end

-- Leaves at once and gives screen, camera and car back.
function BayController.close()
	local s = session
	if not s or closing then
		return
	end
	closing = true
	armed = false
	throughBlack(function()
		session = nil
		closing = false
		dragging = nil
		stick = Vector2.zero
		RunService:UnbindFromRenderStep(BayController.CAMERA_BINDING)
		s.editor.destroy()
		s.view.destroy()
		s.scene.destroy()
		local screen = gui
		if screen then
			screen.Enabled = false
		end
		local camera = workspace.CurrentCamera
		if camera then
			camera.FieldOfView = s.fieldOfView
			camera.CameraType = s.cameraType
		end
		GuiService.SelectedObject = nil
		setGameplayHidden(false)
		if s.parked then
			Net.fire("LeaveBay")
		end
		AudioController.playUi("close")
		if s.onClose then
			s.onClose()
		end
	end)
end

-- The X button: warns once about unsaved changes, then closes.
function BayController.leave()
	local s = session
	if s and s.editor.leaveWarned() then
		BayController.close()
	end
end

-- B, or the Menu key (MenuController passes it on): one page up, or out.
function BayController.back()
	local s = session
	if s and not s.editor.back() then
		BayController.leave()
	end
end

local function nextTab(direction: number)
	local s = session
	if not s then
		return
	end
	local current = BayMenu.page(s.editor.getPage())
	local index = 1
	for position, tab in BayMenu.TABS do
		if current and tab.id == current.tab then
			index = position
		end
	end
	index = (index - 1 + direction) % #BayMenu.TABS + 1
	AudioController.playUi("tab")
	s.editor.setPage(BayMenu.TABS[index].id)
	focusFirst()
end

-- Drive-in check for the own car. Never yields.
function BayController.watch(now: number)
	local model = VehicleController.getModel()
	local chassis = model and model.PrimaryPart
	if session or opening or closing or not model or not chassis then
		return
	end
	if not spotCache or now >= spotCheck then
		spotCheck = now + 2 -- the world may still be streaming in
		spotCache = BaySpot.get()
	end
	local spot = spotCache
	if not spot then
		return
	end
	local state = VehicleController.getState()
	local speed = if state then math.abs(state.speed) else 0
	if not BaySpot.triggers(spot, chassis.CFrame.Position, speed) then
		local away = (chassis.CFrame.Position - spot.Position).Magnitude > BaySpot.TRIGGER_RADIUS * 1.6
		armed = armed or away
		return
	end
	local id = model:GetAttribute(GameConfig.VehicleAttributes.VehicleId)
	if armed and type(id) == "string" and model:GetAttribute("TestDrive") ~= true then
		armed = false -- one try per visit to the ring
		BayController.open(id)
	end
end

local function onInputBegan(input: InputObject, processed: boolean)
	local s = session
	if not s then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.ButtonB then
		BayController.back()
	elseif key == Enum.KeyCode.ButtonL1 then
		nextTab(-1)
	elseif key == Enum.KeyCode.ButtonR1 then
		nextTab(1)
	elseif key == Enum.KeyCode.ButtonR2 then
		s.rig.zoom(1)
	elseif key == Enum.KeyCode.ButtonL2 then
		s.rig.zoom(-1)
	elseif not processed and not dragging then
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			dragging = input
			dragFrom = Vector2.new(input.Position.X, input.Position.Y)
		end
	end
end

local function onInputChanged(input: InputObject, processed: boolean)
	local s = session
	if not s then
		return
	end
	local kind = input.UserInputType
	if input.KeyCode == Enum.KeyCode.Thumbstick2 then
		stick = Vector2.new(input.Position.X, input.Position.Y)
	elseif kind == Enum.UserInputType.MouseWheel and not processed then
		s.rig.zoom(input.Position.Z)
	elseif dragging then
		local mouse = kind == Enum.UserInputType.MouseMovement
			and dragging.UserInputType == Enum.UserInputType.MouseButton1
		if mouse or input == dragging then
			local at = Vector2.new(input.Position.X, input.Position.Y)
			s.rig.drag(at.X - dragFrom.X, at.Y - dragFrom.Y)
			dragFrom = at
		end
	end
end

function BayController.Init(_self: any)
	local screen, frame = Components.screen("Bay", { order = 60, enabled = false })
	gui, root = screen, frame
	local cover = Components.screen("BayFade", {
		order = 95,
		insets = Enum.ScreenInsets.None,
		scaled = false,
	})
	fade = Components.make("Frame", {
		Name = "Fade",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = cover,
	})
end

function BayController.Start(_self: any)
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputChanged:Connect(onInputChanged)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = nil
		end
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			stick = Vector2.zero
		end
	end)
	UserInputService.TouchPinch:Connect(function(_positions: any, scale: number, _velocity: number, state: any)
		local s = session
		if not s then
			return
		end
		if state == Enum.UserInputState.Begin then
			pinch = scale
			dragging = nil
		elseif state == Enum.UserInputState.Change and pinch > 0 then
			s.rig.zoom((scale - pinch) * 6)
			pinch = scale
		end
	end)
	InputController.DeviceChanged:Connect(function(device: string)
		if device == "gamepad" and session and GuiService.SelectedObject == nil then
			focusFirst()
		end
	end)
	ProfileController.Changed:Connect(function()
		local s = session
		if s then
			s.editor.profileChanged()
		end
	end)
	-- a car taken out on the ring itself has to leave it once first
	VehicleController.Entered:Connect(function(model: Model)
		if model:GetAttribute("TestDrive") ~= true then
			armed = false
		end
	end)
	RunService.PreRender:Connect(function()
		BayController.watch(os.clock())
	end)
end

return BayController
