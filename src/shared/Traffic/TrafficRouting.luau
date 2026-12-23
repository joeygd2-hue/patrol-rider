--!strict
--[[
	TrafficRouting — successor choice for one traffic agent (part of
	TrafficModel; operates on the model's flat arrays).

	Rules
	  * Highway lanes keep going (`next[1]`) unless the car decided to take
	    this exit (TrafficConfig.Model.ExitChance per interchange), which keeps
	    highway traffic on the highway.
	  * Street choices are weighted by turn (straight > right > left); the
	    Proving Grounds and rest areas are nearly never chosen.
	  * Private lanes (the start lot) are never taken.
	  * Overrides: routeBias "highway" / "streets" reweights options.
	  * Fleeing cars pick the option that ends farthest from the nearest
	    player vehicle (escape routes), with a little randomness.
]]

local TrafficConfig = require(script.Parent.Parent.Config.TrafficConfig)

local TrafficRouting = {}

local weights: { number } = {}

local function isHighwayish(lane: any): boolean
	return lane.class == "Highway" or lane.class == "Ramp"
end

-- Called when a highway car enters a lane: decides once per interchange
-- whether it will take the next exit.
function TrafficRouting.onEnterLane(M: any, i: number, laneId: number)
	local info = M.info
	if not info.highwayStyle[laneId] then
		return
	end
	local diverge = info.divergeLane[laneId]
	if diverge ~= 0 and diverge ~= M.exitTarget[i] then
		M.exitTarget[i] = diverge
		local chance = TrafficConfig.Model.ExitChance
		local override = M.override[i]
		if override and override.routeBias == "streets" then
			chance = 0.9
		elseif override and override.routeBias == "highway" then
			chance = 0
		end
		M.wantsExit[i] = M.rng:NextNumber() < chance
	end
end

-- Successor lane for car i at the end of `laneId`.
function TrafficRouting.choose(M: any, i: number, laneId: number): number
	local lanes = M.lanes
	local lane = lanes[laneId]
	local options = lane.next
	local count = #options
	if count == 1 then
		return options[1]
	end
	if count == 2 then -- never into the start lot
		for index, option in options do
			if lanes[option].private then
				return options[3 - index]
			end
		end
	end
	local info = M.info
	local override = M.override[i]
	local bias = override and override.routeBias

	-- highway diverge
	local exitOption = 0
	for _, option in options do
		if info.exitLane[option] then
			exitOption = option
		end
	end
	if exitOption ~= 0 then
		if M.exitTarget[i] ~= laneId then
			M.exitTarget[i] = laneId
			local chance = TrafficConfig.Model.ExitChance
			if bias == "streets" then
				chance = 0.9
			elseif bias == "highway" then
				chance = 0
			end
			M.wantsExit[i] = M.rng:NextNumber() < chance
		end
		if M.fleeing[i] and M.obstacleCount > 0 and bias ~= "highway" and bias ~= "streets" then
			-- escape: compare the two branches by distance from the police
			return TrafficRouting.escape(M, i, options)
		end
		return if M.wantsExit[i] then exitOption else options[1]
	end

	if M.fleeing[i] and M.obstacleCount > 0 and bias == nil then
		return TrafficRouting.escape(M, i, options)
	end

	local total = 0
	for index, option in options do
		local optionLane = lanes[option]
		local w = 1
		local turn = optionLane.turn
		if turn == "straight" then
			w = 3
		elseif turn == "right" then
			w = 1.2
		elseif turn == "left" then
			w = 1
		end
		-- look one lane further for where a connector leads
		local beyond = optionLane
		if optionLane.connector and #optionLane.next > 0 then
			beyond = lanes[optionLane.next[1]]
		end
		if beyond.district == "Proving Grounds" or optionLane.district == "Proving Grounds" then
			w *= 0.002
		end
		if string.find(beyond.roadName, "Rest Area", 1, true) then
			w *= 0.1
		end
		if bias == "highway" then
			w *= if isHighwayish(beyond) then 8 else 1
		elseif bias == "streets" then
			w *= if isHighwayish(beyond) then 0.1 else 1
		elseif isHighwayish(beyond) and not isHighwayish(lane) then
			w *= 0.6 -- on-ramps: some traffic joins
		end
		weights[index] = w
		total += w
	end
	local roll = M.rng:NextNumber() * total
	for index = 1, count do
		roll -= weights[index]
		if roll <= 0 then
			return options[index]
		end
	end
	return options[count]
end

-- Option whose end point is farthest from the nearest player vehicle.
function TrafficRouting.escape(M: any, i: number, options: { number }): number
	local px, pz = M.posX[i], M.posZ[i]
	local bestObstacle, bestDistance = 0, math.huge
	for k = 1, M.obstacleCount do
		local dx, dz = M.obX[k] - px, M.obZ[k] - pz
		local d = dx * dx + dz * dz
		if d < bestDistance then
			bestDistance = d
			bestObstacle = k
		end
	end
	if bestObstacle == 0 then
		return options[1]
	end
	local ox, oz = M.obX[bestObstacle], M.obZ[bestObstacle]
	local best, bestScore = options[1], -math.huge
	for _, option in options do
		local points = M.lanes[option].points
		local finish = points[#points]
		local optionLane = M.lanes[option]
		if optionLane.connector and #optionLane.next > 0 then
			local after = M.lanes[optionLane.next[1]].points
			finish = after[math.min(#after, 3)]
		end
		local dx, dz = finish.X - ox, finish.Z - oz
		local score = math.sqrt(dx * dx + dz * dz) + M.rng:NextNumber() * 40
		if M.lanes[option].district == "Proving Grounds" then
			score -= 1e6
		end
		if score > bestScore then
			bestScore = score
			best = option
		end
	end
	return best
end

-- Makes sure the next three lanes of car i are chosen.
function TrafficRouting.fill(M: any, i: number)
	local plan1, plan2, plan3 = M.plan1, M.plan2, M.plan3
	if plan1[i] == 0 then
		plan1[i] = TrafficRouting.choose(M, i, M.laneId[i])
	end
	if plan2[i] == 0 then
		plan2[i] = TrafficRouting.choose(M, i, plan1[i])
	end
	if plan3[i] == 0 then
		plan3[i] = TrafficRouting.choose(M, i, plan2[i])
	end
end

return TrafficRouting
