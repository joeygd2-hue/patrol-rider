--!strict
--[[
	Icons — small pictograms drawn from plain Frames (no image uploads), for
	the HUD action tiles, menu buttons and map legend. Each returns a
	transparent square Frame of `size` px whose children are the strokes,
	coloured `color`; recolour with Icons.tint(frame, color).

		Icons.make("lights", { size = 30, color = ..., Parent = tile })

	Kinds: lights (lightbar), siren (speaker + waves), radar (gun + beam),
	camera, map (folded map), menu (three bars), garage (car front),
	daily (calendar), settings (sliders), patrol (badge), squad (two heads),
	modes (flag), career (chevrons), exit (door arrow), plus, back (chevron).
	Shapes are generic pictograms, not anyone's icon art.
]]

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)

local make = Components.make

local Icons = {}

type Spec = { [string]: any }

-- One stroke: a rectangle at (x, y) centre, w x h, in 0..1 units of the icon
-- box, rotated `r` degrees, rounded by `round` (0..1 of the short side).
local function bar(
	parent: Frame,
	size: number,
	color: Color3,
	x: number,
	y: number,
	w: number,
	h: number,
	r: number?,
	round: number?
): Frame
	local frame = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x * size, y * size),
		Size = UDim2.fromOffset(math.max(2, w * size), math.max(2, h * size)),
		Rotation = r or 0,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = parent.ZIndex,
		Parent = parent,
	})
	if round and round > 0 then
		Components.corner(frame, math.floor(math.min(w, h) * size * round + 0.5))
	end
	return frame
end

-- A ring (outline circle) of thickness t.
local function ring(parent: Frame, size: number, color: Color3, x: number, y: number, d: number, t: number): Frame
	local frame = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x * size, y * size),
		Size = UDim2.fromOffset(d * size, d * size),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = parent.ZIndex,
		Parent = parent,
	})
	Components.corner(frame, math.ceil(d * size))
	make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color,
		Thickness = math.max(1.5, t * size),
		Parent = frame,
	})
	return frame
end

