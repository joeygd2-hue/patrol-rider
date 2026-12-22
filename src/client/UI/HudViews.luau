--!strict
--[[
	HudViews — the driving HUD's edge widgets (positions from UI/HudLayout):

		speedCluster(parent)    bottom right: transmission tag, gear, big speed
		                        + unit, segmented rev bar with 1000-rpm ticks and
		                        the redline zone, vertical Focus meter (green)
		moneyPill(parent)       bottom left: credits and the last gain

	The road sign lives in UI/HudLocation, the action tiles in UI/HudActions.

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
HudViews.SPEED_TEXT = 80 -- speed digits: unreadable at a glance -> raise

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
	focus: Components.Bar,
	focusLabel: TextLabel,
}

function HudViews.speedCluster(parent: Instance): SpeedCluster
	local size = HudLayout.CLUSTER_SIZE
	local m = HudLayout.MARGIN
	local frame = Components.panel({
		Name = "SpeedCluster",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -m, 1, -m),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = Theme.Transparency.PanelSoft,
		Parent = parent,
	})
	-- fade the glass out towards the left so the cluster sits on the road, not in a box
	local fill = frame:FindFirstChildOfClass("UIGradient")
	if fill then
		fill.Rotation = 0
		fill.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.7),
			NumberSequenceKeypoint.new(0.35, 0.1),
			NumberSequenceKeypoint.new(1, 0),
		})
	end
	Components.stripe({ Size = UDim2.new(1, -24, 0, 2), Position = UDim2.fromOffset(12, 0), Parent = frame })

	local transmissionBox = make("Frame", {
		Name = "TransmissionBox",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 16),
		Size = UDim2.fromOffset(40, 22),
		Parent = frame,
	})
	Components.corner(transmissionBox, Theme.Radius.xs)
	Components.stroke(transmissionBox, Color.Text, 0.55)
	local transmission = Components.label({
		Name = "Transmission",
		Text = "A",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = transmissionBox,
	})
	Components.caption({
		Name = "GearCaption",
		Text = "GEAR",
		Position = UDim2.fromOffset(64, 16),
		Size = UDim2.fromOffset(60, 22),
		Parent = frame,
	})
	local gear = Components.label({
		Name = "Gear",
		Text = "N",
		FontFace = Theme.Font.Number,
		TextSize = 44,
		Position = UDim2.fromOffset(16, 38),
		Size = UDim2.fromOffset(110, 50),
		Parent = frame,
	})

	local speedRight = 16 + 22 + 62 -- focus lane + unit column
	local speed = Components.label({
		Name = "Speed",
		Text = "0",
		FontFace = Theme.Font.Number,
		TextSize = HudViews.SPEED_TEXT,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -speedRight, 0, 4),
		Size = UDim2.fromOffset(250, 84),
		Parent = frame,
	})
	Components.textStroke(speed, 0.7)
	local unit = Components.label({
		Name = "Unit",
		Text = "MPH",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Units,
		TextColor3 = Color.TextDim,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -(16 + 22), 0, 50),
		Size = UDim2.fromOffset(58, 24),
		Parent = frame,
	})

	local barWidth = size.X - 32 - 30
	local rpm = Glyphs.segments({
		Name = "Rpm",
		width = barWidth,
		height = 16,
		segments = HudViews.RPM_SEGMENTS,
		gap = 2,
		color = Color.Text,
		Position = UDim2.fromOffset(16, 94),
		Parent = frame,
	})
	local tickRow = make("Frame", {
		Name = "RpmTicks",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 114),
		Size = UDim2.fromOffset(barWidth, 16),
		Parent = frame,
	})
	local ticks: { TextLabel } = {}
	for index = 1, HudViews.RPM_TICKS do
		ticks[index] = Components.label({
			Name = "Tick" .. (index - 1),
			Text = tostring(index - 1),
			FontFace = Theme.Font.Mono,
			TextSize = Theme.TextSize.Caption,
			TextColor3 = Color.TextDim,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale((index - 1) / (HudViews.RPM_TICKS - 1), 0),
			Size = UDim2.fromOffset(20, 16),
			Parent = tickRow,
		})
	end

	local focus = Components.bar({
		Name = "Focus",
		vertical = true,
		color = Color.Go,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(12, size.Y - 32),
		radius = 2,
		Parent = frame,
	})
	local focusLabel = Components.caption({
		Name = "FocusCaption",
		Text = "FOCUS",
		TextColor3 = Color.TextFaint,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -36, 0, 46),
		Size = UDim2.fromOffset(60, 14),
		Rotation = -90,
		Parent = frame,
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
-- Money
--------------------------------------------------------------------------

export type MoneyPill = { frame: Frame, credits: TextLabel, gain: TextLabel }

function HudViews.moneyPill(parent: Instance): MoneyPill
	local size = HudLayout.MONEY_SIZE
	local m = HudLayout.MARGIN
	local frame = Components.panel({
		Name = "Money",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, m, 1, -m),
		Size = UDim2.fromOffset(size.X, size.Y),
		radius = Theme.Radius.s,
		Parent = parent,
	})
	local badge = make("Frame", {
		Name = "Badge",
		BackgroundColor3 = Color.Money,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(34, 34),
		Parent = frame,
	})
	Components.corner(badge, Theme.Radius.s)
	Components.label({
		Name = "Sign",
		Text = "$",
		FontFace = Theme.Font.Number,
		TextSize = 24,
		TextColor3 = Color.TextOnLight,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = badge,
	})
	local credits = Components.label({
		Name = "Credits",
		Text = "$0",
		FontFace = Theme.Font.Number,
		TextSize = 30,
		TextColor3 = Color.Money,
		Position = UDim2.fromOffset(52, 0),
		Size = UDim2.new(1, -60, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = frame,
	})
	local gain = Components.label({
		Name = "Gain",
		Text = "",
		FontFace = Theme.Font.Number,
		TextSize = 22,
		TextColor3 = Color.Money,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 52, 0, -2),
		Size = UDim2.new(1, -52, 0, 26),
		Visible = false,
		Parent = frame,
	})
	Components.textStroke(gain, 0.5)
	return { frame = frame, credits = credits, gain = gain }
end

return HudViews
