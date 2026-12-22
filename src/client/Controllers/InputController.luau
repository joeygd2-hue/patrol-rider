--!strict
--[[
	InputController — keyboard, gamepad and touch behind one interface
	(ARCHITECTURE §6.2), on UserInputService.

	Driving axes are rebuilt every frame in PreRender from three sources and
	smoothed frame-rate independently (x += (target - x) · (1 - e^(-rate·dt))):
	  keyboard  W/S or Up/Down throttle/brake, A/D or Left/Right steer, Space handbrake
	  gamepad   RT throttle, LT brake, left stick steer (dead zone + curve), A handbrake
	  touch     whatever the touch UI feeds through setTouchDrive
	Input the engine marks as game-processed (typing, UI clicks) is ignored
	when it begins; releases are always honoured so nothing sticks.

	Actions fire InputController.Action(actionId, pressed) on press and
	release. Touch buttons call InputController.press. The current device
	follows UserInputService.PreferredInput.

	While driving (setDriving(true), called by VehicleController) the default
	touch movement controls are hidden; jumping is disabled by
	VehicleController on the humanoid. A seated humanoid does not walk.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Core.Signal)

export type DriveInput = { throttle: number, brake: number, steer: number, handbrake: boolean }
export type Device = "keyboard" | "gamepad" | "touch"

local InputController = {
	Priority = 20,
	-- (actionId, pressed) — see docs/ARCHITECTURE.md §6.2 for the action ids
	Action = Signal.new() :: Signal.Signal<string, boolean>,
	DeviceChanged = Signal.new() :: Signal.Signal<string>,
}

local K = Enum.KeyCode

-- Default bindings: action id -> { keyboard key, gamepad button }.
InputController.BINDINGS = {
	LightsUp = { K.Q, K.DPadUp },
	LightsDown = { K.Z, K.DPadDown },
	SirenCycle = { K.R, K.DPadRight },
	Horn = { K.H, K.ButtonL3 },
	SignalLeft = { K.One, nil },
	Hazard = { K.Two, nil },
	SignalRight = { K.Three, nil },
	RadarLock = { K.T, K.DPadLeft },
	RadarAntenna = { K.J, nil },
	Respond = { K.E, K.ButtonX },
	Decline = { K.X, K.ButtonY },
	Gadget1 = { K.F, K.ButtonL1 },
	Gadget2 = { K.G, nil },
	Boost = { K.LeftShift, K.ButtonR1 },
	CameraCycle = { K.C, K.ButtonSelect },
	LookBack = { K.V, K.ButtonB },
	ShiftUp = { K.Period, K.ButtonR3 },
	ShiftDown = { K.Comma, nil },
	ExitVehicle = { K.Y, nil },
	Recover = { K.B, nil },
	Menu = { K.Tab, nil },
	Map = { K.M, nil },
	ScreenNext = { K.N, nil },
	Secure = { K.K, nil },
	Traction = { K.Four, nil },
} :: { [string]: { Enum.KeyCode? } }

-- Smoothing rates (1/s).
InputController.STEER_RATE = 9 -- keyboard steering toward a held key
InputController.STEER_RETURN_RATE = 14 -- keyboard steering back to centre
InputController.ANALOG_RATE = 25 -- gamepad / touch axes
InputController.PEDAL_RATE = 14 -- digital throttle / brake
local STICK_DEAD_ZONE = 0.12
local STICK_CURVE = 1.5 -- >1 = finer control near centre

local GAMEPAD_TEXT: { [string]: string } = {
	ButtonA = "A",
	ButtonB = "B",
	ButtonX = "X",
	ButtonY = "Y",
	ButtonR1 = "RB",
	ButtonL1 = "LB",
	ButtonR2 = "RT",
	ButtonL2 = "LT",
	ButtonR3 = "RS",
	ButtonL3 = "LS",
	ButtonSelect = "View",
	DPadUp = "D-Up",
	DPadDown = "D-Down",
	DPadLeft = "D-Left",
	DPadRight = "D-Right",
}
local KEY_TEXT: { [string]: string } = {
	LeftShift = "Shift",
	Period = ".",
	Comma = ",",
	Space = "Space",
	Tab = "Tab",
	One = "1",
	Two = "2",
	Three = "3",
	Four = "4",
}

local drive: DriveInput = { throttle = 0, brake = 0, steer = 0, handbrake = false }
local device: Device = "keyboard"
local driving = false
local touchControlsWere: boolean? = nil

-- Raw source state.
local keysDown: { [Enum.KeyCode]: boolean } = {}
local stickX, triggerR, triggerL = 0, 0, 0
local padHandbrake = false
local touch = { throttle = 0, brake = 0, steer = 0, handbrake = false }

local actionByKey: { [Enum.KeyCode]: string } = {}
local function rebuildKeyMap()
	table.clear(actionByKey)
	for actionId, pair in InputController.BINDINGS do
		for slot = 1, 2 do
			local key = pair[slot]
			if key then
				actionByKey[key] = actionId
			end
		end
	end
end
rebuildKeyMap()

local function setDevice(value: Device)
	if value ~= device then
		device = value
		InputController.DeviceChanged:Fire(value)
	end
end

local function approach(current: number, target: number, rate: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-rate * dt))
end

