--!strict
--[[
	StreetFurniture — overhead signs before the exits and speed limit signs on
	the outer wall. Street lights: StreetLights beside this file.
]]

local Kit = require(script.Parent.Parent.Build.Kit)
local Layout = require(script.Parent.Parent.Map.Layout)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local StreetLights = require(script.Parent.StreetLights)
local Units = require(script.Parent.Parent.Parent.Core.Units)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan
export type Job = () -> ()

local C = WorldConfig.Colors
local F = WorldConfig.Furniture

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
	text: string,
}

-- Studs before the deceleration lane where an exit is announced, and the
-- line under its name there and at the lane itself.
local GANTRIES = {
	{ before = 1437, line = "EXIT 1/4 MILE" },
	{ before = 0, line = "EXIT RIGHT" },
}

-- Overhead sign gantries: before every deceleration lane and where it begins.
-- None in a tunnel. Pure.
function StreetFurniture.gantries(): { Gantry }
	local result: { Gantry } = {}
	for _, road in Layout.list do
		for _, aux in road.aux do
			if aux.kind ~= "off" or aux.drop then
				continue
			end
			local title = ""
			for _, ramp in Layout.ramps do
				if ramp.from.aux == aux.id then
					title = ramp.title
				end
			end
			for _, sign in GANTRIES do
				local u = aux.u0 - sign.before
				if not road.closed and u < 200 then
					continue
				end
				local s = Layout.station(road, aux.way, u)
				if Layout.inTunnel(road, s) then
					continue
				end
				local at, direction = Layout.pose(road, aux.way, u, Layout.offset(road, Layout.lanesAt(road, s)))
				table.insert(result, {
					at = at,
					direction = direction,
					left = (Layout.pose(road, aux.way, u, 1.2)),
					right = (Layout.pose(road, aux.way, u, Layout.half(road, s) + 1.6)),
					text = `{string.upper(title)}\n{sign.line}`,
				})
			end
		end
	end
	return result
end

local function signJobs(kit: Kit, plan: Plan, jobs: { Job })
	table.insert(jobs, function()
		for _, gantry in StreetFurniture.gantries() do
			local text = gantry.text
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
