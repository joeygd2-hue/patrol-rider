--!strict
--[[
	CareerView — the career file page (inside a MenuViews shell):

		rank ladder     the twelve ranks with XP thresholds, current rank lit,
		                progress to the next rank
		service record  career stats (arrests, stops, pursuits escaped, miles,
		                top speed, hours on duty, ...), Conduct
		daily           today's challenges with progress bars and CLAIM buttons
		commendations   every achievement, unlocked ones in gold (hidden ones
		                stay "???" until unlocked)

	Built once; `update(profile)` rewrites texts. `claim` buttons are exposed
	so the controller can wire ClaimDaily.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Achievements = require(Shared.Config.Achievements)
local DailyChallenges = require(Shared.Config.DailyChallenges)
local Ranks = require(Shared.Config.Ranks)
local RankMath = require(Shared.Progression.RankMath)
local Types = require(Shared.Types)
local Units = require(Shared.Core.Units)

local Components = require(script.Parent.Components)
local Format = require(script.Parent.Format)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local CareerView = {}

CareerView.DAILY_ROWS = 4

-- Stats shown in the service record: { key, label, formatter }.
CareerView.STATS = {
	{ key = "arrest", label = "Arrests" },
	{ key = "clean_arrest", label = "Clean arrests" },
	{ key = "stop", label = "Traffic stops" },
	{ key = "speeder_verified", label = "Speeders verified" },
	{ key = "stolen_recovered", label = "Stolen cars recovered" },
	{ key = "assist", label = "Assists" },
	{ key = "call_closed", label = "Calls closed" },
	{ key = "escape", label = "Suspects escaped" },
	{ key = "close_pass", label = "Precision passes" },
	{ key = "distance", label = "Distance", kind = "distance" },
	{ key = "top_speed", label = "Top speed", kind = "speed" },
	{ key = "time_on_duty", label = "Time on duty", kind = "hours" },
} :: { { key: string, label: string, kind: string? } }

-- Display text for one stat value. Pure.
function CareerView.statText(kind: string?, value: number, unit: Format.SpeedUnit): string
	if kind == "distance" then
		local meters = Units.studsToMeters(value)
		if unit == "kph" then
			return string.format("%.1f km", meters / 1000)
		end
		return string.format("%.1f mi", meters / 1609.344)
	elseif kind == "speed" then
		return Format.speed(value, unit) .. " " .. Format.unitLabel(unit)
	elseif kind == "hours" then
		return string.format("%.1f h", value / 3600)
	end
	return Format.thousands(value)
end

export type DailyRow = {
	frame: Frame,
	title: TextLabel,
	reward: TextLabel,
	bar: Components.Bar,
	progress: TextLabel,
	claim: TextButton,
}
export type View = {
	ladder: { Frame },
	progress: Components.Bar,
	progressText: TextLabel,
	stats: { TextLabel },
	conduct: TextLabel,
	daily: { DailyRow },
	streak: TextLabel,
	achievements: { [string]: Frame },
	update: (profile: Types.PublicProfile, unit: Format.SpeedUnit) -> (),
}

local function heading(text: string, parent: Instance, order: number?): TextLabel
	return Components.label({
		Name = "Heading",
		Text = text,
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.Accent,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = order or 0,
		Parent = parent,
	})
end

local function column(parent: Instance, name: string, x: number, width: number): Frame
	local frame = make("Frame", {
		Name = name,
		BackgroundTransparency = 1,
		Position = UDim2.new(x, 0, 0, 0),
		Size = UDim2.new(width, -16, 1, 0),
		Parent = parent,
	})
	Components.list(frame, { Padding = UDim.new(0, 6) })
	return frame
end

function CareerView.build(parent: Instance): View
	-- rank ladder
	local left = column(parent, "Ladder", 0, 0.26)
	heading("RANK", left)
	local ladder: { Frame } = {}
	for index, rank in Ranks.list do
		local row = make("Frame", {
			Name = "Rank" .. index,
			BackgroundColor3 = Color.PanelRaised,
			BackgroundTransparency = 0.6,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 30),
			LayoutOrder = index,
			Parent = left,
		})
		Components.corner(row, Theme.Radius.s)
		Components.label({
			Name = "Title",
			Text = string.format("%02d  %s", index, string.upper(rank.title)),
			FontFace = Theme.Font.BodyBold,
			TextSize = Theme.TextSize.Small,
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(1, -110, 1, 0),
			Parent = row,
		})
		Components.label({
			Name = "Xp",
			Text = Format.thousands(rank.xp) .. " XP",
			FontFace = Theme.Font.Mono,
			TextSize = 12,
			TextColor3 = Color.TextDim,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 0),
			Size = UDim2.fromOffset(100, 30),
			Parent = row,
		})
		ladder[index] = row
	end
	local progressText = Components.label({
		Name = "ProgressText",
		Text = "",
		FontFace = Theme.Font.Mono,
		TextSize = 12,
		TextColor3 = Color.TextDim,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 50,
		Parent = left,
	})
	local progress = Components.bar({
		Name = "Progress",
		color = Color.Gold,
		Size = UDim2.new(1, 0, 0, 6),
		LayoutOrder = 51,
		Parent = left,
	})

	-- service record
	local middle = column(parent, "Record", 0.26, 0.26)
	heading("SERVICE RECORD", middle)
	local stats: { TextLabel } = {}
	for index, stat in CareerView.STATS do
		local row = make(
			"Frame",
			{
				Name = stat.key,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 24),
				LayoutOrder = index,
				Parent = middle,
			}
		)
		Components.label({
			Name = "Label",
			Text = stat.label,
			TextSize = Theme.TextSize.Label,
			TextColor3 = Color.TextDim,
			Size = UDim2.fromScale(0.62, 1),
			Parent = row,
		})
		stats[index] = Components.label({
			Name = "Value",
			Text = "0",
			FontFace = Theme.Font.Mono,
			TextSize = Theme.TextSize.Label,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromScale(0.38, 1),
			Parent = row,
		})
	end
	local conduct = Components.label({
		Name = "Conduct",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.Success,
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = 60,
		Parent = middle,
	})

	-- daily challenges and commendations
	local right = column(parent, "Right", 0.52, 0.48)
	heading("TODAY'S ORDERS", right, 1)
	local streak = Components.label({
		Name = "Streak",
		Text = "",
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.TextDim,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 2,
		Parent = right,
	})
	local daily: { DailyRow } = {}
	for index = 1, CareerView.DAILY_ROWS do
		local row = make("Frame", {
			Name = "Daily" .. index,
			BackgroundColor3 = Color.PanelRaised,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 58),
			LayoutOrder = 2 + index,
			Visible = false,
			Parent = right,
		})
		Components.corner(row, Theme.Radius.s)
		local title = Components.label({
			Name = "Title",
			Text = "",
			FontFace = Theme.Font.BodyBold,
			TextSize = Theme.TextSize.Label,
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(1, -150, 0, 20),
			Parent = row,
		})
		local reward = Components.label({
			Name = "Reward",
			Text = "",
			TextSize = 12,
			TextColor3 = Color.Success,
			Position = UDim2.fromOffset(12, 26),
			Size = UDim2.new(1, -150, 0, 14),
			Parent = row,
		})
		local bar = Components.bar({
			Name = "Bar",
			color = Color.Accent,
			Position = UDim2.new(0, 12, 1, -12),
			Size = UDim2.new(1, -150, 0, 4),
			Parent = row,
		})
		local progressLabel = Components.label({
			Name = "Progress",
			Text = "",
			FontFace = Theme.Font.Mono,
			TextSize = 12,
			TextColor3 = Color.TextDim,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -124, 0, 6),
			Size = UDim2.fromOffset(80, 20),
			Parent = row,
		})
		local claim = Components.button({
			Name = "Claim",
			text = "CLAIM",
			style = "success",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(104, 38),
			Parent = row,
		})
		daily[index] =
			{ frame = row, title = title, reward = reward, bar = bar, progress = progressLabel, claim = claim }
	end
	heading("COMMENDATIONS", right, 20)
	local scroll = make("ScrollingFrame", {
		Name = "Commendations",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 300),
		CanvasSize = UDim2.fromScale(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		LayoutOrder = 21,
		Parent = right,
	})
	make("UIGridLayout", {
		CellSize = UDim2.new(0.5, -6, 0, 54),
		CellPadding = UDim2.fromOffset(6, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = scroll,
	})
	local achievements: { [string]: Frame } = {}
	for index, def in Achievements.list do
		local tile = make("Frame", {
			Name = def.id,
			BackgroundColor3 = Color.PanelRaised,
			BackgroundTransparency = 0.5,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Parent = scroll,
		})
		Components.corner(tile, Theme.Radius.s)
		Components.label({
			Name = "Name",
			Text = "",
			FontFace = Theme.Font.BodyBold,
			TextSize = Theme.TextSize.Small,
			Position = UDim2.fromOffset(10, 6),
			Size = UDim2.new(1, -20, 0, 18),
			Parent = tile,
		})
		Components.label({
			Name = "Description",
			Text = "",
			TextSize = 12,
			TextColor3 = Color.TextDim,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(10, 26),
			Size = UDim2.new(1, -20, 0, 18),
			Parent = tile,
		})
		achievements[def.id] = tile
	end

	local view: View
	local function update(profile: Types.PublicProfile, unit: Format.SpeedUnit)
		for index, row in ladder do
			local current = index == profile.rank
			local reached = index <= profile.rank
			row.BackgroundColor3 = if current then Color.Gold else Color.PanelRaised
			row.BackgroundTransparency = if current then 0.7 else if reached then 0.55 else 0.8
			local title = row:FindFirstChild("Title") :: TextLabel
			title.TextColor3 = if reached then Color.Text else Color.TextFaint
		end
		local nextXp = profile.xpForNextRank
		if nextXp > 0 then
			progress.set(profile.xpIntoRank / nextXp)
			progressText.Text = string.format(
				"%s / %s XP TO %s",
				Format.thousands(profile.xpIntoRank),
				Format.thousands(nextXp),
				string.upper(RankMath.title(profile.rank + 1))
			)
		else
			progress.set(1)
			progressText.Text = "TOP RANK"
				.. (if profile.prestige > 0 then string.format("  ·  PRESTIGE %d", profile.prestige) else "")
		end
		for index, stat in CareerView.STATS do
			local value = profile.stats[stat.key] or 0
			local text = CareerView.statText(stat.kind, value, unit)
			if stats[index].Text ~= text then
				stats[index].Text = text
			end
		end
		conduct.Text = string.format("CONDUCT  %d / 100", math.floor(profile.conduct + 0.5))
		conduct.TextColor3 = if profile.conduct >= 70
			then Color.Success
			elseif profile.conduct >= 40 then Color.Warning
			else Color.Pursuit
		streak.Text = if profile.daily.streak > 0
			then string.format(
				"Duty streak: %d day%s",
				profile.daily.streak,
				if profile.daily.streak == 1 then "" else "s"
			)
			else ""
		for index, row in daily do
			local challenge = profile.daily.challenges[index]
			row.frame.Visible = challenge ~= nil
			if challenge then
				row.title.Text = DailyChallenges.describe(challenge.id, challenge.goal)
				row.reward.Text = Format.plusCredits(challenge.rewardCredits)
					.. "  "
					.. Format.plusXp(challenge.rewardXp)
				local fraction = if challenge.goal > 0 then challenge.progress / challenge.goal else 0
				row.bar.set(fraction, if fraction >= 1 then Color.Success else Color.Accent)
				row.progress.Text = string.format(
					"%s / %s",
					Format.thousands(math.min(challenge.progress, challenge.goal)),
					Format.thousands(challenge.goal)
				)
				local done = challenge.progress >= challenge.goal
				row.claim.Visible = done and not challenge.claimed
				row.progress.Visible = not (done and not challenge.claimed)
				if challenge.claimed then
					row.progress.Text = "CLAIMED"
				end
			end
		end
		for _, def in Achievements.list do
			local tile = achievements[def.id]
			local unlocked = profile.achievements[def.id] ~= nil
			local name = tile:FindFirstChild("Name") :: TextLabel
			local description = tile:FindFirstChild("Description") :: TextLabel
			name.Text = if unlocked or not def.hidden then string.upper(def.name) else "???"
			name.TextColor3 = if unlocked then Color.Gold else Color.TextDim
			description.Text = if unlocked or not def.hidden then def.description else "Hidden commendation"
			tile.BackgroundTransparency = if unlocked then 0.3 else 0.65
		end
	end
	view = {
		ladder = ladder,
		progress = progress,
		progressText = progressText,
		stats = stats,
		conduct = conduct,
		daily = daily,
		streak = streak,
		achievements = achievements,
		update = update,
	}
	return view
end

return CareerView
