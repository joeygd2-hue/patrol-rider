--!strict
--[[
	All — registers every dressing generator with Dressing, in build order
	(landmarks first so the rest keeps clear of them), and returns Dressing.

		local Dressing = require(Shared.World.Dressing.All)
		local set = Dressing.build(plan)
]]

local Dressing = require(script.Parent.Dressing)
local Billboards = require(script.Parent.Billboards)
local CorridorKit = require(script.Parent.CorridorKit)
local DistrictKits = require(script.Parent.DistrictKits)
local HubYard = require(script.Parent.HubYard)
local Landmarks = require(script.Parent.Landmarks)
local Roadside = require(script.Parent.Roadside)
local StagingYard = require(script.Parent.StagingYard)
local Workshop = require(script.Parent.Workshop)

if Dressing.phaseCount() == 0 then
	Dressing.addPhase(Landmarks.generate)
	Dressing.addPhase(HubYard.generate)
	Dressing.addPhase(StagingYard.generate)
	Dressing.addPhase(Workshop.generate)
	Dressing.addPhase(CorridorKit.generate)
	Dressing.addPhase(Billboards.generate)
	Dressing.addPhase(Roadside.generate)
	Dressing.addPhase(DistrictKits.waterfront)
	Dressing.addPhase(DistrictKits.houses)
	Dressing.addPhase(DistrictKits.lotsWest)
	Dressing.addPhase(DistrictKits.lotsEast)
	Dressing.addPhase(DistrictKits.farms)
end

return Dressing
