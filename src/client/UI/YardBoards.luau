--!strict
--[[
	YardBoards — what is written on the leaderboards in the yard, and the glow
	and label of the areas that start a mode. Views only; the data comes from
	Controllers/YardController.

		YardBoards.board(panel): Board            builds the SurfaceGui on the panel's back
		YardBoards.fill(board, rows, own, rank)   writes entries (nil rows: not loaded yet)
		YardBoards.zone(area): Zone               four glowing sides and a title above
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared").Types)

local Components = require(script.Parent.Components)
local Format = require(script.Parent.Format)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local YardBoards = {}

YardBoards.ROWS = 10
YardBoards.PIXELS_PER_STUD = 32
YardBoards.MAX_DISTANCE = 420 -- studs: beyond it the boards are not drawn

-- First, second and third place; the others are plain.
local MEDALS = { Color3.fromRGB(255, 200, 64), Color3.fromRGB(206, 214, 226), Color3.fromRGB(222, 142, 82) }

export type Row = { frame: Frame, place: TextLabel, name: TextLabel, value: TextLabel }
export type Board = {
	gui: SurfaceGui,
	rows: { Row },
	note: TextLabel, -- "LOADING", "NOBODY YET"
	own: TextLabel,
	scoreKind: string,
}
export type Zone = { gui: BillboardGui, title: TextLabel, detail: TextLabel }

local function text(parent: Instance, name: string, props: { [string]: any }): TextLabel
	props.Name = name
	props.BackgroundTransparency = 1
	props.TextTruncate = Enum.TextTruncate.AtEnd
	props.Parent = parent
	return make("TextLabel", props)
end

function YardBoards.board(panel: BasePart): Board
	local unit = tostring(panel:GetAttribute("Unit") or "")
	local gui = make("SurfaceGui", {
		Name = "BoardGui",
		Face = Enum.NormalId.Back,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = YardBoards.PIXELS_PER_STUD,
		LightInfluence = 0,
		Brightness = 1.4,
		MaxDistance = YardBoards.MAX_DISTANCE,
		ClipsDescendants = true,
		Parent = panel,
	})
	local root = make("Frame", {
		Name = "Root",
		BackgroundColor3 = Color.PanelSunken,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 28),
		PaddingRight = UDim.new(0, 28),
		PaddingTop = UDim.new(0, 14),
		PaddingBottom = UDim.new(0, 12),
		Parent = root,
	})
	text(root, "Title", {
		Text = tostring(panel:GetAttribute("Title") or ""),
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = 58,
		TextColor3 = Color.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -200, 0, 58),
	})
	text(root, "Period", {
		Text = "THIS WEEK",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = 28,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 18),
		Size = UDim2.fromOffset(200, 32),
	})
	local function heading(name: string, label: string, x: number, width: UDim, right: boolean?)
		text(root, name, {
			Text = label,
			FontFace = Theme.Font.HeadingHeavy,
			TextSize = 20,
			TextColor3 = Color.TextDim,
			TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
			AnchorPoint = Vector2.new(if right then 1 else 0, 0),
			Position = if right then UDim2.new(1, -14, 0, 68) else UDim2.fromOffset(x, 68),
			Size = UDim2.new(width.Scale, width.Offset, 0, 22),
		})
	end
	heading("HeadPlace", "#", 14, UDim.new(0, 60))
	heading("HeadName", "OFFICER", 86, UDim.new(0, 400))
	heading("HeadValue", unit, 0, UDim.new(0, 260), true)

	local rows: { Row } = {}
	for index = 1, YardBoards.ROWS do
		local frame = make("Frame", {
			Name = "Row" .. index,
			BackgroundColor3 = if MEDALS[index] then MEDALS[index]:Lerp(Color.Panel, 0.78) else Color.Panel,
			BackgroundTransparency = if index > 3 and index % 2 == 1 then 1 else 0,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 94 + (index - 1) * 37),
			Size = UDim2.new(1, 0, 0, 35),
			Visible = false,
			Parent = root,
		})
		local tint = MEDALS[index] or Color.Text
		local row = {
			frame = frame,
			place = text(frame, "Place", {
				Text = tostring(index),
				FontFace = Theme.Font.Number,
				TextSize = 28,
				TextColor3 = tint,
				TextXAlignment = Enum.TextXAlignment.Left,
				Position = UDim2.fromOffset(14, 0),
				Size = UDim2.new(0, 60, 1, 0),
			}),
			name = text(frame, "PlayerName", {
				Text = "",
				FontFace = Theme.Font.Number,
				TextSize = 28,
				TextColor3 = tint,
				TextXAlignment = Enum.TextXAlignment.Left,
				Position = UDim2.fromOffset(86, 0),
				Size = UDim2.new(1, -360, 1, 0),
			}),
			value = text(frame, "Value", {
				Text = "",
				FontFace = Theme.Font.Number,
				TextSize = 28,
				TextColor3 = tint,
				TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -14, 0, 0),
				Size = UDim2.new(0, 260, 1, 0),
			}),
		}
		rows[index] = row
	end
	local note = text(root, "Note", {
		Text = "LOADING",
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = 34,
		TextColor3 = Color.TextDim,
		Position = UDim2.fromOffset(0, 210),
		Size = UDim2.new(1, 0, 0, 80),
	})
	local own = text(root, "Own", {
		Text = "",
		FontFace = Theme.Font.Number,
		TextSize = 24,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, 0),
		Size = UDim2.new(1, -28, 0, 28),
	})
	return {
		gui = gui,
		rows = rows,
		note = note,
		own = own,
		scoreKind = if unit == "TIME" then "time" else "points",
	}
