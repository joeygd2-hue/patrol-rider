--!strict
--[[
	Draw — small drawing kit for dashboard screens: frames, text, rings,
	dial ticks, needles and segments on a SurfaceGui. No image assets.

	A screen's canvas has a fixed design height; its width follows the quad's
	own proportions (`widthFor`), so pixels are square and the views lay out to
	the width. A quad narrower than the view's minimum gets the minimum width
	scaled down to fit, with bars above and below.
	Angles are clockwise degrees from straight up, as on a dial.
]]

local Draw = {}

export type Needle = { frame: Frame, centre: Vector2, from: number, to: number, angle: number }

local BOLD = Enum.Font.GothamBold
local MEDIUM = Enum.Font.GothamMedium
Draw.BOLD = BOLD
Draw.MEDIUM = MEDIUM

-- Which face of a screen part is seen (its `Face` attribute, default Back).
function Draw.faceOf(part: Instance): Enum.NormalId
	local name = part:GetAttribute("Face")
	return if name == "Front" then Enum.NormalId.Front else Enum.NormalId.Back
end

-- Design width of a screen `height` pixels high on a quad of this size, never
-- below `minimum`. Pure.
function Draw.widthFor(size: Vector3, height: number, minimum: number): number
	local aspect = size.X / math.max(size.Y, 0.01)
	return math.floor(math.max(height * aspect, minimum) + 0.5)
end

local function canvasFor(part: BasePart, width: number, height: number): Vector2
	-- as wide as the design; taller than it only when the quad is narrow
	return Vector2.new(width, math.max(math.floor(width * part.Size.Y / math.max(part.Size.X, 0.01) + 0.5), height))
end

-- A SurfaceGui on `part` with a Root frame of `width` x `height` design pixels.
function Draw.surface(
	part: BasePart,
	name: string,
	width: number,
	height: number,
	background: Color3
): (SurfaceGui, Frame)
	local canvas = canvasFor(part, width, height)
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = Draw.faceOf(part)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = canvas
	gui.LightInfluence = 0 -- the screen glows by itself
	gui.Brightness = 1.6 -- too dim by day -> raise; blooms at night -> lower
	gui.ClipsDescendants = true
	gui.AlwaysOnTop = false
	gui.MaxDistance = 60
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local back = Instance.new("Frame")
	back.Name = "Background"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = background
	back.BorderSizePixel = 0
	back.Parent = gui
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(width, height)
	root.BackgroundTransparency = 1
	root.Parent = back
	return gui, root
end

-- Design-pixel position of a point given in the screen part's object space.
function Draw.project(part: BasePart, point: Vector3, width: number, height: number): Vector2
	local canvas = canvasFor(part, width, height)
	-- seen from the Front face (-Z), +X is on the left
	local sx = if Draw.faceOf(part) == Enum.NormalId.Front then -1 else 1
	return Vector2.new(width / 2 + sx * point.X / part.Size.X * canvas.X, height / 2 - point.Y / part.Size.Y * canvas.Y)
end

-- A plain rectangle centred at (x, y).
function Draw.box(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(w, h)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

function Draw.round(frame: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = frame
end

function Draw.outline(frame: GuiObject, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	return stroke
end

-- One line of text centred at (x, y) (or aligned inside its box).
function Draw.text(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	text: string,
	color: Color3,
	font: Enum.Font?,
	align: Enum.TextXAlignment?
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromOffset(x, y)
	label.Size = UDim2.fromOffset(w, h)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = font or BOLD
	label.Text = text
	label.TextColor3 = color
	label.TextSize = h
	label.TextScaled = false
	label.TextWrapped = false
	label.TextXAlignment = align or Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Parent = parent
	return label
end

-- A filled circle with an outline.
function Draw.disc(
	parent: Instance,
	name: string,
	centre: Vector2,
	radius: number,
	fill: Color3,
	rim: Color3?,
	thickness: number?
): Frame
	local frame = Draw.box(parent, name, centre.X, centre.Y, radius * 2, radius * 2, fill)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	if rim then
		Draw.outline(frame, rim, thickness or 3)
	end
	return frame
end

-- Unit vector of a dial angle in screen space (y down). Pure.
function Draw.direction(degrees: number): Vector2
	local a = math.rad(degrees)
	return Vector2.new(math.sin(a), -math.cos(a))
end

-- A bar lying along the dial direction, centred `at` pixels from `centre`.
function Draw.tick(
	parent: Instance,
	centre: Vector2,
	at: number,
	length: number,
	width: number,
	degrees: number,
	color: Color3
): Frame
	local p = centre + Draw.direction(degrees) * at
	local frame = Draw.box(parent, "Tick", p.X, p.Y, width, length, color)
	frame.Rotation = degrees
	return frame
end

-- Dial scale: `majors` numbered marks from `from` to `to` degrees, `minors`
-- plain ones between each pair; marks from share `redFrom` on are red.
function Draw.scale(
	parent: Instance,
	centre: Vector2,
	radius: number,
	from: number,
	to: number,
	majors: number,
	minors: number,
	color: Color3,
	red: Color3,
	redFrom: number,
	label: (index: number) -> string,
	textSize: number
)
	local steps = majors * (minors + 1)
	for step = 0, steps do
		local share = step / steps
		local degrees = from + (to - from) * share
		local major = step % (minors + 1) == 0
		local ink = if share >= redFrom - 1e-6 then red else color
		local length = if major then radius * 0.13 else radius * 0.07
		Draw.tick(parent, centre, radius - length / 2, length, if major then 5 else 3, degrees, ink)
		if major then
			local text = label(step // (minors + 1))
			if text ~= "" then
				local p = centre + Draw.direction(degrees) * (radius * 0.72)
				Draw.text(parent, "Number", p.X, p.Y, textSize * 3, textSize, text, ink)
			end
		end
	end
end

-- A dial needle turning about `centre`; `pose` moves it.
function Draw.needle(
	parent: Instance,
	name: string,
	centre: Vector2,
	from: number,
	to: number,
	width: number,
	color: Color3
): Needle
	local frame = Draw.box(parent, name, centre.X, centre.Y, width, to - from, color)
	frame.ZIndex = 5
	Draw.round(frame, width / 2)
	local needle = { frame = frame, centre = centre, from = from, to = to, angle = math.huge }
	Draw.pose(needle, 0)
	return needle
end

-- Turns a needle; writes nothing for a change too small to see.
function Draw.pose(needle: Needle, degrees: number)
	if math.abs(degrees - needle.angle) < 0.05 then
		return
	end
	needle.angle = degrees
	local p = needle.centre + Draw.direction(degrees) * ((needle.from + needle.to) / 2)
	needle.frame.Position = UDim2.fromOffset(p.X, p.Y)
	needle.frame.Rotation = degrees
end

-- A turn-signal arrow of three bars pointing left (-1) or right (1).
function Draw.arrow(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	size: number,
	sign: number,
	color: Color3
): Frame
	local holder = Draw.box(parent, name, x, y, size, size, color)
	holder.BackgroundTransparency = 1
	local half = size / 2
	for _, tilt in { -1, 1 } do
		local bar = Draw.box(
			holder,
			"Head",
			half + sign * size * 0.22,
			half + tilt * size * 0.17,
			size * 0.52,
			size * 0.18,
			color
		)
		bar.Rotation = tilt * sign * -45
	end
	Draw.box(holder, "Stem", half - sign * size * 0.12, half, size * 0.6, size * 0.2, color)
	return holder
end

return Draw
