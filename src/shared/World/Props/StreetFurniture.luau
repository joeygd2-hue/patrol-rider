--!strict
--[[
	StreetFurniture — street lights (tag StreetLight), traffic lights at
	signalised stop lines (tag TrafficLight, attributes SignalId/SignalGroup,
	lamp children Red/Yellow/Green), overhead exit and rest-area signs on the
	Beltway and speed-limit signs. Lights are built switched off; the client
	EnvironmentController turns them on at dusk.
]]

local Kit = require(script.Parent.Parent.Build.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local GameConfig = require(script.Parent.Parent.Parent.Config.GameConfig)
local Units = require(script.Parent.Parent.Parent.Core.Units)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan
type Lane = PlanTypes.Lane
export type Job = () -> ()

local C = WorldConfig.Colors
local F = WorldConfig.Furniture
local LAMPS = WorldConfig.SignalLamps
local HW = WorldConfig.Highway
local LANE = WorldConfig.LaneWidth

local StreetFurniture = {}

local function flatRight(direction: Vector3): Vector3
	local flat = Vector3.new(-direction.Z, 0, direction.X)
	return if flat.Magnitude > 1e-6 then flat.Unit else Vector3.new(1, 0, 0)
end

-- A lamp at the arm tip: dark housing over a lens (tag StreetLight,
-- attribute Lamp = kind) carrying a switched-off SpotLight. The client lights
-- the lens at dusk and enables only the nearest SpotLights.
local function lampHead(
	kit: Kit,
	tip: Vector3,
	toward: Vector3,
	kind: string,
	roadY: number,
	parent: Instance?
): BasePart
	local look = WorldConfig.Lights.kinds[kind]
	local housingAt = tip - Vector3.new(0, 0.1, 0)
	kit:part("StreetLights", {
		size = Vector3.new(1.8, 0.5, 3.4),
		cframe = CFrame.lookAt(housingAt, housingAt + toward),
		color = C.LampHousing,
		material = Enum.Material.Metal,
		name = "LampHousing",
		parent = parent,
	})
	local lensAt = tip - Vector3.new(0, 0.5, 0)
	local head = kit:part("StreetLights", {
		size = Vector3.new(1.6, 0.35, 3.2),
		cframe = CFrame.lookAt(lensAt, lensAt + toward),
		color = C.LampOff,
		material = Enum.Material.SmoothPlastic,
		name = "LampHead",
		parent = parent,
	})
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = look.angle
	light.Range = look.range
	light.Brightness = look.brightness
	light.Color = look.light
	light.Shadows = false
	light.Enabled = false
	light.Parent = head
	head:SetAttribute("Lamp", kind)
	head:SetAttribute("RoadY", roadY) -- road height under the lamp (wet-road streaks)
	head:AddTag(GameConfig.Tags.StreetLight)
	return head
end

-- One street light: pole at `foot`, arm reaching `reach` studs toward `toward`.
local function streetLight(
	kit: Kit,
	foot: Vector3,
	toward: Vector3,
	reach: number,
	height: number,
	kind: string,
	roadY: number
)
	local pole = kit:part("StreetLights", {
		size = Vector3.new(0.8, height, 0.8),
		cframe = CFrame.new(foot + Vector3.new(0, height / 2, 0)),
		color = C.Metal,
		material = Enum.Material.Metal,
		collide = true,
		name = "LightPole",
	})
	local tip = foot + toward * reach + Vector3.new(0, height, 0)
	local mid = (foot + Vector3.new(0, height, 0) + tip) / 2
	kit:part("StreetLights", {
		size = Vector3.new(0.5, 0.5, reach),
		cframe = CFrame.lookAt(mid, tip),
		color = C.Metal,
		material = Enum.Material.Metal,
		name = "LightArm",
		parent = pole.Parent,
	})
	lampHead(kit, tip, toward, kind, roadY, pole.Parent)
end

-- Median double-arm pole on the loop centre line: one pole, a crossbar
-- reaching `reach` to each side, a lamp over each carriageway's inner lane.
local function medianLight(kit: Kit, foot: Vector3, direction: Vector3, roadY: number)
	local height = F.medianPoleHeight
	local reach = F.medianArmReach
	local pole = kit:part("StreetLights", {
		size = Vector3.new(0.9, height, 0.9),
		cframe = CFrame.new(foot + Vector3.new(0, height / 2, 0)),
		color = C.Metal,
		material = Enum.Material.Metal,
		collide = true,
		name = "LightPole",
	})
	local right = flatRight(direction)
	local top = foot + Vector3.new(0, height, 0)
	kit:part("StreetLights", {
		size = Vector3.new(reach * 2 + 1, 0.5, 0.5),
		cframe = CFrame.lookAt(top, top + direction),
		color = C.Metal,
		material = Enum.Material.Metal,
		name = "LightArm",
		parent = pole.Parent,
	})
	for _, side in { 1, -1 } do
		lampHead(kit, top + right * (side * reach), right * side, "sodium", roadY, pole.Parent)
	end
end

local function nearRamp(cells: { [number]: boolean }, p: Vector3): boolean
	local cx, cz = math.floor(p.X / 48), math.floor(p.Z / 48)
	for dx = -1, 1 do
		for dz = -1, 1 do
			if cells[(cx + dx) * 100000 + (cz + dz)] then
				return true
			end
		end
	end
	return false
end

-- Calls fn(position, direction) every `spacing` studs along a polyline.
local function along(points: { Vector3 }, spacing: number, first: number, fn: (Vector3, Vector3, number) -> ())
	local travelled, nextAt, index = 0, first, 0
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local segment = (b - a).Magnitude
		if segment > 1e-6 then
			local direction = (b - a) / segment
			while nextAt <= travelled + segment do
				index += 1
				fn(a + direction * (nextAt - travelled), direction, index)
				nextAt += spacing
			end
		end
		travelled += segment
	end
end

-- 48-stud cells of the decks of elevated city roads (overpasses): no
-- 36-stud median pole may stand under one.
local function overpassCells(plan: Plan): { [number]: boolean }
	local cells: { [number]: boolean } = {}
	for _, road in plan.roads do
		if road.class ~= "Highway" and road.elevated then
			for index = 2, #road.points do
				local a, b = road.points[index - 1], road.points[index]
				local steps = math.max(1, math.ceil((b - a).Magnitude / 24))
				for step = 0, steps do
					local p = a + (b - a) * (step / steps)
					cells[math.floor(p.X / 48) * 100000 + math.floor(p.Z / 48)] = true
				end
			end
		end
	end
	return cells
end

local function lightJobs(kit: Kit, plan: Plan, jobs: { Job })
	local overpasses = overpassCells(plan)
	-- both carriageways share the median: a pole is placed once (the second
	-- carriageway finds the first one's pole within half a spacing)
	local placed: { [number]: { Vector3 } } = {}
	local spacing = WorldConfig.Build.streetLightSpacing
	local function poleNear(p: Vector3): boolean
		local cx, cz = math.floor(p.X / spacing), math.floor(p.Z / spacing)
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, other in placed[(cx + dx) * 100000 + (cz + dz)] or {} do
					if (other - p).Magnitude < spacing / 2 then
						return true
					end
				end
			end
		end
		return false
	end
	for _, road in plan.roads do
		if road.tunnel then
			continue
		end
		if road.class == "Highway" then
			table.insert(jobs, function()
				along(road.points, spacing, 90, function(p: Vector3, direction: Vector3)
					local foot = p - flatRight(direction) * (road.width / 2) -- loop centre line
					if nearRamp(overpasses, foot) or poleNear(foot) then
						return
					end
					local key = math.floor(foot.X / spacing) * 100000 + math.floor(foot.Z / spacing)
					placed[key] = placed[key] or {}
					table.insert(placed[key], foot)
					medianLight(kit, foot, direction, p.Y)
				end)
			end)
		elseif (road.class == "Arterial" or road.class == "Street") and not road.oneWay and not road.elevated then
			local kind = if road.district == "Downtown" then "led" else "sodium"
			table.insert(jobs, function()
				along(
					road.points,
					WorldConfig.Build.cityLightSpacing,
					40,
					function(p: Vector3, direction: Vector3, index: number)
						local side = if index % 2 == 0 then 1 else -1
						local right = flatRight(direction) * side
						streetLight(
							kit,
							p + right * (road.width / 2 + 3) + Vector3.new(0, 0.7, 0),
							-right,
							5,
							18,
							kind,
							p.Y
						)
					end
				)
			end)
		end
	end
end

local function trafficLightJobs(kit: Kit, plan: Plan, jobs: { Job })
	-- One head per signalised approach, built over its rightmost lane.
	table.insert(jobs, function()
		for _, lane in plan.lanes do
			if lane.control ~= "signal" or lane.right ~= nil or lane.connector then
				continue
			end
			local count = #lane.points
			local finish = lane.points[count]
			local direction = (finish - lane.points[count - 1]).Unit
			local right = flatRight(direction)
			local lanesAcross = 1
			local cursor: Lane = lane
			while cursor.left and plan.lanes[cursor.left].control == "signal" do
				lanesAcross += 1
				cursor = plan.lanes[cursor.left]
			end
			local foot = finish + right * (LANE / 2 + 6)
			local model = Instance.new("Model")
			model.Name = "TrafficLight"
			model:SetAttribute("SignalId", lane.signalId)
			model:SetAttribute("SignalGroup", lane.signalGroup)
			kit:part("TrafficLights", {
				size = Vector3.new(0.9, 22, 0.9),
				cframe = CFrame.new(foot + Vector3.new(0, 11, 0)),
				color = C.Metal,
				material = Enum.Material.Metal,
				collide = true,
				name = "Pole",
				parent = model,
			})
			local reach = 6 + (lanesAcross - 0.5) * LANE
			local armMid = foot - right * (reach / 2) + Vector3.new(0, 21, 0)
			kit:part("TrafficLights", {
				size = Vector3.new(reach, 0.6, 0.6),
				cframe = CFrame.lookAt(armMid, armMid + direction),
				color = C.Metal,
				material = Enum.Material.Metal,
				name = "Arm",
				parent = model,
			})
			local headPos = foot - right * (reach - LANE / 2) + Vector3.new(0, 18, 0)
			local facing = CFrame.lookAt(headPos, headPos - direction)
			kit:part("TrafficLights", {
				size = Vector3.new(2.2, 6.6, 1.6),
				cframe = facing,
				color = Color3.fromRGB(30, 30, 30),
				material = Enum.Material.SmoothPlastic,
				name = "Housing",
				parent = model,
			})
			for index, name in { "Red", "Yellow", "Green" } do
				local look = LAMPS[name]
				kit:part("TrafficLights", {
					size = Vector3.new(1.5, 1.5, 0.3),
					cframe = facing * CFrame.new(0, 2.1 * (2 - index), -0.85),
					color = look.off,
					material = Enum.Material.SmoothPlastic,
					name = name,
					parent = model,
				})
			end
			model.Parent = kit:chunk("TrafficLights", foot)
			model:AddTag(GameConfig.Tags.TrafficLight)
		end
	end)
end

local function signBoard(
	kit: Kit,
	centre: Vector3,
	facingDirection: Vector3,
	size: Vector3,
	text: string,
	color: Color3,
	parent: Instance?,
	textColor: Color3?
): BasePart
	local board = kit:part("Signs", {
		size = size,
		cframe = CFrame.lookAt(centre, centre + facingDirection),
		color = color,
		material = Enum.Material.SmoothPlastic,
		name = "SignBoard",
		parent = parent,
	})
	kit:text(board, Enum.NormalId.Front, text, textColor or Color3.new(1, 1, 1))
	return board
end

local function nearestIntersectionName(plan: Plan, position: Vector3): string?
	local best, bestDistance = nil, math.huge
	for _, intersection in plan.intersections do
		local d = (intersection.position - position).Magnitude
		if intersection.radius > 0 and d < bestDistance then
			best, bestDistance = intersection, d
		end
	end
	return if best then best.roadNames[1] else nil
end

local function signJobs(kit: Kit, plan: Plan, jobs: { Job })
	table.insert(jobs, function()
		-- overhead gantry where each deceleration lane begins
		for _, lane in plan.lanes do
			if lane.class ~= "Ramp" or not lane.left or lane.turn == "merge" then
				continue
			end
			if plan.lanes[lane.left].class ~= "Highway" or #lane.next ~= 1 then
				continue
			end
			local ramp = plan.lanes[lane.next[1]]
			local text: string
			if string.find(ramp.roadName, "Rest Area") then
				text = `{string.upper(ramp.roadName)}\nFUEL  FOOD  NEXT RIGHT`
			else
				local exit = string.match(ramp.roadName, "Exit (%d+)") or "?"
				local last = ramp.points[#ramp.points]
				local destination = nearestIntersectionName(plan, last) or HW.name
				text = `EXIT {exit}\n{string.upper(destination)}\nNEXT RIGHT`
			end
			local p, q = lane.points[1], lane.points[2]
			local direction = Vector3.new(q.X - p.X, 0, q.Z - p.Z).Unit
			local right = flatRight(direction)
			local loopOffset = HW.medianHalf + (HW.lanes - 0.5) * LANE
			local leftFoot = p - right * (loopOffset - 1.5)
			local rightFoot = p + right * (LANE + HW.shoulder + 4)
			local height = 34 -- panel bottom 19 studs over the road (>= 18.6 clearance, note 12)
			for _, foot in { leftFoot, rightFoot } do
				kit:part("Signs", {
					size = Vector3.new(1.4, height, 1.4),
					cframe = CFrame.new(foot + Vector3.new(0, height / 2, 0)),
					color = C.Metal,
					material = Enum.Material.Metal,
					collide = true,
					name = "GantryPost",
				})
			end
			local span = (rightFoot - leftFoot).Magnitude
			local beamMid = (leftFoot + rightFoot) / 2 + Vector3.new(0, height - 1, 0)
			kit:part("Signs", {
				size = Vector3.new(span, 2.4, 1.6),
				cframe = CFrame.lookAt(beamMid, beamMid + direction),
				color = C.Metal,
				material = Enum.Material.Metal,
				name = "GantryBeam",
			})
			-- 25 x 13 panel: white border plate, green face 0.4 inside it, text
			local panelSize = F.gantryPanel
			local border = F.gantryBorder
			local panelCentre = p - right * 6 + Vector3.new(0, height - 2 - panelSize.Y / 2, 0) - direction * 1.2
			local plate = kit:part("Signs", {
				size = panelSize,
				cframe = CFrame.lookAt(panelCentre, panelCentre - direction),
				color = Color3.fromRGB(240, 240, 236),
				material = Enum.Material.SmoothPlastic,
				name = "SignBorder",
			})
			local faceCentre = panelCentre - direction * (panelSize.Z / 2 + 0.05)
			signBoard(
				kit,
				faceCentre,
				-direction,
				Vector3.new(panelSize.X - border * 2, panelSize.Y - border * 2, 0.1),
				text,
				F.signGreen,
				plate.Parent
			)
			-- exit tab on the top-right corner
			local exitNumber = string.match(text, "^EXIT (%d+)")
			if exitNumber then
				local tabCentre = faceCentre + right * (panelSize.X / 2 - 3) + Vector3.new(0, panelSize.Y / 2 + 1.75, 0)
				signBoard(
					kit,
					tabCentre,
					-direction,
					Vector3.new(5, 3.5, 0.2),
					`EXIT {exitNumber}`,
					F.signGreen,
					plate.Parent
				).Name =
					"ExitTab"
			end
			-- two flood lights below the panel aimed up at its face (on at night)
			for _, offset in { -6, 6 } do
				local floodAt = panelCentre - direction * 2 + right * offset - Vector3.new(0, panelSize.Y / 2 + 0.6, 0)
				local flood = kit:part("Signs", {
					size = Vector3.new(0.8, 0.5, 0.8),
					cframe = CFrame.lookAt(floodAt, floodAt - direction),
					color = C.LampHousing,
					material = Enum.Material.Metal,
					name = "SignFlood",
					parent = plate.Parent,
				})
				local light = Instance.new("SpotLight")
				light.Face = Enum.NormalId.Top
				light.Angle = 70
				light.Range = F.signFloodRange
				light.Brightness = 1
				light.Color = Color3.fromRGB(235, 240, 255)
				light.Shadows = false
				light.Enabled = false
				light.Parent = flood
				flood:AddTag(WorldConfig.Tags.SignFlood)
			end
		end
	end)

	table.insert(jobs, function()
		-- speed limits: Beltway sections where the limit changes, city roads once per direction
		local previous: { [number]: number } = {}
		for _, lane in plan.lanes do
			for _, nextId in lane.next do
				previous[nextId] = lane.id
			end
		end
		for _, road in plan.roads do
			local first = plan.lanes[road.laneIds[1]]
			local before = previous[first.id]
			local show = false
			if road.class == "Highway" then
				show = before ~= nil and math.abs(plan.lanes[before].speedLimit - road.speedLimit) > 0.5
			elseif (road.class == "Arterial" or road.class == "Street") and not road.oneWay and not road.elevated then
				show = (road.points[1] - road.points[#road.points]).Magnitude > 260
			end
			if not show then
				continue
			end
			local p, q = road.points[1], road.points[2]
			local direction = Vector3.new(q.X - p.X, 0, q.Z - p.Z).Unit
			local right = flatRight(direction)
			local foot = p + direction * 30 + right * (road.width / 2 + 3)
			local post = kit:part("Signs", {
				size = Vector3.new(0.5, 9, 0.5),
				cframe = CFrame.new(foot + Vector3.new(0, 4.5, 0)),
				color = C.Metal,
				material = Enum.Material.Metal,
				collide = true,
				name = "SignPost",
			})
			local mph = math.floor(Units.toMph(road.speedLimit) / 5 + 0.5) * 5
			signBoard(
				kit,
				foot + Vector3.new(0, 9.5, 0) - direction * 0.3,
				-direction,
				Vector3.new(3.6, 4.6, 0.3),
				`SPEED\nLIMIT\n{mph}`,
				Color3.fromRGB(245, 245, 245),
				post.Parent,
				Color3.new(0, 0, 0)
			).Name =
				"SpeedLimit"
		end
	end)
end

-- Jobs for every prop.
function StreetFurniture.jobs(kit: Kit, plan: Plan): { Job }
	local jobs: { Job } = {}
	lightJobs(kit, plan, jobs)
	trafficLightJobs(kit, plan, jobs)
	signJobs(kit, plan, jobs)
	return jobs
end

return StreetFurniture