local function stickCurve(value: number): number
	local magnitude = math.abs(value)
	if magnitude < STICK_DEAD_ZONE then
		return 0
	end
	local x = math.min(1, (magnitude - STICK_DEAD_ZONE) / (1 - STICK_DEAD_ZONE))
	return math.sign(value) * x ^ STICK_CURVE
end

local function keyAxis(positive: { Enum.KeyCode }, negative: { Enum.KeyCode }): number
	local value = 0
	for _, key in positive do
		if keysDown[key] then
			value += 1
			break
		end
	end
	for _, key in negative do
		if keysDown[key] then
			value -= 1
			break
		end
	end
	return value
end

local STEER_RIGHT = { K.D, K.Right }
local STEER_LEFT = { K.A, K.Left }
local THROTTLE_KEYS = { K.W, K.Up }
local BRAKE_KEYS = { K.S, K.Down }
local NONE: { Enum.KeyCode } = {}

-- Rebuilds the driving axes from every source; `dt` seconds since the last call.
function InputController.update(dt: number)
	if dt ~= dt or dt <= 0 then
		return
	end
	local keySteer = keyAxis(STEER_RIGHT, STEER_LEFT)
	local keyThrottle = keyAxis(THROTTLE_KEYS, NONE)
	local keyBrake = keyAxis(BRAKE_KEYS, NONE)
	local padSteer = stickCurve(stickX)

	-- Steering: the strongest analog source wins; otherwise the keys.
	local analog = padSteer
	if math.abs(touch.steer) > math.abs(analog) then
		analog = touch.steer
	end
	if analog ~= 0 or keySteer == 0 and (padSteer ~= 0 or touch.steer ~= 0) then
		drive.steer = approach(drive.steer, analog, InputController.ANALOG_RATE, dt)
	else
		local returning = keySteer == 0 or keySteer * drive.steer < 0
		local rate = if returning then InputController.STEER_RETURN_RATE else InputController.STEER_RATE
		drive.steer = approach(drive.steer, keySteer, rate, dt)
	end
	if math.abs(drive.steer) < 1e-3 and keySteer == 0 and analog == 0 then
		drive.steer = 0
	end

	-- Pedals: analog values pass straight through, keys ramp.
	local throttleTarget = math.max(keyThrottle, triggerR, touch.throttle)
	local brakeTarget = math.max(keyBrake, triggerL, touch.brake)
	drive.throttle = math.clamp(approach(drive.throttle, throttleTarget, InputController.PEDAL_RATE, dt), 0, 1)
	drive.brake = math.clamp(approach(drive.brake, brakeTarget, InputController.PEDAL_RATE, dt), 0, 1)
	if throttleTarget == 0 and drive.throttle < 1e-3 then
		drive.throttle = 0
	end
	if brakeTarget == 0 and drive.brake < 1e-3 then
		drive.brake = 0
	end
	drive.handbrake = keysDown[K.Space] == true or padHandbrake or touch.handbrake
end

