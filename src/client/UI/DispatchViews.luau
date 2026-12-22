--!strict
--[[
	DispatchViews — the dispatch panel's widgets (top-right column):

		transcript(parent)    radio log: pooled rows "DISPATCH: ..." / "YOU: ..."
		offerCard(parent)     12-second call offer: title, code, vehicle, location,
		                      distance, payout, countdown bar, Accept / Decline
		activeCard(parent)    the incident you are attached to
		callsBoard(parent)    MDT-lite calls list with Attach buttons (pooled rows)

	Widgets are built once; DispatchUiController fills them.
]]

local Components = require(script.Parent.Components)
local HudLayout = require(script.Parent.HudLayout)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local DispatchViews = {}

DispatchViews.WIDTH = 440
DispatchViews.MARGIN = 24
DispatchViews.RIGHT = HudLayout.RIGHT_INSET -- clear of the HUD action column on the right edge
DispatchViews.TRANSCRIPT_ROWS = 4
DispatchViews.CALL_ROWS = 6

local function caption(text: string, parent: Instance, order: number?): TextLabel
	return Components.label({
		Name = "Caption",
		Text = text,
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = order or 0,
		Parent = parent,
	})
end

-- The right-hand column every dispatch widget stacks in.
function DispatchViews.column(parent: Instance): Frame
	local column = make("Frame", {
		Name = "DispatchColumn",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -DispatchViews.RIGHT, 0, DispatchViews.MARGIN),
		Size = UDim2.fromOffset(DispatchViews.WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = parent,
	})
	Components.list(
		column,
		{ Padding = UDim.new(0, Theme.Space.s), HorizontalAlignment = Enum.HorizontalAlignment.Right }
	)
	return column
end

--------------------------------------------------------------------------
-- Transcript
--------------------------------------------------------------------------

export type Transcript = { frame: Frame, header: TextLabel, channel: TextLabel, rows: { TextLabel } }

function DispatchViews.transcript(parent: Instance): Transcript
	local frame = Components.panel({
		Name = "Transcript",
		Size = UDim2.fromOffset(DispatchViews.WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		hud = true, -- dark glass: the transcript washed out over a bright sky
		LayoutOrder = 1,
		Parent = parent,
	})
	Components.padding(frame, Theme.Space.m, Theme.Space.s)
	Components.list(frame, { Padding = UDim.new(0, 4) })
	local headerRow = make("Frame", {
		Name = "HeaderRow",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		LayoutOrder = 0,
		Parent = frame,
	})
	local header = Components.label({
		Name = "Header",
		Text = "MHP DISPATCH",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Theme.readable(Color.Accent),
		Size = UDim2.fromScale(0.5, 1),
		Parent = headerRow,
	})
	local channel = Components.label({
		Name = "Channel",
		Text = "CH 1 · MERIDIAN",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.5, 1),
		Parent = headerRow,
	})
	local rows: { TextLabel } = {}
	for index = 1, DispatchViews.TRANSCRIPT_ROWS do
		rows[index] = Components.label({
			Name = "Line" .. index,
			Text = "",
			RichText = true,
			TextWrapped = true,
			TextSize = Theme.TextSize.Label,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Visible = false,
			LayoutOrder = index,
			Parent = frame,
		})
	end
	return { frame = frame, header = header, channel = channel, rows = rows }
end

--------------------------------------------------------------------------
-- Offer card
--------------------------------------------------------------------------

export type OfferCard = {
	frame: Frame,
	title: TextLabel,
	code: Components.Chip,
	vehicle: TextLabel,
	location: TextLabel,
	distance: TextLabel,
	payout: TextLabel,
	countdown: Components.Bar,
	seconds: TextLabel,
	accept: TextButton,
	decline: TextButton,
}

local function infoLine(name: string, parent: Instance, order: number, size: number?, color: Color3?): TextLabel
	return Components.label({
		Name = name,
		Text = "",
		TextSize = size or Theme.TextSize.Label,
		TextColor3 = color or Color.Text,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, 0, 0, (size or Theme.TextSize.Label) + 4),
		LayoutOrder = order,
		Parent = parent,
	})
