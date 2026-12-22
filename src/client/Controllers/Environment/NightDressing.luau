--!strict
--[[
	NightDressing — the small things that switch with night:

	  * building windows (tag BuildingWindow) light a deterministic subset by
	    position hash and clock (Environment.windowState), warm / cool / TV
	    colours, re-evaluated every Windows.refresh seconds;
	  * raised pavement markers (tag CatsEye): dim Neon at night;
	  * gantry flood lights (tag SignFlood): SpotLight on at night unless
	    graphicsLow;
	  * aviation beacons (tag Beacon) blink at 1 Hz at night, in phase from the
	    shared clock;
	  * grass ground (tag GroundTile, and Terrain grass) takes
	    NightLook.groundNight at night so it sits darker than the washed road.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Environment = require(Shared.World.Environment)
local SkyView = require(script.Parent.SkyView)
local WorldConfig = require(Shared.Config.WorldConfig)

local WINDOWS = WorldConfig.Windows

local NightDressing = {}

-- window part -> currently shown state (0 dark, else colour index + 1 when lit)
local windows: { [BasePart]: number } = {}
local windowTimer = 0
local catsEyes: { [Instance]: boolean } = {}
local beacons: { [BasePart]: boolean } = {}
local floods: { [Instance]: boolean } = {}
local grounds: { [Instance]: boolean } = {}
local beaconShown: boolean? = nil
local night = false
local lowGraphics = false
local lastClock: number? = nil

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

local function applyFlood(flood: Instance)
	local light = flood:FindFirstChildOfClass("SpotLight")
	if light then
		light.Enabled = night and not lowGraphics
	end
end

local function applyBeacon(beacon: BasePart, on: boolean)
	beacon.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	beacon.Color = if on then WINDOWS.beaconOn else WINDOWS.beaconOff
end

local function applyCatsEye(marker: Instance)
	if not marker:IsA("BasePart") then
		return
	end
	local kind = marker:GetAttribute("CatsEye")
	local look = WorldConfig.CatsEyes[if typeof(kind) == "string" then kind else "white"] or WorldConfig.CatsEyes.white
	marker.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
	marker.Color = if night then look.night else look.day
end

local function applyGround(tile: Instance)
	if tile:IsA("BasePart") then
		tile.Color = if night then WorldConfig.NightLook.groundNight else WorldConfig.Colors.Grass
	end
end

local function applyTerrainGrass()
	local color = if night then WorldConfig.NightLook.groundNight else WorldConfig.Vegetation.grassColor
	workspace.Terrain:SetMaterialColor(Enum.Material.Grass, color)
end

-- Starts tracking every tag through `watchTag(tag, added, removed)`.
function NightDressing.watch(watchTag: (string, (Instance) -> (), (Instance) -> ()) -> ())
	watchTag(WorldConfig.Tags.CatsEye, function(marker: Instance)
		catsEyes[marker] = true
		applyCatsEye(marker)
	end, function(marker: Instance)
		catsEyes[marker] = nil
	end)
	watchTag(WorldConfig.Tags.Window, function(band: Instance)
		if band:IsA("BasePart") then
			windows[band] = -1
			applyWindow(band, lastClock or SkyView.clock(workspace:GetServerTimeNow()))
		end
	end, function(band: Instance)
		windows[band :: BasePart] = nil
	end)
	watchTag(WorldConfig.Tags.SignFlood, function(flood: Instance)
		floods[flood] = true
		applyFlood(flood)
	end, function(flood: Instance)
		floods[flood] = nil
	end)
	watchTag(WorldConfig.Tags.Ground, function(tile: Instance)
		grounds[tile] = true
		applyGround(tile)
	end, function(tile: Instance)
		grounds[tile] = nil
	end)
	watchTag(WorldConfig.Tags.Beacon, function(beacon: Instance)
		if beacon:IsA("BasePart") then
			beacons[beacon] = true
			applyBeacon(beacon, beaconShown == true)
		end
	end, function(beacon: Instance)
		beacons[beacon :: BasePart] = nil
	end)
end

-- Night or graphics setting changed: restyle markers and floods, and
-- re-evaluate the lit windows on the next update.
function NightDressing.setNight(isNight: boolean, low: boolean)
	night = isNight
	lowGraphics = low
	windowTimer = math.huge
	for marker in catsEyes do
		applyCatsEye(marker)
	end
	for flood in floods do
		applyFlood(flood)
	end
	for tile in grounds do
		applyGround(tile)
	end
	applyTerrainGrass()
end

function NightDressing.update(now: number, dt: number)
	local clock = SkyView.clock(now)
	lastClock = clock
	windowTimer += dt
	if windowTimer >= WINDOWS.refresh then
		windowTimer = 0
		for band in windows do
			applyWindow(band, clock)
		end
	end
	local beaconLit = night and Environment.beaconOn(now)
	if beaconLit ~= beaconShown then
		beaconShown = beaconLit
		for beacon in beacons do
			applyBeacon(beacon, beaconLit)
		end
	end
end

return NightDressing
