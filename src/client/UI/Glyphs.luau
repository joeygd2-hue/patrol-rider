--!strict
--[[
	Glyphs — icons and gauges drawn from plain Frames (no image uploads):

		Glyphs.ring(props)      segmented arc gauge (RPM arc, arrest ring, cooldowns)
		Glyphs.pips(props)      row of diamond pips (pursuit level, ratings)
		Glyphs.chevron(props)   ^ / v chevron made of two bars (radar direction)
		Glyphs.cross(props)     X mark (last known suspect position)
		Glyphs.arrow(props)     player arrow for the minimap
		Glyphs.dot(props)       round marker

	Each gauge only writes the segments whose state changed.
]]

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)

local make = Components.make

local Glyphs = {}

export type Ring = {
	frame: Frame,
	segments: { Frame },
	set: (fraction: number, color: Color3?) -> (),
	setZone: (fromFraction: number, color: Color3) -> (),
}

-- Segmented arc. props: size (px), segments, thickness, length, startAngle
-- (degrees clockwise from 12 o'clock), sweep (degrees), color, track.
function Glyphs.ring(props: { [string]: any }): Ring
	local size: number = props.size or 120
	local count: number = props.segments or 32
	local thickness: number = props.thickness or 6
	local startAngle: number = props.startAngle or 0
	local sweep: number = props.sweep or 360
	local color: Color3 = props.color or Theme.Color.Accent
	local track: Color3 = props.track or Theme.Color.Track
	local radius = size * 0.5 - thickness
	local gap = if sweep >= 360 then 0 else 1
	local step = sweep / (count - gap)
	local length: number = props.length or math.max(2, 2 * math.pi * radius * (step / 360) * 0.72)

	local frame = make("Frame", {
		Name = props.Name or "Ring",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(size, size),
		Position = props.Position or UDim2.fromScale(0, 0),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
	})
	local segments: { Frame } = {}
	local zoneFrom = 2 -- fraction above which segments use the zone colour
	local zoneColor = color
	for index = 1, count do
		local angle = startAngle + step * (index - 1)
		local radians = math.rad(angle)
		local segment = make("Frame", {
			Name = tostring(index),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.sin(radians) * radius, 0.5, -math.cos(radians) * radius),
			Size = UDim2.fromOffset(length, thickness),
			Rotation = angle,
			BackgroundColor3 = track,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			ZIndex = props.ZIndex or 1,
			Parent = frame,
		})
		if not props.square then
			Components.corner(segment, math.floor(thickness / 2))
		end
		segments[index] = segment
	end
	if props.Parent then
		frame.Parent = props.Parent
	end

	local litCount = -1
	local litColor = color
	local function paint(index: number, on: boolean)
		local segment = segments[index]
		if on then
			local fraction = index / count
			segment.BackgroundColor3 = if fraction > zoneFrom then zoneColor else litColor
			segment.BackgroundTransparency = 0
		else
			segment.BackgroundColor3 = if (index / count) > zoneFrom then zoneColor else track
			segment.BackgroundTransparency = if (index / count) > zoneFrom then 0.7 else 0.35
		end
	end
	local function set(fraction: number, newColor: Color3?)
		if fraction ~= fraction then
			fraction = 0
		end
		local lit = math.clamp(math.floor(math.clamp(fraction, 0, 1) * count + 0.5), 0, count)
		local recolor = newColor ~= nil and newColor ~= litColor
		if recolor then
			litColor = newColor :: Color3
		end
		if lit == litCount and not recolor then
			return
		end
		local previous = if recolor then -1 else litCount
		litCount = lit
		if previous < 0 then
			for index = 1, count do
				paint(index, index <= lit)
			end
		else
			for index = math.min(previous, lit) + 1, math.max(previous, lit) do
				paint(index, index <= lit)
			end
		end
	end
	local function setZone(fromFraction: number, zone: Color3)
		zoneFrom = fromFraction
		zoneColor = zone
		for index = 1, count do
			paint(index, index <= math.max(litCount, 0))
		end
	end
	set(0)
	return { frame = frame, segments = segments, set = set, setZone = setZone }
