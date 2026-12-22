--!strict
--[[
	ScreenPages — the apps of the centre screen, drawn into the area between
	the tabs and the light keys of Cockpit/Console:

		map       heading-up road map with the route, the call and the suspect
		radio     the last lines heard on the radio
		plate     plates the camera read: the car, its speed, wanted or clear
		reversing the picture of the reversing camera with guide lines

	Every page is { frame, update(info) } and only shows what it is given.
	Sizes are design pixels (Console.HEIGHT = 400).
]]

local Draw = require(script.Parent.Draw)
local MinimapGeometry = require(script.Parent.Parent.UI.MinimapGeometry)
local RearView = require(script.Parent.RearView)
local Theme = require(script.Parent.Parent.UI.Theme)

local ScreenPages = {}

ScreenPages.BARS = 60 -- road pieces on the map at most
ScreenPages.ROUTE_BARS = 14
ScreenPages.LINES = 4 -- radio lines
ScreenPages.READS = 4 -- plates in the list
ScreenPages.MAP_ZOOM = 1.5 -- map pixels per minimap pixel

export type Page = { frame: Frame, update: (info: any) -> () }
export type LogLine = { who: string, text: string, clock: string }
export type PlateLine = { plate: string, look: string, speed: string, limit: string, suspect: boolean }
export type MapInfo = {
	geometry: MinimapGeometry.Map,
	position: Vector3,
	bearing: number, -- degrees clockwise from north
	speed: number, -- studs/s
	route: { Vector3 }?,
	call: Vector3?,
	suspect: Vector3?,
	road: string,
	district: string,
}
export type ReverseInfo = {
	steer: number, -- -1 .. 1, right positive
	lock: number, -- degrees of the front wheels at full lock
	wheelbase: number,
	half: number, -- half the car's width
	overhang: number, -- rear axle to bumper
	ground: number, -- height of the road in the car's space
	gap: number?, -- studs to the car behind
	gapText: string,
}

local rgb = Color3.fromRGB
local INK, DIM = rgb(232, 236, 242), rgb(118, 128, 146)
local RED, GREEN, AMBER = rgb(255, 60, 48), rgb(80, 236, 120), rgb(255, 178, 50)
local ROW = rgb(17, 20, 26)
local LEFT = Enum.TextXAlignment.Left
local RIGHT = Enum.TextXAlignment.Right

local function set(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local function page(root: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3): Frame
	local frame = Draw.box(root, name, x, y, w, h, color)
	frame.ClipsDescendants = true
	return frame
end

-- The part of a line inside a w x h box around the middle, nil when outside.
-- Turned bars are not cut by ClipsDescendants, so the map cuts them itself. Pure.
function ScreenPages.clip(
	x1: number,
	y1: number,
	x2: number,
	y2: number,
	w: number,
	h: number
): (number?, number, number, number)
	local dx, dy = x2 - x1, y2 - y1
	local from, to = 0, 1
	for _, edge in { { -dx, x1 + w / 2 }, { dx, w / 2 - x1 }, { -dy, y1 + h / 2 }, { dy, h / 2 - y1 } } do
		local p, q = edge[1], edge[2]
		if p == 0 then
			if q < 0 then
				return nil, 0, 0, 0
			end
		elseif p < 0 then
			from = math.max(from, q / p)
		else
			to = math.min(to, q / p)
		end
	end
	if from >= to then
		return nil, 0, 0, 0
	end
	return x1 + dx * from, y1 + dy * from, x1 + dx * to, y1 + dy * to
end

local function bars(parent: Instance, name: string, count: number, color: Color3): { Frame }
	local list = {}
	for index = 1, count do
		local bar = Draw.box(parent, name, 0, 0, 1, 1, color)
		bar.Visible = false
		list[index] = bar
	end
	return list
end

-- Lays a bar from (x1, y1) to (x2, y2), pixels of its parent.
local function lay(bar: Frame, x1: number, y1: number, x2: number, y2: number, thick: number)
	local dx, dy = x2 - x1, y2 - y1
	bar.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
	bar.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), thick)
	bar.Rotation = math.deg(math.atan2(dy, dx))
	bar.Visible = true
end

