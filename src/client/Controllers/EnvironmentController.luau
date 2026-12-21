--!strict
--[[
	EnvironmentController — local world visuals, nothing replicated:

	  * traffic-light lamps follow RoadGraph:signalState(SignalId, SignalGroup,
	    workspace:GetServerTimeNow()) (pure function of server time);
	  * street lights (tag StreetLight) and building window bands switch on at
	    dusk and off at dawn;
	  * Lighting.ClockTime follows the shared clock smoothly;
	  * weather (Workspace attributes Weather / Wetness) blends atmosphere,
	    colour grade and clouds, and drives rain particles around the camera.

	Honours the `graphicsLow` setting (no street-light SpotLights, lighter
	rain). Tolerates streaming: tagged instances are tracked through
	CollectionService signals and may appear or vanish at any time.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Environment = require(Shared.World.Environment)
local GameConfig = require(Shared.Config.GameConfig)
local Trove = require(Shared.Core.Trove)
local WorldConfig = require(Shared.Config.WorldConfig)
local WorldData = require(Shared.World.WorldData)

local ProfileController = require(script.Parent.ProfileController)

type SignalLight = { model: Instance, signalId: number, group: number, lamps: { [string]: BasePart }, shown: string? }

local EnvironmentController = {
	Priority = 60,
}

local trove = Trove.new()
local signalLights: { [Instance]: SignalLight } = {}
local streetLights: { [Instance]: boolean } = {}
local windows: { [Instance]: boolean } = {}
local night: boolean? = nil
local lowGraphics = false
local signalTimer, lightTimer, weatherTimer = 0, 0, 0
local blend = { density = 0.3, haze = 0.8, brightness = 0, saturation = 0.05, rain = 0, clouds = 0.4 }
local rainPart: Part? = nil
local rainEmitter: ParticleEmitter? = nil

local LAMP_ON: { [string]: string } = { green = "Green", yellow = "Yellow", red = "Red" }

local function applySignal(light: SignalLight, state: string)
	if light.shown == state then
		return
	end
	light.shown = state
	local active = LAMP_ON[state]
	for name, lamp in light.lamps do
		local look = WorldConfig.SignalLamps[name]
		local on = name == active
		lamp.Color = if on then look.on else look.off
		lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

local function applyStreetLight(head: Instance)
	if not head:IsA("BasePart") then
		return
	end
	local on = night == true
	head.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	head.Color = if on then WorldConfig.Colors.StreetLight else WorldConfig.Colors.Concrete
	local spot = head:FindFirstChildOfClass("SpotLight")
	if spot then
		spot.Enabled = on and not lowGraphics
	end
end

local function applyWindow(band: Instance)
	if not band:IsA("BasePart") then
		return
	end
	local on = night == true
	band.Material = if on then Enum.Material.Neon else Enum.Material.Glass
	band.Color = if on then WorldConfig.Colors.Window else WorldConfig.Colors.WindowDay
end

local function trackSignal(model: Instance)
	local signalId = model:GetAttribute("SignalId")
	local group = model:GetAttribute("SignalGroup")
	if typeof(signalId) ~= "number" or typeof(group) ~= "number" then
		return
	end
	local lamps: { [string]: BasePart } = {}
	for _, name in { "Red", "Yellow", "Green" } do
		local lamp = model:FindFirstChild(name)
		if lamp and lamp:IsA("BasePart") then
			lamps[name] = lamp
		end
	end
	local light: SignalLight = { model = model, signalId = signalId, group = group, lamps = lamps, shown = nil }
	signalLights[model] = light
	local graph = WorldData.get().graph
	applySignal(light, graph:signalState(signalId, group, workspace:GetServerTimeNow()))
end

local function watchTag(tag: string, added: (Instance) -> (), removed: (Instance) -> ())
	trove:Add(CollectionService:GetInstanceAddedSignal(tag):Connect(added))
	trove:Add(CollectionService:GetInstanceRemovedSignal(tag):Connect(removed))
	for _, instance in CollectionService:GetTagged(tag) do
		added(instance)
	end
end

local function ensureRain(): ParticleEmitter
	local emitter = rainEmitter
	if emitter and emitter.Parent then
		return emitter
	end
	local part = Instance.new("Part")
	part.Name = "LocalRain"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(160, 1, 160)
	part.CFrame = CFrame.new(0, 60, 0)
	local particles = Instance.new("ParticleEmitter")
	particles.Name = "Rain"
	particles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	particles.EmissionDirection = Enum.NormalId.Bottom
	particles.Orientation = Enum.ParticleOrientation.VelocityParallel
	particles.Speed = NumberRange.new(110, 140)
	particles.Lifetime = NumberRange.new(0.5, 0.8)
	particles.Size = NumberSequence.new(0.12)
	particles.Squash = NumberSequence.new(3)
	particles.Transparency = NumberSequence.new(0.35)
	particles.Color = ColorSequence.new(Color3.fromRGB(200, 214, 230))
	particles.LightEmission = 0.2
	particles.LightInfluence = 1
	particles.SpreadAngle = Vector2.new(4, 4)
	particles.Acceleration = Vector3.new(0, -60, 0)
	particles.Rate = 0
	particles.Enabled = true
	particles.Parent = part
	part.Parent = workspace
	rainPart = part
	rainEmitter = particles
	trove:Add(part)
	return particles
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function updateWeather(dt: number)
	local state = workspace:GetAttribute("Weather")
	local wetness = workspace:GetAttribute("Wetness")
	local clock = Environment.clockAt(workspace:GetServerTimeNow())
	local look = Environment.lookFor(if typeof(state) == "string" then state else "clear", clock)
	local t = math.clamp(dt / 8, 0, 1) -- ~8 s blend
	blend.density = lerp(blend.density, look.density, t)
	blend.haze = lerp(blend.haze, look.haze, t)
	blend.brightness = lerp(blend.brightness, look.brightness, t)
	blend.saturation = lerp(blend.saturation, look.saturation, t)
	blend.rain = lerp(blend.rain, look.rain, t)
	blend.clouds = lerp(blend.clouds, look.clouds, t)

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Density = blend.density
		atmosphere.Haze = blend.haze
	end
	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if grade then
		grade.Brightness = blend.brightness
		grade.Saturation = blend.saturation
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds.Cover = blend.clouds
	end
	local wet = if typeof(wetness) == "number" then wetness else 0
	Lighting.EnvironmentSpecularScale = 0.8 + 0.2 * wet

	if blend.rain > 0.02 then
		local emitter = ensureRain()
		emitter.Rate = blend.rain * (if lowGraphics then 120 else 420)
	elseif rainEmitter then
		(rainEmitter :: ParticleEmitter).Rate = 0
	end
	local part = rainPart
	local camera = workspace.CurrentCamera
	if part and camera then
		local position = camera.CFrame.Position
		part.CFrame = CFrame.new(position.X, position.Y + 50, position.Z)
	end
end

-- One frame of environment work at server time `now`; driven by Heartbeat,
-- exposed for tests. Does not yield.
function EnvironmentController.update(now: number, dt: number)
	signalTimer += dt
	lightTimer += dt
	weatherTimer += dt

	Lighting.ClockTime = Environment.clockAt(now)

	if signalTimer >= 0.1 then
		signalTimer = 0
		local graph = WorldData.get().graph
		for model, light in signalLights do
			if model.Parent == nil then
				continue
			end
			applySignal(light, graph:signalState(light.signalId, light.group, now))
		end
	end

	if lightTimer >= 1 then
		lightTimer = 0
		local low = ProfileController.getSetting("graphicsLow") == true
		local isNight = Environment.isNight(Environment.clockAt(now))
		if isNight ~= night or low ~= lowGraphics then
			night = isNight
			lowGraphics = low
			for head in streetLights do
				applyStreetLight(head)
			end
			for band in windows do
				applyWindow(band)
			end
		end
	end

	if weatherTimer >= 0.1 then
		updateWeather(weatherTimer)
		weatherTimer = 0
	end
end

-- Whether street lights and windows are currently lit.
function EnvironmentController.isNight(): boolean
	return night == true
end

function EnvironmentController.Init(_self: any) end

function EnvironmentController.Start(_self: any)
	night = Environment.isNight(Environment.clockAt(workspace:GetServerTimeNow()))
	lowGraphics = ProfileController.getSetting("graphicsLow") == true
	watchTag(GameConfig.Tags.TrafficLight, trackSignal, function(model: Instance)
		signalLights[model] = nil
	end)
	watchTag(GameConfig.Tags.StreetLight, function(head: Instance)
		streetLights[head] = true
		applyStreetLight(head)
	end, function(head: Instance)
		streetLights[head] = nil
	end)
	watchTag(WorldConfig.Tags.Window, function(band: Instance)
		windows[band] = true
		applyWindow(band)
	end, function(band: Instance)
		windows[band] = nil
	end)
	trove:Add(RunService.Heartbeat:Connect(function(dt: number)
		EnvironmentController.update(workspace:GetServerTimeNow(), dt)
	end))
end

return EnvironmentController
