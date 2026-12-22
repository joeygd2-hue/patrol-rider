--!strict
--[[
	All — registers every dressing generator with Dressing, in build order,
	and returns Dressing.

		local Dressing = require(Shared.World.Dressing.All)
		local set = Dressing.build(plan)
]]

local Dressing = require(script.Parent.Dressing)
local Cityscape = require(script.Parent.Cityscape)
local StagingYard = require(script.Parent.StagingYard)
local Workshop = require(script.Parent.Workshop)

if Dressing.phaseCount() == 0 then
	Dressing.addPhase(StagingYard.generate)
	Dressing.addPhase(Workshop.generate)
	Dressing.addPhase(Cityscape.landmarks)
	Dressing.addPhase(Cityscape.port)
	Dressing.addPhase(Cityscape.buildings)
end

return Dressing
