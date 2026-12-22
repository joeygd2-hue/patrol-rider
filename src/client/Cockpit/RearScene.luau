--!strict
--[[
	RearScene — what is behind the car, as plain boxes: the road (slab, guard
	rails, edge and lane lines), the nearest cars and patrol units, the
	skyline and the player's own flanks. The mirrors and the reversing camera
	(Cockpit/RearView) show it; Roblox cannot render the real world into a
	screen, so this small stand-in is drawn there instead.

	Everything is in the car's own space and swapped left for right (x -> -x),
	because that is what a mirror does. The scene is a fixed list of slots, so
	every view keeps one part per slot and only moves it.

		local scene = RearScene.new(graph, lanes)
		RearScene.update(scene, frame, cars, half, length, paint)   -- 20 times a second is plenty
		scene.slots[i] = { cframe, size, color, shown }
]]

local RearScene = {}

RearScene.STEPS = { -14, 6, 24, 50, 90, 150, 240, 380 } -- studs behind where the road is sampled
RearScene.DASHES = 5 -- per lane line
RearScene.DASH = { length = 10, gap = 30 }
RearScene.LINES = 4 -- lane lines at most (five lanes)
RearScene.CARS = 9
RearScene.CAR_RANGE = 380
RearScene.TOWERS = 12
RearScene.OFF_ROAD = 26 -- studs beyond the outer lanes: no road is shown
RearScene.RAIL = 5.5 -- studs from the outer lane edge to the guard rail

export type Slot = { cframe: CFrame, size: Vector3, color: Color3, neon: boolean, shown: boolean }
export type Car = {
	cframe: CFrame, -- on the ground under the middle of the car
	size: Vector3, -- width, height, length
	color: Color3,
	lights: boolean,
	beacon: Color3?, -- roof light of a patrol unit now, nil when off
}
export type Graph = {
	nearest: (any, Vector3, number?, Vector3?) -> any?,
	lane: (any, number) -> any,
	sampleCFrame: (any, number, number, number?) -> CFrame,
	length: (any, number) -> number,
}
export type Scene = {
	slots: { Slot },
	graph: Graph,
	previous: { [number]: number },
	order: { Car },
	road: number, -- first slot of each group
	dashes: number,
	cars: number,
	towers: number,
	ground: number,
	flank: number,
}

local rgb = Color3.fromRGB
local ASPHALT, RAIL, LINE = rgb(72, 73, 76), rgb(112, 114, 118), rgb(214, 214, 208)
local GROUND, GLASS, SHADE = rgb(66, 72, 60), rgb(20, 24, 30), rgb(16, 16, 18)
local LAMP_ON, LAMP_OFF = rgb(255, 246, 224), rgb(150, 154, 160)
local ROAD_SLOTS = 5 -- slab, two rails, two edge lines per stretch
local CAR_SLOTS = 6 -- shade, body, cabin, two lamps, beacon

-- A frame seen in a mirror: the scene swapped left for right. The boxes are
-- symmetric, so the result is again an ordinary rotation. Pure.
function RearScene.swap(cframe: CFrame): CFrame
	local p, r, u = cframe.Position, cframe.RightVector, cframe.UpVector
	return CFrame.fromMatrix(Vector3.new(-p.X, p.Y, p.Z), Vector3.new(r.X, -r.Y, -r.Z), Vector3.new(-u.X, u.Y, u.Z))
end

function RearScene.new(graph: Graph, lanes: { any }): Scene
	local scene: Scene = {
		slots = {},
		graph = graph,
		previous = {},
		order = {},
		road = 0,
		dashes = 0,
		cars = 0,
		towers = 0,
		ground = 0,
		flank = 0,
	}
	for id, lane in lanes do
		for _, nextId in lane.next do
			-- the straight way back: a through lane before a ramp or a connector
			local known = scene.previous[nextId]
			if known == nil or (lanes[known].connector and not lane.connector) then
				scene.previous[nextId] = id
			end
		end
	end
	local slots = scene.slots
	local function group(count: number, color: Color3, neon: boolean?): number
		local first = #slots + 1
		for _ = 1, count do
			table.insert(slots, {
				cframe = CFrame.new(),
				size = Vector3.one,
				color = color,
				neon = neon == true,
				shown = false,
			})
		end
		return first
	end
	scene.ground = group(1, GROUND)
	scene.road = #slots + 1
	for _ = 1, #RearScene.STEPS - 1 do
		group(1, ASPHALT)
		group(2, RAIL)
		group(2, LINE)
	end
	scene.dashes = group(RearScene.LINES * RearScene.DASHES, LINE)
	scene.cars = #slots + 1
	for _ = 1, RearScene.CARS do
		group(1, SHADE)
		group(1, RAIL)
		group(1, GLASS)
		group(2, LAMP_OFF, true)
		group(1, LAMP_OFF, true)
	end
	scene.towers = group(RearScene.TOWERS, rgb(70, 78, 92))
	scene.flank = group(1, SHADE)
	return scene
