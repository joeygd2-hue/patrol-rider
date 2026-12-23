--!strict
--[[
	MapUiController — the full-screen city map on the Map action (M / the map
	tile / D-pad), while driving:

		the whole city with district washes and names, every road (built once,
		on the first open), the dispatch route in lime, the start lot, the active call,
		the suspect and the player arrow; the dispatch calls board opens beside
		it (DispatchUiController.toggleCalls) and closes with it

	The game keeps running underneath (multiplayer: nothing pauses). Writes
	marker positions each frame only while open; route at ROUTE_HZ.

		MapUiController.open() / .close() / .toggle() / .isOpen()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldConfig = require(Shared.Config.WorldConfig)
local Land = require(Shared.World.Map.Land)
local WorldData = require(Shared.World.WorldData)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Format = require(UI.Format)
local HudLayout = require(UI.HudLayout)
local Layout = require(UI.Layout)
local MapViews = require(UI.MapViews)
local MinimapGeometry = require(UI.MinimapGeometry)
local Theme = require(UI.Theme)

local AudioController = require(script.Parent.AudioController)
local DispatchController = require(script.Parent.DispatchController)
local DispatchUiController = require(script.Parent.DispatchUiController)
local InputController = require(script.Parent.InputController)
local PursuitController = require(script.Parent.PursuitController)
local TrafficController = require(script.Parent.TrafficController)
local VehicleController = require(script.Parent.VehicleController)

local MapUiController = { Priority = 77 }

MapUiController.ROUTE_HZ = 2
MapUiController.WHERE_HZ = 2

local MAP = Theme.Map

local gui: ScreenGui? = nil
local root: Frame? = nil
local view: MapViews.View? = nil
local builtFor = Vector2.zero
local roadsBuilt = false
local isOpen = false
local routeTimer, whereTimer = 0, 0
local scale = 0.08

local function bounds(): { [string]: number }
	return WorldConfig.Bounds :: any
end

-- World position -> canvas pixels.
function MapUiController.toCanvas(position: Vector3): (number, number)
	local b = bounds()
	return (position.X - b.minX) * scale, (position.Z - b.minZ) * scale
end

local function place(item: GuiObject, position: Vector3)
	local x, y = MapUiController.toCanvas(position)
	item.Position = UDim2.fromOffset(x, y)
end

local function buildRoads(v: MapViews.View)
	if roadsBuilt then
		return
	end
	roadsBuilt = true
	local world = WorldData.get()
	local plan = world.plan
	local b = bounds()
	-- the sea in strips of one land cell
	local step = 256
	for z = b.minZ, b.maxZ - 1, step do
		local from: number? = nil
		for x = b.minX, b.maxX + step, step do
			local wet = x < b.maxX and Land.water(x + step / 2, z + step / 2)
			if wet and not from then
				from = x
			elseif from and not wet then
				local y0, y1 = (z - b.minZ) * scale, (math.min(z + step, b.maxZ) - b.minZ) * scale
				MapViews.water(v, (from - b.minX) * scale, y0, (math.min(x, b.maxX) - b.minX) * scale, y1)
				from = nil
			end
		end
	end
	-- each name at the road point nearest to the middle of its stretch
	for _, district in plan.districts do
		local sum, count = Vector3.zero, 0
		for _, road in plan.roads do
			if road.class == "Highway" and road.district == district.name then
				for _, point in road.points do
					sum += point
					count += 1
				end
			end
		end
		local best, at = math.huge, nil
		for _, road in plan.roads do
			if count > 0 and road.class == "Highway" and road.district == district.name then
				for _, point in road.points do
					local d = (point - sum / count).Magnitude
					if d < best then
						best, at = d, point
					end
				end
			end
		end
		if at then
			local x, y = MapUiController.toCanvas(at)
			MapViews.place(v, district.name, x, y)
		end
	end
	-- one cell over the whole map: every segment at the full-map scale
	local geometry = MinimapGeometry.build(plan, { scale = scale, cell = 100000, tolerance = 12, minWidth = 2.5 })
	local dx, dy = -b.minX * scale, -b.minZ * scale
	for _, cell in geometry.cellList do
		for _, segment in cell.segments do
			Components.make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(segment.x + dx, segment.y + dy),
				Size = UDim2.fromOffset(segment.length, segment.width),
				Rotation = segment.angle,
				BackgroundColor3 = MAP.Road[segment.class] or MAP.Road.Street,
				BackgroundTransparency = MAP.RoadTransparency[segment.class] or 0.2,
				BorderSizePixel = 0,
				Parent = v.roads,
			})
		end
	end
	for _, spawn in plan.spawns do
		if spawn.kind == "Staging" then
			place(v.hq, spawn.cframe.Position)
			v.hq.Visible = true
			break
		end
	end
end

