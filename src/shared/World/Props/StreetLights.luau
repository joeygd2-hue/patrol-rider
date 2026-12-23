--!strict
--[[
	StreetLights — every lamp beside a road: double-arm poles on the median of
	the expressway, single ones on the outer walls of the ramps (low where
	another road passes above). No open road is without one
	(tests/specs/world/StreetLights.spec.luau).

	The server builds a pole and the lens (tag StreetLight) with a switched-off
	SpotLight. Attributes on the lens: Lamp = kind (WorldConfig.Lights.kinds),
	RoadY = road height under it, Arm = offset from the lens to its pole's top.
	The client (Environment/Lamps) adds the dark housing and the arm, which are
	never replicated, lights the lens at dusk and enables the nearest lights.
	Near the camera all of them get a modelled pole over them (Build/RoadKit),
	which reads their places from `medianPoles` and `rampLamps`.
]]

local Decks = require(script.Parent.Parent.Map.Decks)
local Kit = require(script.Parent.Parent.Build.Kit)
local Layout = require(script.Parent.Parent.Map.Layout)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Staging = require(script.Parent.Parent.Build.Staging)
local GameConfig = require(script.Parent.Parent.Parent.Config.GameConfig)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan
type Road = PlanTypes.Road
export type Job = () -> ()

local C = WorldConfig.Colors
local F = WorldConfig.Furniture
local BUILD = WorldConfig.Build
local X = WorldConfig.Expressway

local StreetLights = {}

StreetLights.LENS_DROP = 0.5 -- lens centre below the top of its pole

local function flatRight(direction: Vector3): Vector3
	local flat = Vector3.new(-direction.Z, 0, direction.X)
	return if flat.Magnitude > 1e-6 then flat.Unit else Vector3.new(1, 0, 0)
end

