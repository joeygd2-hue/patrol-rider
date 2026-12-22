--!strict
--[[
	StreetFurniture — traffic lights at signalised stop lines (tag
	TrafficLight, attributes SignalId/SignalGroup, lamp children
	Red/Yellow/Green), overhead exit and rest-area signs on the Beltway and
	speed-limit signs. Street lights: StreetLights beside this file.
]]

local Kit = require(script.Parent.Parent.Build.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Staging = require(script.Parent.Parent.Build.Staging)
local StreetLights = require(script.Parent.StreetLights)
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

export type Gantry = {
	lane: PlanTypes.Lane, -- the deceleration lane it announces
	at: Vector3, -- start of that lane
	direction: Vector3,
	left: Vector3, -- feet: next to the median, and outside the shoulder
	right: Vector3,
}

-- Overhead sign gantries: one where each deceleration lane begins. Pure.
function StreetFurniture.gantries(plan: Plan): { Gantry }
	local result: { Gantry } = {}
	for _, lane in plan.lanes do
		if lane.class ~= "Ramp" or not lane.left or lane.turn == "merge" then
			continue
		end
		if plan.lanes[lane.left].class ~= "Highway" or #lane.next ~= 1 then
			continue
		end
		local p, q = lane.points[1], lane.points[2]
		local direction = Vector3.new(q.X - p.X, 0, q.Z - p.Z).Unit
		local right = flatRight(direction)
		local loopOffset = HW.medianHalf + (HW.lanes - 0.5) * HW.laneWidth
		-- no post on the strip where cars leave the motor pool yard
		p -= direction * Staging.stripAhead(plan, p + right * (HW.laneWidth + HW.shoulder + 4))
		table.insert(result, {
			lane = lane,
			at = p,
			direction = direction,
			left = p - right * (loopOffset - 1.5),
			right = p + right * (HW.laneWidth + HW.shoulder + 4),
		})
	end
	return result
end

local function signJobs(kit: Kit, plan: Plan, jobs: { Job })
	table.insert(jobs, function()
		for _, gantry in StreetFurniture.gantries(plan) do
			local lane = gantry.lane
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
			local p, direction = gantry.at, gantry.direction
			local right = flatRight(direction)
			local leftFoot, rightFoot = gantry.left, gantry.right
			local height = F.gantryHeight
			for _, foot in { leftFoot, rightFoot } do
				kit:part("Signs", {
					size = Vector3.new(F.gantryThick, height, F.gantryThick),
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
				size = Vector3.new(span, F.gantryThick, F.gantryThick),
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
	StreetLights.jobs(kit, plan, jobs)
	trafficLightJobs(kit, plan, jobs)
	signJobs(kit, plan, jobs)
	return jobs
end

return StreetFurniture
