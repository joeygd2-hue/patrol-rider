--!strict
--[[
	MapViews — the full-screen city map (MapUiController fills it):

		backdrop    near-opaque night scrim over the whole screen
		header      MERIDIAN in heavy italic over the lightbar stripe, the
		            district you are in, and the close hint (key pill)
		map         the whole city fitted into the left of the screen: district
		            washes tinted by kind with their names, every road (built
		            on first open), the route in lime, HQ, the active incident,
		            the suspect and the player arrow (pointing along heading)
		legend      what the colours mean, bottom left

	The right side stays free for the dispatch calls board, which opens with
	the map. Coordinates: map pixels = (world - bounds.min) * scale.
]]

local Components = require(script.Parent.Components)
local Glyphs = require(script.Parent.Glyphs)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color
local MAP = Theme.Map

local MapViews = {}

MapViews.MARGIN = 24
MapViews.HEADER = 64 -- title strip above the map
MapViews.RIGHT_RESERVE = 560 -- kept free on the right for the calls board
MapViews.ROUTE_BARS = 64

export type View = {
	frame: Frame,
	area: Frame,
	canvas: Frame,
	districts: Frame,
	roads: Frame,
	labels: Frame,
	overlay: Frame,
	routeBars: { Frame },
	player: Frame,
	hq: Frame,
	incident: Frame,
	suspect: Frame,
	where: TextLabel,
	closeKey: TextLabel,
	closeButton: TextButton,
}

-- Fit of `bounds` (minX, maxX, minZ, maxZ studs) into `width` x `height`
-- pixels: the scale and the canvas size. Pure.
function MapViews.fit(bounds: { [string]: number }, width: number, height: number): (number, number, number)
	local spanX, spanZ = bounds.maxX - bounds.minX, bounds.maxZ - bounds.minZ
	local scale = math.min(width / spanX, height / spanZ)
	return scale, spanX * scale, spanZ * scale
end

local function legendRow(parent: Instance, order: number, color: Color3, text: string, wide: boolean?)
	local row = make("Frame", {
		Name = "Legend" .. order,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(200, 20),
		LayoutOrder = order,
		Parent = parent,
	})
	local swatch = make("Frame", {
		Name = "Swatch",
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(if wide then 22 else 12, if wide then 5 else 12),
		Parent = row,
	})
	Components.corner(swatch, if wide then 2 else 3)
	Components.label({
		Name = "Text",
		Text = text,
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		Position = UDim2.fromOffset(32, 0),
		Size = UDim2.new(1, -32, 1, 0),
		Parent = row,
	})
end

