--!strict
--[[
	ScreenFeed — gathers what the centre screen shows (Cockpit/Console.Info):
	radar readings, light stage, the radio log, the plates the camera read, and
	the map while it is open. Reads other controllers, changes nothing.

		ScreenFeed.start()                              listens to the radio, once
		local info = ScreenFeed.new()
		ScreenFeed.fill(info, model, speed, unit, stage, dt)
		ScreenFeed.reverse(info, def, steer, gap, unit)  while reversing
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CivilianBuilder = require(Shared.Vehicle.CivilianBuilder)
local GameConfig = require(Shared.Config.GameConfig)
local Geometry = require(Shared.Vehicle.Parts.Geometry)
local Instruments = require(Shared.Vehicle.Cockpit.Instruments)
local Types = require(Shared.Types)
local Units = require(Shared.Core.Units)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local WorldData = require(Shared.World.WorldData)

local Controllers = script.Parent.Parent.Controllers
local Console = require(script.Parent.Console)
local DispatchController = require(Controllers.DispatchController)
local Format = require(script.Parent.Parent.UI.Format)
local MinimapController = require(Controllers.MinimapController)
local PursuitController = require(Controllers.PursuitController)
local RadarController = require(Controllers.RadarController)
local ScreenPages = require(script.Parent.ScreenPages)
local TrafficController = require(Controllers.TrafficController)

local ScreenFeed = {}

ScreenFeed.LOG = 12 -- radio lines kept
ScreenFeed.PLACE_INTERVAL = 1 -- seconds between looks for the route and the road name

local Attr = GameConfig.VehicleAttributes

-- Kept while the player changes cars.
local log: { ScreenPages.LogLine } = {}
local reads: { ScreenPages.PlateLine } = {}
local placeTimer = 0
local lastRead = ""

local function onLine(line: Types.DispatchLine)
	if line.speaker == "system" or line.text == "" then
		return
	end
	table.insert(log, {
		who = if line.speaker == "unit" then "UNIT" else "DISPATCH",
		text = line.text,
		clock = Instruments.clockText(Lighting.ClockTime),
	})
	if #log > ScreenFeed.LOG then
		table.remove(log, 1)
	end
end

function ScreenFeed.start()
	DispatchController.Line:Connect(onLine)
end

function ScreenFeed.new(): Console.Info
	return {
		target = nil,
		fast = nil,
		lock = nil,
		locked = false,
		antenna = "FRONT",
		patrol = 0,
		plate = "",
		suspect = false,
		stage = 0,
		tone = "off",
		horn = false,
		page = "radar",
		log = log,
		reads = reads,
		map = nil,
		reverse = nil,
	}
end

local function speedOf(contact: Types.RadarContact?, unit: Units.SpeedUnit): number?
	return if contact then Units.toDisplaySpeed(contact.speed, unit) else nil
end

local function speedText(speed: number, unit: Units.SpeedUnit): string
	return string.format("%d", math.floor(Units.toDisplaySpeed(speed, unit) + 0.5))
end

-- Keeps the list of plates read, newest first; the car ahead stays up to date.
local function readPlate(plate: RadarController.PlateRead?, unit: Units.SpeedUnit)
	if not plate then
		return
	end
	local car = TrafficController.getCar(plate.carId)
	if not car then
		return
	end
	local look = CivilianBuilder.describe(car.info.body, car.info.color)
	local line: ScreenPages.PlateLine = {
		plate = plate.plate,
		look = string.upper(look.color .. " " .. look.class),
		speed = speedText(car.speed, unit) .. (if unit == "kph" then " KM/H" else " MPH"),
		limit = speedText(car.speedLimit, unit),
		suspect = plate.suspect,
	}
	if plate.plate == lastRead and reads[1] then
		reads[1] = line
		return
	end
	lastRead = plate.plate
	for index, known in reads do
		if known.plate == plate.plate then
			table.remove(reads, index)
			break
		end
	end
	table.insert(reads, 1, line)
	if #reads > ScreenPages.READS then
		table.remove(reads)
	end
end

local function fillMap(info: Console.Info, model: Model, speed: number, dt: number)
	local pivot = model:GetPivot()
	local map = info.map
	placeTimer -= dt
	if not map then
		placeTimer = 0
		local fresh: ScreenPages.MapInfo = {
			geometry = MinimapController.getGeometry(),
			position = pivot.Position,
			bearing = 0,
			speed = 0,
			route = nil,
			call = nil,
			suspect = nil,
			road = "",
			district = "",
		}
		map = fresh
		info.map = fresh
	end
	local place = map :: ScreenPages.MapInfo
	place.position, place.speed = pivot.Position, speed
	place.bearing = Format.bearing(pivot.LookVector)
	local active = DispatchController.getActive()
	local hud = PursuitController.getHud()
	place.suspect = nil
	if hud and active and active.suspectCarId and hud.visual ~= "search" then
		local car = TrafficController.getCar(active.suspectCarId)
		place.suspect = if car then car.cframe.Position else nil
	elseif hud and hud.visual == "search" then
		place.suspect = hud.lastKnown
	end
	place.call = if active and not place.suspect then active.position else nil
	if placeTimer <= 0 then
		placeTimer = ScreenFeed.PLACE_INTERVAL
		place.route = DispatchController.getRoute()
		local here = WorldData.get().graph:describe(pivot.Position)
		place.road, place.district = string.upper(here.road), string.upper(here.district)
	end
end

function ScreenFeed.fill(
	info: Console.Info,
	model: Model,
	speed: number,
	unit: Units.SpeedUnit,
	stage: number,
	dt: number
)
	local radar = RadarController.getState()
	local rear = radar.front.locked == nil
		and (radar.rear.locked ~= nil or (radar.front.strongest == nil and radar.rear.strongest ~= nil))
	local antenna = if rear then radar.rear else radar.front
	info.target = speedOf(antenna.strongest, unit)
	info.fast = speedOf(antenna.fastest, unit)
	info.lock = speedOf(antenna.locked, unit)
	info.locked = antenna.locked ~= nil
	info.antenna = if rear then "REAR" else "FRONT"
	info.patrol = Units.toDisplaySpeed(math.abs(speed), unit)
	local plate = radar.plate
	info.plate = if plate then plate.plate else ""
	info.suspect = plate ~= nil and plate.suspect
	readPlate(plate, unit)
	info.stage = stage
	local tone = model:GetAttribute(Attr.SirenTone)
	info.tone = if type(tone) == "string" then tone else "off"
	info.horn = model:GetAttribute(Attr.Horn) == true
	if info.page == "map" then
		fillMap(info, model, speed, dt)
	else
		info.map = nil
	end
end

-- What the reversing picture needs: the path of the car and the gap behind it.
function ScreenFeed.reverse(
	info: Console.Info,
	def: VehicleCatalog.VehicleDef,
	steer: number,
	gap: number?,
	unit: Units.SpeedUnit
)
	local body = def.body
	local meters = Units.studsToMeters(gap or 0)
	info.reverse = {
		steer = steer,
		lock = def.chassis.steering.lock,
		wheelbase = body.wheelbase,
		half = body.width / 2,
		overhang = (body.length - body.wheelbase) / 2,
		ground = -Geometry.layout(body).chassisY,
		gap = gap,
		gapText = if not gap
			then ""
			elseif unit == "kph" then string.format("%.1f M", meters)
			else string.format("%d FT", math.floor(meters * 3.281 + 0.5)),
	}
end

return ScreenFeed
