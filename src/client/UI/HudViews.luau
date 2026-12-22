--!strict
--[[
	HudViews — the driving HUD's edge widgets (positions from UI/HudLayout):

		speedCluster(parent)    bottom right: gear, big speed + unit, a thin
		                        segmented rev bar with 1000-rpm ticks and the
		                        redline zone; the Focus line appears in a pursuit
		moneyPill(parent)       bottom left: credits and the last gain

	All of it sits straight on the scene, no panels. The road name lives in
	UI/HudLocation, the action tiles in UI/HudActions.

	Views only build instances and hand back references; HudController owns
	every update (write on change, throttled).
]]

local Components = require(script.Parent.Components)
local Glyphs = require(script.Parent.Glyphs)
local HudLayout = require(script.Parent.HudLayout)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local HudViews = {}

HudViews.MARGIN = HudLayout.MARGIN
HudViews.CLUSTER_SIZE = HudLayout.CLUSTER_SIZE
HudViews.LOCATION_SIZE = HudLayout.LOCATION_SIZE
HudViews.RPM_SEGMENTS = 40
HudViews.RPM_TICKS = 10 -- pooled tick labels (0..9 thousand rpm)
HudViews.SPEED_TEXT = 78 -- speed digits: unreadable at a glance -> raise

--------------------------------------------------------------------------
-- Speedometer
--------------------------------------------------------------------------

export type SpeedCluster = {
	frame: Frame,
	speed: TextLabel,
	unit: TextLabel,
	gear: TextLabel,
	transmission: TextLabel,
	rpm: Glyphs.Ring,
	ring: Glyphs.Ring, -- alias of rpm (older callers)
	ticks: { TextLabel },
	focusRow: Frame, -- caption and line, shown in a pursuit
	focus: Components.Bar,
	focusLabel: TextLabel,
}

function HudViews.speedCluster(parent: Instance): SpeedCluster
	local size = HudLayout.CLUSTER_SIZE
	local m = HudLayout.MARGIN
	local frame = make("Frame", {
		Name = "SpeedCluster",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -m, 1, -m),
		Size = UDim2.fromOffset(size.X, size.Y),
		Parent = parent,
	})
	local gear = Components.onScene({
		Name = "Gear",
		Text = "N",
		FontFace = Theme.Font.Number,
		TextSize = 40,
		Position = UDim2.fromOffset(0, 24),
		Size = UDim2.fromOffset(34, 44),
		Parent = frame,
	})
	local transmission = Components.onScene({
		Name = "Transmission",
		Text = "A",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.TextDim,
		Position = UDim2.fromOffset(36, 42),
		Size = UDim2.fromOffset(24, 20),
		Parent = frame,
	})

	local unitWidth = 46
	local speed = Components.onScene({
		Name = "Speed",
		Text = "0",
		FontFace = Theme.Font.Number,
		TextSize = HudViews.SPEED_TEXT,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -unitWidth, 0, -6),
		Size = UDim2.fromOffset(220, 80),
		Parent = frame,
	})
	local unit = Components.onScene({
		Name = "Unit",
		Text = "MPH",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 42),
		Size = UDim2.fromOffset(unitWidth - 6, 20),
		Parent = frame,
	})

	local rpm = Glyphs.segments({
		Name = "Rpm",
		width = size.X,
		height = 9,
		segments = HudViews.RPM_SEGMENTS,
		gap = 2,
		color = Color.Text,
		Position = UDim2.fromOffset(0, 74),
		Parent = frame,
	})
	local tickRow = make("Frame", {
		Name = "RpmTicks",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 86),
		Size = UDim2.fromOffset(size.X, 14),
		Parent = frame,
	})
	local ticks: { TextLabel } = {}
	for index = 1, HudViews.RPM_TICKS do
		ticks[index] = Components.onScene({
			Name = "Tick" .. (index - 1),
			Text = tostring(index - 1),
			FontFace = Theme.Font.BodyBold,
			TextSize = Theme.TextSize.Caption,
			TextColor3 = Color.TextDim,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale((index - 1) / (HudViews.RPM_TICKS - 1), 0),
			Size = UDim2.fromOffset(20, 14),
			Parent = tickRow,
		})
	end

	local focusRow = make("Frame", {
		Name = "FocusRow",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 102),
		Size = UDim2.new(1, 0, 0, 14),
		Visible = false,
		Parent = frame,
	})
	local focusLabel = Components.onScene({
		Name = "FocusCaption",
		Text = "FOCUS",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Caption,
		TextColor3 = Color.TextDim,
		Size = UDim2.fromOffset(52, 14),
		Parent = focusRow,
	})
	local focus = Components.bar({
		Name = "Focus",
		color = Color.Go,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.new(1, -56, 0, 5),
		radius = 1,
		Parent = focusRow,
	})
	return {
		frame = frame,
		speed = speed,
		unit = unit,
		gear = gear,
		transmission = transmission,
		rpm = rpm,
		ring = rpm,
		ticks = ticks,
		focusRow = focusRow,
		focus = focus,
		focusLabel = focusLabel,
	}
