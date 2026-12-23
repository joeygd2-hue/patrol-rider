--!strict
--[[
	StreetFurniture — overhead signs before the exits and speed limit signs on
	the outer wall. Street lights: StreetLights beside this file.
]]

local Kit = require(script.Parent.Parent.Build.Kit)
local Layout = require(script.Parent.Parent.Map.Layout)
local Signs = require(script.Parent.Parent.Map.Signs)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local RoadKitConfig = require(script.Parent.Parent.Parent.Config.RoadKitConfig)
local StreetLights = require(script.Parent.StreetLights)
local Units = require(script.Parent.Parent.Parent.Core.Units)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan
export type Job = () -> ()

local C = WorldConfig.Colors
local F = WorldConfig.Furniture
local SB = RoadKitConfig.signBridge

local StreetFurniture = {}

local function flatRight(direction: Vector3): Vector3
	local flat = Vector3.new(-direction.Z, 0, direction.X)
	return if flat.Magnitude > 1e-6 then flat.Unit else Vector3.new(1, 0, 0)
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

export type Gantry = {
	at: Vector3, -- road height, in the middle of the outermost lane
	direction: Vector3, -- of the traffic that reads it
	left: Vector3, -- feet: next to the median, and outside the wall
	right: Vector3,
	wide: boolean, -- two panels side by side (three lanes a side)
	text: string,
	through: string, -- the left panel of a wide one
}

-- Overhead sign gantries (Map/Signs), with the feet of their posts. Pure.
function StreetFurniture.gantries(): { Gantry }
	local result: { Gantry } = {}
	for _, sign in Signs.list() do
		local road, way, u = sign.road, sign.way, sign.u
		local at, direction = Layout.pose(road, way, u, Layout.offset(road, Layout.lanesAt(road, sign.s)))
		table.insert(result, {
			at = at,
			direction = direction,
			left = (Layout.pose(road, way, u, 1.2)),
			right = (Layout.pose(road, way, u, Layout.half(road, sign.s) + 1.6)),
			wide = road.lanes >= 3,
			text = `{string.upper(sign.title)}\n{sign.line}`,
			through = `{string.upper(road.title)}\nSTRAIGHT ON`,
		})
	end
	return result
end

-- A panel over the road: white border plate, green face inside it, the words,
-- a bare metal back for the other carriageway, and two lights below it aimed
-- up at its face (on at night).
local function panel(kit: Kit, centre: Vector3, direction: Vector3, size: Vector3, text: string)
	local right = flatRight(direction)
	local border = F.gantryBorder
	local plate = kit:part("Signs", {
		size = size,
		cframe = CFrame.lookAt(centre, centre - direction),
		color = Color3.fromRGB(240, 240, 236),
		material = Enum.Material.SmoothPlastic,
		name = "SignBorder",
	})
	signBoard(
		kit,
		centre - direction * (size.Z / 2 + 0.05),
		-direction,
		Vector3.new(size.X - border * 2, size.Y - border * 2, 0.1),
		text,
		F.signGreen,
		plate.Parent
	)
	local behind = centre + direction * (size.Z / 2 + 0.08)
	kit:part("Signs", {
		size = Vector3.new(size.X + 0.1, size.Y + 0.1, 0.16),
		cframe = CFrame.lookAt(behind, behind + direction),
		color = F.signBack,
		material = Enum.Material.Metal,
		name = "SignBack",
		parent = plate.Parent,
	})
	for _, offset in { -size.X / 4, size.X / 4 } do
		local floodAt = centre - direction * 2 + right * offset - Vector3.new(0, size.Y / 2 + 0.6, 0)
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

local function signJobs(kit: Kit, plan: Plan, jobs: { Job })
	table.insert(jobs, function()
		for _, gantry in StreetFurniture.gantries() do
			local direction = gantry.direction
			local right = flatRight(direction)
			local leftFoot, rightFoot = gantry.left, gantry.right
			local span = (rightFoot - leftFoot).Magnitude
			local height = SB.chord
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
			local middle = (leftFoot + rightFoot) / 2
			-- inside the upper chord of the modelled truss
			local beamAt = middle + Vector3.new(0, SB.chord, 0) - direction * 1.3
			kit:part("Signs", {
				size = Vector3.new(span, 0.25, 0.25),
				cframe = CFrame.lookAt(beamAt, beamAt + direction),
				color = C.Metal,
				material = Enum.Material.Metal,
				name = "GantryBeam",
			})
			local scale = span / (if gantry.wide then SB.span else SB.single)
			local size = Vector3.new(F.bridgePanel.X * scale, F.bridgePanel.Y, F.bridgePanel.Z)
			local texts = if gantry.wide then { [-1] = gantry.through, [1] = gantry.text } else { [0] = gantry.text }
			for side, text in texts do
				local centre = middle
					+ right * (side * SB.panel * scale)
					+ Vector3.new(0, SB.panelHeight, 0)
					- direction * SB.panelOut
				panel(kit, centre, direction, size, text)
			end
		end
	end)

	table.insert(jobs, function()
		-- speed limits where the limit changes, on the outer wall
		local previous: { [number]: number } = {}
		for _, lane in plan.lanes do
			for _, nextId in lane.next do
				previous[nextId] = lane.id
			end
		end
		for _, road in plan.roads do
			local before = previous[plan.lanes[road.laneIds[1]].id]
			if
				road.class ~= "Highway"
				or road.tunnel
				or not before
				or math.abs(plan.lanes[before].speedLimit - road.speedLimit) < 0.5
			then
				continue
			end
			local p, q = road.points[1], road.points[2]
			local direction = Vector3.new(q.X - p.X, 0, q.Z - p.Z).Unit
			local right = flatRight(direction)
			local foot = p + direction * 30 + right * (road.width / 2 + 0.5) + Vector3.new(0, 3, 0)
			local post = kit:part("Signs", {
				size = Vector3.new(0.5, 9, 0.5),
				cframe = CFrame.new(foot + Vector3.new(0, 4.5, 0)),
				color = C.Metal,
				material = Enum.Material.Metal,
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
	signJobs(kit, plan, jobs)
	return jobs
end

return StreetFurniture
