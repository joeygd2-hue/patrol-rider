--!strict
--[[
	HudViews — the driving HUD's widgets, built once and updated through
	small setters that write only on change. HudController owns the data
	plumbing and the update rates; these modules own the look.

		speedCluster(parent)    RPM arc with redline zone, speed digits, unit,
		                        gear letter, transmission tag, Focus bar
		emergencyStrip(parent)  light stage chip + siren tone chip with key glyphs
		statusChip(parent)      unit call sign · status · timer
		locationCluster(parent) green road sign, cross street, heading, district,
		                        speed-limit sign (US rectangle for mph, round for km/h)

	All anchored bottom-right at the 1920 x 1080 reference; nothing reaches the
	centre third of the screen.
]]

local Components = require(script.Parent.Components)
local Glyphs = require(script.Parent.Glyphs)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local HudViews = {}

HudViews.MARGIN = 32
HudViews.CLUSTER_SIZE = Vector2.new(392, 214)
HudViews.LOCATION_SIZE = Vector2.new(330, 112)

--------------------------------------------------------------------------
-- Speed cluster
--------------------------------------------------------------------------

export type SpeedCluster = {
	frame: Frame,
	ring: Glyphs.Ring,
	speed: TextLabel,
	unit: TextLabel,
	gear: TextLabel,
	transmission: TextLabel,
	focus: Components.Bar,
	focusLabel: TextLabel,
}

function HudViews.speedCluster(parent: Instance): SpeedCluster
	local size = HudViews.CLUSTER_SIZE
	local frame = Components.panel({
		Name = "SpeedCluster",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -HudViews.MARGIN, 1, -HudViews.MARGIN),
		Size = UDim2.fromOffset(size.X, size.Y),
		Parent = parent,
	})
	local ring = Glyphs.ring({
		Name = "Rpm",
		size = 196,
		segments = 40,
		thickness = 7,
		startAngle = -130,
		sweep = 260,
		color = Color.Text,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 4),
		Parent = frame,
	})
	local speed = Components.label({
		Name = "Speed",
		Text = "0",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Speed,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -8),
		Size = UDim2.fromOffset(180, 96),
		Parent = ring.frame,
	})
	local unit = Components.label({
		Name = "Unit",
		Text = "MPH",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Units,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 40),
		Size = UDim2.fromOffset(120, 26),
		Parent = ring.frame,
	})

	local side = make("Frame", {
		Name = "Side",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.new(0, 164, 1, -32),
		Parent = frame,
	})
	Components.label({
		Name = "GearCaption",
		Text = "GEAR",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(1, 0, 0, 16),
		Parent = side,
	})
	local gear = Components.label({
		Name = "Gear",
		Text = "N",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Huge,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(0, 12),
		Size = UDim2.new(1, -34, 0, 70),
		Parent = side,
	})
	local transmission = Components.label({
		Name = "Transmission",
		Text = "A",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -28, 0, 56),
		Size = UDim2.fromOffset(28, 20),
		Parent = side,
	})
	local focusLabel = Components.label({
		Name = "FocusCaption",
		Text = "FOCUS",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -14),
		Size = UDim2.new(1, 0, 0, 16),
		Parent = side,
	})
	local focus = Components.bar({
		Name = "Focus",
		color = Color.Accent,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 8),
		Parent = side,
	})
	return {
		frame = frame,
		ring = ring,
		speed = speed,
		unit = unit,
		gear = gear,
		transmission = transmission,
		focus = focus,
		focusLabel = focusLabel,
	}
end

--------------------------------------------------------------------------
-- Emergency strip and status chip (stacked above the cluster)
--------------------------------------------------------------------------

export type EmergencyStrip = {
	frame: Frame,
	lights: Components.Chip,
	siren: Components.Chip,
	lightsKey: TextLabel,
	sirenKey: TextLabel,
}

local function keyed(parent: Instance, order: number, chipText: string, color: Color3): (Components.Chip, TextLabel)
	local holder = make("Frame", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
		LayoutOrder = order,
		Parent = parent,
	})
	Components.list(holder, {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
	})
	local glyph, keyLabel = Components.keyGlyph({ text = "", LayoutOrder = 1, Parent = holder })
	glyph.Name = "Key"
	local chip = Components.chip({ text = chipText, color = color, LayoutOrder = 2, Parent = holder })
	return chip, keyLabel
end

function HudViews.emergencyStrip(parent: Instance): EmergencyStrip
	local frame = make("Frame", {
		Name = "Emergency",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -HudViews.MARGIN, 1, -(HudViews.MARGIN + HudViews.CLUSTER_SIZE.Y + 10)),
		Size = UDim2.fromOffset(HudViews.CLUSTER_SIZE.X, 26),
		Parent = parent,
	})
	Components.list(frame, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 12),
	})
	local lights, lightsKey = keyed(frame, 1, "LIGHTS OFF", Color.TextDim)
	local siren, sirenKey = keyed(frame, 2, "SIREN OFF", Color.TextDim)
	return { frame = frame, lights = lights, siren = siren, lightsKey = lightsKey, sirenKey = sirenKey }
end