-- Builds the screen inside `root` (a scaled screen root of `width` x
-- `height` units); the canvas is sized for `bounds`.
function MapViews.build(root: Instance, width: number, height: number, bounds: { [string]: number }): View
	local m = MapViews.MARGIN
	local frame = make("Frame", {
		Name = "FullMap",
		BackgroundColor3 = Color.Scrim,
		BackgroundTransparency = 0.04,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = root,
	})
	-- header
	Components.title({
		Name = "Title",
		Text = "MERIDIAN",
		Position = UDim2.fromOffset(m + 8, m - 4),
		Size = UDim2.fromOffset(400, 40),
		Parent = frame,
	})
	Components.stripe({ Position = UDim2.fromOffset(m + 10, m + 38), Size = UDim2.fromOffset(160, 3), Parent = frame })
	local where = Components.label({
		Name = "Where",
		Text = "",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.TextDim,
		Position = UDim2.fromOffset(m + 260, m + 6),
		Size = UDim2.fromOffset(420, 24),
		Parent = frame,
	})
	local closeButton = Components.button({
		Name = "Close",
		text = "CLOSE MAP",
		style = "danger",
		key = "M",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -(MapViews.RIGHT_RESERVE + m), 0, m - 6),
		Size = UDim2.fromOffset(210, 48),
		Parent = frame,
	})
	local closeKey = closeButton:FindFirstChild("Text", true) :: TextLabel

	-- map area: left of the calls board, under the header
	local areaW = width - 2 * m - MapViews.RIGHT_RESERVE
	local areaH = height - 2 * m - MapViews.HEADER
	local scale, canvasW, canvasH = MapViews.fit(bounds, areaW, areaH)
	local area = Components.panel({
		Name = "Area",
		Position = UDim2.fromOffset(m, m + MapViews.HEADER),
		Size = UDim2.fromOffset(areaW, areaH),
		gradient = false,
		hud = true,
		Parent = frame,
	})
	area.BackgroundColor3 = MAP.Base
	local canvas = make("Frame", {
		Name = "Canvas",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(canvasW, canvasH),
		ClipsDescendants = true,
		Parent = area,
	})
	canvas:SetAttribute("Scale", scale)
	local districts =
		make("Frame", { Name = "Districts", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = canvas })
	local roads = make(
		"Frame",
		{ Name = "Roads", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = canvas }
	)
	local labels = make(
		"Frame",
		{ Name = "Labels", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = canvas }
	)
	local overlay = make(
		"Frame",
		{ Name = "Overlay", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = canvas }
	)
	local routeBars: { Frame } = {}
	for index = 1, MapViews.ROUTE_BARS do
		routeBars[index] = make("Frame", {
			Name = "Route" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = MAP.Route,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 4,
			Parent = overlay,
		})
	end
	local hq = make("Frame", {
		Name = "HQ",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color.ProgressDeep,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(30, 30),
		Visible = false,
		ZIndex = 5,
		Parent = overlay,
	})
	Components.corner(hq, Theme.Radius.s)
	Components.stroke(hq, Color.White, 0.2, 2)
	Icons.make("patrol", {
		Name = "Icon",
		size = 18,
		color = Color.White,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ZIndex = 6,
		Parent = hq,
	})
	local incident = make("Frame", {
		Name = "Incident",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(18, 18),
		Rotation = 45,
		BackgroundColor3 = Color.Warning,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 6,
		Parent = overlay,
	})
	Components.stroke(incident, Color.Black, 0.2, 2)
	local suspect = Glyphs.dot({
		Name = "Suspect",
		size = 16,
		color = Color.PoliceRed,
		ring = true,
		Visible = false,
		ZIndex = 7,
		Parent = overlay,
	})
	local player = Glyphs.arrow({ Name = "Player", size = 26, color = Color.White, ZIndex = 8, Parent = overlay })

	-- legend
	local legend = Components.panel({
		Name = "Legend",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, m + 16, 1, -(m + 16)),
		Size = UDim2.fromOffset(220, 6 * 24 + 20),
		hud = true,
		ZIndex = 9,
		Parent = frame,
	})
	Components.padding(legend, 12, 10)
	Components.list(legend, { Padding = UDim.new(0, 4) })
	legendRow(legend, 1, MAP.Road.Highway, "MOTORWAY", true)
	legendRow(legend, 2, MAP.Road.Arterial, "AVENUE", true)
	legendRow(legend, 3, MAP.Route, "YOUR ROUTE", true)
	legendRow(legend, 4, Color.Warning, "CALL")
	legendRow(legend, 5, Color.PoliceRed, "SUSPECT")
	legendRow(legend, 6, Color.ProgressDeep, "MHP HEADQUARTERS")

	return {
		frame = frame,
		area = area,
		canvas = canvas,
		districts = districts,
		roads = roads,
		labels = labels,
		overlay = overlay,
		routeBars = routeBars,
		player = player,
		hq = hq,
		incident = incident,
		suspect = suspect,
		where = where,
		closeKey = closeKey,
		closeButton = closeButton,
	}
end

-- One district: a wash tinted by kind under the roads and its name above
-- them (min / max in map pixels).
function MapViews.district(view: View, name: string, kind: string, x0: number, y0: number, x1: number, y1: number)
	local tint = MAP.District[kind] or Color.Outline
	local wash = make("Frame", {
		Name = "District_" .. name,
		BackgroundColor3 = tint,
		BackgroundTransparency = MAP.DistrictTransparency,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x0, y0),
		Size = UDim2.fromOffset(x1 - x0, y1 - y0),
		Parent = view.districts,
	})
	Components.stroke(wash, tint, 0.7, 1)
	local label = Components.label({
		Name = "Label_" .. name,
		Text = string.upper(name),
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = 18,
		TextColor3 = Color.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = MAP.Base,
		BackgroundTransparency = 0.25,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset((x0 + x1) / 2, (y0 + y1) / 2),
		Size = UDim2.fromOffset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		Parent = view.labels,
	})
	Components.corner(label, Theme.Radius.s)
	Components.padding(label, 8, 0)
end

return MapViews
