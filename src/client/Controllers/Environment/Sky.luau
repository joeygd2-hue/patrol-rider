--!strict
--[[
	Sky — the lighting look on this client:

	  * every Lighting / Atmosphere / Clouds / Bloom / ColorCorrection / SunRays
	    value follows SkyView (the player's sky, or the live clock and
	    weather), easing into weather changes over WorldConfig.Time.WeatherBlend
	    seconds; the first update and a newly picked sky snap;
	  * eye adaptation in tunnels: while a part named TunnelRoof is overhead,
	    exposure eases up by Tunnel.exposureBoost and the indoor Ambient eases
	    to NightLook.tunnelAmbient (teal tunnel walls);
	  * river water colour follows daylight; Sky stars and GlobalWind change
	    only on change.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Environment = require(Shared.World.Environment)
local WorldConfig = require(Shared.Config.WorldConfig)
local SkyView = require(script.Parent.SkyView)

local TUNNEL = WorldConfig.Tunnel
local WATER = WorldConfig.Water
local NIGHT_LOOK = WorldConfig.NightLook

local Sky = {}

-- `target` = preset for the clock and weather now, `current` = what is shown
local target: Environment.LightingPreset = Environment.newPreset()
local current: Environment.LightingPreset = Environment.newPreset()
local shownChoice: string? = nil -- the pick `current` belongs to
local targets: Environment.Targets = { lighting = Lighting }
local skyRef: Sky? = nil
local shownStars = -1
local shownWind: Vector3? = nil
local shownWater: Color3? = nil
local tunnelBoost = 0 -- current exposure lift (eases toward TUNNEL.exposureBoost inside a tunnel)
local roofRay = RaycastParams.new()
roofRay.FilterType = Enum.RaycastFilterType.Exclude
roofRay.IgnoreWater = true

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

-- One lighting update at server time `now`, `dt` seconds after the last.
-- Returns the preset now shown.
function Sky.update(now: number, dt: number): Environment.LightingPreset
	local choice = SkyView.choice()
	SkyView.lightingInto(target, now)
	if choice == shownChoice then
		Environment.blendInto(current, current, target, math.clamp(dt / WorldConfig.Time.WeatherBlend, 0, 1))
	else
		Environment.blendInto(current, target, target, 0)
		shownChoice = choice
	end
	resolveTargets()
	Environment.apply(current, targets)

	-- eye adaptation: brighter exposure and teal ambient while a TunnelRoof is overhead
	local camera = workspace.CurrentCamera
	local inTunnel = false
	if camera then
		local hit = workspace:Raycast(camera.CFrame.Position, Vector3.new(0, 60, 0), roofRay)
		inTunnel = hit ~= nil and hit.Instance.Name == "TunnelRoof"
	end
	local goal = if inTunnel then TUNNEL.exposureBoost else 0
	tunnelBoost += (goal - tunnelBoost) * math.clamp(dt / TUNNEL.exposureBlend, 0, 1)
	Lighting.ExposureCompensation = current.exposure + tunnelBoost
	local inside = if TUNNEL.exposureBoost > 0 then math.clamp(tunnelBoost / TUNNEL.exposureBoost, 0, 1) else 0
	if inside > 0.001 then
		Lighting.Ambient = current.ambient:Lerp(NIGHT_LOOK.tunnelAmbient, inside)
	end

	-- water colour follows daylight (note 14)
	local water = WATER.night:Lerp(WATER.day, current.daylight)
	local shown = shownWater
	if
		shown == nil
		or math.abs(shown.R - water.R) + math.abs(shown.G - water.G) + math.abs(shown.B - water.B) > 0.01
	then
		shownWater = water
		workspace.Terrain.WaterColor = water
	end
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
	return current
end

-- The lighting preset currently shown (read-only).
function Sky.current(): Environment.LightingPreset
	return current
end

-- Current tunnel exposure lift (0 outside, eases to Tunnel.exposureBoost inside).
function Sky.tunnelBoost(): number
	return tunnelBoost
end

return Sky
