--!strict
--[[
	ControlsView — the CONTROLS page of the menu: every action with its
	keyboard key and gamepad button, in four groups. The keys come from
	InputController.BINDINGS through the `text` function the menu passes in,
	so the page cannot go out of date; a spec checks no action is missing.

		local view = ControlsView.build(content, InputController.describe)
		view.rows.Horn.keyboard.Text
]]

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

export type Describe = (action: string, device: string) -> string
export type Row = { frame: Frame, keyboard: TextLabel, gamepad: TextLabel }
export type View = { rows: { [string]: Row } }

local ControlsView = {}

ControlsView.ROW_HEIGHT = 40 -- page overflows -> lower; hard to read -> raise
ControlsView.HEADING_HEIGHT = 38
ControlsView.GAP = 4
ControlsView.KEY_WIDTH = 132 -- each of the two key columns

-- Column, heading, { action, what it does }. Drive* are the axes, not actions.
ControlsView.GROUPS = {
	{
		column = 1,
		title = "DRIVING",
		rows = {
			{ "DriveThrottle", "Accelerate" },
			{ "DriveBrake", "Brake, reverse" },
			{ "DriveSteer", "Steer" },
			{ "DriveHandbrake", "Handbrake" },
			{ "Boost", "Boost (hold)" },
			{ "ShiftUp", "Shift up" },
			{ "ShiftDown", "Shift down" },
			{ "Traction", "Traction control on or off" },
			{ "Recover", "Put the car back on the road" },
			{ "ExitVehicle", "Get out" },
		},
	},
	{
		column = 1,
		title = "VIEW AND MENU",
		rows = {
			{ "CameraCycle", "Change camera" },
			{ "LookBack", "Look back (hold)" },
			{ "Map", "Map" },
			{ "ScreenNext", "Next page on the car's screen" },
			{ "Menu", "Menu" },
		},
	},
	{
		column = 2,
		title = "LIGHTS AND SIREN",
		rows = {
			{ "LightsUp", "Emergency lights up" },
			{ "LightsDown", "Emergency lights down" },
			{ "SirenCycle", "Siren" },
			{ "Horn", "Horn (hold)" },
			{ "SignalLeft", "Turn signal left" },
			{ "SignalRight", "Turn signal right" },
			{ "Hazard", "Hazard lights" },
		},
	},
	{
		column = 2,
		title = "PATROL",
		rows = {
			{ "RadarLock", "Lock radar speed" },
			{ "RadarAntenna", "Radar front or rear" },
			{ "Respond", "Take the call" },
			{ "Decline", "Turn the call down" },
			{ "Gadget1", "Pulse" },
			{ "Gadget2", "Tracking dart" },
			{ "Secure", "Make the arrest" },
		},
	},
}

local function keycap(parent: Instance, name: string, text: string, x: number): TextLabel
	local bound = text ~= ""
	local cap = make("Frame", {
		Name = name,
		BackgroundColor3 = Color.Key,
		BackgroundTransparency = if bound then 0 else 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -x, 0.5, 0),
		Size = UDim2.fromOffset(ControlsView.KEY_WIDTH - 12, 28),
		Parent = parent,
	})
	Components.corner(cap, Theme.Radius.s)
	return Components.label({
		Name = "Text",
		Text = if bound then string.upper(text) else "-",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Small,
		TextColor3 = if bound then Color.White else Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = cap,
	})
end

local function heading(parent: Instance, text: string, order: number)
	local bar = make("Frame", {
		Name = "Heading_" .. text,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, ControlsView.HEADING_HEIGHT),
		LayoutOrder = order,
		Parent = parent,
	})
	Components.label({
		Name = "Title",
		Text = text,
		FontFace = Theme.Font.HeadingHeavy,
		TextSize = Theme.TextSize.Label,
		TextColor3 = Theme.readable(Color.Progress),
		TextYAlignment = Enum.TextYAlignment.Bottom,
		Size = UDim2.new(1, -2 * ControlsView.KEY_WIDTH, 1, -4),
		Parent = bar,
	})
	for index, caption in { "GAMEPAD", "KEYBOARD" } do
		Components.label({
			Name = caption,
			Text = caption,
			FontFace = Theme.Font.BodyBold,
			TextSize = Theme.TextSize.Caption,
			TextColor3 = Color.TextDim,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Bottom,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -(index - 1) * ControlsView.KEY_WIDTH - 12, 0, 0),
			Size = UDim2.new(0, ControlsView.KEY_WIDTH - 12, 1, -4),
			Parent = bar,
		})
	end
end

function ControlsView.build(parent: Instance, describe: Describe): View
	local columns: { Frame } = {}
	for index = 1, 2 do
		columns[index] = make("Frame", {
			Name = "Column" .. index,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(index - 1, 0),
			Position = UDim2.fromScale(index - 1, 0),
			Size = UDim2.new(0.5, -16, 1, -34),
			Parent = parent,
		})
		Components.list(columns[index], { Padding = UDim.new(0, ControlsView.GAP) })
	end
	local rows: { [string]: Row } = {}
	for groupIndex, group in ControlsView.GROUPS do
		local column = columns[group.column]
		heading(column, group.title, groupIndex * 100)
		for index, entry in group.rows do
			local action, words = entry[1], entry[2]
			local frame = make("Frame", {
				Name = action,
				BackgroundColor3 = Color.PanelRaised,
				BackgroundTransparency = 0.35,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, ControlsView.ROW_HEIGHT),
				LayoutOrder = groupIndex * 100 + index,
				Parent = column,
			})
			Components.corner(frame, Theme.Radius.s)
			Components.label({
				Name = "Label",
				Text = words,
				FontFace = Theme.Font.BodyBold,
				TextSize = Theme.TextSize.Label,
				Position = UDim2.fromOffset(16, 0),
				Size = UDim2.new(1, -2 * ControlsView.KEY_WIDTH - 24, 1, 0),
				Parent = frame,
			})
			rows[action] = {
				frame = frame,
				keyboard = keycap(frame, "Keyboard", describe(action, "keyboard"), 12 + ControlsView.KEY_WIDTH),
				gamepad = keycap(frame, "Gamepad", describe(action, "gamepad"), 12),
			}
		end
	end
	Components.label({
		Name = "Touch",
		Text = "Phone and tablet: steer on the left, pedals and buttons on the right.",
		FontFace = Theme.Font.Body,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Color.TextDim,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 26),
		Parent = parent,
	})
	return { rows = rows }
end

return ControlsView
