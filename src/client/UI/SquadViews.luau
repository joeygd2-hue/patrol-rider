--!strict
--[[
	SquadViews — the squad screens, from the UI kit:

		page(parent)        the Squad page (MenuViews.screenShell): members with
		                    leader chip, status and JOIN; LEAVE SQUAD; the list of
		                    officers in the server with INVITE
		inviteCard(parent)  a HUD card for an incoming invite: who, ACCEPT /
		                    DECLINE with key glyphs, a draining timer bar
]]

local Components = require(script.Parent.Components)
local HudLayout = require(script.Parent.HudLayout)
local MenuViews = require(script.Parent.MenuViews)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local SquadViews = {}

SquadViews.MEMBER_ROWS = 4
SquadViews.CANDIDATE_ROWS = 8

local function small(text: string, props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		Text = text,
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
	}
	for key, value in props do
		base[key] = value
	end
	return Components.label(base)
end

export type MemberRow = { frame: Frame, name: TextLabel, leader: Components.Chip, status: TextLabel, join: TextButton }
export type CandidateRow = { frame: Frame, name: TextLabel, distance: TextLabel, invite: TextButton }

export type Page = {
	shell: MenuViews.Shell,
	members: { MemberRow },
	empty: TextLabel,
	leave: TextButton,
	candidates: { CandidateRow },
	noCandidates: TextLabel,
	status: TextLabel,
}

local function column(parent: Instance, name: string, x: number, width: number, title: string): Frame
	local frame = Components.panel({
		Name = name,
		Position = UDim2.new(x, if x > 0 then 12 else 0, 0, 0),
		Size = UDim2.new(width, -12, 1, 0),
		Parent = parent,
	})
	Components.padding(frame, Theme.Space.xl, Theme.Space.l)
	Components.list(frame, { Padding = UDim.new(0, Theme.Space.s) })
	small(title, { Name = "Heading", FontFace = Theme.Font.BodyHeavy, LayoutOrder = 0, Parent = frame })
	return frame
end

function SquadViews.page(parent: Instance): Page
	local shell = MenuViews.screenShell(parent, "SquadPage", "SQUAD")
	local left =
		column(shell.content, "Members", 0, 0.5, "YOUR SQUAD  ·  UP TO 4 OFFICERS, +5% PER SQUADMATE ON THE SAME CALL")
	local members: { MemberRow } = {}
	for index = 1, SquadViews.MEMBER_ROWS do
		local frame = make("Frame", {
			Name = "Member" .. index,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 52),
			LayoutOrder = index,
			Visible = false,
			Parent = left,
		})
		local name = Components.label({
			Name = "MemberName",
			FontFace = Theme.Font.BodyHeavy,
			TextSize = Theme.TextSize.Heading,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(1, -230, 0, 28),
			Parent = frame,
		})
		local leader = Components.chip({
			Name = "Leader",
			text = "LEADER",
			color = Color.Gold,
			Position = UDim2.new(1, -224, 0, 2),
			Parent = frame,
		})
		local status = small(
			"",
			{ Name = "Status", Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, -120, 0, 18), Parent = frame }
		)
		local join = Components.button({
			Name = "Join",
			text = "JOIN",
			style = "danger",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(110, 40),
			Visible = false,
			Parent = frame,
		})
		members[index] = { frame = frame, name = name, leader = leader, status = status, join = join }
	end
	local empty = Components.label({
		Name = "Empty",
		Text = "You patrol solo. Invite officers from the list: squads share calls and earn a squad bonus together.",
		TextWrapped = true,
		TextColor3 = Color.TextDim,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = 10,
		Parent = left,
	})
	local leave = Components.button({
		Name = "Leave",
		text = "LEAVE SQUAD",
		style = "ghost",
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = 20,
		Parent = left,
	})
	local right = column(shell.content, "Officers", 0.5, 0.5, "OFFICERS IN THIS SERVER")
	local candidates: { CandidateRow } = {}
	for index = 1, SquadViews.CANDIDATE_ROWS do
		local frame = make("Frame", {
			Name = "Officer" .. index,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 40),
			LayoutOrder = index,
			Visible = false,
			Parent = right,
		})
		local name = Components.label({
			Name = "OfficerName",
			FontFace = Theme.Font.BodyBold,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(1, -250, 1, 0),
			Parent = frame,
		})
		local distance = Components.label({
			Name = "Distance",
			FontFace = Theme.Font.Mono,
			TextSize = Theme.TextSize.Label,
			TextColor3 = Color.TextDim,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.new(1, -244, 0, 0),
			Size = UDim2.new(0, 110, 1, 0),
			Parent = frame,
		})
		local invite = Components.button({
			Name = "Invite",
			text = "INVITE",
			style = "secondary",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(120, 38),
			Parent = frame,
		})
		candidates[index] = { frame = frame, name = name, distance = distance, invite = invite }
	end
	local noCandidates =
		small("No other officers in this server yet.", { Name = "NoCandidates", LayoutOrder = 30, Parent = right })
	local status = small("", { Name = "PageStatus", TextColor3 = Color.Warning, LayoutOrder = 40, Parent = right })
	return {
		shell = shell,
		members = members,
		empty = empty,
		leave = leave,
		candidates = candidates,
		noCandidates = noCandidates,
		status = status,
	}
end

export type InviteCard =
	{ frame: Frame, name: TextLabel, accept: TextButton, decline: TextButton, timer: Components.Bar }

function SquadViews.inviteCard(parent: Instance): InviteCard
	local frame = Components.panel({
		Name = "SquadInvite",
		night = true,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -HudLayout.RIGHT_INSET, 0.62, 0),
		Size = UDim2.fromOffset(340, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = parent,
	})
	local stroke = frame:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = Color.Success
	stroke.Transparency = 0.4
	Components.padding(frame, Theme.Space.l, Theme.Space.m)
	Components.list(frame, { Padding = UDim.new(0, 6) })
	small("SQUAD INVITE", {
		Name = "Caption",
		FontFace = Theme.Font.BodyHeavy,
		TextColor3 = Color.Success,
		LayoutOrder = 1,
		Parent = frame,
	})
	local name = Components.label({
		Name = "From",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Heading,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, 0, 0, 30),
		LayoutOrder = 2,
		Parent = frame,
	})
	local timer = Components.bar({
		Name = "Timer",
		color = Color.Success,
		Size = UDim2.new(1, 0, 0, 4),
		LayoutOrder = 3,
		Parent = frame,
	})
	local buttons = make(
		"Frame",
		{ Name = "Buttons", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 4, Parent = frame }
	)
	Components.list(buttons, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, Theme.Space.s) })
	local accept = Components.button({
		Name = "Accept",
		text = "ACCEPT",
		style = "success",
		Size = UDim2.new(0.5, -4, 1, 0),
		LayoutOrder = 1,
		Parent = buttons,
	})
	local decline = Components.button({
		Name = "Decline",
		text = "DECLINE",
		style = "ghost",
		Size = UDim2.new(0.5, -4, 1, 0),
		LayoutOrder = 2,
		Parent = buttons,
	})
	return { frame = frame, name = name, accept = accept, decline = decline, timer = timer }
end

return SquadViews
