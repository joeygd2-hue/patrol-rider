--!strict
--[[
	StreetLights — every lamp beside a road: double-arm poles on the Beltway
	median, single poles in the city, on ramps, overpass decks, rest areas and
	the Proving Grounds. No road a player can reach is without one
	(tests/specs/world/StreetLights.spec.luau).

	The server builds a pole and the lens (tag StreetLight) with a switched-off
	SpotLight. Attributes on the lens: Lamp = kind (WorldConfig.Lights.kinds),
	RoadY = road height under it, Arm = offset from the lens to its pole's top.
	The client (Environment/Lamps) adds the dark housing and the arm, which are
	never replicated, lights the lens at dusk and enables the nearest lights.
	The median poles get a modelled pole over them (Build/RoadKit), which
	reads their places from `medianPoles`.
]]

local Kit = require(script.Parent.Parent.Build.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local GameConfig = require(script.Parent.Parent.Parent.Config.GameConfig)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan
type Road = PlanTypes.Road
export type Job = () -> ()

local C = WorldConfig.Colors
local F = WorldConfig.Furniture
local BUILD = WorldConfig.Build

local StreetLights = {}

StreetLights.LENS_DROP = 0.5 -- lens centre below the top of its pole

local CITY_HEIGHT, CITY_REACH = 18, 5
local CITY_LENS = Vector3.new(1.6, 0.35, 3.2)
local LANE_CLEAR = 9 -- studs from a pole to the nearest lane centre

local function flatRight(direction: Vector3): Vector3
	local flat = Vector3.new(-direction.Z, 0, direction.X)
	return if flat.Magnitude > 1e-6 then flat.Unit else Vector3.new(1, 0, 0)
end

-- The lens under `top + arm`, where `top` is the pole's top.
local function lampHead(
	kit: Kit,
	top: Vector3,
	arm: Vector3,
	kind: string,
	roadY: number,
	parent: Instance?,
	lens: Vector3?
)
	local look = WorldConfig.Lights.kinds[kind]
	local at = top + arm - Vector3.new(0, StreetLights.LENS_DROP, 0)
	local head = kit:part("StreetLights", {
		size = lens or CITY_LENS,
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

-- One lamp on a pole at `foot`, its arm toward `toward` (sites).
function StreetLights.post(kit: Kit, foot: Vector3, toward: Vector3, kind: string, roadY: number)
	local top, parent = pole(kit, foot, CITY_HEIGHT, 0.8)
	lampHead(kit, top, toward * CITY_REACH, kind, roadY, parent)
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

-- 48-stud cells of the decks of overpasses: no median pole stands under one.
local function overpassCells(plan: Plan): { [number]: boolean }
	local cells: { [number]: boolean } = {}
	for _, road in plan.roads do
		if road.class ~= "Highway" and road.elevated then
			along(road.points, 24, 0, function(p: Vector3)
				cells[cellKey(math.floor(p.X / 48), math.floor(p.Z / 48))] = true
			end)
		end
	end
	return cells
end

local function anyNear(cells: { [number]: boolean }, p: Vector3): boolean
	local cx, cz = math.floor(p.X / 48), math.floor(p.Z / 48)
	for dx = -1, 1 do
		for dz = -1, 1 do
			if cells[cellKey(cx + dx, cz + dz)] then
				return true
			end
		end
	end
	return false
end

-- Lane centres every 6 studs in 16-stud cells: answers "is `foot` in a lane?".
local function laneLookup(plan: Plan): (foot: Vector3) -> boolean
	local cells: { [number]: { Vector3 } } = {}
	for _, lane in plan.lanes do
		if lane.class ~= "Highway" or lane.right == nil then
			along(lane.points, 6, 0, function(p: Vector3)
				local key = cellKey(math.floor(p.X / 16), math.floor(p.Z / 16))
				local list = cells[key]
				if not list then
					list = {}
					cells[key] = list
				end
				table.insert(list, p)
			end)
		end
	end
	return function(foot: Vector3): boolean
		local cx, cz = math.floor(foot.X / 16), math.floor(foot.Z / 16)
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, p in cells[cellKey(cx + dx, cz + dz)] or {} do
					local flat = Vector3.new(p.X - foot.X, 0, p.Z - foot.Z)
					if flat.Magnitude < LANE_CLEAR and math.abs(p.Y - foot.Y) < 16 then
						return true
					end
				end
			end
		end
		return false
	end
end

export type MedianPole = { road: Road, foot: Vector3, direction: Vector3, right: Vector3 }

-- The double-arm poles on the Beltway median: on the loop centre line at road
-- height, none under an overpass. Both carriageways walk the median, so gaps
-- where one changes its lane count are filled by the other; a pole within
-- half a spacing of another one is left out. Pure.
function StreetLights.medianPoles(plan: Plan): { MedianPole }
	local result: { MedianPole } = {}
	local overpasses = overpassCells(plan)
	local spacing = BUILD.streetLightSpacing
	local placed: { [number]: { Vector3 } } = {}
	local function keyOf(p: Vector3, dx: number, dz: number): number
		return cellKey(math.floor(p.X / spacing) + dx, math.floor(p.Z / spacing) + dz)
	end
	local function blocked(p: Vector3): boolean
		if anyNear(overpasses, p) then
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
			lampHead(kit, top, arm, "highway", item.foot.Y, parent, F.medianLens)
		end
	end
end

local function singleJob(kit: Kit, road: Road, inLane: () -> (Vector3) -> boolean)
	local kind = if road.district == "Downtown" then "led" else "sodium"
	local city = not road.oneWay and not road.elevated
	-- short roads get their one lamp in the middle
	local spacing = if city then BUILD.cityLightSpacing else BUILD.rampLightSpacing
	local first = if city then 40 else math.min(spacing / 2, lengthOf(road.points) / 2)
	along(road.points, spacing, first, function(p: Vector3, direction: Vector3, index: number)
		local right = flatRight(direction)
		local out = road.width / 2 + 3
		local up = 0.7
		if road.elevated then
			out, up = road.width / 2 - 0.4, 0 -- inside the parapet
		elseif not city then
			up = 0
		end
		-- the city alternates; elsewhere the right-hand side unless a lane runs there
		local sides = if city or not road.oneWay then { if index % 2 == 0 then 1 else -1 } else { 1, -1 }
		for _, side in sides do
			local outward = right * side
			local foot = p + outward * out + Vector3.new(0, up, 0)
			if city or road.elevated or not inLane()(foot) then
				local top, parent = pole(kit, foot, CITY_HEIGHT, 0.8)
				lampHead(kit, top, -outward * CITY_REACH, kind, p.Y, parent)
				return
			end
		end
	end)
end

-- Adds one job per road to `jobs`.
function StreetLights.jobs(kit: Kit, plan: Plan, jobs: { Job })
	local median: { MedianPole }? = nil -- found by the first job that needs them
	local function poles(): { MedianPole }
		local found = median or StreetLights.medianPoles(plan)
		median = found
		return found
	end
	local lookup: ((Vector3) -> boolean)? = nil
	local function inLane(): (Vector3) -> boolean
		local found = lookup or laneLookup(plan)
		lookup = found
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
				singleJob(kit, road, inLane)
			end
		end)
	end
end

return StreetLights
