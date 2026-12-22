--!strict
--[[
	Landmarks — places the set pieces of DressingConfig.Landmarks (recipes in
	LandmarkRecipes / LandmarkRecipesB) on free ground near the Beltway.

	Each landmark wants a centre (`at`); when that ground is taken by a road,
	block, the river, a tunnel hill, a pier zone, the headquarters hub or the
	map edge, the spot is searched on rings of growing radius up to `nudge`.
	A landmark that finds no spot is skipped (Landmarks.lastSkipped lists it).
	Unless the config fixes `yaw`, local -Z faces the nearest Beltway point.
]]

local Clearance = require(script.Parent.Clearance)
local Dressing = require(script.Parent.Dressing)
local Pieces = require(script.Parent.Pieces)
local Recipes = require(script.Parent.LandmarkRecipesB)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)
local PlanTypes = require(script.Parent.Parent.PlanTypes)

type Ctx = Dressing.Ctx
type Plan = PlanTypes.Plan

local Landmarks = {}

Landmarks.recipes = Recipes
Landmarks.lastSkipped = {} :: { string }

-- Nearest point of any Beltway carriageway to (x, z) and its distance.
function Landmarks.nearestBeltway(plan: Plan, x: number, z: number): (Vector3, number)
	local best, bestPoint = math.huge, Vector3.new(x, 0, z)
	for _, road in plan.roads do
		if road.class == "Highway" then
			local p, _, _, d = Clearance.project(road.points, x, z)
			if d < best then
				best, bestPoint = d, p
			end
		end
	end
	return bestPoint, best
end

local function inRiver(clearance: Clearance.Clearance, frame: CFrame, half: Vector2): boolean
	for ix = -1, 1 do
		for iz = -4, 4 do
			local p = frame:PointToWorldSpace(Vector3.new(half.X * ix, 0, half.Y * iz / 4))
			if bit32.band(clearance:maskAt(p.X, p.Z), Clearance.RIVER) == 0 then
				return false
			end
		end
	end
	return true
end

local function frameAt(plan: Plan, def: DressingConfig.LandmarkDef, x: number, z: number): CFrame
	local centre = Vector3.new(x, 0, z)
	if def.yaw then
		return CFrame.new(centre) * CFrame.Angles(0, math.rad(def.yaw), 0)
	end
	local road = Landmarks.nearestBeltway(plan, x, z)
	local toward = Vector3.new(road.X - x, 0, road.Z - z)
	if toward.Magnitude < 1e-3 then
		return CFrame.new(centre)
	end
	return CFrame.lookAt(centre, centre + toward.Unit)
end

-- Finds a free frame for `def` near its wanted centre, or nil.
function Landmarks.place(ctx: Ctx, def: DressingConfig.LandmarkDef): CFrame?
	local recipe = Recipes[def.recipe]
	if not recipe then
		return nil
	end
	local half = recipe.half * def.scale
	local mask = if def.water then Clearance.WATER else Clearance.LAND
	local clearance = ctx.clearance
	local function fits(x: number, z: number): CFrame?
		local frame = frameAt(ctx.plan, def, x, z)
		if not clearance:rectFree(frame, half.X, half.Y, mask) then
			return nil
		end
		if def.water and not inRiver(clearance, frame, half) then
			return nil
		end
		return frame
	end
	local found = fits(def.at.X, def.at.Y)
	if found then
		return found
	end
	local step = 40
	for radius = step, def.nudge, step do
		local count = math.max(8, math.floor(2 * math.pi * radius / step))
		for k = 0, count - 1 do
			local a = k / count * math.pi * 2
			local frame = fits(def.at.X + math.cos(a) * radius, def.at.Y + math.sin(a) * radius)
			if frame then
				return frame
			end
		end
	end
	return nil
end

-- Generator phase: every configured landmark that finds ground.
function Landmarks.generate(ctx: Ctx)
	table.clear(Landmarks.lastSkipped)
	for _, def in DressingConfig.Landmarks do
		local frame = Landmarks.place(ctx, def)
		local recipe = Recipes[def.recipe]
		if not frame or not recipe then
			table.insert(Landmarks.lastSkipped, def.id)
			continue
		end
		local P = Pieces.new()
		local anims = recipe.build(P, frame, def.scale)
		local half = recipe.half * def.scale
		local centre = frame.Position
		local radius = 0
		local far, near = 0, 0
		for _, item in P.items do
			local p = item.cframe.Position
			radius = math.max(
				radius,
				(Vector3.new(p.X, 0, p.Z) - Vector3.new(centre.X, 0, centre.Z)).Magnitude + item.size.Magnitude / 2
			)
			if item.near then
				near += 1
			else
				far += 1
			end
		end
		ctx.clearance:claimRect(frame, half.X, half.Y)
		ctx:addLandmark({
			id = def.id,
			name = def.name,
			recipe = def.recipe,
			centre = centre,
			radius = radius,
			items = P.items,
			anims = anims,
			farCount = far,
			nearCount = near,
		})
	end
end

return Landmarks