end

-- Places the 1000-rpm tick labels for a gauge whose full scale is `maxRpm`.
function HudViews.setTicks(view: SpeedCluster, maxRpm: number)
	local scale = math.max(maxRpm, 1000)
	for index, label in view.ticks do
		local rpm = (index - 1) * 1000
		local inside = rpm <= scale
		label.Visible = inside
		if inside then
			label.Position = UDim2.fromScale(rpm / scale, 0)
		end
	end
end

--------------------------------------------------------------------------
-- Ring gauge (the clean HUD style)
--------------------------------------------------------------------------

export type RingGauge = { frame: Frame, gear: TextLabel, speed: TextLabel, unit: TextLabel, rpm: Glyphs.Ring }

HudViews.RING_SIZE = 116
HudViews.RING_SWEEP = 270 -- open at the bottom, where the speed stands

-- One small ring: revs around, gear inside, speed under it.
function HudViews.ringGauge(parent: Instance): RingGauge
	local size = HudViews.RING_SIZE
	local frame = make("Frame", {
		Name = "RingGauge",
		BackgroundColor3 = Color.Black,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(size, size),
		Visible = false,
		Parent = parent,
	})
	Components.corner(frame, size // 2)
	local rpm = Glyphs.ring({
		Name = "Rpm",
		size = size - 8,
		segments = 40,
		thickness = 6,
		startAngle = -HudViews.RING_SWEEP / 2,
		sweep = HudViews.RING_SWEEP,
		length = 8, -- they touch: reads as one line
		square = true,
		color = Color.Text,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Parent = frame,
	})
	local function line(name: string, y: number, height: number, textSize: number): TextLabel
		return Components.onScene({
			Name = name,
			Text = "",
			FontFace = Theme.Font.Number,
			TextSize = textSize,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, y),
			Size = UDim2.fromOffset(size - 24, height),
			Parent = frame,
		})
	end
	local gear = line("Gear", 22, 46, 46)
	local speed = line("Speed", 70, 24, 24)
	local unit = line("Unit", 93, 14, Theme.TextSize.Caption)
	unit.FontFace = Theme.Font.BodyBold
	unit.TextColor3 = Color.TextDim
	return { frame = frame, gear = gear, speed = speed, unit = unit, rpm = rpm }
end

--------------------------------------------------------------------------
-- Money
--------------------------------------------------------------------------

export type MoneyPill = { frame: Frame, credits: TextLabel, gain: TextLabel }

function HudViews.moneyPill(parent: Instance): MoneyPill
	local size = HudLayout.MONEY_SIZE
	local m = HudLayout.MARGIN
	local frame = make("Frame", {
		Name = "Money",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, m, 1, -m),
		Size = UDim2.fromOffset(size.X, size.Y),
		Parent = parent,
	})
	Components.list(frame, {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 14),
	})
	local credits = Components.onScene({
		Name = "Credits",
		Text = "$0",
		FontFace = Theme.Font.Number,
		TextSize = 28,
		TextColor3 = Color.Money,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		LayoutOrder = 1,
		Parent = frame,
	})
	local gain = Components.onScene({
		Name = "Gain",
		Text = "",
		FontFace = Theme.Font.Number,
		TextSize = 20,
		TextColor3 = Color.Money,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		LayoutOrder = 2,
		Visible = false,
		Parent = frame,
	})
	return { frame = frame, credits = credits, gain = gain }
end

return HudViews
