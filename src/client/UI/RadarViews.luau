--!strict
--[[
	RadarViews — the radar head (bottom centre-left) in the three-window
	order of real traffic radars: TARGET | FAST / LOCK | PATROL, each with
	ghost "888" digits behind the live ones, direction chevrons, an antenna
	chip, a LOCK badge, the "+N over" helper, the zone limit and the plate
	reader, plus the INITIATE STOP prompt above the head. Colour themes
	(amber, crimson, emerald, ice) each have a day and a night variant.
]]

local Components = require(script.Parent.Components)
local Glyphs = require(script.Parent.Glyphs)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local RadarViews = {}

RadarViews.SIZE = Vector2.new(560, 132)

export type RadarTheme = { digits: Color3, ghost: Color3, label: Color3, panel: Color3, panelTransparency: number }

-- Night dims the digits a little (glare) but keeps 4.5:1 in their black
-- window; the head is HUD glass day and night (HudReadability).
local function variant(digits: Color3, night: boolean): RadarTheme
	return {
		digits = if night then digits:Lerp(Color3.new(0, 0, 0), 0.1) else digits,
		ghost = digits:Lerp(Color3.new(0, 0, 0), if night then 0.88 else 0.82),
		label = Color.TextDim,
		panel = if night then Color.PanelSunken else Color.Panel,
		panelTransparency = Theme.Transparency.Hud,
	}
end

RadarViews.WINDOW_TRANSPARENCY = 0.12 -- black digit windows: digits wash out at midday -> lower

RadarViews.THEMES = {
	amber = Color3.fromRGB(255, 176, 40),
	crimson = Color3.fromRGB(255, 70, 62),
	emerald = Color3.fromRGB(80, 235, 140),
	ice = Color3.fromRGB(120, 200, 255),
} :: { [string]: Color3 }

RadarViews.THEME_ORDER = { "amber", "crimson", "emerald", "ice" }

-- Theme colours for a theme id (unknown ids fall back to amber) and time of day.
function RadarViews.theme(id: string, night: boolean): RadarTheme
	return variant(RadarViews.THEMES[id] or RadarViews.THEMES.amber, night)
end

export type Window = {
	frame: Frame,
	caption: TextLabel,
	ghost: TextLabel,
	digits: TextLabel,
	chevron: Frame,
	setChevron: (up: boolean?, color: Color3?) -> (),
}

local function window(parent: Instance, name: string, caption: string, x: number, width: number): Window
	local frame = make("Frame", {
		Name = name,
		BackgroundColor3 = Color.Black,
		BackgroundTransparency = RadarViews.WINDOW_TRANSPARENCY,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, 28),
		Size = UDim2.fromOffset(width, 62),
		Parent = parent,
	})
	Components.corner(frame, Theme.Radius.s)
	local captionLabel = Components.label({
		Name = "Caption",
		Text = caption,
		FontFace = Theme.Font.BodyBold,
		TextSize = 12,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, -18),
		Size = UDim2.new(1, 0, 0, 16),
		Parent = frame,
	})
	local ghost = Components.label({
		Name = "Ghost",
		Text = "888",
		FontFace = Theme.Font.Mono,
		TextSize = 46,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.new(1, -34, 1, 0),
		ZIndex = 1,
		Parent = frame,
	})
	local digits = Components.label({
		Name = "Digits",
		Text = "---",
		FontFace = Theme.Font.Mono,
		TextSize = 46,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.new(1, -34, 1, 0),
		ZIndex = 2,
		Parent = frame,
	})
	local chevron, setChevron = Glyphs.chevron({
		size = 16,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Parent = frame,
	})
	setChevron(nil)
	return {
		frame = frame,
		caption = captionLabel,
		ghost = ghost,
		digits = digits,
		chevron = chevron,
		setChevron = setChevron,
	}
end

export type Head = {
	frame: Frame,
	antenna: Components.Chip,
	antennaKey: TextLabel,
	lock: Components.Chip,
	target: Window,
	fast: Window,
	patrol: Window,
	over: TextLabel,
	limit: TextLabel,
	plate: TextLabel,
	status: TextLabel,
	button: TextButton,
}

function RadarViews.head(parent: Instance): Head
	local size = RadarViews.SIZE
	local frame = Components.panel({
		Name = "Radar",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -88), -- RadarUiController.setLayout places it (HudLayout)
		Size = UDim2.fromOffset(size.X, size.Y),
		gradient = false,
		hud = true,
		Parent = parent,
	})
	-- a transparent button over the head: tap to lock (touch / mouse)
	local button = make("TextButton", {
		Name = "Tap",
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
		Selectable = false,
		AutoLocalize = false,
		Parent = frame,
	})
	local antennaRow = make("Frame", {
		Name = "AntennaRow",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.fromOffset(120, 24),
		Parent = frame,
	})
	Components.list(antennaRow, {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
	})
	local glyph, antennaKey = Components.keyGlyph({ text = "", LayoutOrder = 1, Parent = antennaRow })
	glyph.Name = "Key"
	local antenna = Components.chip({ text = "FRONT", color = Color.Accent, LayoutOrder = 2, Parent = antennaRow })
	antenna.frame.Name = "Antenna"
	local lock = Components.chip({
		text = "LOCK",
		color = Color.Pursuit,
		Position = UDim2.fromOffset(12, 50),
		Visible = false,
		Parent = frame,
	})
	lock.frame.Name = "Lock"
	local target = window(frame, "Target", "TARGET", 136, 132)
	local fast = window(frame, "Fast", "FAST", 278, 132)
	local patrol = window(frame, "Patrol", "PATROL", 420, 128)
	local over = Components.label({
		Name = "Over",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = 18,
		TextColor3 = Color.Warning,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(278, 96),
		Size = UDim2.fromOffset(132, 22),
		Parent = frame,
	})
	local limit = Components.label({
		Name = "Limit",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = 13,
		TextColor3 = Color.TextDim,
		Position = UDim2.fromOffset(12, 98),
		Size = UDim2.fromOffset(120, 18),
		Parent = frame,
	})
	local plate = Components.label({
		Name = "Plate",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = 13,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(420, 98),
		Size = UDim2.fromOffset(128, 18),
		Parent = frame,
	})
	local status = Components.label({
		Name = "Status",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = 12,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(136, 98),
		Size = UDim2.fromOffset(132, 18),
		Parent = frame,
	})
	return {
		frame = frame,
		antenna = antenna,
		antennaKey = antennaKey,
		lock = lock,
		target = target,
		fast = fast,
		patrol = patrol,
		over = over,
		limit = limit,
		plate = plate,
		status = status,
		button = button,
	}
end

export type StopPrompt = { frame: Frame, button: TextButton, detail: TextLabel }

function RadarViews.stopPrompt(parent: Instance): StopPrompt
	local frame = Components.panel({
		Name = "StopPrompt",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -(88 + RadarViews.SIZE.Y + 8)),
		Size = UDim2.fromOffset(RadarViews.SIZE.X, 52),
		Visible = false,
		hud = true,
		Parent = parent,
	})
	Components.padding(frame, Theme.Space.s, Theme.Space.s)
	local detail = Components.label({
		Name = "Detail",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Label,
		Size = UDim2.new(1, -230, 1, 0),
		Parent = frame,
	})
	local button = Components.button({
		Name = "Initiate",
		text = "INITIATE STOP",
		style = "danger",
		key = "E",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(220, 36),
		Parent = frame,
	})
	return { frame = frame, button = button, detail = detail }
end

return RadarViews