end

-- Horizontal segmented bar gauge (the speedometer's rev bar): same API as
-- `ring` (set / setZone, segments named "1".."n", lit = transparency 0).
-- props: width, height, segments, gap (px between segments), color, track.
function Glyphs.segments(props: { [string]: any }): Ring
	local width: number = props.width or 400
	local height: number = props.height or 16
	local count: number = props.segments or 40
	local gap: number = props.gap or 2
	local color: Color3 = props.color or Theme.Color.Text
	local track: Color3 = props.track or Theme.Color.Track
	local segmentWidth = (width - gap * (count - 1)) / count
	local frame = make("Frame", {
		Name = props.Name or "Segments",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(width, height),
		Position = props.Position or UDim2.fromScale(0, 0),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
	})
	local segments: { Frame } = {}
	for index = 1, count do
		segments[index] = make("Frame", {
			Name = tostring(index),
			Position = UDim2.fromOffset((index - 1) * (segmentWidth + gap), 0),
			Size = UDim2.new(0, segmentWidth, 1, 0),
			BackgroundColor3 = track,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			ZIndex = props.ZIndex or 1,
			Parent = frame,
		})
	end
	if props.Parent then
		frame.Parent = props.Parent
	end
	local zoneFrom = 2
	local zoneColor = color
	local litCount = -1
	local litColor = color
	local function paint(index: number, on: boolean)
		local segment = segments[index]
		local inZone = (index / count) > zoneFrom
		local tint = if on then (if inZone then zoneColor else litColor) elseif inZone then zoneColor else track
		local alpha = if on then 0 elseif inZone then 0.62 else 0.35
		if segment.BackgroundColor3 ~= tint then
			segment.BackgroundColor3 = tint
		end
		if segment.BackgroundTransparency ~= alpha then
			segment.BackgroundTransparency = alpha
		end
	end
	local function set(fraction: number, newColor: Color3?)
		if fraction ~= fraction then
			fraction = 0
		end
		local lit = math.clamp(math.floor(math.clamp(fraction, 0, 1) * count + 0.5), 0, count)
		local recolor = newColor ~= nil and newColor ~= litColor
		if recolor then
			litColor = newColor :: Color3
		end
		if lit == litCount and not recolor then
			return
		end
		local previous = if recolor then -1 else litCount
		litCount = lit
		if previous < 0 then
			for index = 1, count do
				paint(index, index <= lit)
			end
		else
			for index = math.min(previous, lit) + 1, math.max(previous, lit) do
				paint(index, index <= lit)
			end
		end
	end
	local function setZone(fromFraction: number, zone: Color3)
		zoneFrom = fromFraction
		zoneColor = zone
		for index = 1, count do
			paint(index, index <= math.max(litCount, 0))
		end
	end
	set(0)
	return { frame = frame, segments = segments, set = set, setZone = setZone }
end

export type Pips = { frame: Frame, set: (count: number, color: Color3?) -> () }

-- Row of diamond pips. props: count, size, gap, color.
function Glyphs.pips(props: { [string]: any }): Pips
	local count: number = props.count or 5
	local size: number = props.size or 12
	local gap: number = props.gap or 6
	local color: Color3 = props.color or Theme.Color.Pursuit
	local frame = make("Frame", {
		Name = props.Name or "Pips",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(count * (size + gap) - gap + 4, size + 4),
		Position = props.Position or UDim2.fromScale(0, 0),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
	})
	local items: { Frame } = {}
	for index = 1, count do
		items[index] = make("Frame", {
			Name = tostring(index),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, 2 + (index - 1) * (size + gap) + size / 2, 0.5, 0),
			Size = UDim2.fromOffset(size * 0.72, size * 0.72),
			Rotation = 45,
			BackgroundColor3 = Theme.Color.Track,
			BorderSizePixel = 0,
			Parent = frame,
		})
	end
	if props.Parent then
		frame.Parent = props.Parent
	end
	local shown, shownColor = -1, color
	local function set(value: number, newColor: Color3?)
		local lit = math.clamp(math.floor(value + 0.5), 0, count)
		local tint = newColor or shownColor
		if lit == shown and tint == shownColor then
			return
		end
		shown, shownColor = lit, tint
		for index, item in items do
			item.BackgroundColor3 = if index <= lit then tint else Theme.Color.Track
			item.BackgroundTransparency = if index <= lit then 0 else 0.3
		end
	end
	set(0)
	return { frame = frame, set = set }