local DRAW: { [string]: (Frame, number, Color3) -> () } = {
	lights = function(f, s, c)
		-- lightbar: two lamps on a bar (the lamps take the police colours when lit)
		bar(f, s, c, 0.5, 0.62, 0.9, 0.12, 0, 0.5)
		local left = bar(f, s, c, 0.3, 0.44, 0.34, 0.22, 0, 0.45)
		left.Name = "LampL"
		local right = bar(f, s, c, 0.7, 0.44, 0.34, 0.22, 0, 0.45)
		right.Name = "LampR"
		bar(f, s, c, 0.5, 0.78, 0.5, 0.08, 0, 0.5)
	end,
	siren = function(f, s, c)
		bar(f, s, c, 0.2, 0.5, 0.16, 0.3, 0, 0.2)
		bar(f, s, c, 0.36, 0.5, 0.18, 0.56, 0, 0.15)
		bar(f, s, c, 0.62, 0.5, 0.07, 0.3, 0, 0.5)
		bar(f, s, c, 0.76, 0.5, 0.07, 0.5, 0, 0.5)
		bar(f, s, c, 0.9, 0.5, 0.07, 0.7, 0, 0.5)
	end,
	radar = function(f, s, c)
		bar(f, s, c, 0.36, 0.38, 0.5, 0.2, 0, 0.3) -- body
		bar(f, s, c, 0.26, 0.6, 0.14, 0.34, 14, 0.3) -- grip
		bar(f, s, c, 0.68, 0.38, 0.08, 0.3, 0, 0.5) -- muzzle
		bar(f, s, c, 0.82, 0.24, 0.07, 0.18, 30, 0.5) -- beam
		bar(f, s, c, 0.86, 0.38, 0.07, 0.18, 0, 0.5)
		bar(f, s, c, 0.82, 0.52, 0.07, 0.18, -30, 0.5)
	end,
	camera = function(f, s, c)
		bar(f, s, c, 0.5, 0.56, 0.84, 0.56, 0, 0.18)
		bar(f, s, c, 0.36, 0.24, 0.26, 0.12, 0, 0.3)
		local lens = ring(f, s, Theme.Color.Tile, 0.5, 0.56, 0.32, 0.07)
		lens.Name = "Lens"
	end,
	map = function(f, s, c)
		bar(f, s, c, 0.22, 0.5, 0.24, 0.7, -6, 0.1)
		bar(f, s, c, 0.5, 0.5, 0.24, 0.7, 6, 0.1)
		bar(f, s, c, 0.78, 0.5, 0.24, 0.7, -6, 0.1)
	end,
	menu = function(f, s, c)
		for _, y in { 0.28, 0.5, 0.72 } do
			bar(f, s, c, 0.5, y, 0.76, 0.12, 0, 0.5)
		end
	end,
	garage = function(f, s, c)
		bar(f, s, c, 0.5, 0.42, 0.56, 0.2, 0, 0.3) -- cabin
		bar(f, s, c, 0.5, 0.6, 0.9, 0.24, 0, 0.3) -- body
		bar(f, s, c, 0.24, 0.8, 0.16, 0.14, 0, 0.3)
		bar(f, s, c, 0.76, 0.8, 0.16, 0.14, 0, 0.3)
	end,
	daily = function(f, s, c)
		ring(f, s, c, 0.5, 0.56, 0.78, 0.09)
		bar(f, s, c, 0.5, 0.3, 0.78, 0.14, 0, 0.2)
		bar(f, s, c, 0.3, 0.16, 0.08, 0.18, 0, 0.5)
		bar(f, s, c, 0.7, 0.16, 0.08, 0.18, 0, 0.5)
		bar(f, s, c, 0.44, 0.62, 0.08, 0.22, -40, 0.5) -- tick
		bar(f, s, c, 0.58, 0.56, 0.08, 0.36, 40, 0.5)
	end,
	settings = function(f, s, c)
		for index, y in { 0.26, 0.5, 0.74 } do
			bar(f, s, c, 0.5, y, 0.84, 0.08, 0, 0.5)
			bar(f, s, c, ({ 0.32, 0.66, 0.44 })[index], y, 0.16, 0.22, 0, 0.3)
		end
	end,
	patrol = function(f, s, c)
		-- shield badge
		bar(f, s, c, 0.5, 0.36, 0.7, 0.42, 0, 0.2)
		bar(f, s, c, 0.5, 0.6, 0.5, 0.5, 45, 0.15)
	end,
	squad = function(f, s, c)
		bar(f, s, c, 0.34, 0.32, 0.26, 0.26, 0, 0.5)
		bar(f, s, c, 0.34, 0.72, 0.44, 0.3, 0, 0.4)
		bar(f, s, c, 0.68, 0.36, 0.22, 0.22, 0, 0.5)
		bar(f, s, c, 0.72, 0.72, 0.36, 0.26, 0, 0.4)
	end,
	modes = function(f, s, c)
		bar(f, s, c, 0.24, 0.52, 0.08, 0.86, 0, 0.5) -- pole
		bar(f, s, c, 0.56, 0.32, 0.56, 0.36, 0, 0.1) -- flag
	end,
	career = function(f, s, c)
		-- two stacked "^" rank chevrons
		for _, y in { 0.38, 0.66 } do
			bar(f, s, c, 0.34, y, 0.42, 0.13, -35, 0.5)
			bar(f, s, c, 0.66, y, 0.42, 0.13, 35, 0.5)
		end
	end,
	exit = function(f, s, c)
		bar(f, s, c, 0.3, 0.5, 0.36, 0.8, 0, 0.1)
		bar(f, s, c, 0.68, 0.5, 0.44, 0.12, 0, 0.5)
		bar(f, s, c, 0.82, 0.4, 0.22, 0.1, 45, 0.5)
		bar(f, s, c, 0.82, 0.6, 0.22, 0.1, -45, 0.5)
	end,
	plus = function(f, s, c)
		bar(f, s, c, 0.5, 0.5, 0.7, 0.16, 0, 0.5)
		bar(f, s, c, 0.5, 0.5, 0.16, 0.7, 0, 0.5)
	end,
	back = function(f, s, c)
		bar(f, s, c, 0.44, 0.36, 0.44, 0.14, -45, 0.5)
		bar(f, s, c, 0.44, 0.64, 0.44, 0.14, 45, 0.5)
	end,
}

Icons.KINDS = {} :: { string }
for kind in DRAW do
	table.insert(Icons.KINDS, kind)
end
table.sort(Icons.KINDS)

-- Builds icon `kind` (see the header). spec: size (px, default 28), color,
-- Name, Position, AnchorPoint, ZIndex, LayoutOrder, Parent.
function Icons.make(kind: string, spec: Spec?): Frame
	local options: Spec = spec or {}
	local size: number = options.size or 28
	local color: Color3 = options.color or Theme.Color.Text
	local frame = make("Frame", {
		Name = options.Name or ("Icon" .. kind),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(size, size),
		Position = options.Position or UDim2.fromScale(0.5, 0.5),
		AnchorPoint = options.AnchorPoint or Vector2.new(0.5, 0.5),
		ZIndex = options.ZIndex or 1,
		LayoutOrder = options.LayoutOrder or 0,
	})
	local draw = DRAW[kind] or DRAW.menu
	draw(frame, size, color)
	if options.Parent then
		frame.Parent = options.Parent
	end
	return frame
end

-- Recolours every stroke of an icon (lamps and lenses keep their own names
-- so callers can tint them separately afterwards).
function Icons.tint(icon: Frame, color: Color3)
	for _, child in icon:GetChildren() do
		if child:IsA("Frame") then
			if child.BackgroundTransparency < 1 and child.BackgroundColor3 ~= color then
				child.BackgroundColor3 = color
			end
		end
	end
end

return Icons
