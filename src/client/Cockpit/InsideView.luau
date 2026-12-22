--!strict
--[[
	InsideView — everything that exists only while the player looks out of the
	driver's seat: rain and wipers on the windscreen (Windscreen), the mirrors
	and the reversing camera (Mirrors), the light strips (AmbientLight).

		local view = InsideView.new(def, model, chassis)
		InsideView.dress(view)                               now and then: theme and daylight
		InsideView.step(view, console, speed, reverse, dt)   every frame
		InsideView.destroy(view)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Geometry = require(Shared.Vehicle.Parts.Geometry)
local Log = require(Shared.Core.Log)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local Controllers = script.Parent.Parent.Controllers
local AmbientLight = require(script.Parent.AmbientLight)
local AudioController = require(Controllers.AudioController)
local Cluster = require(script.Parent.Cluster)
local Console = require(script.Parent.Console)
local EnvironmentController = require(Controllers.EnvironmentController)
local Mirrors = require(script.Parent.Mirrors)
local ProfileController = require(Controllers.ProfileController)
local Windscreen = require(script.Parent.Windscreen)

local InsideView = {}

InsideView.GAP_RANGE = 40 -- studs the reversing camera warns about

local log = Log.scope("InsideView")

export type View = {
	def: VehicleCatalog.VehicleDef,
	model: Model,
	chassis: BasePart,
	chassisY: number,
	glass: Windscreen.View?,
	strokes: number,
	glow: AmbientLight.View?,
	theme: string,
	mirrors: Mirrors.Mirrors?,
	picture: Console.View?, -- the console that shows the reversing camera now
}

function InsideView.new(def: VehicleCatalog.VehicleDef, model: Model, chassis: BasePart): View
	local view: View = {
		def = def,
		model = model,
		chassis = chassis,
		chassisY = Geometry.layout(def.body).chassisY,
		glass = nil,
		strokes = 0,
		glow = nil,
		theme = "",
		mirrors = nil,
		picture = nil,
	}
	local ok, made = pcall(Mirrors.new, def.id, model, chassis, ProfileController.getSetting("graphicsLow") == true)
	if ok then
		view.mirrors = made
	else
		log.warn("mirrors unavailable: %s", tostring(made))
	end
	return view
end

-- Light strips in the colours of the dash theme, weaker by day.
function InsideView.dress(view: View)
	local theme = tostring(view.model:GetAttribute("DashTheme") or "patrol")
	if theme ~= view.theme then
		if view.glow then
			AmbientLight.destroy(view.glow)
		end
		view.theme = theme
		view.glow = AmbientLight.new(view.def.id, view.model, view.chassis, view.chassisY, Cluster.theme(theme).glow)
	end
	if view.glow then
		AmbientLight.dim(view.glow, EnvironmentController.getLighting().daylight)
	end
end

-- Rain on the windscreen: made with the first drops, gone when it is dry again.
local function stepGlass(view: View, speed: number, dt: number)
	local rain = EnvironmentController.getLighting().rain
	local glass = view.glass
	if not glass then
		if rain <= 0.05 then
			return
		end
		glass = Windscreen.new(view.def.id, view.model, view.chassis, view.chassisY)
		view.glass, view.strokes = glass, 0
	end
	if glass then
		-- under a roof (tunnel) no new drops land
		local falling = if EnvironmentController.isCovered() then 0 else rain
		local strokes = Windscreen.step(glass, falling, speed, dt)
		if strokes ~= view.strokes then
			view.strokes = strokes
			AudioController.playOneShot("wiper", "effects", 0.5)
		end
		if not Windscreen.active(glass) then
			Windscreen.destroy(glass)
			view.glass = nil
		end
	end
end

local function closePicture(view: View)
	local shown = view.picture
	view.picture = nil
	if view.mirrors then
		Mirrors.closeCamera(view.mirrors)
	end
	if shown then
		Console.reversing(shown, nil)
	end
end

function InsideView.step(view: View, console: Console.View?, speed: number, reverse: boolean, dt: number)
	stepGlass(view, speed, dt)
	local mirrors = view.mirrors
	if not mirrors then
		return
	end
	-- the screen can be rebuilt while reversing: the picture moves to the new one
	local wanted = if reverse then console else nil
	if wanted ~= view.picture then
		closePicture(view)
		view.picture = wanted
		if wanted then
			Console.reversing(wanted, Mirrors.lens(view.def.body.length), function(parent: Instance)
				Mirrors.camera(mirrors, parent)
			end)
		end
	end
	Mirrors.step(mirrors, dt)
end

-- Studs to the car straight behind, nil when the way is clear.
function InsideView.gap(view: View): number?
	return if view.mirrors then Mirrors.gap(view.mirrors, InsideView.GAP_RANGE) else nil
end

function InsideView.destroy(view: View)
	closePicture(view)
	if view.glass then
		Windscreen.destroy(view.glass)
	end
	if view.glow then
		AmbientLight.destroy(view.glow)
	end
	if view.mirrors then
		Mirrors.destroy(view.mirrors)
	end
	view.glass, view.glow, view.mirrors = nil, nil, nil
end

return InsideView