-- (Re)builds the screen for the current root size (cheap until roads exist).
local function ensureView(): MapViews.View?
	local container = root
	if not container then
		return nil
	end
	local size = HudLayout.rootSize()
	local current = view
	if current and (size - builtFor).Magnitude < 1 then
		return current
	end
	if current then
		current.frame:Destroy()
	end
	builtFor = size
	roadsBuilt = false
	local made = MapViews.build(container, size.X, size.Y, bounds())
	scale = made.canvas:GetAttribute("Scale") :: number
	made.closeButton.Activated:Connect(function()
		MapUiController.close()
	end)
	view = made
	return made
end

local function placeBar(bar: Frame, x1: number, y1: number, x2: number, y2: number)
	local dx, dy = x2 - x1, y2 - y1
	local length = math.sqrt(dx * dx + dy * dy)
	bar.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
	bar.Size = UDim2.fromOffset(length + 3, 5)
	bar.Rotation = math.deg(math.atan2(dy, dx))
	bar.Visible = true
end

local function updateRoute(v: MapViews.View)
	local route = DispatchController.getRoute()
	local bars = v.routeBars
	local used = 0
	if route and #route >= 2 then
		local stride = math.max(1, math.ceil((#route - 1) / #bars))
		local index = 1
		while index < #route and used < #bars do
			local nextIndex = math.min(index + stride, #route)
			local x1, y1 = MapUiController.toCanvas(route[index])
			local x2, y2 = MapUiController.toCanvas(route[nextIndex])
			used += 1
			placeBar(bars[used], x1, y1, x2, y2)
			index = nextIndex
		end
	end
	for index = used + 1, #bars do
		if bars[index].Visible then
			bars[index].Visible = false
		end
	end
end

-- Per-frame driver while open: player, call, suspect, route, district.
function MapUiController.step(dt: number)
	local v = view
	if not isOpen or not v then
		return
	end
	local model = VehicleController.getModel()
	if not model then
		MapUiController.close()
		return
	end
	local pivot = model:GetPivot()
	place(v.player, pivot.Position)
	v.player.Rotation = Format.bearing(pivot.LookVector)
	local active = DispatchController.getActive()
	v.incident.Visible = active ~= nil
	if active then
		place(v.incident, active.position)
	end
	local hud = PursuitController.getHud()
	local suspectShown = false
	if hud and active and active.suspectCarId and hud.visual ~= "search" then
		local car = TrafficController.getCar(active.suspectCarId)
		if car then
			place(v.suspect, car.cframe.Position)
			suspectShown = true
		end
	end
	v.suspect.Visible = suspectShown
	routeTimer += dt
	if routeTimer >= 1 / MapUiController.ROUTE_HZ then
		routeTimer = 0
		updateRoute(v)
	end
	whereTimer += dt
	if whereTimer >= 1 / MapUiController.WHERE_HZ then
		whereTimer = 0
		local ok, name = pcall(function(): string
			return WorldData.get().graph:describe(pivot.Position).district
		end)
		local text = if ok and type(name) == "string" then "YOU ARE IN  " .. string.upper(name) else ""
		if v.where.Text ~= text then
			v.where.Text = text
		end
	end
end

function MapUiController.isOpen(): boolean
	return isOpen
end

-- The built screen (tests).
function MapUiController.getView(): MapViews.View?
	return view
end

-- Opens the map while driving (builds the roads on the first open).
function MapUiController.open()
	local screen = gui
	if isOpen or not screen or not VehicleController.getModel() then
		return
	end
	local v = ensureView()
	if not v then
		return
	end
	buildRoads(v)
	isOpen = true
	screen.Enabled = true
	routeTimer, whereTimer = math.huge, math.huge
	local binding = InputController.getBindingText("Map")
	v.closeKey.Text = binding
	local pill = v.closeKey.Parent :: GuiObject?
	if pill then
		pill.Visible = binding ~= ""
	end
	AudioController.playUi("click")
	DispatchUiController.toggleCalls(true)
	MapUiController.step(0)
end

function MapUiController.close()
	local screen = gui
	if not isOpen or not screen then
		return
	end
	isOpen = false
	screen.Enabled = false
	DispatchUiController.toggleCalls(false)
end

function MapUiController.toggle()
	if isOpen then
		MapUiController.close()
	else
		MapUiController.open()
	end
end

function MapUiController.Init(_self: any)
	local screen, container = Components.screen("Map", { order = 12, enabled = false })
	gui = screen
	root = container
	-- the Map action is ours now: the calls board opens with the map
	DispatchUiController.setMapOwner(true)
end

function MapUiController.Start(_self: any)
	InputController.Action:Connect(function(actionId: string, pressed: boolean)
		if pressed and actionId == "Map" then
			MapUiController.toggle()
		end
	end)
	VehicleController.Exited:Connect(MapUiController.close)
	Layout.onChanged(function()
		if isOpen then
			-- the screen changed shape: rebuild at the new size
			MapUiController.close()
			MapUiController.open()
		end
	end)
	RunService.PreRender:Connect(MapUiController.step)
end

return MapUiController
