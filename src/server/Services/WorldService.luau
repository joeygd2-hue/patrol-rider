--!strict
--[[
	WorldService — builds Meridian City at boot, owns lighting, the day/night
	clock, the weather state machine and the collision-group matrix.

	  * Init: registers collision groups, creates Workspace.World and
	    Workspace.Vehicles, configures Lighting (sky, atmosphere, post effects).
	  * Start: plans the build, runs one budgeted step, then builds the rest
	    in chunks on later Heartbeats (per frame at most WorldConfig.BootBudget.unitsPerFrame work units
	    or BootBudget.frameBudget seconds, B-013) with progress logging, then
	    fires Ready. The staging area with the SpawnLocation is built first.
	    Workspace attributes WorldProgress (0..1) and WorldReady tell the
	    clients' loading screen how far it is.
	  * Every Heartbeat (throttled to 1 Hz): the Workspace attributes
	    ClockTime, Weather and Wetness.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Environment = require(Shared.World.Environment)
local GameConfig = require(Shared.Config.GameConfig)
local Log = require(Shared.Core.Log)
local PlanTypes = require(Shared.World.PlanTypes)
local Signal = require(Shared.Core.Signal)
local WorldBuilder = require(Shared.World.WorldBuilder)
local WorldConfig = require(Shared.Config.WorldConfig)
local WorldData = require(Shared.World.WorldData)

local log = Log.scope("World")

local WorldService = {
	Priority = 20,
	Ready = Signal.new() :: Signal.Signal<>,
}

local ready = false
local worldFolder: Folder? = nil
local builder: WorldBuilder.Builder? = nil
local weather: Environment.Weather? = nil
local publishAccumulator = math.huge

function WorldService.isReady(): boolean
	return ready
end

-- Spawn point by id; the staging area's front bay (first) when id is nil/unknown.
function WorldService.getSpawn(id: string?): PlanTypes.SpawnPoint
	local spawns = WorldData.get().plan.spawns
	if id then
		for _, spawn in spawns do
			if spawn.id == id then
				return spawn
			end
		end
	end
	return spawns[1]
end

function WorldService.getSpawns(): { PlanTypes.SpawnPoint }
	return WorldData.get().plan.spawns
end

-- Server-driven time of day, 0..24 (a pure function of server time).
function WorldService.getClockTime(): number
	return Environment.clockAt(workspace:GetServerTimeNow())
end

-- Current weather state and wetness (0..1).
function WorldService.getWeather(): (string, number)
	local current = weather
	if not current then
		return "clear", 0
	end
	return current.state, current.wetness
end

-- Builder statistics (parts per category); nil before Start.
function WorldService.getBuildStats(): { [string]: number }?
	local current = builder
	return if current then current.kit.counts else nil
end

local function registerCollisionGroups()
	local groups = GameConfig.CollisionGroups
	for _, name in { groups.Vehicle, groups.VehicleDetail, groups.Traffic, groups.Character, groups.Sensor } do
		if not workspace:IsCollisionGroupRegistered(name) then
			workspace:RegisterCollisionGroup(name)
		end
	end
	local all =
		{ groups.Default, groups.Vehicle, groups.VehicleDetail, groups.Traffic, groups.Character, groups.Sensor }
	for _, name in all do
		-- detail visuals and query volumes never collide
		workspace:CollisionGroupSetCollidable(groups.VehicleDetail, name, false)
		workspace:CollisionGroupSetCollidable(groups.Sensor, name, false)
	end
	workspace:CollisionGroupSetCollidable(groups.Vehicle, groups.Default, true)
	workspace:CollisionGroupSetCollidable(groups.Vehicle, groups.Vehicle, true)
	workspace:CollisionGroupSetCollidable(groups.Vehicle, groups.Traffic, true)
	workspace:CollisionGroupSetCollidable(groups.Vehicle, groups.Character, true)
	workspace:CollisionGroupSetCollidable(groups.Traffic, groups.Default, true)
	-- client-rendered traffic bodies are anchored; they never need to touch each other
	workspace:CollisionGroupSetCollidable(groups.Traffic, groups.Traffic, false)
	workspace:CollisionGroupSetCollidable(groups.Traffic, groups.Character, true)
	workspace:CollisionGroupSetCollidable(groups.Character, groups.Default, true)
end

local function child(className: string, name: string, parent: Instance): Instance
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	local instance = Instance.new(className :: any)
	instance.Name = name
	return instance
end

-- Creates the Lighting objects with the night preset (night-first boot);
-- EnvironmentController then blends every value by clock and weather.
local function configureLighting()
	local night = Environment.nightPreset()
	Lighting.GlobalShadows = true
	Lighting.ColorShift_Bottom = Color3.new(0, 0, 0)
	Lighting.GeographicLatitude = 38
	Lighting.ClockTime = WorldService.getClockTime()

	local atmosphere = child("Atmosphere", "Atmosphere", Lighting) :: Atmosphere
	local sky = child("Sky", "Sky", Lighting) :: Sky
	sky.StarCount = night.stars
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 12
	sky.MoonAngularSize = 11

	local bloom = child("BloomEffect", "Bloom", Lighting) :: BloomEffect
	bloom.Enabled = true
	local grade = child("ColorCorrectionEffect", "Grade", Lighting) :: ColorCorrectionEffect
	grade.Enabled = true
	local tonemap = child("ColorGradingEffect", "ToneMap", Lighting) :: ColorGradingEffect
	tonemap.TonemapperPreset = Enum.TonemapperPreset.Default
	tonemap.Enabled = true
	local rays = child("SunRaysEffect", "SunRays", Lighting) :: SunRaysEffect
	rays.Enabled = true
	local clouds = child("Clouds", "Clouds", workspace.Terrain) :: Clouds
	clouds.Enabled = true

	Environment.apply(night, {
		lighting = Lighting,
		atmosphere = atmosphere,
		bloom = bloom,
		grade = grade,
		rays = rays,
		clouds = clouds,
	})
	atmosphere.Parent = Lighting
	sky.Parent = Lighting
	bloom.Parent = Lighting
	grade.Parent = Lighting
	tonemap.Parent = Lighting
	rays.Parent = Lighting
	clouds.Parent = workspace.Terrain
	workspace.GlobalWind = Environment.WEATHER.clear.wind
	-- river water (note 14); the client tints WaterColor by daylight
	local water = WorldConfig.Water
	local terrain = workspace.Terrain
	terrain.WaterColor = water.night
	terrain.WaterReflectance = water.reflectance
	terrain.WaterTransparency = water.transparency
	terrain.WaterWaveSize = water.waveSize
	terrain.WaterWaveSpeed = water.waveSpeed
end

-- Publishes clock and weather as Workspace attributes. Lighting is each
-- client's own (they may have picked another sky), so it is not written here.
local function publish()
	local clock = WorldService.getClockTime()
	workspace:SetAttribute("ClockTime", clock)
	local state, wetness = WorldService.getWeather()
	workspace:SetAttribute("Weather", state)
	workspace:SetAttribute("Wetness", math.floor(wetness * 100 + 0.5) / 100)
end

-- Advances weather and publishing; driven by Heartbeat, exposed for tests.
local function pinnedWeather(): string?
	if not RunService:IsStudio() then
		return nil
	end
	local value = workspace:GetAttribute(GameConfig.DebugAttributes.Weather)
	if type(value) == "string" and table.find(WorldConfig.Weather.states, value) then
		return value
	end
	return nil
end

function WorldService.update(dt: number)
	local current = weather
	if current then
		local pinned = pinnedWeather()
		if pinned then
			if current.state ~= pinned then
				log.info("weather pinned by %s: %s", GameConfig.DebugAttributes.Weather, pinned)
			end
			current.state = pinned :: any
			current.remaining = math.max(current.remaining, 60)
			current.wetness = if pinned == "rain" then 1 else 0
		elseif current:step(dt) then
			log.info("weather: %s", current.state)
		end
	end
	publishAccumulator += dt
	if publishAccumulator >= 1 then
		publishAccumulator = 0
		publish()
	end
end

-- Frustum streaming (note 27): designed for fast forward motion; server-only property.
local function configurePlayer(player: Player)
	player.FrustumStreaming = Enum.FrustumStreamingMode.Automatic
end

-- Build state for the clients' loading screen (src/first/LoadingScreen).
local function publishBuild(share: number, finished: boolean)
	workspace:SetAttribute(GameConfig.WorldAttributes.Progress, math.floor(share * 50) / 50)
	workspace:SetAttribute(GameConfig.WorldAttributes.Ready, finished)
end

function WorldService.Init(_self: any)
	registerCollisionGroups()
	Players.PlayerAdded:Connect(configurePlayer)
	for _, player in Players:GetPlayers() do
		configurePlayer(player)
	end

	local folder = Instance.new("Folder")
	folder.Name = GameConfig.Folders.World
	folder.Parent = workspace
	worldFolder = folder
	for _, name in { GameConfig.Folders.Vehicles } do
		if not workspace:FindFirstChild(name) then
			local vehicles = Instance.new("Folder")
			vehicles.Name = name
			vehicles.Parent = workspace
		end
	end

	configureLighting()
	weather = Environment.Weather.new(GameConfig.WorldSeed + math.floor(workspace:GetServerTimeNow() / 3600))
	publish()
	publishBuild(0, false)
end

function WorldService.Start(_self: any)
	local folder = worldFolder :: Folder
	local plan = WorldData.get().plan
	local started = os.clock()
	local current = WorldBuilder.new(plan, folder, workspace.Terrain)
	builder = current
	log.info("building Meridian City: %d lanes, %d blocks, %d build jobs", #plan.lanes, #plan.blocks, current.jobCount)

	local nextReport = 0.2
	local reportedFailures = 0
	local connection: RBXScriptConnection? = nil
	local function step()
		-- one frame of world work: a part/terrain budget, and a time budget
		-- measured on the server clock (B-013)
		local deadline = os.clock() + WorldConfig.BootBudget.frameBudget
		local finished = current:step(WorldConfig.BootBudget.unitsPerFrame, deadline)
		while reportedFailures < #current.failures do
			reportedFailures += 1
			local failure = current.failures[reportedFailures]
			log.error("world build job %d failed (skipped): %s", failure.index, failure.message)
		end
		publishBuild(current:progress(), finished)
		if current:progress() >= nextReport and not finished then
			log.info("world build %d%% (%d parts)", math.floor(current:progress() * 100), current.kit.total)
			nextReport += 0.2
		end
		if finished then
			if connection then
				connection:Disconnect()
				connection = nil
			end
			ready = true
			if #current.failures > 0 then
				log.warn("world ready with %d failed build job(s); see the errors above", #current.failures)
			end
			log.info("world ready: %d parts in %.1fs", current.kit.total, os.clock() - started)
			WorldService.Ready:Fire()
		end
	end
	-- one budgeted step in the boot frame (skyline, headquarters spawn, ground
	-- tiles), the rest on later Heartbeats (B-013)
	step()
	if not ready then
		connection = RunService.Heartbeat:Connect(step)
	end
	RunService.Heartbeat:Connect(WorldService.update)
end

return WorldService
