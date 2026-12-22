--!strict
--[[
	RadarViews — the radar strip (bottom left) in the order of real traffic
	radars: TARGET | FAST / LOCK | PATROL, each with ghost "888" digits behind
	the live ones, direction chevrons, an antenna chip, a LOCK badge, the
	"+N over" helper, the zone limit and the plate reader, plus the INITIATE
	STOP prompt above the strip. Colour themes
	(amber, crimson, emerald, ice) each have a day and a night variant.
]]

local Components = require(script.Parent.Components)
local Glyphs = require(script.Parent.Glyphs)
local HudLayout = require(script.Parent.HudLayout)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local RadarViews = {}

RadarViews.SIZE = HudLayout.RADAR_SIZE
RadarViews.PANEL_TRANSPARENCY = 0.1

export type RadarTheme = { digits: Color3, ghost: Color3, label: Color3, panel: Color3, panelTransparency: number }

-- Night dims the digits a little (glare) but keeps 4.5:1 on the strip, which
-- is more solid than other HUD surfaces for it (HudReadability).
local function variant(digits: Color3, night: boolean): RadarTheme
	return {
		digits = if night then digits:Lerp(Color3.new(0, 0, 0), 0.1) else digits,
		ghost = digits:Lerp(Color3.new(0, 0, 0), if night then 0.88 else 0.82),
		label = Color.TextDim,
		panel = Color.PanelSunken,
		panelTransparency = RadarViews.PANEL_TRANSPARENCY,
	}
end

RadarViews.THEMES = {
	amber = Color3.fromRGB(255, 176, 40),
	crimson = Color3.fromRGB(255, 100, 92),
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
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, 4),
		Size = UDim2.fromOffset(width, 46),
		Parent = parent,
	})
	local captionLabel = Components.label({
		Name = "Caption",
		Text = caption,
		FontFace = Theme.Font.BodyBold,
		TextSize = 12,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(1, 0, 0, 14),
		Parent = frame,
	})
	local ghost = Components.label({
		Name = "Ghost",
		Text = "888",
		FontFace = Theme.Font.Mono,
		TextSize = 34,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(20, 14),
		Size = UDim2.new(1, -20, 0, 32),
		ZIndex = 1,
		Parent = frame,
	})
	local digits = Components.label({
		Name = "Digits",
		Text = "---",
		FontFace = Theme.Font.Mono,
		TextSize = 34,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(20, 14),
		Size = UDim2.new(1, -20, 0, 32),
		ZIndex = 2,
		Parent = frame,
	})
	local chevron, setChevron = Glyphs.chevron({
		size = 12,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(8, 30),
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

-- A chip as plain words: the strip has no room for boxes in a box.
local function plainChip(chip: Components.Chip)
	chip.frame.BackgroundTransparency = 1
	local padding = chip.frame:FindFirstChildOfClass("UIPadding")
	if padding then
		padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 0), UDim.new(0, 0)
	end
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
		Position = UDim2.fromOffset(10, 8),
		Size = UDim2.fromOffset(92, 22),
		Parent = frame,
	})
	Components.list(antennaRow, {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
	})
	local glyph, antennaKey = Components.keyGlyph({ text = "", LayoutOrder = 1, Parent = antennaRow })
	glyph.Name = "Key"
	local antenna = Components.chip({
		text = "FRONT",
		color = Color.Accent,
		Size = UDim2.fromOffset(0, 20),
		LayoutOrder = 2,
		Parent = antennaRow,
	})
	antenna.frame.Name = "Antenna"
	plainChip(antenna)
	local lock = Components.chip({
		text = "LOCK",
		color = Color.Pursuit,
		Size = UDim2.fromOffset(0, 20),
		Position = UDim2.fromOffset(10, 30),
		Visible = false,
		Parent = frame,
	})
	lock.frame.Name = "Lock"
	plainChip(lock)
	lock.label.TextColor3 = Theme.readable(Color.Pursuit)
	local target = window(frame, "Target", "TARGET", 104, 88)
	local fast = window(frame, "Fast", "FAST", 198, 88)
	local patrol = window(frame, "Patrol", "PATROL", 292, 88)
	local over = Components.label({
		Name = "Over",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.Warning,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(194, 51),
		Size = UDim2.fromOffset(92, 16),
		Parent = frame,
	})
	local limit = Components.label({
		Name = "Limit",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = 12,
		TextColor3 = Color.TextDim,
		Position = UDim2.fromOffset(10, 51),
		Size = UDim2.fromOffset(90, 16),
		Parent = frame,
	})
	local plate = Components.label({
		Name = "Plate",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = 12,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(280, 51),
		Size = UDim2.fromOffset(100, 16),
		Parent = frame,
	})
	local status = Components.label({
		Name = "Status",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = 12,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(100, 51),
		Size = UDim2.fromOffset(92, 16),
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
		Size = UDim2.fromOffset(HudLayout.STOP_SIZE.X, HudLayout.STOP_SIZE.Y),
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
		Size = UDim2.new(1, -190, 1, 0),
		Parent = frame,
	})
	local button = Components.button({
		Name = "Initiate",
		text = "INITIATE STOP",
		style = "danger",
		key = "E",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(182, 34),
		Parent = frame,
	})
	return { frame = frame, button = button, detail = detail }
end

return RadarViews
