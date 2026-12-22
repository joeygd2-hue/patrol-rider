--!strict
--[[
	MinimapController — the heading-up minimap, top left.

	The road map is drawn ONCE from the plan (MinimapGeometry: simplified
	polylines bucketed into 2000-stud cells) as plain Frames inside a
	CanvasGroup that clips to a rounded square. Per frame only three things
	change: the Pivot's rotation (heading up), the Map's offset (car at the
	centre) and a UIScale (auto-zoom with speed); cells far from the car are
	hidden. No instance is created after the build: markers and the route
	line come from fixed pools.

		player arrow   fixed at the centre, pointing up
		suspect blip   solid while someone has visual, flashing in the grace
		               period, last-known X with an expanding search ring after
		incident       diamond at the active incident's reported position
		route          DispatchController.getRoute() polyline (pooled bars)
		compass        an N tick on the rim that turns with the map
		district       the district's name on a pill at the bottom (2 Hz)

	Night look (Theme.Map): deep navy base, roads brighter by class, the
	motorway with a glow stroke, the route in lime, a teal rim.

		MinimapController.build()        -- (re)build the road drawing; returns instance count
		MinimapController.update(dt)     -- per-frame driver (PreRender)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldData = require(Shared.World.WorldData)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Format = require(UI.Format)
local Glyphs = require(UI.Glyphs)
local MinimapGeometry = require(UI.MinimapGeometry)
local Theme = require(UI.Theme)

local DispatchController = require(script.Parent.DispatchController)
local PursuitController = require(script.Parent.PursuitController)
local TrafficController = require(script.Parent.TrafficController)
local VehicleController = require(script.Parent.VehicleController)

local MinimapController = { Priority = 78 }

MinimapController.SIZE = 264
MinimapController.MARGIN = 24
MinimapController.SCALE = 0.1 -- map pixels per stud at zoom 1
MinimapController.ROUTE_BARS = 48
MinimapController.ROUTE_HZ = 2
MinimapController.CELL_HZ = 4
MinimapController.ZOOM_RATE = 2.5

local Color = Theme.Color

local MAP = Theme.Map
local DISTRICT_HZ = 2

local gui: ScreenGui? = nil
local clip: CanvasGroup? = nil
local pivot: Frame? = nil
local zoomScale: UIScale? = nil
local mapFrame: Frame? = nil
local overlayFrame: Frame? = nil
local cellFrames: { [string]: Frame } = {}
local geometry: MinimapGeometry.Map? = nil
local routeBars: { Frame } = {}
local suspectDot: Frame? = nil
local lastKnown: Frame? = nil
local searchRing: Frame? = nil
local incidentMarker: Frame? = nil
local compass: TextLabel? = nil
local districtLabel: TextLabel? = nil
local districtTimer = 0
local hiddenBy: { [string]: boolean } = {}
local zoom = 1.7
local routeTimer, cellTimer = 0, 0
local flashClock = 0
local visibleCells: { [string]: boolean } = {}

local function toMap(position: Vector3): (number, number)
	local scale = MinimapController.SCALE
	return position.X * scale, position.Z * scale
end

local function placeBar(bar: Frame, x1: number, y1: number, x2: number, y2: number)
	local dx, dy = x2 - x1, y2 - y1
	local length = math.sqrt(dx * dx + dy * dy)
	bar.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
	bar.Size = UDim2.fromOffset(length + 3, 4)
	bar.Rotation = math.deg(math.atan2(dy, dx))
	bar.Visible = true
end

local function applyVisibility()
	local screen = gui
	if not screen then
		return
	end
	local visible = VehicleController.getModel() ~= nil and next(hiddenBy) == nil
	if screen.Enabled ~= visible then
		screen.Enabled = visible
	end
end

-- Hides (or shows again) the minimap for `reason`.
function MinimapController.setHidden(reason: string, hidden: boolean)
	hiddenBy[reason] = if hidden then true else nil
	applyVisibility()
end

-- Builds the road drawing from the plan (once). Returns the number of
-- instances under the minimap's ScreenGui. May take ~0.1 s; does not yield.
function MinimapController.build(): number
	local map = mapFrame
	if not map then
		return 0
	end
	if geometry == nil then
		local plan = WorldData.get().plan
		local built = MinimapGeometry.build(plan, { scale = MinimapController.SCALE, cell = 2000, tolerance = 5 })
		geometry = built
		for _, cell in built.cellList do
			local frame = Components.make("Frame", {
				Name = "Cell_" .. cell.key,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(0, 0),
				Visible = false,
			})
			for _, segment in cell.segments do
				local bar = Components.make("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(segment.x, segment.y),
					Size = UDim2.fromOffset(segment.length, segment.width),
					Rotation = segment.angle,
					BackgroundColor3 = MAP.Road[segment.class] or MAP.Road.Street,
					BackgroundTransparency = MAP.RoadTransparency[segment.class] or 0.2,
					BorderSizePixel = 0,
					Parent = frame,
				})
				if segment.class == "Highway" then
					-- the motorway glows: a soft halo in its own colour
					Components.make("UIStroke", {
						Color = MAP.Road.Highway,
						Thickness = 2,
						Transparency = MAP.Glow,
						Parent = bar,
					})
				end
			end
			frame.Parent = map
			cellFrames[cell.key] = frame
		end
	end
	local screen = gui
	return if screen then #screen:GetDescendants() else 0
end

local function updateCells(x: number, z: number)
	local map = geometry
	if not map then
		return
	end
	local radius = (MinimapController.SIZE * 0.75) / (MinimapController.SCALE * zoom) + map.cellSize * 0.75
	local wanted: { [string]: boolean } = {}
	for _, key in MinimapGeometry.cellsNear(map, x, z, radius) do
		wanted[key] = true
	end
	for key in visibleCells do
		if not wanted[key] then
			cellFrames[key].Visible = false
			visibleCells[key] = nil
		end
	end
	for key in wanted do
		if not visibleCells[key] then
			cellFrames[key].Visible = true
			visibleCells[key] = true
		end
	end
end

local function updateRoute()
	local route = DispatchController.getRoute()
	local used = 0
	if route and #route >= 2 then
		local stride = math.max(1, math.ceil((#route - 1) / #routeBars))
		local index = 1
		while index < #route and used < #routeBars do
			local nextIndex = math.min(index + stride, #route)
			local x1, y1 = toMap(route[index])
			local x2, y2 = toMap(route[nextIndex])
			used += 1
			placeBar(routeBars[used], x1, y1, x2, y2)
			index = nextIndex
		end
	end
	for index = used + 1, #routeBars do
		if routeBars[index].Visible then
			routeBars[index].Visible = false
		end
	end
end

local function updateMarkers(dt: number)
	flashClock += dt
	local hud = PursuitController.getHud()
	local active = DispatchController.getActive()
	local dot = suspectDot :: Frame
	local cross = lastKnown :: Frame
	local ring = searchRing :: Frame
	local marker = incidentMarker :: Frame
	local visual = if hud then hud.visual or "solid" else nil
	local suspectShown = false
	if hud and active and active.suspectCarId and visual ~= "search" then
		local car = TrafficController.getCar(active.suspectCarId)
		if car then
			local x, y = toMap(car.cframe.Position)
			dot.Position = UDim2.fromOffset(x, y)
			-- flashing in the grace period (4 Hz), solid otherwise
			dot.Visible = visual ~= "grace" or (math.floor(flashClock * 4) % 2 == 0)
			suspectShown = true
		end
	end
	if not suspectShown then
		dot.Visible = false
	end
	local searching = hud ~= nil and visual == "search" and hud.lastKnown ~= nil
	cross.Visible = searching
	ring.Visible = searching
	if searching and hud and hud.lastKnown then
		local x, y = toMap(hud.lastKnown)
		cross.Position = UDim2.fromOffset(x, y)
		ring.Position = UDim2.fromOffset(x, y)
		local diameter = math.max(16, 2 * (hud.searchRadius or 200) * MinimapController.SCALE)
		ring.Size = UDim2.fromOffset(diameter, diameter)
	end
	if active and not suspectShown and not searching then
		local x, y = toMap(active.position)
		marker.Position = UDim2.fromOffset(x, y)
		marker.Visible = true
	else
		marker.Visible = false
	end
end

-- Per-frame driver: heading-up rotation, offset, auto-zoom, cell culling,
-- markers and (at ROUTE_HZ) the route. `dt` seconds; does not yield.
function MinimapController.update(dt: number)
	applyVisibility()
	local model = VehicleController.getModel()
	local map = mapFrame
	local turn = pivot
	local scale = zoomScale
	if not model or not map or not turn or not scale then
		return
	end
	if geometry == nil then
		MinimapController.build()
	end
	local pivotCFrame = model:GetPivot()
	local position = pivotCFrame.Position
	local bearing = Format.bearing(pivotCFrame.LookVector)
	turn.Rotation = -bearing
	local x, y = toMap(position)
	map.Position = UDim2.fromOffset(-x, -y)
	local state = VehicleController.getState()
	local target = MinimapGeometry.zoomFor(if state then state.speed else 0)
	zoom += (target - zoom) * (1 - math.exp(-MinimapController.ZOOM_RATE * dt))
	scale.Scale = zoom
	local north = compass
	if north then
		local radians = math.rad(-bearing)
		local r = MinimapController.SIZE * 0.5 - 14
		north.Position = UDim2.new(0.5, math.sin(radians) * r, 0.5, -math.cos(radians) * r)
	end
	cellTimer += dt
	if cellTimer >= 1 / MinimapController.CELL_HZ then
		cellTimer = 0
		updateCells(position.X, position.Z)
	end
	routeTimer += dt
	if routeTimer >= 1 / MinimapController.ROUTE_HZ then
		routeTimer = 0
		updateRoute()
	end
	updateMarkers(dt)
	districtTimer += dt
	local label = districtLabel
	if label and districtTimer >= 1 / DISTRICT_HZ then
		districtTimer = 0
		local ok, name = pcall(function(): string
			return WorldData.get().graph:districtAt(position)
		end)
		local text = if ok and type(name) == "string" then string.upper(name) else ""
		if label.Text ~= text then
			label.Text = text
		end
	end
end

-- Current auto-zoom factor (tests).
function MinimapController.getZoom(): number
	return zoom
end

function MinimapController.Init(_self: any)
	local size = MinimapController.SIZE
	local screen, root = Components.screen("Minimap", { order = 9, enabled = false })
	gui = screen
	local frame = Components.panel({
		Name = "Minimap",
		Position = UDim2.fromOffset(MinimapController.MARGIN, MinimapController.MARGIN),
		Size = UDim2.fromOffset(size + 8, size + 8),
		radius = 22,
		gradient = false,
		hud = true,
		Parent = root,
	})
	local rim = frame:FindFirstChildOfClass("UIStroke")
	if rim then
		rim.Color = Color.Outline
		rim.Transparency = 0.45
		rim.Thickness = 1.5
	end
	local group = Components.make("CanvasGroup", {
		Name = "Clip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = MAP.Base,
		BackgroundTransparency = MAP.BaseTransparency,
		BorderSizePixel = 0,
		GroupTransparency = 0,
		Parent = frame,
	})
	Components.corner(group, 18)
	clip = group
	local turn = Components.make("Frame", {
		Name = "Pivot",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(0, 0),
		Parent = group,
	})
	pivot = turn
	zoomScale = Components.make("UIScale", { Name = "Zoom", Scale = zoom, Parent = turn })
	local map = Components.make("Frame", {
		Name = "Map",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, 0),
		Parent = turn,
	})
	mapFrame = map
	-- overlays on the map (rotate and zoom with it), drawn above the roads
	local overlay = Components.make(
		"Frame",
		{ Name = "Overlay", BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0), ZIndex = 3, Parent = map }
	)
	overlayFrame = overlay
	for index = 1, MinimapController.ROUTE_BARS do
		local bar = Components.make("Frame", {
			Name = "Route" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = MAP.Route,
			BackgroundTransparency = 0.05,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 3,
			Parent = overlay,
		})
		routeBars[index] = bar
	end
	local ring = Components.make("Frame", {
		Name = "SearchRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color.Pursuit,
		BackgroundTransparency = 0.85,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 4,
		Parent = overlay,
	})
	Components.corner(ring, 999)
	Components.stroke(ring, Color.Pursuit, 0.3, 2)
	searchRing = ring
	lastKnown = Glyphs.cross({ Name = "LastKnown", size = 14, Visible = false, Parent = overlay })
	incidentMarker = Components.make("Frame", {
		Name = "Incident",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(13, 13),
		Rotation = 45,
		BackgroundColor3 = Color.Warning,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 5,
		Parent = overlay,
	})
	Components.stroke(incidentMarker :: Frame, Color.Black, 0.3, 2)
	suspectDot = Glyphs.dot({
		Name = "Suspect",
		size = 12,
		color = Color.Pursuit,
		ring = true,
		Visible = false,
		ZIndex = 6,
		Parent = overlay,
	})

	-- fixed (non-rotating) layer: player arrow and compass
	Glyphs.arrow({ Name = "Player", size = 20, color = Color.White, ZIndex = 8, Parent = group })
	compass = Components.label({
		Name = "North",
		Text = "N",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = 14,
		TextColor3 = Color.Pursuit,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -(size * 0.5 - 14)),
		Size = UDim2.fromOffset(18, 18),
		ZIndex = 9,
		Parent = group,
	})
	Components.textStroke(compass :: TextLabel, 0.3)
	-- where am I: district name on a dark pill at the bottom of the map
	local where = Components.label({
		Name = "District",
		Text = "",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = 13,
		TextColor3 = Color.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Color.Panel,
		BackgroundTransparency = Theme.Transparency.Hud,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 9,
		Parent = group,
	})
	Components.corner(where, Theme.Radius.pill)
	Components.padding(where, 10, 0)
	districtLabel = where
end

function MinimapController.Start(_self: any)
	VehicleController.Entered:Connect(function()
		if geometry == nil then
			MinimapController.build()
		end
		applyVisibility()
	end)
	VehicleController.Exited:Connect(applyVisibility)
	RunService.PreRender:Connect(MinimapController.update)
end

-- The CanvasGroup the map renders into (tests, screenshots).
function MinimapController.getClip(): CanvasGroup?
	return clip
end

-- (added by modes) The overlay frame that rotates and zooms with the map:
-- other controllers parent their own pooled markers here (squadmates,
-- checkpoints) and place them with MinimapController.mapOffset.
function MinimapController.getOverlay(): Frame?
	return overlayFrame
end

-- (added by modes) Offset of a world position inside the overlay, as a UDim2.
function MinimapController.mapOffset(position: Vector3): UDim2
	local x, y = toMap(position)
	return UDim2.fromOffset(x, y)
end

return MinimapController
