--!strict
--[[
	ModesViews — the Modes page (from the menu and the results card), built
	from the UI kit inside a MenuViews.screenShell:

		page(parent)     a mode list (title, one line, rank-gate chip, best) and
		                 a detail pane: description, rank gate, variants with
		                 bests, the weekly board (top 5) and START / LEAVE
		fill(view, data) writes the current selection, rank and bests into it
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Activities = require(Shared.Config.Activities)
local RankMath = require(Shared.Progression.RankMath)

local Components = require(script.Parent.Components)
local MenuViews = require(script.Parent.MenuViews)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local ModesViews = {}

ModesViews.MODE_ROWS = 6
ModesViews.VARIANT_ROWS = 4
ModesViews.BOARD_ROWS = 5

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

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local function setVisible(item: GuiObject, visible: boolean)
	if item.Visible ~= visible then
		item.Visible = visible
	end
end

--------------------------------------------------------------------------
-- Modes page
--------------------------------------------------------------------------

export type ModeRow = { button: TextButton, title: TextLabel, short: TextLabel, gate: Components.Chip, best: TextLabel }
export type VariantRow = { button: TextButton, title: TextLabel, best: TextLabel }

export type Modes = {
	shell: MenuViews.Shell,
	rows: { ModeRow },
	detailTitle: TextLabel,
	description: TextLabel,
	gate: TextLabel,
	variants: { VariantRow },
	variantText: TextLabel,
	boardTitle: TextLabel,
	board: { TextLabel },
	start: TextButton,
	status: TextLabel,
}

function ModesViews.page(parent: Instance): Modes
	local shell = MenuViews.screenShell(parent, "ModesPage", "MODES")
	local content = shell.content
	local list = make(
		"Frame",
		{ Name = "List", BackgroundTransparency = 1, Size = UDim2.new(0.42, -12, 1, 0), Parent = content }
	)
	Components.list(list, { Padding = UDim.new(0, Theme.Space.s) })
	local rows: { ModeRow } = {}
	for index = 1, ModesViews.MODE_ROWS do
		local button = Components.button({
			Name = "Mode" .. index,
			text = "",
			style = "secondary",
			Size = UDim2.new(1, 0, 0, 72),
			LayoutOrder = index,
			Visible = false,
			Parent = list,
		})
		local layout = button:FindFirstChildOfClass("UIListLayout")
		if layout then
			layout:Destroy()
		end
		Components.padding(button, Theme.Space.l, Theme.Space.s)
		local title = Components.label({
			Name = "ModeTitle",
			FontFace = Theme.Font.DisplayHeavy,
			TextSize = Theme.TextSize.Heading,
			Size = UDim2.new(1, -120, 0, 30),
			Parent = button,
		})
		local short = small(
			"",
			{
				Name = "Short",
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(0, 32),
				Size = UDim2.new(1, -120, 0, 18),
				Parent = button,
			}
		)
		local gate = Components.chip({
			Name = "Gate",
			text = "",
			color = Color.Accent,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Parent = button,
		})
		local best = small(
			"",
			{
				Name = "Best",
				TextColor3 = Color.Gold,
				TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, 32),
				Size = UDim2.fromOffset(120, 18),
				Parent = button,
			}
		)
		rows[index] = { button = button, title = title, short = short, gate = gate, best = best }
	end
	local detail = Components.panel({
		Name = "Detail",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.58, -12, 1, 0),
		Parent = content,
	})
	Components.padding(detail, Theme.Space.xl, Theme.Space.l)
	Components.list(detail, { Padding = UDim.new(0, Theme.Space.s) })
	local detailTitle = Components.label({
		Name = "DetailTitle",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Title,
		Size = UDim2.new(1, 0, 0, 40),
		LayoutOrder = 1,
		Parent = detail,
	})
	local description = Components.label({
		Name = "Description",
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = 2,
		Parent = detail,
	})
	local gate = small("", { Name = "GateText", LayoutOrder = 3, Parent = detail })
	local variants: { VariantRow } = {}
	for index = 1, ModesViews.VARIANT_ROWS do
		local button = Components.button({
			Name = "Variant" .. index,
			text = "",
			style = "ghost",
			Size = UDim2.new(1, 0, 0, 40),
			LayoutOrder = 10 + index,
			Visible = false,
			Parent = detail,
		})
		local layout = button:FindFirstChildOfClass("UIListLayout")
		if layout then
			layout:Destroy()
		end
		Components.padding(button, Theme.Space.l, 0)
		local title = Components.label({
			Name = "VariantTitle",
			FontFace = Theme.Font.BodyBold,
			Size = UDim2.new(1, -120, 1, 0),
			Parent = button,
		})
		local best = Components.label({
			Name = "Best",
			FontFace = Theme.Font.Mono,
			TextSize = Theme.TextSize.Label,
			TextColor3 = Color.Gold,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, 120, 1, 0),
			Parent = button,
		})
		variants[index] = { button = button, title = title, best = best }
	end
	local variantText = small(
		"",
		{
			Name = "VariantText",
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 20,
			Parent = detail,
		}
	)
	local boardTitle = small(
		"WEEKLY BOARD",
		{ Name = "BoardTitle", FontFace = Theme.Font.BodyHeavy, LayoutOrder = 30, Parent = detail }
	)
	local board: { TextLabel } = {}
	for index = 1, ModesViews.BOARD_ROWS do
		board[index] = Components.label({
			Name = "Board" .. index,
			FontFace = Theme.Font.Mono,
			TextSize = Theme.TextSize.Label,
			Size = UDim2.new(1, 0, 0, 20),
			LayoutOrder = 30 + index,
			Parent = detail,
		})
	end
	local start = Components.button({
		Name = "Start",
		text = "START",
		style = "primary",
		key = "",
		Size = UDim2.new(1, 0, 0, 52),
		LayoutOrder = 50,
		Parent = detail,
	})
	local status = small("", { Name = "Status", TextColor3 = Color.Warning, LayoutOrder = 51, Parent = detail })
	return {
		shell = shell,
		rows = rows,
		detailTitle = detailTitle,
		description = description,
		gate = gate,
		variants = variants,
		variantText = variantText,
		boardTitle = boardTitle,
		board = board,
		start = start,
		status = status,
	}
