--!strict
--[[
	SpillLights — the emergency-light colour a car's light bar throws on
	nearby surfaces: PointLights on light modules (left and right; one on
	other players' cars), each with a night glow sprite (graphics library
	note 19). Client-built by EmergencyLightsController for the nearest
	vehicles only, never with reduced flashing.

	Until 2026-12-22 two PointLights of Range 24 at Brightness 3 sat on the
	roof bar: their lit disc on the road had a ~23-stud radius and tinted
	the whole road and both lane lines red/blue (Studio screenshots 04/05).
	Now each light's Range is set from its height so it reaches the road only
	`VehicleLooks.Spill.groundRadius` studs around the car: the flash shows
	on the car body, walls and cars alongside, not on the next lanes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleLooks = require(Shared.Config.VehicleLooks)

local SpillLights = {}

local SPILL = VehicleLooks.Spill

export type Spill = { lights: { PointLight }, glows: { BillboardGui } }

-- Range for a spill light `height` studs above the road, so its lit disc on
-- the road has radius `groundRadius`. Pure.
function SpillLights.rangeFor(height: number): number
	local radius = SPILL.groundRadius
	return math.min(math.sqrt(radius * radius + height * height), VehicleLooks.Lights.maxRange)
end

-- Radius of the lit disc on the road under a light of `range` at `height`. Pure.
function SpillLights.groundRadius(range: number, height: number): number
	return math.sqrt(math.max(range * range - height * height, 0))
end

local function newGlow(host: BasePart): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Glow"
	gui.Size = UDim2.fromScale(SPILL.glowSize, SPILL.glowSize)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = 1500
	gui.Enabled = false
	local image = Instance.new("ImageLabel")
	image.Name = "Dot"
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.Image = "rbxasset://textures/glow.png"
	image.ImageTransparency = 0.25
	image.Parent = gui
	gui.Parent = host
	return gui
end

-- Builds up to `count` spill lights on `hosts` (left first, then right),
-- all off. `heightOf` gives a host's height above the road. Nil without hosts.
function SpillLights.build(hosts: { BasePart }, count: number, heightOf: (BasePart) -> number): Spill?
	if #hosts == 0 or count <= 0 then
		return nil
	end
	local spill: Spill = { lights = {}, glows = {} }
	for index = 1, math.min(count, #hosts) do
		local host = hosts[index]
		table.insert(spill.glows, newGlow(host))
		local light = Instance.new("PointLight")
		light.Name = "SpillLight"
		light.Range = SpillLights.rangeFor(heightOf(host))
		light.Brightness = SPILL.brightness
		light.Shadows = false
		light.Enabled = false
		light.Parent = host
		table.insert(spill.lights, light)
	end
	return spill
end

-- Shows this frame's flash: left and right light bar halves (a single
-- light takes whichever side is lit, left first). Glows only at night.
function SpillLights.apply(spill: Spill, anyL: boolean, colorL: Color3, anyR: boolean, colorR: Color3, night: boolean)
	local lights = spill.lights
	lights[1].Enabled = anyL or (#lights == 1 and anyR)
	lights[1].Color = if anyL then colorL else colorR
	if lights[2] then
		lights[2].Enabled = anyR
		lights[2].Color = colorR
	end
	for index, sprite in spill.glows do
		local light = lights[index]
		sprite.Enabled = night and light ~= nil and light.Enabled
		local dot = sprite:FindFirstChild("Dot")
		if dot and dot:IsA("ImageLabel") and light then
			dot.ImageColor3 = light.Color
		end
	end
end

-- Removes every instance the spill created. Never yields.
function SpillLights.destroy(spill: Spill)
	for _, light in spill.lights do
		light:Destroy()
	end
	for _, sprite in spill.glows do
		sprite:Destroy()
	end
	table.clear(spill.lights)
	table.clear(spill.glows)
end

return SpillLights
