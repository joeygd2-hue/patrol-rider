--!strict
--[[
	All — registers every dressing generator with Dressing, in build order
	(landmarks first so the rest keeps clear of them), and returns Dressing.

		local Dressing = require(Shared.World.Dressing.All)
		local set = Dressing.build(plan)
]]

local Dressing = require(script.Parent.Dressing)
local Landmarks = require(script.Parent.Landmarks)

if Dressing.phaseCount() == 0 then
	Dressing.addPhase(Landmarks.generate)
end

return Dressing
