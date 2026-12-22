--!strict
--[[
	LevelSliders — a column of sliders for the garage's sound pages: whole
	steps from -max to +max with a centre mark. Drag the track, tap a spot on
	it, or use the minus and plus buttons (also with a gamepad).

		local column = LevelSliders.build(parent, { width, max, rows = { { id, name, unit, value } } })
		column.changed = function(id, value, final) ... end   -- final on release
		column.set(id, value)
]]

local UserInputService = game:GetService("UserInputService")

local BayKit = require(script.Parent.BayKit)
local Components = require(script.Parent.Parent.Components)
local Theme = require(script.Parent.Parent.Theme)

local make = Components.make
local Color = Theme.Color

export type Row = { id: string, name: string, unit: string, value: number }
export type Column = {
	frame: Frame,
	changed: ((id: string, value: number, final: boolean) -> ())?,
	set: (id: string, value: number) -> (),
	destroy: () -> (),
}

local LevelSliders = {}

LevelSliders.ROW = 104
LevelSliders.BUTTON = 48

-- The step a share (0..1) of the track stands for. Pure.
function LevelSliders.valueAt(share: number, max: number): number
	return math.floor((math.clamp(share, 0, 1) * 2 - 1) * max + 0.5)
end

-- "+3 dB", "0 dB", "-2". Pure.
function LevelSliders.text(value: number, unit: string): string
	return (if value > 0 then "+" else "") .. string.format("%d", value) .. unit
end

function LevelSliders.build(parent: Instance, options: { width: number, max: number, rows: { Row } }): Column
	local width, max, button = options.width, options.max, LevelSliders.BUTTON
	local frame = make("Frame", {
		Name = "Levels",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, #options.rows * LevelSliders.ROW),
	})
	local column = { frame = frame, changed = nil } :: any
	local values: { [string]: number } = {}
	local draws: { [string]: () -> () } = {}
	local dragging: { id: string, track: GuiObject, moved: (x: number, final: boolean) -> () }? = nil
	local links: { RBXScriptConnection } = {}

	local function change(id: string, value: number, final: boolean)
		local clean = math.clamp(value, -max, max)
		local same = values[id] == clean
		values[id] = clean
		draws[id]()
		local callback = column.changed :: ((string, number, boolean) -> ())?
		if callback and (final or not same) then
			callback(id, clean, final)
		end
	end

	for index, row in options.rows do
		local id = row.id
		values[id] = row.value
		local holder = make("Frame", {
			Name = "Level_" .. id,
			BackgroundColor3 = BayKit.Color.Cell,
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, (index - 1) * LevelSliders.ROW),
			Size = UDim2.fromOffset(width, LevelSliders.ROW - 8),
			Parent = frame,
		})
		Components.corner(holder, Theme.Radius.s)
		BayKit.label({
			Name = "Name",
			Text = string.upper(row.name),
			TextSize = 18,
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(0.65, -12, 0, 26),
			Parent = holder,
		})
		local shown = BayKit.label({
			Name = "Value",
			TextSize = 20,
			TextColor3 = BayKit.Color.Price,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 6),
			Size = UDim2.new(0.35, 0, 0, 26),
			Parent = holder,
		})
		for _, side in { -1, 1 } do
			local step = Components.button({
				Name = if side < 0 then "Less" else "More",
				style = "secondary",
				text = if side < 0 then "-" else "+",
				Position = if side < 0
					then UDim2.new(0, 8, 1, -button - 6)
					else UDim2.new(1, -button - 8, 1, -button - 6),
				Size = UDim2.fromOffset(button, button),
				Parent = holder,
			})
			step.Activated:Connect(function()
				change(id, values[id] + side, true)
			end)
		end
		local track = make("TextButton", {
			Name = "Track",
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Selectable = false,
			Position = UDim2.new(0, button + 26, 1, -button - 6),
			Size = UDim2.new(1, -2 * (button + 26), 0, button),
			Parent = holder,
		})
		local function bar(name: string, height: number, color: Color3, z: number): Frame
			return make("Frame", {
				Name = name,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.new(1, 0, 0, height),
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				ZIndex = z,
				Parent = track,
			})
		end
		bar("Rail", 6, BayKit.Color.Header, 1)
		local fill = bar("Fill", 6, BayKit.Color.Price, 2)
		local mark = bar("Centre", 16, Color.TextDim, 2)
		mark.Position, mark.Size = UDim2.new(0.5, -1, 0.5, 0), UDim2.fromOffset(2, 16)
		local knob = bar("Knob", 28, Color.White, 3)
		knob.AnchorPoint, knob.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(12, 28)
		Components.corner(knob, Theme.Radius.s)
		draws[id] = function()
			local share = (values[id] / max + 1) / 2
			knob.Position = UDim2.fromScale(share, 0.5)
			fill.Position = UDim2.fromScale(math.min(share, 0.5), 0.5)
			fill.Size = UDim2.new(math.abs(share - 0.5), 0, 0, 6)
			shown.Text = LevelSliders.text(values[id], row.unit)
		end
		draws[id]()
		local began = track.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
				return
			end
			local function moved(x: number, final: boolean)
				local extent = track.AbsoluteSize.X
				if extent > 0 then
					change(id, LevelSliders.valueAt((x - track.AbsolutePosition.X) / extent, max), final)
				end
			end
			dragging = { id = id, track = track, moved = moved }
			moved(input.Position.X, false)
		end)
		table.insert(links, began)
	end
	local moved = UserInputService.InputChanged:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if dragging and (kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch) then
			dragging.moved(input.Position.X, false)
		end
	end)
	table.insert(links, moved)
	local ended = UserInputService.InputEnded:Connect(function(input: InputObject)
		local kind = input.UserInputType
		local held = dragging
		if held and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
			dragging = nil
			held.moved(input.Position.X, true)
		end
	end)
	table.insert(links, ended)

	function column.set(id: string, value: number)
		if draws[id] and not dragging then
			values[id] = value
			draws[id]()
		end
	end
	function column.destroy()
		for _, link in links do
			link:Disconnect()
		end
		frame:Destroy()
	end
	frame.Parent = parent
	return column :: Column
end

return LevelSliders