end

-- Lane and position `back` studs behind (laneId, s), following the road.
function RearScene.behind(scene: Scene, laneId: number, s: number, back: number): (number, number)
	local at = s - back
	for _ = 1, 12 do
		if at >= 0 then
			local over = at - scene.graph:length(laneId)
			return laneId, if over > 0 then scene.graph:length(laneId) else at
		end
		local before = scene.previous[laneId]
		if not before then
			return laneId, 0
		end
		laneId = before
		at += scene.graph:length(laneId)
	end
	return laneId, math.max(at, 0)
end

local function put(slot: Slot, cframe: CFrame, size: Vector3)
	slot.cframe = RearScene.swap(cframe)
	slot.size = size
	slot.shown = true
end

local function hide(scene: Scene, first: number, count: number)
	for index = first, first + count - 1 do
		scene.slots[index].shown = false
	end
end

-- A box from a to b (centres of its ends), `up` studs above the line.
local function beam(slot: Slot, a: Vector3, b: Vector3, width: number, height: number, up: number)
	local lift = Vector3.new(0, up + height / 2, 0)
	local length = (b - a).Magnitude
	if length < 0.1 then
		slot.shown = false
		return
	end
	put(slot, CFrame.lookAt((a + b) / 2 + lift, b + lift), Vector3.new(width, height, length + 0.3))
end

-- Lanes to the left and right of `laneId`, and the half widths they add up to.
local function edges(scene: Scene, laneId: number): (number, number, number)
	local lane = scene.graph:lane(laneId)
	local half = lane.width / 2
	local left, right, count = half, half, 0
	local step = lane.left
	while step and count < 6 do
		local other = scene.graph:lane(step)
		left += other.width
		step, count = other.left, count + 1
	end
	step = lane.right
	while step and count < 6 do
		local other = scene.graph:lane(step)
		right += other.width
		step, count = other.right, count + 1
	end
	return left, right, lane.width
end

