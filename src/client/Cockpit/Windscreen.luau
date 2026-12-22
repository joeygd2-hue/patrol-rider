--!strict
--[[
	Windscreen — draws Shared/Vehicle/Cockpit/RainGlass on the glass ahead of
	the driver: drops and two wiper blades on a clear quad just inside the
	windscreen (Config/CockpitFit, measured from the car's mesh pack). Cockpit
	view only; made with the first rain and dropped when the view is left.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CockpitFit = require(Shared.Config.CockpitFit)
local GameConfig = require(Shared.Config.GameConfig)
local RainGlass = require(Shared.Vehicle.Cockpit.RainGlass)

local Windscreen = {}

Windscreen.PIXELS = 90 -- per stud
Windscreen.INSIDE = 0.07 -- studs behind the glass: hidden by it -> raise
Windscreen.INTERVAL = 1 / 40 -- seconds between redraws
Windscreen.DROP = Color3.fromRGB(226, 234, 244)
Windscreen.DROP_CLEAR = 0.62 -- transparency: drops look like dots -> raise
local BLADE = Color3.fromRGB(12, 12, 13)

export type View = {
	part: Part,
	state: RainGlass.State,
	drops: { Frame },
	blades: { Frame },
	arms: { Frame },
	timer: number,
}

local function frame(parent: Instance, name: string, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

-- nil for a car whose windscreen was not measured. `chassisY`: height of the
-- chassis centre in build space.
function Windscreen.new(vehicleId: string, model: Model, chassis: BasePart, chassisY: number): View?
	local fit = CockpitFit[vehicleId]
	local w = fit and fit.windscreen
	if not w then
		return nil
	end
	local height, foot, top = w[7], w[8], w[9]
	local width = math.max(foot, top)
	local outward = Vector3.new(w[4], w[5], w[6])
	local centre = Vector3.new(w[1], w[2] - chassisY, w[3]) - outward * Windscreen.INSIDE
	-- the Back face looks at the driver: +Z inward, +X stays the car's right
	local inward = -outward
	local right = Vector3.xAxis
	local pose = CFrame.fromMatrix(centre, right, inward:Cross(right), inward)

	local part = Instance.new("Part")
	part.Name = "WindscreenRain"
	part.Size = Vector3.new(width, height, 0.02)
	part.Transparency = 1
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
	part.CollisionGroup = GameConfig.CollisionGroups.VehicleDetail
	part.CFrame = chassis.CFrame * pose
	local weld = Instance.new("Weld")
	weld.Part0 = chassis
	weld.Part1 = part
	weld.C0 = pose
	weld.Parent = part

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Rain"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = Windscreen.PIXELS
	gui.LightInfluence = 1
	gui.ClipsDescendants = true
	gui.MaxDistance = 30
	gui.Parent = part

	local view: View = {
		part = part,
		state = RainGlass.new(height, foot, top),
		drops = {},
		blades = {},
		arms = {},
		timer = 0,
	}
	for index = 1, RainGlass.DROPS do
		local drop = frame(gui, "Drop", Windscreen.DROP)
		drop.BackgroundTransparency = Windscreen.DROP_CLEAR
		drop.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = drop
		view.drops[index] = drop
	end
	for index in view.state.wipers do
		view.arms[index] = frame(gui, "WiperArm", BLADE)
		view.blades[index] = frame(gui, "WiperBlade", BLADE)
	end
	part.Parent = model
	return view
end

local function draw(view: View)
	local state = view.state
	local scale = Windscreen.PIXELS
	local middle = view.part.Size.X / 2
	for index, drop in state.drops do
		local shown = view.drops[index]
		if shown.Visible ~= drop.on then
			shown.Visible = drop.on
		end
		if drop.on then
			local size = drop.size * scale
			shown.Position = UDim2.fromOffset((middle + drop.x) * scale, (state.height - drop.y) * scale)
			shown.Size = UDim2.fromOffset(size, size * 1.25)
		end
	end
	for index, wiper in state.wipers do
		local angle = math.rad(state.angle)
		local dx, dy = math.cos(angle), math.sin(angle)
		local function place(f: Frame, from: number, to: number, thick: number)
			local along = (from + to) / 2 * wiper.length
			f.Position =
				UDim2.fromOffset((middle + wiper.x + dx * along) * scale, (state.height - wiper.y - dy * along) * scale)
			f.Size = UDim2.fromOffset((to - from) * wiper.length * scale, thick * scale)
			f.Rotation = -state.angle
		end
		place(view.arms[index], 0, 0.62, 0.035)
		place(view.blades[index], 0.2, 1, 0.055)
	end
end

-- Advances rain (0..1) at `speed` studs/s. Returns the number of finished
-- wiper strokes so far (the sound).
function Windscreen.step(view: View, rain: number, speed: number, dt: number): number
	RainGlass.step(view.state, rain, speed, dt)
	view.timer += dt
	if view.timer >= Windscreen.INTERVAL then
		view.timer = 0
		draw(view)
	end
	return view.state.strokes
end

function Windscreen.active(view: View): boolean
	return RainGlass.active(view.state)
end

function Windscreen.destroy(view: View)
	view.part:Destroy()
end

return Windscreen