end

function DispatchViews.offerCard(parent: Instance): OfferCard
	local frame = Components.panel({
		Name = "Offer",
		Size = UDim2.fromOffset(DispatchViews.WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		hud = true,
		Visible = false,
		LayoutOrder = 2,
		Parent = parent,
	})
	local accent = frame:FindFirstChildOfClass("UIStroke") :: UIStroke
	accent.Color = Color.Warning
	accent.Transparency = 0.35
	accent.Thickness = 2
	Components.padding(frame, Theme.Space.l, Theme.Space.m)
	Components.list(frame, { Padding = UDim.new(0, 6) })

	local top = make(
		"Frame",
		{ Name = "Top", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 1, Parent = frame }
	)
	caption("INCOMING CALL", top).Size = UDim2.new(0.6, 0, 1, 0)
	local code = Components.chip({
		text = "CODE 2",
		color = Color.Warning,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Parent = top,
	})
	local title = Components.label({
		Name = "Title",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Heading,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, 0, 0, 30),
		LayoutOrder = 2,
		Parent = frame,
	})
	local vehicle = infoLine("Vehicle", frame, 3)
	local location = infoLine("Location", frame, 4, nil, Color.TextDim)
	local facts = make(
		"Frame",
		{ Name = "Facts", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 5, Parent = frame }
	)
	local distance = Components.label({
		Name = "Distance",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Label,
		Size = UDim2.fromScale(0.5, 1),
		Parent = facts,
	})
	local payout = Components.label({
		Name = "Payout",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.Success,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.5, 1),
		Parent = facts,
	})
	local timer = make(
		"Frame",
		{ Name = "Timer", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14), LayoutOrder = 6, Parent = frame }
	)
	local countdown = Components.bar({
		Name = "Countdown",
		color = Color.Warning,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, -36, 0, 5),
		Parent = timer,
	})
	local seconds = Components.label({
		Name = "Seconds",
		Text = "12",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Theme.readable(Color.Warning),
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(30, 14),
		Parent = timer,
	})
	local buttons = make(
		"Frame",
		{ Name = "Buttons", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 46), LayoutOrder = 7, Parent = frame }
	)
	Components.list(buttons, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalFlex = Enum.UIFlexAlignment.Fill,
		Padding = UDim.new(0, Theme.Space.s),
	})
	local accept = Components.button({
		Name = "Accept",
		text = "ACCEPT",
		style = "success",
		key = "E",
		LayoutOrder = 1,
		Parent = buttons,
	})
	local decline = Components.button({
		Name = "Decline",
		text = "DECLINE",
		style = "ghost",
		key = "X",
		LayoutOrder = 2,
		Parent = buttons,
	})
	return {
		frame = frame,
		title = title,
		code = code,
		vehicle = vehicle,
		location = location,
		distance = distance,
		payout = payout,
		countdown = countdown,
		seconds = seconds,
		accept = accept,
		decline = decline,
	}
end

--------------------------------------------------------------------------
-- Active incident card
--------------------------------------------------------------------------

export type ActiveCard = {
	frame: Frame,
	title: TextLabel,
	phase: Components.Chip,
	vehicle: TextLabel,
	location: TextLabel,
	distance: TextLabel,
	units: TextLabel,
}