local function drawRoad(scene: Scene, frame: CFrame)
	local graph, slots = scene.graph, scene.slots
	local count = (#RearScene.STEPS - 1) * ROAD_SLOTS
	local dashes = RearScene.LINES * RearScene.DASHES
	local here = graph:nearest(frame.Position, 60, frame.LookVector)
	if here then
		local left, right = edges(scene, here.laneId)
		if here.lateral > right + RearScene.OFF_ROAD or here.lateral < -left - RearScene.OFF_ROAD then
			here = nil
		end
	end
	if not here then
		hide(scene, scene.road, count)
		hide(scene, scene.dashes, dashes)
		return
	end
	local points: { { Vector3 } } = {}
	for index, back in RearScene.STEPS do
		local laneId, s = RearScene.behind(scene, here.laneId, here.s, back)
		local left, right = edges(scene, laneId)
		local rail = RearScene.RAIL
		local row = {}
		for column, lateral in { (right - left) / 2, -left - rail, right + rail, -left + 0.4, right - 0.4 } do
			row[column] = frame:PointToObjectSpace(graph:sampleCFrame(laneId, s, lateral).Position)
		end
		row[6] = Vector3.new(left + right + 2 * rail, 0, 0)
		points[index] = row
	end
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local first = scene.road + (index - 1) * ROAD_SLOTS
		beam(slots[first], a[1], b[1], a[6].X, 0.2, -0.2)
		beam(slots[first + 1], a[2], b[2], 0.7, 2.7, 0)
		beam(slots[first + 2], a[3], b[3], 0.7, 2.7, 0)
		beam(slots[first + 3], a[4], b[4], 0.5, 0.05, 0)
		beam(slots[first + 4], a[5], b[5], 0.5, 0.05, 0)
	end
	-- lane lines: dashes painted on the road, so they run away behind the car
	local left, right, width = edges(scene, here.laneId)
	local lines = math.clamp(math.floor((left + right) / width + 0.5) - 1, 0, RearScene.LINES)
	local spacing = RearScene.DASH.length + RearScene.DASH.gap
	for line = 1, RearScene.LINES do
		for k = 1, RearScene.DASHES do
			local slot = slots[scene.dashes + (line - 1) * RearScene.DASHES + k - 1]
			if line > lines then
				slot.shown = false
			else
				local back = here.s % spacing + (k - 1) * spacing
				local laneId, s = RearScene.behind(scene, here.laneId, here.s, back)
				local pose = graph:sampleCFrame(laneId, s, -left + line * width)
				put(
					slot,
					frame:ToObjectSpace(pose) * CFrame.new(0, 0.05, 0),
					Vector3.new(0.45, 0.05, RearScene.DASH.length)
				)
			end
		end
	end
end

local function drawCars(scene: Scene, frame: CFrame, cars: { Car })
	local order = scene.order
	table.clear(order)
	for _, car in cars do
		local p = frame:PointToObjectSpace(car.cframe.Position)
		if p.Z > -4 and p.Z < RearScene.CAR_RANGE and math.abs(p.X) < 120 then
			table.insert(order, car)
		end
	end
	local origin = frame.Position
	table.sort(order, function(a: Car, b: Car)
		return (a.cframe.Position - origin).Magnitude < (b.cframe.Position - origin).Magnitude
	end)
	for index = 1, RearScene.CARS do
		local first = scene.cars + (index - 1) * CAR_SLOTS
		local car = order[index]
		if not car then
			hide(scene, first, CAR_SLOTS)
			continue
		end
		local slots = scene.slots
		local w, h, l = car.size.X, car.size.Y, car.size.Z
		local at = frame:ToObjectSpace(car.cframe) * CFrame.new(0, h / 2, 0)
		put(slots[first], at * CFrame.new(0, -h * 0.42, 0), Vector3.new(w * 0.94, h * 0.18, l * 0.96))
		put(slots[first + 1], at * CFrame.new(0, -h * 0.12, 0), Vector3.new(w, h * 0.42, l))
		put(slots[first + 2], at * CFrame.new(0, h * 0.28, l * 0.06), Vector3.new(w * 0.8, h * 0.38, l * 0.5))
		slots[first + 1].color = car.color
		for side = 0, 1 do
			local lamp = slots[first + 3 + side]
			local x = (side * 2 - 1) * w * 0.36
			put(lamp, at * CFrame.new(x, -h * 0.08, -l / 2), Vector3.new(w * 0.2, h * 0.13, 0.3))
			lamp.color = if car.lights then LAMP_ON else LAMP_OFF
		end
		local beacon = slots[first + 5]
		beacon.shown = false
		if car.beacon then
			put(beacon, at * CFrame.new(0, h * 0.54, 0), Vector3.new(w * 0.62, h * 0.1, 0.9))
			beacon.color = car.beacon
		end
	end
end

-- Writes everything behind a car at `frame` (its chassis). `half` and
-- `length`: the car's own half width and length, `paint` its colour.
function RearScene.update(scene: Scene, frame: CFrame, cars: { Car }, half: number, length: number, paint: Color3)
	local slots = scene.slots
	-- heading only: the ground and the skyline stay level when the car pitches
	local flat = Vector3.new(frame.LookVector.X, 0, frame.LookVector.Z)
	local level = if flat.Magnitude > 1e-3 then CFrame.lookAt(frame.Position, frame.Position + flat) else frame
	put(slots[scene.ground], frame:ToObjectSpace(level) * CFrame.new(0, -3.2, 700), Vector3.new(3000, 0.2, 1500))
	drawRoad(scene, frame)
	drawCars(scene, frame, cars)
	for index = 1, RearScene.TOWERS do
		-- fixed directions in the world, so they swing past in a bend
		local bearing = math.rad(index * 360 / RearScene.TOWERS + (index * 37) % 17)
		local tall = 70 + (index * 53) % 90
		local spot = frame.Position + Vector3.new(math.sin(bearing) * 1000, tall / 2 - 10, math.cos(bearing) * 1000)
		put(
			slots[scene.towers + index - 1],
			frame:ToObjectSpace(CFrame.lookAt(spot, Vector3.new(frame.Position.X, spot.Y, frame.Position.Z))),
			Vector3.new(60 + (index * 29) % 70, tall, 40)
		)
	end
	local own = slots[scene.flank]
	put(own, CFrame.new(0, -0.2, length * 0.24), Vector3.new(half * 2, 2.6, length * 0.46))
	own.color = paint
end

return RearScene
