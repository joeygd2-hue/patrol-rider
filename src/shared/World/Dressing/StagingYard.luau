--!strict
--[[
	StagingYard — what stands on the patrol staging area besides the player's
	car (World/Build/Staging builds the pad): cruisers nosed out of the stalls
	along the back wall, ahead of the start bays, and cones where the exit taper meets the road.
	Client-built, like all dressing.
]]

local Dressing = require(script.Parent.Dressing)
local Lots = require(script.Parent.Lots)
local Pieces = require(script.Parent.Pieces)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

local ST = WorldConfig.Staging

local StagingYard = {}

function StagingYard.generate(ctx: Dressing.Ctx)
	for _, block in ctx.plan.blocks do
		if block.kind ~= "Staging" then
			continue
		end
		local base = CFrame.new(block.center.X, WorldConfig.RoadY, block.center.Z) * CFrame.Angles(0, block.rotation, 0)
		local half = ST.depth / 2
		local P = Pieces.new()
		for _, stall in ST.stalls.parked do
			local x = ST.stalls.from + (stall - 0.5) * ST.stalls.width
			-- nose toward the road, ready to pull out
			Lots.car(
				P,
				{ body = "sedan", color = 1, police = true },
				base * CFrame.new(x, 0, half - 4 - ST.stalls.depth / 2)
			)
		end
		for index = 0, 4 do
			local t = index / 4
			local x = ST.length / 2 + ST.taper * (0.25 + 0.6 * t)
			local z = half - 5 - (ST.depth - 14) * (0.25 + 0.6 * t)
			P:vcyl("SafetyOrange", (base * CFrame.new(x, 0, z)).Position, 2.4, 1)
		end
		ctx:addTogether("medium", "StagingYard", base.Position, P.items)
	end
end

return StagingYard
