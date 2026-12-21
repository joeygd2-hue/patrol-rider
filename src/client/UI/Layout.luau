--!strict
--[[
	Layout — viewport-driven scaling and screen classes.

	Every screen is designed in pixels at the 1920 x 1080 reference and
	carries one UIScale at its root. Layout.scaleFor turns the viewport and
	the HUD-scale setting into that scale:

		base  = min(viewport.X / 1920, viewport.Y / 1080)
		phone : base * PHONE_BOOST (thumb-sized controls, readable at arm's length)
		scale = clamp(base, MIN, MAX) * hudScale

	Layout.attach keeps every registered UIScale in step with the camera's
	ViewportSize and the setting, so screens never re-layout themselves.
]]

local GuiService = game:GetService("GuiService")

local Layout = {}

Layout.REFERENCE = Vector2.new(1920, 1080)
Layout.MIN_SCALE = 0.42
Layout.MAX_SCALE = 1.5
Layout.PHONE_BOOST = 1.45 -- small screens: the HUD is a larger share of the view
Layout.PHONE_HEIGHT = 560 -- viewport heights below this count as a phone
Layout.HUD_SCALE_MIN = 0.75
Layout.HUD_SCALE_MAX = 1.25

export type ScreenClass = "phone" | "tablet" | "desktop" | "tv"

-- Screen class from the viewport size (logical pixels) and the input device.
function Layout.classify(viewport: Vector2, device: string?): ScreenClass
	local short = math.min(viewport.X, viewport.Y)
	if device == "touch" then
		return if short < Layout.PHONE_HEIGHT then "phone" else "tablet"
	end
	if device == "gamepad" and viewport.X >= 1600 then
		return "tv"
	end
	if short < Layout.PHONE_HEIGHT * 0.8 then
		return "phone"
	end
	return "desktop"
end

-- UIScale for a viewport and the HUD-scale setting. Pure.
function Layout.scaleFor(viewport: Vector2, hudScale: number?, device: string?): number
	local x, y = viewport.X, viewport.Y
	if x ~= x or y ~= y or x <= 0 or y <= 0 then
		return 1
	end
	local base = math.min(x / Layout.REFERENCE.X, y / Layout.REFERENCE.Y)
	local class = Layout.classify(viewport, device)
	if class == "phone" then
		base *= Layout.PHONE_BOOST
	elseif class == "tablet" then
		base *= 1.15
	end
	local user = math.clamp(hudScale or 1, Layout.HUD_SCALE_MIN, Layout.HUD_SCALE_MAX)
	return math.clamp(base, Layout.MIN_SCALE, Layout.MAX_SCALE) * user
end

-- Current viewport (falls back to the reference when there is no camera yet
-- or the engine has not computed it).
function Layout.viewport(): Vector2
	local camera = workspace.CurrentCamera
	if camera then
		local ok, size = pcall(function(): Vector2
			return camera.ViewportSize
		end)
		if ok and typeof(size) == "Vector2" and size.X > 0 and size.Y > 0 then
			return size
		end
	end
	return Layout.REFERENCE
end

-- True when the player asked the OS for reduced motion.
function Layout.reducedMotion(): boolean
	local ok, value = pcall(function(): boolean
		return GuiService.ReducedMotionEnabled
	end)
	return ok and value == true
end

--------------------------------------------------------------------------
-- Live scaling
--------------------------------------------------------------------------

local scales: { UIScale } = {}
local hudScale = 1
local device = "keyboard"
local cameraConnection: RBXScriptConnection? = nil
local watchedCamera: Camera? = nil
local listeners: { (number) -> () } = {}

-- The scale every registered screen currently uses.
function Layout.current(): number
	return Layout.scaleFor(Layout.viewport(), hudScale, device)
end

local function apply()
	local scale = Layout.current()
	for index = #scales, 1, -1 do
		local uiScale = scales[index]
		if uiScale.Parent == nil then
			table.remove(scales, index)
		else
			uiScale.Scale = scale
		end
	end
	for _, listener in listeners do
		task.spawn(listener, scale)
	end
end

local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera == watchedCamera then
		return
	end
	if cameraConnection then
		cameraConnection:Disconnect()
		cameraConnection = nil
	end
	watchedCamera = camera
	if camera then
		cameraConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(apply)
	end
end

-- Registers a UIScale to follow the viewport and HUD scale. Does not yield.
function Layout.attach(uiScale: UIScale)
	table.insert(scales, uiScale)
	uiScale.Scale = Layout.current()
	watchCamera()
end

-- Calls `fn(scale)` whenever the scale changes (layout-dependent screens).
function Layout.onChanged(fn: (number) -> ())
	table.insert(listeners, fn)
end

-- HUD-scale setting (0.75..1.25).
function Layout.setHudScale(value: number)
	if value ~= value then
		return
	end
	hudScale = math.clamp(value, Layout.HUD_SCALE_MIN, Layout.HUD_SCALE_MAX)
	apply()
end

function Layout.getHudScale(): number
	return hudScale
end

-- Input device ("keyboard" | "gamepad" | "touch") for the phone boost.
function Layout.setDevice(value: string)
	if value ~= device then
		device = value
		apply()
	end
end

-- Re-reads the camera (CurrentCamera can be replaced) and re-applies.
function Layout.refresh()
	watchCamera()
	apply()
end

return Layout
