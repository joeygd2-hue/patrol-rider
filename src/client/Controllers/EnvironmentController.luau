--!strict
--[[
	EnvironmentController — local world visuals, nothing replicated:

	  * traffic-light lamps follow RoadGraph:signalState(SignalId, SignalGroup,
	    workspace:GetServerTimeNow()) (pure function of server time);
	  * street-light lenses (tag StreetLight) switch on at dusk and off at
	    dawn; building windows (tag BuildingWindow) light a deterministic
	    subset by position hash and clock (Environment.windowState), warm /
	    cool / TV colours; aviation beacons blink at 1 Hz at night; only the nearest WorldConfig.Lights.maxActive
	    SpotLights within maxDistance of the camera are enabled (4 Hz);
	  * Lighting.ClockTime follows the shared (warped) clock smoothly;
	  * at 10 Hz every Lighting / Atmosphere / Clouds / Bloom / ColorCorrection
	    / SunRays value follows Environment.lightingFor(clock, weather), easing
	    into weather changes; Sky stars and GlobalWind change only on change;
	  * rain particles follow the camera.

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
-- A street-light lens; `position` is cached (anchored), `mark` = last cull
-- pass that selected it.
type Lamp = { head: BasePart, light: SpotLight?, position: Vector3, kind: string, lit: boolean, index: number, mark: number }

local EnvironmentController = {
	Priority = 60,
}

local trove = Trove.new()
local signalLights: { [Instance]: SignalLight } = {}
local LIGHTS = WorldConfig.Lights
local lamps: { Lamp } = {}
local lampOf: { [Instance]: Lamp } = {}
local candidates: { number } = {} -- scratch: lamp indices within range
local distances: { number } = {} -- scratch: distance per lamp index
local cullMark = 0
local activeLights = 0
-- window part -> currently shown state (0 dark, else colour index + 1 when lit)
local windows: { [BasePart]: number } = {}
local windowTimer = 0
local catsEyes: { [Instance]: boolean } = {}
local beacons: { [BasePart]: boolean } = {}
local beaconShown: boolean? = nil
local lastNow: number? = nil -- server time of the last update (for late-tagged windows)
local WINDOWS = WorldConfig.Windows
local night: boolean? = nil
local lowGraphics = false
local signalTimer, lightTimer, weatherTimer = 0, 0, 0
-- lighting: `target` = preset for the clock and weather now, `current` = what
-- is shown (eases toward target over WorldConfig.Time.WeatherBlend seconds)
local target: Environment.LightingPreset = Environment.newPreset()
local current: Environment.LightingPreset = Environment.newPreset()
local primed = false
local targets: Environment.Targets = { lighting = Lighting }
local skyRef: Sky? = nil
local shownStars = -1
local shownWind: Vector3? = nil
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

local function applyLampLook(lamp: Lamp)
	local on = night == true
	local look = LIGHTS.kinds[lamp.kind] or LIGHTS.kinds.sodium
	lamp.head.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	lamp.head.Color = if on then look.lens else WorldConfig.Colors.LampOff
end

local function trackLamp(head: Instance)
	if not head:IsA("BasePart") or lampOf[head] then
		return
	end
	local kind = head:GetAttribute("Lamp")
	local lamp: Lamp = {
		head = head,
		light = head:FindFirstChildOfClass("SpotLight"),
		position = head.CFrame.Position,
		kind = if typeof(kind) == "string" then kind else "sodium",
		lit = false,
		index = #lamps + 1,
		mark = 0,
	}
	local light = lamp.light
	if light then
		light.Enabled = false -- the next cull pass enables it when it is among the nearest
	end
	table.insert(lamps, lamp)
	lampOf[head] = lamp
	applyLampLook(lamp)
end

local function untrackLamp(head: Instance)
	local lamp = lampOf[head]
	if not lamp then
		return
	end
	lampOf[head] = nil
	local last = lamps[#lamps]
	lamps[lamp.index] = last
	last.index = lamp.index
	lamps[#lamps] = nil
end

local function byDistance(a: number, b: number): boolean
	return distances[a] < distances[b]
end

-- Enables the SpotLights of at most `maxActive` lamps, nearest first, within
-- `maxDistance` of `origin` (none by day or on graphicsLow); writes Enabled
-- only where it changes. No allocation in steady state.
local function cullStreetLights(origin: Vector3)
	table.clear(candidates)
	cullMark += 1
	if night == true and not lowGraphics then
		local limit = LIGHTS.maxDistance
		for index, lamp in lamps do
			local d = (lamp.position - origin).Magnitude
			distances[index] = d
			if d <= limit then
				table.insert(candidates, index)
			end
		end
		if #candidates > LIGHTS.maxActive then
			table.sort(candidates, byDistance)
		end
		for rank = 1, math.min(#candidates, LIGHTS.maxActive) do
			lamps[candidates[rank]].mark = cullMark
		end
	end
	local active = 0
	for _, lamp in lamps do
		local want = lamp.mark == cullMark
		if want then
			active += 1
		end
		if lamp.lit ~= want then
			lamp.lit = want
			local light = lamp.light
			if light then
				light.Enabled = want
			end
		end
	end
	activeLights = active
end

local function cameraPosition(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

-- Lights the window part if it belongs to tonight's lit subset (a pure
-- function of its position and the clock); writes only on change.
local function applyWindow(band: BasePart, clock: number)
	local lit, colorIndex = Environment.windowState(band.CFrame.Position, clock)
	local shown = if lit then colorIndex + 1 else 0
	if windows[band] == shown then
		return
	end
	windows[band] = shown
	band.Material = if lit then Enum.Material.Neon else Enum.Material.Glass
	band.Color = if lit then WINDOWS.colors[colorIndex] else WorldConfig.Colors.WindowDay
end

local function applyBeacon(beacon: BasePart, on: boolean)
	beacon.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	beacon.Color = if on then WINDOWS.beaconOn else WINDOWS.beaconOff
end

-- Raised pavement markers: Neon at night (dim colour values so they read as
-- reflectors, not lamps), plain plastic by day.
local function applyCatsEye(marker: Instance)
	if not marker:IsA("BasePart") then
		return
	end
	local kind = marker:GetAttribute("CatsEye")
	local look = WorldConfig.CatsEyes[if typeof(kind) == "string" then kind else "white"] or WorldConfig.CatsEyes.white
	local on = night == true
	marker.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	marker.Color = if on then look.night else look.day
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

-- Cached Lighting children; re-resolved only when missing or streamed away.
local function resolve(instance: Instance?, parent: Instance, name: string, className: string): Instance?
	if instance and instance.Parent then
		return instance
	end
	return parent:FindFirstChild(name) or parent:FindFirstChildOfClass(className :: any)
end

local function resolveTargets()
	targets.atmosphere = resolve(targets.atmosphere, Lighting, "Atmosphere", "Atmosphere") :: Atmosphere?
	targets.bloom = resolve(targets.bloom, Lighting, "Bloom", "BloomEffect") :: BloomEffect?
	targets.grade = resolve(targets.grade, Lighting, "Grade", "ColorCorrectionEffect") :: ColorCorrectionEffect?
	targets.rays = resolve(targets.rays, Lighting, "SunRays", "SunRaysEffect") :: SunRaysEffect?
	targets.clouds = resolve(targets.clouds, workspace.Terrain, "Clouds", "Clouds") :: Clouds?
	skyRef = resolve(skyRef, Lighting, "Sky", "Sky") :: Sky?
end

local function updateWeather(now: number, dt: number)
	local state = workspace:GetAttribute("Weather")
	local clock = Environment.clockAt(now)
	Environment.lightingInto(target, clock, if typeof(state) == "string" then state else "clear")
	if primed then
		Environment.blendInto(current, current, target, math.clamp(dt / WorldConfig.Time.WeatherBlend, 0, 1))
	else
		Environment.blendInto(current, target, target, 0)
		primed = true
	end
	resolveTargets()
	Environment.apply(current, targets)
	local sky = skyRef
	if sky and target.stars ~= shownStars then
		shownStars = target.stars
		sky.StarCount = math.floor(target.stars)
	end
	local wind = shownWind
	if wind == nil or (wind - current.wind).Magnitude > 0.5 then
		shownWind = current.wind
		workspace.GlobalWind = current.wind
	end

	if current.rain > 0.02 then
		local emitter = ensureRain()
		emitter.Rate = current.rain * (if lowGraphics then 120 else 420)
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

-- The lighting preset currently shown (read-only; for tests and other visuals).
function EnvironmentController.getLighting(): Environment.LightingPreset
	return current
end

-- One frame of environment work at server time `now`; driven by Heartbeat,
-- exposed for tests. Does not yield.
function EnvironmentController.update(now: number, dt: number)
	signalTimer += dt
	lightTimer += dt
	weatherTimer += dt
	lastNow = now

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

	if lightTimer >= LIGHTS.cullInterval then
		lightTimer = 0
		local low = ProfileController.getSetting("graphicsLow") == true
		local isNight = Environment.isNight(Environment.clockAt(now))
		if isNight ~= night or low ~= lowGraphics then
			night = isNight
			lowGraphics = low
			for _, lamp in lamps do
				applyLampLook(lamp)
			end
			windowTimer = math.huge -- re-evaluate the lit subset now
			for marker in catsEyes do
				applyCatsEye(marker)
			end
		end
		cullStreetLights(cameraPosition())
	end

	windowTimer += dt
	if windowTimer >= WINDOWS.refresh then
		windowTimer = 0
		local clock = Environment.clockAt(now)
		for band in windows do
			applyWindow(band, clock)
		end
	end

	-- aviation beacons blink at night (all in phase, from the shared clock)
	local beaconLit = night == true and Environment.beaconOn(now)
	if beaconLit ~= beaconShown then
		beaconShown = beaconLit
		for beacon in beacons do
			applyBeacon(beacon, beaconLit)
		end
	end

	if weatherTimer >= 0.1 then
		updateWeather(now, weatherTimer)
		weatherTimer = 0
	end
end

-- Number of street-light SpotLights enabled by the last cull pass.
function EnvironmentController.activeStreetLights(): number
	return activeLights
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
	watchTag(GameConfig.Tags.StreetLight, trackLamp, untrackLamp)
	watchTag(WorldConfig.Tags.CatsEye, function(marker: Instance)
		catsEyes[marker] = true
		applyCatsEye(marker)
	end, function(marker: Instance)
		catsEyes[marker] = nil
	end)
	watchTag(WorldConfig.Tags.Window, function(band: Instance)
		if band:IsA("BasePart") then
			windows[band] = -1
			applyWindow(band, Environment.clockAt(lastNow or workspace:GetServerTimeNow()))
		end
	end, function(band: Instance)
		windows[band :: BasePart] = nil
	end)
	watchTag(WorldConfig.Tags.Beacon, function(beacon: Instance)
		if beacon:IsA("BasePart") then
			beacons[beacon] = true
			applyBeacon(beacon, beaconShown == true)
		end
	end, function(beacon: Instance)
		beacons[beacon :: BasePart] = nil
	end)
	trove:Add(RunService.Heartbeat:Connect(function(dt: number)
		EnvironmentController.update(workspace:GetServerTimeNow(), dt)
	end))
end

return EnvironmentController
