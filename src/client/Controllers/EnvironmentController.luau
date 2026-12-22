--!strict
--[[
	EnvironmentController — local world visuals, nothing replicated. Thin
	orchestrator over the modules in Controllers/Environment/:

	  * Signals: traffic-light lamps follow RoadGraph:signalState (10 Hz);
	  * Lamps: street-light lenses glow at night, the nearest
	    WorldConfig.Lights.maxActive SpotLights within maxDistance are enabled
	    (none on graphicsLow); tunnel PointLights culled nearest-first;
	  * NightDressing: lit windows, cat's eyes, gantry floods, beacons;
	  * Sky: Lighting.ClockTime and, at 10 Hz, every lighting value follow the
	    sky the player picked or the shared (warped) clock (SkyView; the night key is the warm sodium wash, WorldConfig.NightLook), with
	    tunnel eye adaptation, water colour, stars and wind;
	  * Rain: streak emitters led ahead of the camera, splashes by wetness;
	  * LitRain: at night, self-lit rain in the car's headlight pool and
	    under the nearest street lamps;
	  * Storm: lightning and thunder in heavy rain;
	  * RoadGrain: asphalt grain overlays on the nearest road surfaces
	    (uploaded asphalt texture when its id exists, wet variant when wet);
	  * RoadMaterial: the uploaded asphalt MaterialVariants (dry / wet) when
	    the project provides them.

	Honours the `graphicsLow` setting. Tolerates streaming: tagged instances
	are tracked through CollectionService signals and may appear or vanish
	at any time. Public API unchanged by the split (WetRoadController reads
	getLamps()).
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

local ProfileController = require(script.Parent.ProfileController)
local VehicleController = require(script.Parent.VehicleController)
local Modules = script.Parent:WaitForChild("Environment")
local Lamps = require(Modules:WaitForChild("Lamps"))
local LitRain = require(Modules:WaitForChild("LitRain"))
local NightDressing = require(Modules:WaitForChild("NightDressing"))
local Rain = require(Modules:WaitForChild("Rain"))
local RoadGrain = require(Modules:WaitForChild("RoadGrain"))
local RoadMaterial = require(Modules:WaitForChild("RoadMaterial"))
local Signals = require(Modules:WaitForChild("Signals"))
local Storm = require(Modules:WaitForChild("Storm"))
local Sky = require(Modules:WaitForChild("Sky"))
local SkyView = require(Modules:WaitForChild("SkyView"))

export type Lamp = Lamps.Lamp

local EnvironmentController = {
	Priority = 60,
}

local LIGHTS = WorldConfig.Lights
local trove = Trove.new()
local night: boolean? = nil
local lowGraphics = false
local signalTimer, lightTimer, weatherTimer = 0, 0, 0

local function cameraPosition(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

local function cameraLook(): Vector3?
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.LookVector else nil
end

local function watchTag(tag: string, added: (Instance) -> (), removed: (Instance) -> ())
	trove:Add(CollectionService:GetInstanceAddedSignal(tag):Connect(added))
	trove:Add(CollectionService:GetInstanceRemovedSignal(tag):Connect(removed))
	for _, instance in CollectionService:GetTagged(tag) do
		added(instance)
	end
end

-- The lighting preset currently shown (read-only; for tests and other visuals).
function EnvironmentController.getLighting(): Environment.LightingPreset
	return Sky.current()
end

-- Under a tunnel roof: no rain, no lightning.
function EnvironmentController.isCovered(): boolean
	return Sky.tunnelBoost() > 0.05
end

-- One frame of environment work at server time `now`; driven by Heartbeat,
-- exposed for tests. Does not yield.
function EnvironmentController.update(now: number, dt: number)
	signalTimer += dt
	lightTimer += dt
	weatherTimer += dt

	Lighting.ClockTime = SkyView.clock(now)

	if signalTimer >= 0.1 then
		signalTimer = 0
		Signals.update(now)
	end

	if lightTimer >= LIGHTS.cullInterval then
		lightTimer = 0
		local low = ProfileController.getSetting("graphicsLow") == true
		local isNight = SkyView.isNight(now)
		if isNight ~= night or low ~= lowGraphics then
			night = isNight
			lowGraphics = low
			Lamps.setNight(isNight)
			NightDressing.setNight(isNight, low)
		end
		Lamps.cull(cameraPosition(), lowGraphics, cameraLook())
	end

	local wetValue = workspace:GetAttribute("Wetness")
	local wetness = if typeof(wetValue) == "number" then wetValue else 0
	NightDressing.update(now, dt)
	local day = Environment.dayStep(Sky.current().daylight)
	RoadGrain.update(cameraPosition(), dt, lowGraphics, wetness, RoadMaterial.active(), day)

	if weatherTimer >= 0.1 then
		local look = Sky.update(now, weatherTimer)
		Rain.update(look, weatherTimer, lowGraphics, trove)
		LitRain.update(
			look.rain,
			look.wind,
			weatherTimer,
			lowGraphics,
			night == true,
			Lamps.all() :: any,
			VehicleController.getModel(),
			trove
		)
		RoadMaterial.update(wetness)
		weatherTimer = 0
	end
	local shown = Sky.current()
	Storm.update(now, shown.rain, shown.exposure + Sky.tunnelBoost(), EnvironmentController.isCovered())
end

-- Number of tunnel PointLights enabled by the last cull pass.
function EnvironmentController.activeTunnelLights(): number
	return Lamps.activeTunnelLights()
end

-- Current tunnel exposure lift (0 outside, eases to Tunnel.exposureBoost inside).
function EnvironmentController.getTunnelBoost(): number
	return Sky.tunnelBoost()
end

-- Every tracked street-light lens (read-only; WetRoadController picks streak
-- sources from it). Lenses glow while isNight() is true.
function EnvironmentController.getLamps(): { Lamp }
	return Lamps.all()
end

-- Number of street-light SpotLights enabled by the last cull pass.
function EnvironmentController.activeStreetLights(): number
	return Lamps.activeStreetLights()
end

-- Number of road surfaces carrying asphalt grain overlays.
function EnvironmentController.grainSurfaces(): number
	return RoadGrain.dressedCount()
end

-- Whether street lights and windows are currently lit.
function EnvironmentController.isNight(): boolean
	return night == true
end

function EnvironmentController.Init(_self: any) end

function EnvironmentController.Start(_self: any)
	night = SkyView.isNight(workspace:GetServerTimeNow())
	lowGraphics = ProfileController.getSetting("graphicsLow") == true
	Lamps.setNight(night == true)
	NightDressing.setNight(night == true, lowGraphics)
	watchTag(GameConfig.Tags.TrafficLight, Signals.track, Signals.untrack)
	watchTag(GameConfig.Tags.StreetLight, Lamps.track, Lamps.untrack)
	watchTag(WorldConfig.Tags.TunnelLight, Lamps.trackTunnel, Lamps.untrackTunnel)
	watchTag(WorldConfig.Tags.RoadSurface, RoadGrain.track, RoadGrain.untrack)
	NightDressing.watch(watchTag)
	trove:Add(RunService.Heartbeat:Connect(function(dt: number)
		EnvironmentController.update(workspace:GetServerTimeNow(), dt)
	end))
end

return EnvironmentController