local function onBegan(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	local key = input.KeyCode
	local inputType = input.UserInputType
	if inputType == Enum.UserInputType.Keyboard then
		setDevice("keyboard")
		keysDown[key] = true
	elseif string.find(inputType.Name, "Gamepad") then
		setDevice("gamepad")
		if key == K.ButtonA then
			padHandbrake = true
		elseif key == K.ButtonR2 then
			triggerR = 1
		elseif key == K.ButtonL2 then
			triggerL = 1
		end
	elseif inputType == Enum.UserInputType.Touch then
		setDevice("touch")
	end
	local actionId = actionByKey[key]
	if actionId then
		InputController.Action:Fire(actionId, true)
	end
end

local function onEnded(input: InputObject, _gameProcessed: boolean)
	local key = input.KeyCode
	local inputType = input.UserInputType
	if inputType == Enum.UserInputType.Keyboard then
		if not keysDown[key] then
			return -- began while game-processed: never pressed for us
		end
		keysDown[key] = nil
	elseif string.find(inputType.Name, "Gamepad") then
		if key == K.ButtonA then
			padHandbrake = false
		elseif key == K.ButtonR2 then
			triggerR = 0
		elseif key == K.ButtonL2 then
			triggerL = 0
		elseif key == K.Thumbstick1 then
			stickX = 0
		end
	end
	local actionId = actionByKey[key]
	if actionId then
		InputController.Action:Fire(actionId, false)
	end
end

local function onChanged(input: InputObject, _gameProcessed: boolean)
	local key = input.KeyCode
	if key == K.Thumbstick1 then
		stickX = math.clamp(input.Position.X, -1, 1)
		if math.abs(stickX) > STICK_DEAD_ZONE then
			setDevice("gamepad")
		end
	elseif key == K.ButtonR2 then
		triggerR = math.clamp(input.Position.Z, 0, 1)
	elseif key == K.ButtonL2 then
		triggerL = math.clamp(input.Position.Z, 0, 1)
	end
end

local function readPreferred()
	local ok, preferred = pcall(function(): EnumItem
		return UserInputService.PreferredInput
	end)
	if not ok then
		return
	end
	if preferred == Enum.PreferredInput.Touch then
		setDevice("touch")
	elseif preferred == Enum.PreferredInput.Gamepad or preferred == Enum.PreferredInput.MicroGamepad then
		setDevice("gamepad")
	elseif preferred == Enum.PreferredInput.KeyboardAndMouse then
		setDevice("keyboard")
	end
end

-- Current driving axes: throttle/brake 0..1, steer -1..1 (right positive). Do not mutate.
function InputController.getDrive(): DriveInput
	return drive
end

-- Called by touch UI buttons and by tests to trigger an action.
function InputController.press(actionId: string, pressed: boolean)
	InputController.Action:Fire(actionId, pressed)
end

-- Touch UI feeds axes here; nil leaves an axis unchanged.
function InputController.setTouchDrive(throttle: number?, brake: number?, steer: number?, handbrake: boolean?)
	if throttle and throttle == throttle then
		touch.throttle = math.clamp(throttle, 0, 1)
	end
	if brake and brake == brake then
		touch.brake = math.clamp(brake, 0, 1)
	end
	if steer and steer == steer then
		touch.steer = math.clamp(steer, -1, 1)
	end
	if handbrake ~= nil then
		touch.handbrake = handbrake
	end
end

-- "keyboard" | "gamepad" | "touch", following UserInputService.PreferredInput.
function InputController.getDevice(): Device
	return device
end

-- The driving axes for the CONTROLS page: { keyboard, gamepad }.
local AXES: { [string]: { string } } = {
	DriveThrottle = { "W", "RT" },
	DriveBrake = { "S", "LT" },
	DriveSteer = { "A / D", "Left stick" },
	DriveHandbrake = { "Space", "A" },
}

-- Human-readable binding of an action or a Drive* axis on a device: "Q",
-- "RB", "" on touch or when unbound.
function InputController.describe(actionId: string, on: string): string
	if on == "touch" then
		return ""
	end
	local slot = if on == "gamepad" then 2 else 1
	if AXES[actionId] then
		return AXES[actionId][slot]
	end
	local pair = InputController.BINDINGS[actionId]
	local key = if pair then pair[slot] else nil
	if not key then
		return ""
	end
	return (if on == "gamepad" then GAMEPAD_TEXT else KEY_TEXT)[key.Name] or key.Name
end

-- The same for the current device.
function InputController.getBindingText(actionId: string): string
	return if AXES[actionId] then "" else InputController.describe(actionId, device)
end

-- VehicleController: hides the default touch movement controls while driving
-- and clears held driving input on entry and exit.
function InputController.setDriving(active: boolean)
	if active == driving then
		return
	end
	driving = active
	if active then
		local ok, enabled = pcall(function(): boolean
			return GuiService.TouchControlsEnabled
		end)
		touchControlsWere = if ok then enabled else true
		GuiService.TouchControlsEnabled = false
	else
		if touchControlsWere ~= nil then
			GuiService.TouchControlsEnabled = touchControlsWere
		end
		touchControlsWere = nil
	end
	drive.throttle, drive.brake, drive.steer, drive.handbrake = 0, 0, 0, false
end

-- True between setDriving(true) and setDriving(false).
function InputController.isDriving(): boolean
	return driving
end

function InputController.Init(_self: any)
	UserInputService.InputBegan:Connect(onBegan)
	UserInputService.InputEnded:Connect(onEnded)
	UserInputService.InputChanged:Connect(onChanged)
	UserInputService.WindowFocusReleased:Connect(function()
		-- releases that happen while unfocused never arrive
		table.clear(keysDown)
		triggerR, triggerL, stickX, padHandbrake = 0, 0, 0, false
	end)
end

function InputController.Start(_self: any)
	readPreferred()
	pcall(function()
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(readPreferred)
	end)
	RunService.PreRender:Connect(InputController.update)
end

return InputController
