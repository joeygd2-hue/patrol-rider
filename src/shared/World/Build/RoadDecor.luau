--!strict
--[[
	RoadDecor — the client-side decoration along the Beltway (Decor
	generator; built near the camera by DecorController, never on the
	server): cat's eyes, guardrail posts, delineators, median glare screens
	and noise-wall posts. Pure; uses the same runs as the road builder.
]]

local PlanTypes = require(script.Parent.Parent.PlanTypes)
local RoadMath = require(script.Parent.RoadMath)
local Structures = require(script.Parent.Structures)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Plan = PlanTypes.Plan

local HW = WorldConfig.Highway
local MARK = WorldConfig.Markings
local F = WorldConfig.Furniture
local VEG = WorldConfig.Vegetation
local LANE = WorldConfig.Highway.laneWidth

local RoadDecor = {}

-- Client-side decoration along the Beltway (built near the camera by
-- DecorController, never on the server): cat's eyes in the separator gaps
-- (variant 1 white) and along the median edge line (variant 2 amber), and
-- guardrail posts every Furniture.postSpacing along the server-built rails,
-- delineators, median glare screens (WorldConfig.Roadside) and posts on
-- the urban noise walls.
-- `emit(kind, cframe, size, variant)`. Pure; same runs as the builder.

-- The carriageway of a median-separated pair that emits the shared median's
-- glare screens: exactly one of two opposite directions points along this
-- fixed axis (a skewed axis, so no straight of the loop is perpendicular).
local GLARE_AXIS = Vector3.new(1, 0, 0.37).Unit

function RoadDecor.decor(plan: Plan, emit: (string, CFrame, Vector3, number) -> ())
	local rampCells = RoadMath.classCells(plan, "Ramp")
	local city = RoadMath.cityCells(plan)
	local SIDE = WorldConfig.Roadside
	local post = F.postSize
	local size = MARK.catsEyeSize
	local function markers(
		a: Vector3,
		b: Vector3,
		travelled: number,
		lateral: number,
		every: number,
		phase: number,
		variant: number
	)
		local delta = b - a
		local length = delta.Magnitude
		if length < 1e-6 then
			return
		end
		local direction = delta / length
		local shift = RoadMath.rightOf(a, b) * lateral
		for _, s in RoadMath.markerStations(travelled, length, every, phase) do
			local centre = a + direction * (s - travelled) + shift + Vector3.new(0, size.Y / 2, 0)
			emit("CatsEye", CFrame.lookAt(centre, centre + delta), size, variant)
		end
	end
	local period = MARK.dash + MARK.gap
	for _, road in plan.roads do
		if road.class ~= "Highway" then
			continue
		end
		local half = road.width / 2
		local travelled = 0
		for _, run in RoadMath.runs(road.points, 0.6) do
			local a, b = run.a, run.b
			for k = 1, road.lanesPerDirection - 1 do
				markers(
					a,
					b,
					travelled,
					HW.medianHalf + k * LANE - half,
					MARK.catsEyeEvery,
					MARK.dash + MARK.gap / 2,
					1
				)
			end
			markers(a, b, travelled, HW.medianHalf - 0.6 - half, MARK.catsEyeMedianEvery, period / 2, 2)
			if road.tunnel then
				Structures.tunnelRibs(a, b, half, 0.4, emit)
			elseif road.lanesPerDirection == HW.lanes then
				local length = (b - a).Magnitude
				local direction = (b - a) / math.max(length, 1e-6)
				local shift = RoadMath.rightOf(a, b) * (half + 0.1)
				local rails = RoadMath.guardrailSpans(a, b, half, rampCells)
				for _, span in rails do
					local s = span[1] + 0.5
					while s <= span[2] - 0.5 do
						local centre = a + direction * s + shift + Vector3.new(0, post.Y / 2, 0)
						emit("GuardrailPost", CFrame.lookAt(centre, centre + direction), post, 1)
						s += F.postSpacing
					end
				end
				-- anti-glare panels on the median wall (one carriageway of the pair)
				if direction:Dot(GLARE_AXIS) > 0 then
					local g = SIDE.glareSize
					local centreLine = RoadMath.rightOf(a, b) * -half
					local yaw = CFrame.Angles(0, math.rad(SIDE.glareYaw), 0)
					for _, s in RoadMath.markerStations(travelled, length, SIDE.glareEvery, SIDE.glareEvery / 2) do
						local at = a
							+ direction * (s - travelled)
							+ centreLine
							+ Vector3.new(0, F.barrierHeight + g.Y / 2, 0)
						emit("GlareScreen", CFrame.lookAt(at, at + direction) * yaw, g, 1)
					end
				end
				-- posts on the road face of urban noise walls (wall at half + 6)
				local urban = RoadMath.nearCity(city, (a + b) / 2 + RoadMath.rightOf(a, b) * (half + 200))
				if urban then
					local wallFace = RoadMath.rightOf(a, b) * (half + 6 - 0.4 - SIDE.noiseWallPostSize.X / 2)
					local postSize =
						Vector3.new(SIDE.noiseWallPostSize.X, VEG.noiseWallHeight + 0.6, SIDE.noiseWallPostSize.Z)
					for _, span in rails do
						local s = span[1] + SIDE.noiseWallPostEvery / 2
						while s <= span[2] - 1 do
							local at = a + direction * s + wallFace + Vector3.new(0, postSize.Y / 2, 0)
							emit("NoiseWallPost", CFrame.lookAt(at, at + direction), postSize, 1)
							s += SIDE.noiseWallPostEvery
						end
					end
				end
				-- delineator posts behind the rail (none across a ramp's mouth or the
				-- staging area), reflector cap above it
				local behind = RoadMath.rightOf(a, b) * (half + 1.2)
				for _, s in RoadMath.markerStations(travelled, length, VEG.delineatorEvery, VEG.delineatorEvery / 2) do
					if not RoadMath.inSpans(rails, s - travelled) then
						continue
					end
					local foot = a + direction * (s - travelled) + behind
					local postAt = foot + Vector3.new(0, 1.7, 0)
					emit("Delineator", CFrame.lookAt(postAt, postAt + direction), Vector3.new(0.3, 3.4, 0.3), 1)
					local capAt = foot + Vector3.new(0, 3.1, 0)
					emit("DelineatorCap", CFrame.lookAt(capAt, capAt + direction), Vector3.new(0.34, 0.6, 0.34), 1)
				end
			end
			travelled += (b - a).Magnitude
		end
	end
end

return RoadDecor
