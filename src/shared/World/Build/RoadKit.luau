--!strict
--[[
	RoadKit — where the modelled road furniture stands along the Beltway
	(Decor generator, client only): median barrier with its green anti-glare
	blades, W-beam guard rail with posts, rail on the bridge parapets, noise
	walls with a glass top, and the double-arm lamp poles.

	Pure; uses the same runs as the road builder, so every piece covers the
	block the server built there. Mesh items carry a scale in `size`.
]]

local PlanTypes = require(script.Parent.Parent.PlanTypes)
local RoadKitConfig = require(script.Parent.Parent.Parent.Config.RoadKitConfig)
local RoadMath = require(script.Parent.RoadMath)
local StreetLights = require(script.Parent.Parent.Props.StreetLights)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Plan = PlanTypes.Plan
type Emit = (string, CFrame, Vector3, number) -> ()

local F = WorldConfig.Furniture
local HW = WorldConfig.Highway

local RoadKit = {}

-- Decor kind of a kit piece.
function RoadKit.kind(piece: string): string
	return "Kit" .. piece
end

-- Pieces from `a` to `b` (road surface points), `lateral` studs to the right
-- and `lift` up; the last one ends exactly at `b`.
local function row(emit: Emit, piece: string, a: Vector3, b: Vector3, lateral: number, lift: number)
	local delta = b - a
	local length = delta.Magnitude
	if length < 1 then
		return
	end
	local count = math.max(1, math.round(length / RoadKitConfig.length))
	local each = length / count
	local scale = Vector3.new(1, 1, (each + RoadKitConfig.overlap) / RoadKitConfig.length)
	local direction = delta / length
	local shift = RoadMath.rightOf(a, b) * lateral + Vector3.new(0, lift, 0)
	for index = 1, count do
		local at = a + direction * ((index - 0.5) * each) + shift
		emit(RoadKit.kind(piece), CFrame.lookAt(at, at + direction), scale, 1)
	end
end

function RoadKit.decor(plan: Plan, emit: Emit)
	local rampCells = RoadMath.classCells(plan, "Ramp")
	local city = RoadMath.cityCells(plan)
	for _, road in plan.roads do
		if road.class ~= "Highway" or road.tunnel then
			continue
		end
		local half = road.width / 2
		local median = RoadMath.ownsMedian(road)
		local edged = road.lanesPerDirection == HW.lanes
		for _, run in RoadMath.runs(road.points, 0.6) do
			local a, b = run.a, run.b
			if median then
				row(emit, "Barrier", a, b, -half, 0)
				row(emit, "GlareScreen", a, b, -half, RoadKitConfig.glareLift)
			end
			if not edged then
				continue
			end
			local direction = (b - a) / math.max((b - a).Magnitude, 1e-6)
			local urban = RoadMath.nearCity(city, (a + b) / 2 + RoadMath.rightOf(a, b) * (half + 200))
			for _, span in RoadMath.guardrailSpans(a, b, half, rampCells) do
				local p0, p1 = a + direction * span[1], a + direction * span[2]
				if road.elevated then
					row(emit, "ParapetRail", p0, p1, half - RoadKitConfig.parapet.inset, RoadKitConfig.parapet.lift)
				else
					row(emit, "GuardRail", p0, p1, half + RoadKitConfig.railOut, 0)
				end
				if urban then
					row(emit, "NoiseWall", p0, p1, half + F.noiseWallOut, 0)
					row(emit, "NoiseGlass", p0, p1, half + F.noiseWallOut, 0)
				end
			end
		end
	end
	-- lamp poles: stretched so the modelled lenses sit on the server's lenses
	local stretch = Vector3.new(1, (F.medianPoleHeight - StreetLights.LENS_DROP) / RoadKitConfig.poleLens, 1)
	for _, pole in StreetLights.medianPoles(plan) do
		emit(RoadKit.kind("LightPole"), CFrame.lookAt(pole.foot, pole.foot + pole.direction), stretch, 1)
	end
end

return RoadKit
