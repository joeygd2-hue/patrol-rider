--!strict
--[[
	Dropdown — a filter field that opens a list under itself ("ALL BRANDS").

		local brands = Dropdown.build(parent, {
			name = "Brands", all = "ALL BRANDS", options = { "AURELIA", ... },
			position = UDim2.new(), size = UDim2.fromOffset(200, 44),
			changed = function(value) end,   -- nil = everything
		})
		brands.set(nil); brands.get(); brands.close(); brands.isOpen()

	The list opens in the same parent, above its other children. The option
	buttons exist only while the list is open. Works with mouse, touch
	and gamepad (the current value is selected on opening).
]]

local GuiService = game:GetService("GuiService")

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

export type Dropdown = {
	button: TextButton,
	get: () -> string?,
	set: (value: string?) -> (),
	close: () -> (),
	isOpen: () -> boolean,
}
type Options = {
	name: string,
	all: string,
	options: { string },
	changed: (value: string?) -> (),
	position: UDim2,
	size: UDim2,
}

local Dropdown = {}

Dropdown.ROW = 44 -- option height, thumb-sized
Dropdown.ROWS = 7 -- options visible before the list scrolls

-- Builds the field in `parent`; its list opens right below it.
function Dropdown.build(parent: Instance, options: Options): Dropdown
	local value: string? = nil
	local list: ScrollingFrame? = nil
	local button = make("TextButton", {
		Name = options.name,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color.PanelSunken,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Position = options.position,
		Size = options.size,
		Selectable = true,
		AutoLocalize = false,
		Parent = parent,
	})
	Components.corner(button, Theme.Radius.m)
	Components.hover(button, Components.stroke(button, Color.Outline, 0.4, 1.5))
	local label = Components.label({
		Name = "Label",
		Text = options.all,
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Label,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -44, 1, 0),
		Parent = button,
	})
	-- arrow head: two short strokes
	for side = -1, 1, 2 do
		make("Frame", {
			Name = "Arrow",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -20 + side * 4, 0.5, 0),
			Size = UDim2.fromOffset(12, 3),
			Rotation = -side * 45,
			BackgroundColor3 = Color.TextDim,
			BorderSizePixel = 0,
			Parent = button,
		})
	end

	local made = { button = button } :: any
	function made.get(): string?
		return value
	end
	function made.isOpen(): boolean
		return list ~= nil
	end
	function made.close()
		local open = list
		if open then
			list = nil
			open:Destroy()
		end
	end
	function made.set(wanted: string?)
		if wanted == value then
			return
		end
		value = wanted
		label.Text = wanted or options.all
		options.changed(wanted)
	end

	local function open()
		local count = #options.options + 1
		local frame = make("ScrollingFrame", {
			Name = options.name .. "List",
			BackgroundColor3 = Color.PanelSunken,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			Active = true, -- clicks do not reach the cards below
			Position = options.position + UDim2.new(0, 0, 0, options.size.Y.Offset + 6),
			Size = UDim2.new(
				options.size.X.Scale,
				options.size.X.Offset,
				0,
				math.min(count, Dropdown.ROWS) * Dropdown.ROW + 8
			),
			CanvasSize = UDim2.fromOffset(0, count * Dropdown.ROW + 8),
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = 4,
			ZIndex = 30,
		})
		Components.corner(frame, Theme.Radius.m)
		Components.stroke(frame, Color.Outline, 0.2, 1.5)
		local focus: TextButton? = nil
		for index = 1, count do
			local option: string? = if index == 1 then nil else options.options[index - 1]
			local chosen = option == value
			local item = make("TextButton", {
				Name = "Option" .. index,
				Text = option or options.all,
				FontFace = Theme.Font.BodyBold,
				TextSize = Theme.TextSize.Label,
				TextColor3 = if chosen then Color.White else Color.TextDim,
				TextXAlignment = Enum.TextXAlignment.Left,
				AutoButtonColor = false,
				BackgroundColor3 = Color.ProgressDeep,
				BackgroundTransparency = if chosen then 0 else 1,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(4, 4 + (index - 1) * Dropdown.ROW),
				Size = UDim2.new(1, -12, 0, Dropdown.ROW),
				ZIndex = 31,
				AutoLocalize = false,
				Parent = frame,
			})
			Components.corner(item, Theme.Radius.s)
			Components.padding(item, 10, 0)
			item.MouseEnter:Connect(function()
				item.TextColor3 = Color.White
			end)
			item.MouseLeave:Connect(function()
				item.TextColor3 = if chosen then Color.White else Color.TextDim
			end)
			item.Activated:Connect(function()
				made.close()
				made.set(option)
				if GuiService.SelectedObject ~= nil then
					GuiService.SelectedObject = button
				end
			end)
			if chosen then
				focus = item
			end
		end
		frame.Parent = parent
		list = frame
		if GuiService.SelectedObject == button then
			GuiService.SelectedObject = focus
		end
	end
	button.Activated:Connect(function()
		if list then
			made.close()
		else
			open()
		end
	end)
	return made :: Dropdown
end

return Dropdown
