--!strict
--[[
	Transition — black between two places (menu to road, road to station), so
	the player never sees a car appear, a camera jump or streets still
	streaming in.

		Transition.cover()            -- fades to black; yields until it is dark
		Transition.reveal(title?, line?)  -- fades back in; a caption (where the
		                                  -- player is) stays for a few seconds
		Transition.isCovered(): boolean

	With reduced motion the black comes and goes without a fade.
]]

local TweenService = game:GetService("TweenService")

local Components = require(script.Parent.Components)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)

local make = Components.make

local Transition = {}

Transition.COVER = 0.3 -- seconds to black: feels sluggish -> lower
Transition.REVEAL = 0.7
Transition.CAPTION = 3.2 -- seconds the caption stays

local gui: ScreenGui? = nil
local black: Frame? = nil
local title: TextLabel? = nil
local line: TextLabel? = nil
local covered = false
local turn = 0

local function label(name: string, parent: Instance, font: Font, size: number, color: Color3, y: number): TextLabel
	return make("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Text = "",
		FontFace = font,
		TextSize = size,
		TextColor3 = color,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextStrokeTransparency = 1,
		AutoLocalize = false,
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, size + 8),
		Parent = parent,
	})
end

local function ensure(): Frame
	local existing = black
	if existing and gui and gui.Parent then
		return existing
	end
	local screen, root =
		Components.screen("Transition", { order = 900, insets = Enum.ScreenInsets.None, scaled = false })
	gui = screen
	local frame = make("Frame", {
		Name = "Black",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Active = false,
		Parent = root,
	})
	local holder = make("Frame", {
		Name = "Caption",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 64, 0.78, 0),
		Size = UDim2.fromOffset(760, 84),
		Parent = root,
	})
	title = label("Title", holder, Theme.Font.HeadingUpright, 34, Theme.Color.Text, 0)
	line = label("Line", holder, Theme.Font.Body, 20, Theme.Color.TextDim, 44)
	black = frame
	return frame
end

local function fade(item: GuiObject, property: string, goal: number, seconds: number)
	if Motion.reduced() or seconds <= 0 then
		(item :: any)[property] = goal
	else
		local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(item, info, { [property] = goal }):Play()
	end
end

function Transition.isCovered(): boolean
	return covered
end

-- Fades to black and yields until the screen is dark.
function Transition.cover()
	local frame = ensure()
	turn += 1
	covered = true
	frame.Active = true -- no clicks reach what is behind
	for _, text in { title, line } do
		if text then
			text.TextTransparency = 1
		end
	end
	fade(frame, "BackgroundTransparency", 0, Transition.COVER)
	if not Motion.reduced() then
		task.wait(Transition.COVER)
	end
end

-- Fades back in. `heading` / `detail` name the place for a few seconds.
function Transition.reveal(heading: string?, detail: string?)
	if not covered then
		return
	end
	local frame = ensure()
	covered = false
	frame.Active = false
	turn += 1
	local mine = turn
	fade(frame, "BackgroundTransparency", 1, Transition.REVEAL)
	local top, bottom = title, line
	if not heading or not top or not bottom then
		return
	end
	top.Text = heading
	bottom.Text = detail or ""
	fade(top, "TextTransparency", 0, Transition.REVEAL)
	fade(bottom, "TextTransparency", 0, Transition.REVEAL)
	task.delay(Transition.CAPTION, function()
		if turn == mine then
			fade(top, "TextTransparency", 1, Transition.REVEAL)
			fade(bottom, "TextTransparency", 1, Transition.REVEAL)
		end
	end)
end

return Transition