function ScreenPages.map(root: Instance, x: number, y: number, w: number, h: number): Page
	local frame = page(root, "Map", x, y, w, h, Theme.Map.Base)
	local roads = bars(frame, "Road", ScreenPages.BARS, INK)
	local route = bars(frame, "Route", ScreenPages.ROUTE_BARS, Theme.Map.Route)
	local call = Draw.disc(frame, "Call", Vector2.zero, 9, AMBER)
	local suspect = Draw.disc(frame, "Suspect", Vector2.zero, 9, RED)
	local mh = h - 38 -- the road ends above the name bar
	local oy = mh * 0.68 -- more road ahead than behind
	-- the own car: an arrow pointing up
	local me = Draw.box(frame, "Me", w / 2, oy, 16, 16, INK)
	me.BackgroundTransparency = 1
	for _, side in { -1, 1 } do
		local wing = Draw.box(me, "Wing", 8 + side * 6, 8, 9, 30, rgb(30, 190, 255))
		wing.Rotation = -side * 26
		Draw.outline(wing, rgb(9, 11, 15), 2)
	end
	local plate = Draw.box(frame, "NameBar", w / 2, h - 17, w, 34, rgb(9, 11, 15))
	local name = Draw.text(plate, "Road", w * 0.36, 17, w * 0.68, 24, "", INK, nil, LEFT)
	local area = Draw.text(plate, "District", w * 0.84, 17, w * 0.28, 18, "", DIM, nil, RIGHT)

	local function update(info: any)
		local map: MapInfo? = info.map
		if not map then
			return
		end
		local geometry = map.geometry
		local zoom = MinimapGeometry.zoomFor(map.speed) * ScreenPages.MAP_ZOOM
		local turn = math.rad(-map.bearing)
		local cos, sin = math.cos(turn), math.sin(turn)
		local px, py = map.position.X * geometry.scale, map.position.Z * geometry.scale
		-- map pixels -> page pixels from the page's middle
		local function place(mx: number, my: number): (number, number)
			local dx, dy = (mx - px) * zoom, (my - py) * zoom
			return dx * cos - dy * sin, dx * sin + dy * cos + (oy - mh / 2)
		end
		local function draw(bar: Frame, x1: number, y1: number, x2: number, y2: number, thick: number): boolean
			local a, b, c, d = ScreenPages.clip(x1, y1, x2, y2, w, mh)
			if not a then
				return false
			end
			lay(bar, a + w / 2, b + mh / 2, c + w / 2, d + mh / 2, thick)
			return true
		end
		local reach = (w / 2 + h) / (geometry.scale * zoom) + geometry.cellSize * 0.5
		local near = MinimapGeometry.cellsNear(geometry, map.position.X, map.position.Z, reach)
		local used = 0
		-- the big roads first: they stay when the bars run out
		for _, class in { "Highway", "Arterial", "Ramp", "Street" } do
			for _, key in near do
				for _, segment in geometry.cells[key].segments do
					if segment.class ~= class or used >= #roads then
						continue
					end
					local along = math.rad(segment.angle)
					local hx, hy = math.cos(along) * segment.length / 2, math.sin(along) * segment.length / 2
					local x1, y1 = place(segment.x - hx, segment.y - hy)
					local x2, y2 = place(segment.x + hx, segment.y + hy)
					if draw(roads[used + 1], x1, y1, x2, y2, math.max(3, segment.width * zoom)) then
						used += 1
						local bar = roads[used]
						bar.BackgroundColor3 = Theme.Map.Road[class]
						bar.ZIndex = MinimapGeometry.CLASS_ORDER[class]
					end
				end
			end
		end
		for index = used + 1, #roads do
			roads[index].Visible = false
		end
		used = 0
		local points = map.route
		if points and #points >= 2 then
			local stride = math.max(1, math.ceil((#points - 1) / #route))
			for index = 1, #points - 1, stride do
				local a, b = points[index], points[math.min(index + stride, #points)]
				local x1, y1 = place(a.X * geometry.scale, a.Z * geometry.scale)
				local x2, y2 = place(b.X * geometry.scale, b.Z * geometry.scale)
				if used < #route and draw(route[used + 1], x1, y1, x2, y2, 7) then
					used += 1
					route[used].ZIndex = 6
				end
			end
		end
		for index = used + 1, #route do
			route[index].Visible = false
		end
		local function dot(mark: Frame, at: Vector3?)
			if not at then
				mark.Visible = false
				return
			end
			local mx, my = place(at.X * geometry.scale, at.Z * geometry.scale)
			-- off the page: kept at its edge, so the direction still shows
			local left = math.clamp(mx, 12 - w / 2, w / 2 - 12)
			local top = math.clamp(my, 12 - mh / 2, mh / 2 - 12)
			mark.Position = UDim2.fromOffset(left + w / 2, top + mh / 2)
			mark.ZIndex = 7
			mark.Visible = true
		end
		dot(call, map.call)
		dot(suspect, map.suspect)
		set(name, map.road)
		set(area, map.district)
	end
	me.ZIndex, plate.ZIndex = 8, 9
	return { frame = frame, update = update }
end

function ScreenPages.radio(root: Instance, x: number, y: number, w: number, h: number): Page
	local frame = page(root, "Radio", x, y, w, h, rgb(7, 9, 13))
	local rows: { { box: Frame, who: TextLabel, text: TextLabel, clock: TextLabel } } = {}
	local pitch = h / ScreenPages.LINES
	for index = 1, ScreenPages.LINES do
		local row = Draw.box(frame, "Line", w / 2, pitch * (index - 0.5), w - 16, pitch - 6, ROW)
		Draw.round(row, 6)
		local text =
			Draw.text(row, "Text", w / 2 + 52, (pitch - 6) / 2, w - 140, pitch - 10, "", INK, Draw.MEDIUM, LEFT)
		text.TextSize = 20
		text.TextWrapped = true
		text.TextTruncate = Enum.TextTruncate.AtEnd
		rows[index] = {
			box = row,
			who = Draw.text(row, "Who", 60, pitch * 0.32, 100, 18, "", AMBER, nil, LEFT),
			clock = Draw.text(row, "Clock", 60, pitch * 0.64, 100, 16, "", DIM, Draw.MEDIUM, LEFT),
			text = text,
		}
	end
	local empty = Draw.text(frame, "Empty", w / 2, h / 2, w, 24, "NO RADIO TRAFFIC YET", DIM)
	local function update(info: any)
		local log: { LogLine } = info.log
		empty.Visible = #log == 0
		for index, row in rows do
			-- newest line at the bottom
			local line = log[#log - ScreenPages.LINES + index]
			if #log < ScreenPages.LINES then
				line = log[index]
			end
			row.box.Visible = line ~= nil
			set(row.who, if line then line.who else "")
			set(row.clock, if line then line.clock else "")
			set(row.text, if line then line.text else "")
		end
	end
	return { frame = frame, update = update }
end

function ScreenPages.plate(root: Instance, x: number, y: number, w: number, h: number): Page
	local frame = page(root, "Plates", x, y, w, h, rgb(7, 9, 13))
	-- the newest read, drawn as a plate
	local shield = Draw.box(frame, "Shield", 132, h * 0.3, 236, 84, rgb(238, 238, 232))
	Draw.round(shield, 10)
	Draw.outline(shield, rgb(40, 70, 140), 4)
	local big = Draw.text(shield, "Plate", 118, 42, 228, 46, "", rgb(24, 34, 80), Enum.Font.Code)
	local result = Draw.text(frame, "Result", 270 + (w - 280) / 2, h * 0.16, w - 280, 32, "", GREEN, nil, LEFT)
	local look = Draw.text(frame, "Look", 270 + (w - 280) / 2, h * 0.32, w - 280, 22, "", INK, nil, LEFT)
	local speed = Draw.text(frame, "Speed", 270 + (w - 280) / 2, h * 0.45, w - 280, 20, "", DIM, nil, LEFT)
	local rows: { { box: Frame, plate: TextLabel, look: TextLabel, result: TextLabel } } = {}
	local top, pitch = h * 0.58, h * 0.42 / (ScreenPages.READS - 1)
	for index = 1, ScreenPages.READS - 1 do
		local box = Draw.box(frame, "Read", w / 2, top + pitch * (index - 0.5), w - 16, pitch - 4, ROW)
		Draw.round(box, 6)
		local middle = (pitch - 4) / 2
		rows[index] = {
			box = box,
			plate = Draw.text(box, "Plate", 84, middle, 150, 20, "", INK, Enum.Font.Code, LEFT),
			look = Draw.text(box, "Look", w / 2, middle, w - 330, 17, "", DIM, nil, LEFT),
			result = Draw.text(box, "Result", w - 86, middle, 120, 17, "", GREEN, nil, RIGHT),
		}
	end
	local function update(info: any)
		local reads: { PlateLine } = info.reads
		local newest = reads[1]
		shield.Visible = newest ~= nil
		set(big, if newest then newest.plate else "")
		set(result, if not newest then "" elseif newest.suspect then "WANTED" else "NO RECORD")
		result.TextColor3 = if newest and newest.suspect then RED else GREEN
		set(look, if newest then newest.look else "NO PLATE READ YET")
		set(speed, if newest then newest.speed .. "  IN A " .. newest.limit else "DRIVE UP BEHIND A CAR")
		for index, row in rows do
			local read = reads[index + 1]
			row.box.Visible = read ~= nil
			if read then
				set(row.plate, read.plate)
				set(row.look, read.look)
				set(row.result, if read.suspect then "WANTED" else "CLEAR")
				row.result.TextColor3 = if read.suspect then RED else GREEN
			end
		end
	end
	return { frame = frame, update = update }
end

ScreenPages.GUIDES = { 2, 6, 11, 18 } -- studs behind the bumper, red to green
local GUIDE_COLORS = { RED, AMBER, GREEN }

-- Points of the path the car takes backwards: car space, `side` -1 or 1. Pure.
function ScreenPages.guide(info: ReverseInfo, side: number, back: number, rear: number): Vector3
	local bend = math.tan(math.rad(info.steer * info.lock)) / math.max(info.wheelbase, 1)
	local d = back + info.overhang
	return Vector3.new(side * (info.half + 0.3) + bend * d * d / 2, info.ground, rear + back)
end

function ScreenPages.reversing(
	root: Instance,
	w: number,
	h: number,
	lens: RearView.Lens,
	mount: (parent: Instance) -> ()
): Page
	local frame = page(root, "Reversing", w / 2, h / 2, w, h, rgb(4, 5, 7))
	frame.ZIndex = 20
	local picture = Draw.box(frame, "Camera", w / 2, h / 2, w, h, rgb(4, 5, 7))
	mount(picture)
	local lines = bars(frame, "Guide", 9, GREEN)
	local title = Draw.text(frame, "Title", w / 2, 26, w - 40, 20, "REAR CAMERA  CHECK SURROUNDINGS", INK, Draw.MEDIUM)
	local gap = Draw.text(frame, "Gap", w / 2, h - 28, w - 40, 32, "", AMBER)
	title.ZIndex, gap.ZIndex = 4, 4
	local rear = lens.from.Z - 0.1
	local function update(info: any)
		local reverse: ReverseInfo? = info.reverse
		if not reverse then
			return
		end
		local used = 0
		local marks = ScreenPages.GUIDES
		local function line(a: Vector3, b: Vector3, color: Color3, thick: number)
			used += 1
			local bar = lines[used]
			local ax, ay = RearView.project(lens, a, w, h)
			local bx, by = RearView.project(lens, b, w, h)
			if ax and bx then
				local x1, y1, x2, y2 =
					ScreenPages.clip(ax :: number - w / 2, ay - h / 2, bx :: number - w / 2, by - h / 2, w, h)
				if x1 ~= nil then
					local left: number = x1
					lay(bar, left + w / 2, y1 + h / 2, x2 + w / 2, y2 + h / 2, thick)
					bar.BackgroundColor3 = color
					bar.ZIndex = 3
					return
				end
			end
			bar.Visible = false
		end
		for index = 1, 3 do
			local near, far = marks[index], marks[index + 1]
			local color = GUIDE_COLORS[index]
			for _, side in { -1, 1 } do
				line(
					ScreenPages.guide(reverse, side, near, rear),
					ScreenPages.guide(reverse, side, far, rear),
					color,
					6
				)
			end
			line(ScreenPages.guide(reverse, -1, near, rear), ScreenPages.guide(reverse, 1, near, rear), color, 5)
		end
		set(gap, reverse.gapText)
		gap.TextColor3 = if reverse.gap and reverse.gap < marks[2] then RED else AMBER
	end
	return { frame = frame, update = update }
end

return ScreenPages