export type StatusChip = { frame: Frame, sign: TextLabel, status: Components.Chip, timer: TextLabel }

function HudViews.statusChip(parent: Instance): StatusChip
	local frame = make("Frame", {
		Name = "Status",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -HudViews.MARGIN, 1, -(HudViews.MARGIN + HudViews.CLUSTER_SIZE.Y + 46)),
		Size = UDim2.fromOffset(HudViews.CLUSTER_SIZE.X, 26),
		Parent = parent,
	})
	Components.list(frame, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 8),
	})
	local sign = Components.label({
		Name = "CallSign",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.Text,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
		LayoutOrder = 1,
		Parent = frame,
	})
	Components.textStroke(sign)
	local status = Components.chip({ text = "AVAILABLE", color = Color.Success, LayoutOrder = 2, Parent = frame })
	local timer = Components.label({
		Name = "Timer",
		Text = "0:00",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.TextDim,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
		LayoutOrder = 3,
		Parent = frame,
	})
	Components.textStroke(timer)
	return { frame = frame, sign = sign, status = status, timer = timer }
end

--------------------------------------------------------------------------
-- Location cluster
--------------------------------------------------------------------------

export type LocationCluster = {
	frame: Frame,
	road: TextLabel,
	cross: TextLabel,
	district: TextLabel,
	heading: TextLabel,
	limitUs: Frame,
	limitUsValue: TextLabel,
	limitRound: Frame,
	limitRoundValue: TextLabel,
	limitStroke: UIStroke,
}

function HudViews.locationCluster(parent: Instance): LocationCluster
	local size = HudViews.LOCATION_SIZE
	local frame = make("Frame", {
		Name = "Location",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -(HudViews.MARGIN + HudViews.CLUSTER_SIZE.X + 14), 1, -HudViews.MARGIN),
		Size = UDim2.fromOffset(size.X, size.Y),
		Parent = parent,
	})
	-- green highway sign with the road name
	local sign = make("Frame", {
		Name = "Sign",
		BackgroundColor3 = Color.SignGreen,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -88, 0, 0),
		Size = UDim2.new(1, -88, 0, 54),
		Parent = frame,
	})
	Components.corner(sign, Theme.Radius.s)
	Components.stroke(sign, Color.SignWhite, 0.15, 2)
	local heading = Components.label({
		Name = "Heading",
		Text = "N",
		FontFace = Theme.Font.Sign,
		TextSize = 22,
		TextColor3 = Color.SignGreen,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = Color.SignWhite,
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(38, 34),
		Parent = sign,
	})
	Components.corner(heading, 4)
	local road = Components.label({
		Name = "Road",
		Text = "",
		FontFace = Theme.Font.Sign,
		TextSize = 26,
		TextColor3 = Color.SignWhite,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(54, 0),
		Size = UDim2.new(1, -62, 1, 0),
		Parent = sign,
	})
	local cross = Components.label({
		Name = "Cross",
		Text = "",
		FontFace = Theme.Font.Body,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -88, 0, 60),
		Size = UDim2.new(1, -88, 0, 22),
		Parent = frame,
	})
	Components.textStroke(cross)
	local district = Components.label({
		Name = "District",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -88, 0, 84),
		Size = UDim2.new(1, -88, 0, 18),
		Parent = frame,
	})
	Components.textStroke(district)

	-- US-style rectangular limit sign (mph)
	local limitUs = make("Frame", {
		Name = "LimitUs",
		BackgroundColor3 = Color.SignWhite,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(74, 92),
		Parent = frame,
	})
	Components.corner(limitUs, 6)
	local usStroke = Components.stroke(limitUs, Color.Black, 0, 3)
	Components.label({
		Name = "Caption",
		Text = "SPEED\nLIMIT",
		FontFace = Theme.Font.Sign,
		TextSize = 14,
		TextColor3 = Color.Black,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 0, 32),
		Parent = limitUs,
	})
	local limitUsValue = Components.label({
		Name = "Value",
		Text = "--",
		FontFace = Theme.Font.Sign,
		TextSize = 40,
		TextColor3 = Color.Black,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 40),
		Size = UDim2.new(1, 0, 0, 44),
		Parent = limitUs,
	})
	-- round limit sign (km/h)
	local limitRound = make("Frame", {
		Name = "LimitRound",
		BackgroundColor3 = Color.SignWhite,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -2, 0, 8),
		Size = UDim2.fromOffset(76, 76),
		Visible = false,
		Parent = frame,
	})
	Components.corner(limitRound, 38)
	Components.stroke(limitRound, Color.EmergencyRed, 0, 7)
	local limitRoundValue = Components.label({
		Name = "Value",
		Text = "--",
		FontFace = Theme.Font.Sign,
		TextSize = 32,
		TextColor3 = Color.Black,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = limitRound,
	})
	return {
		frame = frame,
		road = road,
		cross = cross,
		district = district,
		heading = heading,
		limitUs = limitUs,
		limitUsValue = limitUsValue,
		limitRound = limitRound,
		limitRoundValue = limitRoundValue,
		limitStroke = usStroke,
	}
end

return HudViews
