--!strict
--[[
	Slant — a leaning plate (parallelogram) drawn from plain Frames: the look
	of every button and tile in the customisation bay. Roblox has no skewed
	frame, so the fill is a stack of opaque strips, each a little further
	left, and four thin lines (two of them rotated) cover the steps and form
	the rim.

		local plate = Slant.make(button, 264, 60, { lean = 16, shine = true })
		plate.fill(top, bottom)      -- vertical gradient
		plate.rim(color, transparency)

	Sizes are fixed at build time. Edges look stepped -> lower STRIP; seams
	between strips -> raise OVERLAP.
]]

local Components = require(script.Parent.Parent.Components)

local make = Components.make

export type Plate = {
	frame: Frame,
	fill: (top: Color3, bottom: Color3) -> (),
	rim: (color: Color3, transparency: number?) -> (),
}
type Options = { lean: number?, shine: boolean?, line: number?, zIndex: number? }

local Slant = {}

Slant.STRIP = 7 -- strip height in units
Slant.OVERLAP = 1

-- Horizontal offset of the left edge at height fraction `v` (0 top). Pure.
function Slant.offset(lean: number, v: number): number
	return lean * (1 - v)
end

-- Builds a plate of `width` x `height` units filling `parent`'s top left.
function Slant.make(parent: Instance, width: number, height: number, options: Options?): Plate
	local opts: Options = options or {}
	local lean = opts.lean or 14
	local line = opts.line or 2
	local z = opts.zIndex or 1
	local frame = make("Frame", {
		Name = "Plate",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(width, height),
		ZIndex = z,
	})
	local count = math.max(2, math.floor(height / Slant.STRIP + 0.5))
	local step = height / count
	local inner = width - lean
	local strips: { Frame } = {}
	local shines: { Frame } = {}
	for index = 1, count do
		local strip = make("Frame", {
			Name = "Strip",
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(Slant.offset(lean, (index - 0.5) / count), (index - 1) * step),
			Size = UDim2.fromOffset(inner, if index < count then step + Slant.OVERLAP else step),
			ZIndex = z,
			Parent = frame,
		})
		table.insert(strips, strip)
		if opts.shine then
			-- two leaning light bands, like light on a panel
			for _, band in { { 0.34, 0.2 }, { 0.6, 0.05 } } do
				table.insert(
					shines,
					make("Frame", {
						Name = "Shine",
						BorderSizePixel = 0,
						BackgroundColor3 = Color3.new(1, 1, 1),
						BackgroundTransparency = 0.88,
						Position = UDim2.new(band[1], 0, 0, 0),
						-- one strip high without the overlap, or the bands would double up
						Size = UDim2.new(band[2], 0, 0, step),
						ZIndex = z,
						Parent = strip,
					})
				)
			end
		end
	end

	local lines: { Frame } = {}
	local function edge(x: number, y: number, w: number, h: number, rotation: number)
		table.insert(
			lines,
			make("Frame", {
				Name = "Rim",
				AnchorPoint = Vector2.new(0.5, 0.5),
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(w, h),
				Rotation = rotation,
				ZIndex = z,
				Parent = frame,
			})
		)
	end
	edge(lean + inner / 2, line / 2, inner, line, 0)
	edge(inner / 2, height - line / 2, inner, line, 0)
	local length = math.sqrt(lean * lean + height * height)
	local angle = math.deg(math.atan2(lean, height))
	edge(lean / 2 + line / 2, height / 2, line, length, angle)
	edge(inner + lean / 2 - line / 2, height / 2, line, length, angle)
	frame.Parent = parent

	local plate = { frame = frame } :: any
	function plate.fill(top: Color3, bottom: Color3)
		for index, strip in strips do
			strip.BackgroundColor3 = top:Lerp(bottom, (index - 1) / (count - 1))
		end
	end
	function plate.rim(color: Color3, transparency: number?)
		for _, piece in lines do
			piece.BackgroundColor3 = color
			piece.BackgroundTransparency = transparency or 0
		end
	end
	return plate :: Plate
end

return Slant
