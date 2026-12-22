--!strict
--[[
	Cluster — the instrument cluster drawn on a car's `ClusterScreen`.

		local view = Cluster.build(part, kind, scale, theme, needles?)
		Cluster.update(view, reading, extra, dt)    every frame
		Cluster.destroy(view)

	Three layouts, 380 design pixels high and as wide as the screen's own
	proportions ask for, at least MIN_WIDTH (Config/CockpitConfig):
	  classic  two round dials (rpm left, mph right) around an odometer window
	  digital  big speed, segmented rev bar over the full width, info columns
	  exotic   gear in a hexagon between two rev wings, flashing at the limiter
	A mesh car's own 3D needles replace the drawn ones: pass their pivots
	(`needles`, design pixels) and the dials are drawn around them.

	Only the local driver's cluster exists. Needles and rev segments change
	every frame but write only real changes; text is refreshed at TEXT_HZ.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CockpitConfig = require(Shared.Config.CockpitConfig)
local Instruments = require(Shared.Vehicle.Cockpit.Instruments)
local Units = require(Shared.Core.Units)
local Draw = require(script.Parent.Draw)

local Cluster = {}

Cluster.MIN_WIDTH = 960
Cluster.HEIGHT = 380
Cluster.TEXT_HZ = 12

export type Theme = {
	background: Color3,
	ink: Color3,
	dim: Color3,
	accent: Color3,
	needle: Color3,
	face: Color3,
	glow: { Color3 },
}
export type Needles = { rpm: Vector2?, speed: Vector2? }
-- What the cluster shows besides the gauges.
export type Extra = {
	clock: number, -- Lighting.ClockTime
	unit: string, -- "mph" | "kph" (numbers on the digital layouts)
	left: boolean, -- turn signals lit right now
	right: boolean,
	highBeam: boolean,
	lights: boolean, -- headlamps on
	brakeWarning: boolean, -- handbrake
	traction: boolean, -- tyres slipping
	emergency: number, -- light stage 0..3
}
export type View = {
	gui: SurfaceGui,
	kind: string,
	rpm: Draw.Needle?,
	speed: Draw.Needle?,
	segments: { Frame },
	segmentColors: { Color3 },
	segmentOff: Color3,
	lit: number,
	labels: { [string]: TextLabel },
	bars: { [string]: { frame: Frame, length: number } },
	lamps: { [string]: { parts: { GuiObject }, on: boolean? } },
	flash: { GuiObject },
	timer: number,
	blink: number,
}

local rgb = Color3.fromRGB
local RED = rgb(255, 58, 44)
local AMBER = rgb(255, 170, 40)
local GREEN = rgb(70, 230, 110)
local BLUE = rgb(80, 150, 255)

-- Colours of the DashTheme attribute (Customization `dash` items).
Cluster.themes = {
	patrol = {
		background = rgb(6, 8, 12),
		ink = rgb(235, 240, 248),
		dim = rgb(120, 132, 150),
		accent = rgb(80, 130, 255),
		needle = rgb(255, 80, 40),
		face = rgb(12, 15, 21),
		glow = { rgb(40, 120, 255), rgb(190, 60, 255) },
	},
	night = {
		background = rgb(10, 4, 4),
		ink = rgb(255, 90, 76),
		dim = rgb(140, 44, 38),
		accent = rgb(255, 60, 50),
		needle = rgb(255, 230, 220),
		face = rgb(18, 7, 7),
		glow = { rgb(255, 40, 30), rgb(255, 120, 30) },
	},
	amber = {
		background = rgb(10, 7, 3),
		ink = rgb(255, 176, 66),
		dim = rgb(146, 96, 34),
		accent = rgb(255, 150, 30),
		needle = rgb(255, 60, 30),
		face = rgb(19, 13, 6),
		glow = { rgb(255, 150, 30), rgb(255, 60, 40) },
	},
	digital = {
		background = rgb(3, 8, 11),
		ink = rgb(214, 250, 255),
		dim = rgb(84, 136, 146),
		accent = rgb(40, 220, 230),
		needle = rgb(40, 220, 230),
		face = rgb(6, 15, 19),
		glow = { rgb(20, 220, 210), rgb(255, 60, 170) },
	},
	analog = {
		background = rgb(12, 12, 13),
		ink = rgb(24, 25, 28),
		dim = rgb(96, 98, 104),
		accent = rgb(200, 40, 34),
		needle = rgb(200, 36, 28),
		face = rgb(232, 230, 222),
		glow = { rgb(255, 196, 130), rgb(255, 120, 70) },
	},
} :: { [string]: Theme }

function Cluster.theme(name: any): Theme
	return Cluster.themes[if type(name) == "string" then name else "patrol"] or Cluster.themes.patrol
end

local SWEEP = CockpitConfig.Needles.dialSweep

local function lamp(view: View, name: string, parts: { GuiObject })
	view.lamps[name] = { parts = parts, on = nil }
end

local function pill(
	view: View,
	root: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	size: number,
	text: string,
	color: Color3
)
	local label = Draw.text(root, name, x, y, w, size, text, color)
	lamp(view, name, { label })
end

-- The warning and indicator lamps every layout has, centred `from` .. `to`.
local function lamps(view: View, root: Instance, y: number, from: number, to: number, size: number)
	local entries = {
		{ "beam", "HIGH", BLUE },
		{ "lights", "LIGHTS", GREEN },
		{ "brake", "PARK", RED },
		{ "engine", "CHECK", AMBER },
		{ "traction", "TCS", AMBER },
	} :: { { any } }
	local step = (to - from) / (#entries - 1)
	for index, entry in entries do
		pill(view, root, entry[1], from + step * (index - 1), y, step, size, entry[2], entry[3])
	end
end

local function arrows(view: View, root: Instance, y: number, x1: number, x2: number, size: number)
	lamp(view, "left", { Draw.arrow(root, "SignalLeft", x1, y, size, -1, GREEN) })
	lamp(view, "right", { Draw.arrow(root, "SignalRight", x2, y, size, 1, GREEN) })
end

-- A thin level bar (fuel, temperature) from (x, y), `length` pixels wide.
local function level(
	view: View,
	root: Instance,
	name: string,
	x: number,
	y: number,
	length: number,
	theme: Theme,
	ends: { string }
)
	local ink = if theme.face.G > 0.5 then rgb(210, 212, 216) else theme.ink
	Draw.text(root, name .. "Low", x - 14, y, 24, 18, ends[1], theme.dim)
	Draw.text(root, name .. "High", x + length + 14, y, 24, 18, ends[2], theme.dim)
	local track = Draw.box(root, name .. "Track", x + length / 2, y, length, 8, rgb(44, 48, 56))
	Draw.round(track, 4)
	local fill = Draw.box(track, name, 0, 4, length, 8, ink)
	fill.AnchorPoint = Vector2.new(0, 0.5)
	Draw.round(fill, 4)
	view.bars[name] = { frame = fill, length = length }
end

-- Rev bar segment colours: ink, amber close to the redline, red past it.
local function segmentColor(share: number, scale: Instruments.Scale, ink: Color3): Color3
	local rpm = share * scale.rpmMax
	return if rpm >= scale.redline * 0.97 then RED elseif rpm >= scale.redline * 0.85 then AMBER else ink
end

--------------------------------------------------------------------------
-- Layouts
--------------------------------------------------------------------------

local function classic(view: View, root: Frame, width: number, scale: Instruments.Scale, theme: Theme, needles: Needles)
	local radius = 168
	local left = needles.rpm or Vector2.new(200, 196)
	local right = needles.speed or Vector2.new(width - 200, 196)
	Draw.disc(root, "RpmDial", left, radius + 8, theme.face, rgb(96, 100, 108), 4)
	Draw.disc(root, "SpeedDial", right, radius + 8, theme.face, rgb(96, 100, 108), 4)
	local thousands = scale.rpmMax // 1000
	Draw.scale(
		root,
		left,
		radius,
		-SWEEP,
		SWEEP,
		thousands,
		3,
		theme.ink,
		RED,
		scale.redline / scale.rpmMax,
		function(index: number): string
			return tostring(index)
		end,
		34
	)
	local twenties = scale.speedMax // 20
	-- fast cars have a crowded scale: number every second mark
	local every = if twenties > 9 then 2 else 1
	Draw.scale(root, right, radius, -SWEEP, SWEEP, twenties, 1, theme.ink, RED, 2, function(index: number): string
		return if index % every == 0 then tostring(index * 20) else ""
	end, 30)
	Draw.text(root, "RpmUnit", left.X, left.Y + 74, 160, 17, "RPM x1000", theme.dim)
	Draw.text(root, "SpeedUnit", right.X, right.Y + 74, 100, 20, "MPH", theme.dim)
	if not needles.rpm then
		view.rpm = Draw.needle(root, "RpmNeedle", left, -30, radius - 18, 8, theme.needle)
	end
	if not needles.speed then
		view.speed = Draw.needle(root, "SpeedNeedle", right, -30, radius - 18, 8, theme.needle)
	end
	for _, centre in { left, right } do
		Draw.disc(root, "Cap", centre, 22, rgb(26, 27, 30), rgb(70, 72, 78), 3).ZIndex = 6
	end

	-- centre column: a small LCD window between the dials
	local x = (left.X + right.X) / 2
	local column = math.clamp(right.X - left.X - 2 * radius - 40, 150, 320)
	local lcd = Draw.box(root, "Window", x, 206, column, 172, rgb(18, 26, 24))
	Draw.round(lcd, 10)
	local ink = rgb(170, 240, 200)
	view.labels.gear = Draw.text(root, "Gear", x, 160, column, 62, "P", ink)
	view.labels.odometer = Draw.text(root, "Odometer", x, 212, column, 28, "000000", ink, Enum.Font.Code)
	view.labels.trip = Draw.text(root, "Trip", x, 242, column, 22, "TRIP 0.0", ink, Enum.Font.Code)
	view.labels.clock = Draw.text(root, "Clock", x, 272, column, 22, "12:00 AM", ink, Enum.Font.Code)
	view.labels.selector = Draw.text(root, "Selector", x, 316, column, 24, "P R N D", rgb(210, 212, 216))
	arrows(view, root, 50, x - 62, x + 62, 40)
	level(view, root, "fuel", x - column / 2 + 24, 342, column - 48, theme, { "E", "F" })
	level(view, root, "temperature", x - column / 2 + 24, 94, column - 48, theme, { "C", "H" })
	lamps(view, root, 366, x - 155, x + 155, 17)
end

local function digital(
	view: View,
	root: Frame,
	width: number,
	scale: Instruments.Scale,
	theme: Theme,
	_needles: Needles
)
	local ink = if theme.face.G > 0.5 then rgb(235, 238, 242) else theme.ink
	local count = 48
	local x1, x2 = 60, width - 60
	local middle, right = width / 2, width - 150
	local pitch = (x2 - x1) / count
	view.segmentOff = rgb(30, 34, 42)
	for index = 1, count do
		local share = (index - 0.5) / count
		-- the bar grows toward the redline
		local height = 26 + 34 * share * share
		local segment =
			Draw.box(root, "Rev", x1 + (index - 0.5) * pitch, 92 - height / 2, pitch - 4, height, view.segmentOff)
		table.insert(view.segments, segment)
		table.insert(view.segmentColors, segmentColor(share, scale, theme.accent))
	end
	for thousand = 0, scale.rpmMax // 1000 do
		local share = thousand * 1000 / scale.rpmMax
		local red = thousand * 1000 >= scale.redline * 0.97
		Draw.text(
			root,
			"RevNumber",
			x1 + (x2 - x1) * share,
			112,
			40,
			22,
			tostring(thousand),
			if red then RED else theme.dim
		)
	end
	view.labels.speed = Draw.text(root, "Speed", middle, 212, 420, 150, "0", ink)
	view.labels.unit = Draw.text(root, "Unit", middle, 298, 120, 26, "MPH", theme.dim)
	arrows(view, root, 206, middle - 208, middle + 208, 48)

	view.labels.gear = Draw.text(root, "Gear", right, 196, 160, 104, "P", ink)
	view.labels.selector = Draw.text(root, "Selector", right, 268, 200, 26, "P R N D", theme.dim)
	view.labels.rpm = Draw.text(root, "Rpm", right, 302, 200, 24, "0 RPM", theme.dim, Draw.MEDIUM)

	local left = Enum.TextXAlignment.Left
	view.labels.clock = Draw.text(root, "Clock", 160, 160, 200, 32, "12:00 AM", ink, nil, left)
	Draw.text(root, "OdometerTitle", 160, 196, 200, 16, "ODOMETER", theme.dim, nil, left)
	view.labels.odometer = Draw.text(root, "Odometer", 160, 218, 200, 26, "000000", ink, Enum.Font.Code, left)
	Draw.text(root, "TripTitle", 160, 250, 200, 16, "TRIP", theme.dim, nil, left)
	view.labels.trip = Draw.text(root, "Trip", 160, 272, 200, 26, "0.0", ink, Enum.Font.Code, left)
	level(view, root, "fuel", 74, 322, 170, theme, { "E", "F" })
	level(view, root, "temperature", right - 94, 336, 170, theme, { "C", "H" })
	lamps(view, root, 356, middle - 180, middle + 180, 20)
end

local function exotic(view: View, root: Frame, width: number, scale: Instruments.Scale, theme: Theme, _needles: Needles)
	local ink = if theme.face.G > 0.5 then rgb(235, 238, 242) else theme.ink
	local cx, cy, radius = width / 2, 186, 164
	local left, right = cx - 330, cx + 330
	-- hexagon outline: six bars between the corners
	for side = 0, 5 do
		local mid = Draw.direction(side * 60) * (radius * math.cos(math.rad(30)))
		local bar = Draw.box(root, "Hex", cx + mid.X, cy + mid.Y, radius + 5, 6, theme.accent)
		bar.Rotation = side * 60
		table.insert(view.flash, bar)
	end
	view.labels.gear = Draw.text(root, "Gear", cx, cy - 34, 200, 150, "P", ink)
	view.labels.speed = Draw.text(root, "Speed", cx, cy + 66, 200, 62, "0", ink)
	view.labels.unit = Draw.text(root, "Unit", cx, cy + 110, 100, 20, "MPH", theme.dim)
	-- rev wings: both sides fill from the outside in, slanted like a chevron
	local count = 18
	view.segmentOff = rgb(28, 31, 38)
	for index = 1, count do
		local share = (index - 0.5) / count
		local offset = 440 - (index - 1) * 14.5
		local height = 44 + 74 * share
		local color = segmentColor(share, scale, theme.accent)
		for _, sign in { -1, 1 } do
			local segment = Draw.box(root, "Rev", cx + sign * offset, 110 + 26 * share, 10, height, view.segmentOff)
			segment.Rotation = sign * 16
			table.insert(view.segments, segment)
			table.insert(view.segmentColors, color)
		end
	end
	view.labels.rpm = Draw.text(root, "Rpm", left, 226, 240, 40, "0", ink)
	Draw.text(root, "RpmUnit", left, 254, 240, 16, "RPM", theme.dim)
	view.labels.selector = Draw.text(root, "Selector", right, 226, 240, 34, "P R N D", ink)
	view.labels.clock = Draw.text(root, "Clock", right, 256, 240, 20, "12:00 AM", theme.dim)
	view.labels.odometer = Draw.text(root, "Odometer", left, 300, 240, 24, "000000", theme.dim, Enum.Font.Code)
	view.labels.trip = Draw.text(root, "Trip", right, 300, 240, 24, "TRIP 0.0", theme.dim, Enum.Font.Code)
	arrows(view, root, 40, cx - 170, cx + 170, 40)
	level(view, root, "fuel", left - 85, 330, 170, theme, { "E", "F" })
	level(view, root, "temperature", right - 85, 330, 170, theme, { "C", "H" })
	lamps(view, root, 364, cx - 170, cx + 170, 20)
end

type Layout = (
	view: View,
	root: Frame,
	width: number,
	scale: Instruments.Scale,
	theme: Theme,
	needles: Needles
) -> ()
local LAYOUTS: { [string]: Layout } = { classic = classic, digital = digital, exotic = exotic }

-- Design width of the cluster on this screen part. Pure.
function Cluster.widthOf(part: BasePart): number
	return Draw.widthFor(part.Size, Cluster.HEIGHT, Cluster.MIN_WIDTH)
end

-- Draws a cluster on `part` (see header). Never yields.
function Cluster.build(part: BasePart, kind: string, scale: Instruments.Scale, theme: Theme, needles: Needles?): View
	local width = Cluster.widthOf(part)
	local gui, root = Draw.surface(part, "Cluster", width, Cluster.HEIGHT, theme.background)
	local view: View = {
		gui = gui,
		kind = kind,
		rpm = nil,
		speed = nil,
		segments = {},
		segmentColors = {},
		segmentOff = rgb(30, 34, 42),
		lit = 0,
		labels = {},
		bars = {},
		lamps = {},
		flash = {},
		timer = 0,
		blink = 0,
	}
	local layout: Layout = LAYOUTS[kind] or digital
	layout(view, root, width, scale, theme, needles or {})
	gui.Parent = part
	return view
end

local function set(view: View, name: string, text: string)
	local label = view.labels[name]
	if label and label.Text ~= text then
		label.Text = text
	end
end

local function setLamp(view: View, name: string, on: boolean)
	local entry = view.lamps[name]
	if entry and entry.on ~= on then
		entry.on = on
		for _, part in entry.parts do
			part.Visible = on
		end
	end
end

-- "P R N D" with the engaged letter in brackets.
local function selectorText(selector: string): string
	local out = {}
	for _, letter in { "P", "R", "N", if selector == "M" then "M" else "D" } do
		table.insert(out, if letter == selector then "[" .. letter .. "]" else letter)
	end
	return table.concat(out, " ")
end

-- Shows a reading. Never yields.
function Cluster.update(view: View, reading: Instruments.Reading, extra: Extra, dt: number)
	if view.rpm then
		Draw.pose(view.rpm, -SWEEP + 2 * SWEEP * reading.rpmFraction)
	end
	if view.speed then
		Draw.pose(view.speed, -SWEEP + 2 * SWEEP * reading.speedFraction)
	end
	-- both exotic wings share a level, so segments come in pairs there
	local group = if view.kind == "exotic" then 2 else 1
	local lit = math.floor(#view.segments / group * reading.rpmFraction + 0.5) * group
	if lit ~= view.lit then
		for index = math.min(lit, view.lit) + 1, math.max(lit, view.lit) do
			view.segments[index].BackgroundColor3 = if index <= lit then view.segmentColors[index] else view.segmentOff
		end
		view.lit = lit
	end
	view.blink = if reading.limiter then (view.blink + dt * 8) % 1 else 0
	for _, part in view.flash do
		part.BackgroundTransparency = if view.blink > 0.5 then 0.8 else 0
	end

	local test = reading.lampTest
	setLamp(view, "left", test or extra.left)
	setLamp(view, "right", test or extra.right)
	setLamp(view, "beam", test or extra.highBeam)
	setLamp(view, "lights", test or extra.lights)
	setLamp(view, "brake", test or extra.brakeWarning)
	setLamp(view, "engine", test)
	setLamp(view, "traction", test or extra.traction)

	view.timer -= dt
	if view.timer > 0 then
		return
	end
	view.timer = 1 / Cluster.TEXT_HZ
	local kph = extra.unit == "kph"
	local speed = if kph then reading.speed * Units.KPH_PER_SPS / Units.MPH_PER_SPS else reading.speed
	set(view, "speed", tostring(math.floor(speed + 0.5)))
	set(view, "unit", if kph then "KM/H" else "MPH")
	set(view, "gear", reading.gear)
	set(view, "selector", selectorText(reading.selector))
	local revs = tostring(math.floor(reading.rpm / 50 + 0.5) * 50)
	set(view, "rpm", if view.kind == "digital" then revs .. " RPM" else revs)
	set(view, "odometer", Instruments.odometerText(reading.odometer))
	local trip = string.format("%.1f", reading.trip)
	set(view, "trip", if view.kind == "digital" then trip .. " mi" else "TRIP " .. trip)
	set(view, "clock", Instruments.clockText(extra.clock))
	for name, bar in view.bars do
		local value = if name == "fuel" then reading.fuel else reading.temperature
		local pixels = math.floor(bar.length * math.clamp(value, 0, 1) + 0.5)
		bar.frame.Size = UDim2.fromOffset(pixels, 8)
	end
end

function Cluster.destroy(view: View)
	view.gui:Destroy()
end

return Cluster