function DispatchViews.activeCard(parent: Instance): ActiveCard
	local frame = Components.panel({
		Name = "Active",
		Size = UDim2.fromOffset(DispatchViews.WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		hud = true,
		Visible = false,
		LayoutOrder = 3,
		Parent = parent,
	})
	Components.padding(frame, Theme.Space.m, Theme.Space.s)
	Components.list(frame, { Padding = UDim.new(0, 3) })
	local top = make(
		"Frame",
		{ Name = "Top", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 1, Parent = frame }
	)
	local title = Components.label({
		Name = "Title",
		Text = "",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Body,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, -130, 1, 0),
		Parent = top,
	})
	local phase = Components.chip({
		text = "RESPONDING",
		color = Color.Accent,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Parent = top,
	})
	local vehicle = infoLine("Vehicle", frame, 2)
	local location = infoLine("Location", frame, 3, nil, Color.TextDim)
	local facts = make(
		"Frame",
		{ Name = "Facts", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 4, Parent = frame }
	)
	local distance = Components.label({
		Name = "Distance",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = Theme.TextSize.Label,
		Size = UDim2.fromScale(0.5, 1),
		Parent = facts,
	})
	local units = Components.label({
		Name = "Units",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.5, 1),
		Parent = facts,
	})
	return {
		frame = frame,
		title = title,
		phase = phase,
		vehicle = vehicle,
		location = location,
		distance = distance,
		units = units,
	}
end

--------------------------------------------------------------------------
-- Calls board (MDT-lite)
--------------------------------------------------------------------------

export type CallRow = { frame: Frame, title: TextLabel, detail: TextLabel, phase: Components.Chip, attach: TextButton }
export type CallsBoard = { frame: Frame, empty: TextLabel, rows: { CallRow }, request: TextButton, close: TextButton }

function DispatchViews.callsBoard(parent: Instance): CallsBoard
	local frame = Components.panel({
		Name = "Calls",
		hud = true,
		Size = UDim2.fromOffset(DispatchViews.WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		LayoutOrder = 4,
		Parent = parent,
	})
	Components.padding(frame, Theme.Space.m, Theme.Space.m)
	Components.list(frame, { Padding = UDim.new(0, 6) })
	local top = make(
		"Frame",
		{ Name = "Top", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 0, Parent = frame }
	)
	Components.label({
		Name = "Heading",
		Text = "MDT · ACTIVE CALLS",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Theme.readable(Color.Accent),
		Size = UDim2.fromScale(0.7, 1),
		Parent = top,
	})
	local close = Components.button({
		Name = "Close",
		text = "CLOSE",
		style = "ghost",
		key = "M",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(110, 22),
		Parent = top,
	})
	local empty = Components.label({
		Name = "Empty",
		Text = "No active calls. Patrol, or request a call.",
		TextColor3 = Color.TextDim,
		TextSize = Theme.TextSize.Label,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = 1,
		Parent = frame,
	})
	local rows: { CallRow } = {}
	for index = 1, DispatchViews.CALL_ROWS do
		local row = make("Frame", {
			Name = "Call" .. index,
			BackgroundColor3 = Color.PanelRaised,
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 52),
			Visible = false,
			LayoutOrder = 1 + index,
			Parent = frame,
		})
		Components.corner(row, Theme.Radius.s)
		local title = Components.label({
			Name = "Title",
			Text = "",
			FontFace = Theme.Font.BodyBold,
			TextSize = Theme.TextSize.Label,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(10, 5),
			Size = UDim2.new(1, -200, 0, 20),
			Parent = row,
		})
		local detail = Components.label({
			Name = "Detail",
			Text = "",
			TextSize = Theme.TextSize.Small,
			TextColor3 = Color.TextDim,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(10, 27),
			Size = UDim2.new(1, -200, 0, 18),
			Parent = row,
		})
		local phase = Components.chip({
			text = "",
			color = Color.Accent,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -96, 0.5, 0),
			Parent = row,
		})
		local attach = Components.button({
			Name = "Attach",
			text = "ATTACH",
			style = "primary",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(80, 34),
			Parent = row,
		})
		rows[index] = { frame = row, title = title, detail = detail, phase = phase, attach = attach }
	end
	local request = Components.button({
		Name = "Request",
		text = "REQUEST A CALL",
		style = "secondary",
		Size = UDim2.new(1, 0, 0, 40),
		LayoutOrder = 99,
		Parent = frame,
	})
	return { frame = frame, empty = empty, rows = rows, request = request, close = close }
end

return DispatchViews
