--!strict
--[[
	ColorPicker — hue ring, saturation / brightness square and swatches, from
	plain Frames and gradients. Works with mouse, touch (drag on the ring or
	the square) and gamepad (the swatches are selectable).

		local picker = ColorPicker.build(parent, { size = 260, swatches = {...} })
		picker.changed = function(color, final) ... end   -- final on release
		picker.set(color)
]]

local UserInputService = game:GetService("UserInputService")

local Components = require(script.Parent.Parent.Components)
local Theme = require(script.Parent.Parent.Theme)

local make = Components.make
local Color = Theme.Color

export type Picker = {
	frame: Frame,
	swatches: { TextButton },
	changed: ((color: Color3, final: boolean) -> ())?,
	set: (color: Color3) -> (),
	destroy: () -> (),
}

local ColorPicker = {}

ColorPicker.SEGMENTS = 48
ColorPicker.RING = 0.115 -- ring thickness / size

-- Hue (0..1) of a point relative to the ring centre: 0 at the top, clockwise. Pure.
function ColorPicker.hueAt(x: number, y: number): number
	return (math.atan2(x, -y) / (2 * math.pi)) % 1
end

-- Saturation and value of a point in the square (0..1 from its top left). Pure.
function ColorPicker.shadeAt(u: number, v: number): (number, number)
	return math.clamp(u, 0, 1), 1 - math.clamp(v, 0, 1)
end

-- Builds the picker, `size` wide, with rows of eight swatches below. `ring`:
-- diameter of the wheel when it should be smaller than that.
function ColorPicker.build(parent: Instance, options: { size: number, ring: number?, swatches: { string } }): Picker
	local width = options.size
	local size = math.min(options.ring or width, width)
	local ringWidth = size * ColorPicker.RING
	local cell = math.floor((width - 7 * 6) / 8)
	local rows = math.ceil(#options.swatches / 8)
	local frame = make("Frame", {
		Name = "Picker",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, size + 14 + rows * (math.max(cell, 44) + 6)),
	})
	local wheel = make("TextButton", {
		Name = "Wheel",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Selectable = false,
		Position = UDim2.fromOffset((width - size) / 2, 0),
		Size = UDim2.fromOffset(size, size),
		Parent = frame,
	})
	local radius = (size - ringWidth) / 2
	local length = 2 * math.pi * radius / ColorPicker.SEGMENTS + 2
	for index = 0, ColorPicker.SEGMENTS - 1 do
		local hue = index / ColorPicker.SEGMENTS
		local angle = hue * 2 * math.pi
		make("Frame", {
			Name = "Hue",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			BackgroundColor3 = Color3.fromHSV(hue, 1, 1),
			Position = UDim2.fromOffset(size / 2 + math.sin(angle) * radius, size / 2 - math.cos(angle) * radius),
			Size = UDim2.fromOffset(length, ringWidth),
			Rotation = math.deg(angle),
			Parent = wheel,
		})
	end
	local side = math.floor((radius - ringWidth / 2) * math.sqrt(2) - 14)
	local square = make("Frame", {
		Name = "Shade",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(side, side),
		BorderSizePixel = 0,
		BackgroundColor3 = Color.White,
		Parent = wheel,
	})
	local tone = make("UIGradient", { Name = "Tone", Parent = square })
	local dark = make("Frame", {
		Name = "Dark",
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = Color.Black,
		ZIndex = 2,
		Parent = square,
	})
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = dark })
	local function knob(name: string, d: number, host: Instance): Frame
		local dot = make("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(d, d),
			BorderSizePixel = 0,
			ZIndex = 4,
			Parent = host,
		})
		Components.corner(dot, Theme.Radius.pill)
		Components.stroke(dot, Color.White, 0, 3)
		return dot
	end
	local hueKnob = knob("HueKnob", ringWidth * 0.8, wheel)
	local shadeKnob = knob("ShadeKnob", 18, square)

	local hue, saturation, value = 0, 0, 1
	local picker = { frame = frame, swatches = {}, changed = nil } :: any

	local function draw()
		local pure = Color3.fromHSV(hue, 1, 1)
		tone.Color = ColorSequence.new(Color.White, pure)
		local angle = hue * 2 * math.pi
		hueKnob.Position = UDim2.fromOffset(size / 2 + math.sin(angle) * radius, size / 2 - math.cos(angle) * radius)
		hueKnob.BackgroundColor3 = pure
		shadeKnob.Position = UDim2.fromScale(saturation, 1 - value)
		shadeKnob.BackgroundColor3 = Color3.fromHSV(hue, saturation, value)
	end
	local function emit(final: boolean)
		local callback = picker.changed :: ((color: Color3, final: boolean) -> ())?
		if callback then
			callback(Color3.fromHSV(hue, saturation, value), final)
		end
	end
	function picker.set(color: Color3)
		local h, s, v = color:ToHSV()
		if s > 0.01 then
			hue = h -- a grey keeps the last hue
		end
		saturation, value = s, v
		draw()
	end

	local dragging: string? = nil
	local function follow(position: Vector3)
		local origin, extent = wheel.AbsolutePosition, wheel.AbsoluteSize
		if extent.X <= 0 then
			return
		end
		local u = (position.X - origin.X) / extent.X
		local v = (position.Y - origin.Y) / extent.Y
		if dragging == "hue" then
			hue = ColorPicker.hueAt(u - 0.5, v - 0.5)
		else
			local half = side / size / 2
			saturation, value = ColorPicker.shadeAt((u - 0.5 + half) / (2 * half), (v - 0.5 + half) / (2 * half))
		end
		draw()
		emit(false)
	end
	local began = wheel.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		local origin, extent = wheel.AbsolutePosition, wheel.AbsoluteSize
		local u = (input.Position.X - origin.X) / math.max(extent.X, 1) - 0.5
		local v = (input.Position.Y - origin.Y) / math.max(extent.Y, 1) - 0.5
		local distance = math.sqrt(u * u + v * v)
		-- a finger is wide: anything past the square's corner is the ring
		dragging = if distance > 0.5 - ColorPicker.RING * 1.3 then "hue" else "shade"
		follow(input.Position)
	end)
	local moved = UserInputService.InputChanged:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if dragging and (kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch) then
			follow(input.Position)
		end
	end)
	local ended = UserInputService.InputEnded:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if dragging and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
			dragging = nil
			emit(true)
		end
	end)

	for index, hex in options.swatches do
		local column, row = (index - 1) % 8, math.floor((index - 1) / 8)
		local swatch = make("TextButton", {
			Name = "Swatch_" .. hex,
			Text = "",
			AutoButtonColor = false,
			BorderSizePixel = 0,
			BackgroundColor3 = Color3.fromHex(hex),
			Position = UDim2.fromOffset(column * (cell + 6), size + 14 + row * (math.max(cell, 44) + 6)),
			Size = UDim2.fromOffset(cell, math.max(cell, 44)),
			Parent = frame,
		})
		Components.corner(swatch, Theme.Radius.s)
		Components.hover(swatch, Components.stroke(swatch, Color.White, 0.6))
		swatch.Activated:Connect(function()
			picker.set(Color3.fromHex(hex))
			emit(true)
		end)
		table.insert(picker.swatches, swatch)
	end

	function picker.destroy()
		began:Disconnect()
		moved:Disconnect()
		ended:Disconnect()
		frame:Destroy()
	end
	draw()
	frame.Parent = parent
	return picker :: Picker
end

return ColorPicker