-- The lens under `top + arm`, where `top` is the pole's top.
local function lampHead(kit: Kit, top: Vector3, arm: Vector3, kind: string, roadY: number, parent: Instance?)
	local look = WorldConfig.Lights.kinds[kind]
	local at = top + arm - Vector3.new(0, StreetLights.LENS_DROP, 0)
	local head = kit:part("StreetLights", {
		size = F.medianLens,
		cframe = CFrame.lookAt(at, at + arm),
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
	head:SetAttribute("Arm", top - at)
	head:SetAttribute("RoadY", roadY) -- also for the wet-road streaks
	head:AddTag(GameConfig.Tags.StreetLight)
end

local function pole(kit: Kit, foot: Vector3, height: number, thick: number): (Vector3, Instance?)
	local part = kit:part("StreetLights", {
		size = Vector3.new(thick, height, thick),
		cframe = CFrame.new(foot + Vector3.new(0, height / 2, 0)),
		color = C.Metal,
		material = Enum.Material.Metal,
		collide = true,
		name = "LightPole",
	})
	return foot + Vector3.new(0, height, 0), part.Parent
end

-- Calls fn(position, direction, index) every `spacing` studs along a polyline.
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

local function lengthOf(points: { Vector3 }): number
	local total = 0
	for i = 2, #points do
		total += (points[i] - points[i - 1]).Magnitude
	end
	return total
end

local function cellKey(cx: number, cz: number): number
	return cx * 100000 + cz
end

local OVER = 40 -- cell size, and studs from a pole to a ramp that crosses over it

-- Points of every ramp by cell: a pole may not stand under one.
local function rampCells(plan: Plan): { [number]: { Vector3 } }
	local cells: { [number]: { Vector3 } } = {}
	for _, road in plan.roads do
		if road.class ~= "Highway" then
			along(road.points, 16, 0, function(p: Vector3)
				local key = cellKey(math.floor(p.X / OVER), math.floor(p.Z / OVER))
				local list = cells[key] or {}
				cells[key] = list
				table.insert(list, p)
			end)
		end
	end
	return cells
end

local function under(cells: { [number]: { Vector3 } }, p: Vector3): boolean
	local cx, cz = math.floor(p.X / OVER), math.floor(p.Z / OVER)
	for dx = -1, 1 do
		for dz = -1, 1 do
			for _, q in cells[cellKey(cx + dx, cz + dz)] or {} do
				if q.Y > p.Y + 8 and Vector3.new(q.X - p.X, 0, q.Z - p.Z).Magnitude < OVER then
					return true
				end
			end
		end
	end
	return false
end

export type MedianPole = { road: Road, foot: Vector3, direction: Vector3, right: Vector3 }

-- The double-arm poles on the median: on the road's centre line at road
-- height, none under a ramp. Both carriageways walk the median, so gaps
-- where one changes its lane count are filled by the other; a pole within
-- half a spacing of another one is left out. Pure.
function StreetLights.medianPoles(plan: Plan): { MedianPole }
	local result: { MedianPole } = {}
	local ramps = rampCells(plan)
	local spacing = BUILD.streetLightSpacing
	local placed: { [number]: { Vector3 } } = {}
	local function keyOf(p: Vector3, dx: number, dz: number): number
		return cellKey(math.floor(p.X / spacing) + dx, math.floor(p.Z / spacing) + dz)
	end
	local function blocked(p: Vector3): boolean
		if under(ramps, p) then
			return true
		end
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, other in placed[keyOf(p, dx, dz)] or {} do
					if (other - p).Magnitude < spacing / 2 then
						return true
					end
				end
			end
		end
		return false
	end
	for _, road in plan.roads do
		if road.class ~= "Highway" or road.tunnel then
			continue
		end
		along(road.points, spacing, 90, function(p: Vector3, direction: Vector3)
			local right = flatRight(direction)
			local foot = p - right * (road.width / 2)
			if blocked(foot) then
				return
			end
			local key = keyOf(foot, 0, 0)
			placed[key] = placed[key] or {}
			table.insert(placed[key], foot)
			local flat = Vector3.new(direction.X, 0, direction.Z).Unit
			table.insert(result, { road = road, foot = foot, direction = flat, right = right })
		end)
	end
	return result
end

local function medianJob(kit: Kit, road: Road, poles: { MedianPole })
	for _, item in poles do
		if item.road ~= road then
			continue
		end
		local top, parent = pole(kit, item.foot, F.medianPoleHeight, F.medianPoleThick)
		for _, side in { 1, -1 } do
			local arm = item.right * (side * F.medianArmReach)
			lampHead(kit, top, arm, "highway", item.foot.Y, parent)
		end
	end
end

export type RampLamp = {
	road: Road,
	base: Vector3, -- on top of the wall it stands on
	inward: Vector3, -- toward the ramp
	height: number, -- of the lens over the base
	roadY: number,
}

-- The lamps on the outer walls of the ramps: on the right-hand wall, or the
-- left one where the right side is open. Pure.
function StreetLights.rampLamps(plan: Plan): { RampLamp }
	local CELL = 16
	local walls: { [number]: { Vector3 } } = {}
	for _, wall in Layout.walls do
		if wall.kind ~= "lot" then
			along(wall.points, 6, 0, function(p: Vector3)
				local key = cellKey(math.floor(p.X / CELL), math.floor(p.Z / CELL))
				walls[key] = walls[key] or {}
				table.insert(walls[key], p)
			end)
		end
	end
	local function walled(at: Vector3): boolean
		local cx, cz = math.floor(at.X / CELL), math.floor(at.Z / CELL)
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, p in walls[cellKey(cx + dx, cz + dz)] or {} do
					if (p - at).Magnitude < 4 then
						return true
					end
				end
			end
		end
		return false
	end
	local list: { RampLamp } = {}
	for _, road in plan.roads do
		if road.class == "Highway" or road.tunnel then
			continue
		end
		-- short ramps get their one lamp in the middle
		local spacing = BUILD.rampLightSpacing
		local first = math.min(spacing / 2, lengthOf(road.points) / 2)
		along(road.points, spacing, first, function(p: Vector3, direction: Vector3)
			if Staging.inside(plan, p) then
				return -- the lot has its own masts
			end
			for _, side in { 1, -1 } do
				local outward = flatRight(direction) * side
				local edge = p + outward * (road.width / 2)
				if walled(edge) then
					local covered = Decks.over(p.X, p.Z, 12, p.Y, X.wall + F.rampLamp + 12)
					table.insert(list, {
						road = road,
						base = edge + outward * (X.wallThick / 2) + Vector3.new(0, X.wall, 0),
						inward = -outward,
						height = if covered then F.rampLampLow else F.rampLamp,
						roadY = p.Y,
					})
					return
				end
			end
		end)
	end
	return list
end

local function rampJob(kit: Kit, road: Road, lamps: { RampLamp })
	for _, lamp in lamps do
		if lamp.road == road then
			local top, parent = pole(kit, lamp.base, lamp.height + StreetLights.LENS_DROP, 0.24)
			lampHead(kit, top, lamp.inward * F.rampLampReach, "sodium", lamp.roadY, parent)
		end
	end
end

-- Adds one job per road to `jobs`.
function StreetLights.jobs(kit: Kit, plan: Plan, jobs: { Job })
	local median: { MedianPole }? = nil -- found by the first job that needs them
	local function poles(): { MedianPole }
		local found = median or StreetLights.medianPoles(plan)
		median = found
		return found
	end
	local ramps: { RampLamp }? = nil
	local function lamps(): { RampLamp }
		local found = ramps or StreetLights.rampLamps(plan)
		ramps = found
		return found
	end
	for _, road in plan.roads do
		if road.tunnel then
			continue
		end
		table.insert(jobs, function()
			if road.class == "Highway" then
				medianJob(kit, road, poles())
			else
				rampJob(kit, road, lamps())
			end
		end)
	end
end

return StreetLights