end

function YardBoards.value(board: Board, value: number): string
	if board.scoreKind == "time" then
		local tenths = math.floor(value * 10 + 0.5)
		return string.format("%d:%02d.%d", tenths // 600, (tenths // 10) % 60, tenths % 10)
	end
	return Format.thousands(value)
end

-- `entries` nil: the board could not be read (what is shown stays). `userId`
-- marks the player's own line; `ownRank` is their place in the list.
function YardBoards.fill(board: Board, entries: { Types.LeaderboardEntry }?, userId: number, ownRank: number?)
	if not entries then
		if board.note.Text == "LOADING" then
			board.note.Text = "BOARD NOT AVAILABLE RIGHT NOW"
		end
		return
	end
	local mine: Types.LeaderboardEntry? = nil
	for _, entry in entries do
		if entry.userId == userId then
			mine = entry
		end
	end
	for index, row in board.rows do
		local entry = entries[index]
		row.frame.Visible = entry ~= nil
		if entry then
			row.place.Text = tostring(entry.rank)
			row.name.Text = entry.name
			row.value.Text = YardBoards.value(board, entry.value)
			local plain = MEDALS[index] or Color.Text
			row.name.TextColor3 = if entry == mine then Color.Go else plain
		end
	end
	board.note.Visible = #entries == 0
	board.note.Text = "NOBODY YET THIS WEEK. BE THE FIRST."
	board.own.Text = if mine
		then string.format("YOU  #%d   %s", ownRank or mine.rank, YardBoards.value(board, mine.value))
		else ""
end

function YardBoards.zone(area: BasePart): Zone
	local color = area.Color
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		local gui = make("SurfaceGui", {
			Name = "Glow" .. face.Name,
			Face = face,
			SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
			PixelsPerStud = 4,
			LightInfluence = 0,
			Brightness = 1.2,
			MaxDistance = 600,
			Parent = area,
		})
		local fill = make("Frame", {
			Name = "Fill",
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			Parent = gui,
		})
		make("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.55, 0.86),
				NumberSequenceKeypoint.new(1, 0.35),
			}),
			Parent = fill,
		})
	end
	local gui = make("BillboardGui", {
		Name = "ZoneLabel",
		Size = UDim2.new(26, 0, 6, 0),
		StudsOffsetWorldSpace = Vector3.new(0, 9, 0),
		LightInfluence = 0,
		MaxDistance = 600,
		Parent = area,
	})
	local function line(name: string, value: string, y: number, height: number, tint: Color3): TextLabel
		local label = text(gui, name, {
			Text = value,
			FontFace = Theme.Font.HeadingHeavy,
			TextScaled = true,
			TextColor3 = tint,
			Position = UDim2.fromScale(0, y),
			Size = UDim2.fromScale(1, height),
		})
		Components.stroke(label, Color.Scrim, 0.35, 1.5).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		return label
	end
	return {
		gui = gui,
		title = line("ZoneTitle", tostring(area:GetAttribute("Title") or ""), 0, 0.6, Color.White),
		detail = line("ZoneDetail", "STOP HERE TO START", 0.62, 0.36, color:Lerp(Color.White, 0.35)),
	}
end

return YardBoards