end

export type FillData = {
	modes: { Activities.ModeDef },
	selectedMode: number,
	selectedVariant: number,
	rank: number,
	activeModeId: string?, -- the live activity, if any
	starting: boolean,
	startKey: string, -- binding text for START
	bestFor: (modeId: string, variantId: string?) -> number?,
	format: (scoreKind: string?, value: number?) -> string,
}

-- Writes the list, the selected mode's details and the START state.
function ModesViews.fill(view: Modes, data: FillData)
	for index, row in view.rows do
		local mode = data.modes[index]
		setVisible(row.button, mode ~= nil)
		if mode then
			local locked = data.rank < mode.rankGate
			setText(row.title, string.upper(mode.title))
			setText(row.short, mode.short)
			row.gate.set(
				if locked then "RANK " .. mode.rankGate else "OPEN",
				if locked then Color.TextDim else Color.Success
			)
			local best = data.bestFor(mode.id, nil)
			setText(row.best, if best then "BEST " .. data.format(mode.scoreKind, best) else "")
			row.button.BackgroundColor3 = if index == data.selectedMode then Color.Accent else Color.PanelRaised
			row.title.TextColor3 = if locked then Color.TextDim else Color.Text
		end
	end
	local mode = data.modes[data.selectedMode]
	if not mode then
		return
	end
	local variant = mode.variants[math.clamp(data.selectedVariant, 1, #mode.variants)]
	local locked = data.rank < mode.rankGate
	setText(view.detailTitle, string.upper(mode.title))
	setText(view.description, mode.description)
	setText(
		view.gate,
		if locked
			then string.format("Unlocks at rank %d (%s)", mode.rankGate, RankMath.title(mode.rankGate))
			else "Open to your rank"
	)
	view.gate.TextColor3 = if locked then Color.Warning else Color.Success
	for index, row in view.variants do
		local entry = mode.variants[index]
		setVisible(row.button, entry ~= nil and #mode.variants > 1)
		if entry then
			setText(row.title, entry.title)
			local best = data.bestFor(mode.id, entry.id)
			setText(row.best, if best then data.format(mode.scoreKind, best) else "")
			row.button.BackgroundTransparency = if entry == variant then 0.1 else 0.55
		end
	end
	setText(view.variantText, variant.description)
	local active = data.activeModeId
	local isActive = active == mode.id
	local label = if isActive then "LEAVE ACTIVITY" elseif data.starting then "STARTING..." else "START"
	Components.setButton(view.start, label, data.startKey)
	view.start.Active = not locked and not data.starting and (active == nil or isActive)
	view.start.BackgroundColor3 = if isActive
		then Color.Pursuit
		elseif locked or active then Color.PanelRaised
		else Color.Accent
	if active and not isActive then
		setText(view.status, "Leave your current activity first.")
	elseif not data.starting then
		setText(view.status, "")
	end
end

return ModesViews