end

-- Chevron pointing up ("^", receding) or down ("v", closing).
function Glyphs.chevron(props: { [string]: any }): (Frame, (up: boolean?, color: Color3?) -> ())
	local size: number = props.size or 14
	local color: Color3 = props.color or Theme.Color.Text
	local frame = make("Frame", {
		Name = props.Name or "Chevron",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(size, size),
		Position = props.Position or UDim2.fromScale(0, 0),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
	})
	local bars: { Frame } = {}
	for side = -1, 1, 2 do
		table.insert(
			bars,
			make("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, side * size * 0.2, 0.5, 0),
				Size = UDim2.fromOffset(size * 0.62, math.max(2, size * 0.18)),
				Rotation = side * -45,
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				Parent = frame,
			})
		)
	end
	if props.Parent then
		frame.Parent = props.Parent
	end
	local state: boolean? = true
	local function set(up: boolean?, newColor: Color3?)
		if up ~= state then
			state = up
			frame.Visible = up ~= nil
			-- the bars form "^"; rotate the frame for "v"
			frame.Rotation = if up == false then 180 else 0
		end
		if newColor then
			for _, bar in bars do
				bar.BackgroundColor3 = newColor
			end
		end
	end
	return frame, set
end

-- X mark (two crossed bars).
function Glyphs.cross(props: { [string]: any }): Frame
	local size: number = props.size or 16
	local frame = make("Frame", {
		Name = props.Name or "Cross",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(size, size),
		AnchorPoint = props.AnchorPoint or Vector2.new(0.5, 0.5),
		Position = props.Position or UDim2.fromScale(0.5, 0.5),
		Visible = props.Visible ~= false,
	})
	for _, rotation in { 45, -45 } do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 2, 0, math.max(2, size * 0.2)),
			Rotation = rotation,
			BackgroundColor3 = props.color or Theme.Color.Pursuit,
			BorderSizePixel = 0,
			Parent = frame,
		})
	end
	if props.Parent then
		frame.Parent = props.Parent
	end
	return frame
end

-- Minimap player arrow: a chevron head over a short body, pointing up.
function Glyphs.arrow(props: { [string]: any }): Frame
	local size: number = props.size or 18
	local color: Color3 = props.color or Theme.Color.Text
	local frame = make("Frame", {
		Name = props.Name or "Arrow",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(size, size),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = props.Position or UDim2.fromScale(0.5, 0.5),
		ZIndex = props.ZIndex or 5,
	})
	for side = -1, 1, 2 do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, side * size * 0.17, 0.45, 0),
			Size = UDim2.fromOffset(size * 0.7, math.max(3, size * 0.24)),
			Rotation = side * 60,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = props.ZIndex or 5,
			Parent = frame,
		})
	end
	if props.Parent then
		frame.Parent = props.Parent
	end
	return frame
end

-- Round marker dot with an optional ring.
function Glyphs.dot(props: { [string]: any }): Frame
	local size: number = props.size or 10
	local frame = make("Frame", {
		Name = props.Name or "Dot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = props.Position or UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = props.color or Theme.Color.Pursuit,
		BorderSizePixel = 0,
		ZIndex = props.ZIndex or 4,
		Visible = props.Visible ~= false,
	})
	Components.corner(frame, size)
	if props.ring then
		Components.stroke(frame, Theme.Color.White, 0.2, 2)
	end
	if props.Parent then
		frame.Parent = props.Parent
	end
	return frame
end

return Glyphs
