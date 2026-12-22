--!strict
--[[
	Incidents — the launch incident types (GAME_DESIGN §2.4) and the rules
	that scale them to the officer who gets them.

	Each type has a difficulty band, compliance odds, how the driver behaves
	before and after a stop is initiated, a suspect vehicle pool, base
	payouts, a radio priority, dispatch template ids (Config/DispatchLexicon)
	and the rank it becomes available at.

	Fairness rule: a pursuit must be winnable in the car that started it.
	Difficulty is capped by the officer's rank band and vehicle tier, and the
	suspect's flee top speed is never more than `pursuerMargin` of the
	pursuing vehicle's catalog top speed (Incidents.fleeTopSpeed).

	Units: studs/second and seconds; payouts are credits / XP at difficulty 1
	(PursuitConfig.Reward.difficultyScale multiplies them). These numbers are RELATIVE
	values: IncidentView.rewardContext divides them by the "speeding" entry and
	multiplies by Config/Economy, which sets the actual size of every payout.
]]

local Units = require(script.Parent.Parent.Core.Units)
local TrafficTypes = require(script.Parent.Parent.Traffic.TrafficTypes)
local PursuitConfig = require(script.Parent.PursuitConfig)
local SuspectConfig = require(script.Parent.SuspectConfig)

export type Pay = { credits: number, xp: number }

export type DispatchTemplate = {
	opener: string, -- DispatchLexicon "opener.<id>"
	response: string, -- "response.<id>"
	addressee: "unit" | "all" | "near",
	tone: "routine" | "priority" | "emergency",
	caution: string?, -- "caution.<id>"
}

export type IncidentDef = {
	id: string,
	title: string,
	priority: number, -- 1 routine, 2 urgent, 3 emergency
	minRank: number, -- eligibility
	difficulty: { min: number, max: number }, -- band, 1..5
	complianceOdds: number, -- chance to comply when a stop is initiated
	stopFleeChance: number, -- chance a complying driver runs after all
	startsFleeing: boolean, -- already running when the call goes out
	pair: boolean, -- a second car takes part (street racing)
	flagOnly: boolean, -- drives normally; found by the plate reader
	ambientOneIn: number?, -- promoted from nearby traffic with a 1-in-N chance
	dispatchWeight: number, -- relative chance as a dispatched call (0 = never)
	-- How the car drives before a stop is initiated (nil = like anyone else).
	behaviour: TrafficTypes.DrivingOverride?,
	flee: { aggression: number, routeBias: "highway" | "streets" | "any", weave: number? },
	vehicleClasses: { string }, -- preferred CivilianBuilder class words
	arrest: Pay,
	warning: Pay?, -- a traffic stop is possible only when both are set
	citation: Pay?,
	progress: string?, -- extra ProgressService event when resolved
	dispatch: DispatchTemplate,
}

local Incidents = {}

-- Flee top speed by difficulty (GAME_DESIGN §3: suspects 120–210 mph).
Incidents.fleeTopMph = { 120, 142, 165, 188, 210 }
-- ...and never more than this share of the pursuing vehicle's top speed.
Incidents.pursuerMargin = { 0.9, 0.92, 0.94, 0.96, 0.98 }
-- Lowest rank of each rank band (bands mirror the vehicle tier gates).
Incidents.rankBandStarts = { 1, 3, 6, 9, 11 }
-- Compliance drops a little with every rank band above the first.
Incidents.compliancePerBand = 0.04

local defs: { IncidentDef } = {
	{
		id = "speeding",
		title = "Speeding",
		priority = 1,
		minRank = 1,
		difficulty = { min = 1, max = 3 },
		complianceOdds = 0.55,
		stopFleeChance = 0.06,
		startsFleeing = false,
		pair = false,
		flagOnly = false,
		ambientOneIn = 40,
		dispatchWeight = 3,
		behaviour = { speedFactor = 1.4, aggression = 0.5 },
		flee = { aggression = 0.5, routeBias = "highway" },
		vehicleClasses = { "coupe", "sedan", "sports car" },
		arrest = { credits = 220, xp = 110 },
		warning = { credits = 50, xp = 40 },
		citation = { credits = 90, xp = 50 },
		progress = nil,
		dispatch = { opener = "radar", response = "intercept", addressee = "unit", tone = "routine" },
	},
	{
		id = "reckless",
		title = "Reckless driving",
		priority = 1,
		minRank = 1,
		difficulty = { min = 1, max = 3 },
		complianceOdds = 0.45,
		stopFleeChance = 0.08,
		startsFleeing = false,
		pair = false,
		flagOnly = false,
		ambientOneIn = 120,
		dispatchWeight = 3,
		behaviour = { speedFactor = 1.25, aggression = 0.9, weave = 0.35 },
		flee = { aggression = 0.75, routeBias = "any" },
		vehicleClasses = { "pickup", "sedan", "coupe" },
		arrest = { credits = 260, xp = 130 },
		warning = { credits = 60, xp = 45 },
		citation = { credits = 110, xp = 55 },
		progress = nil,
		dispatch = { opener = "caller", response = "code2", addressee = "near", tone = "routine" },
	},
	{
		id = "impaired",
		title = "Impaired driver",
		priority = 1,
		minRank = 1,
		difficulty = { min = 1, max = 2 },
		complianceOdds = 0.6,
		stopFleeChance = 0.1,
		startsFleeing = false,
		pair = false,
		flagOnly = false,
		ambientOneIn = 150,
		dispatchWeight = 2,
		behaviour = { speedFactor = 0.85, weave = 0.8 },
		flee = { aggression = 0.4, routeBias = "any", weave = 0.5 },
		vehicleClasses = { "van", "sedan", "pickup" },
		arrest = { credits = 280, xp = 140 },
		warning = { credits = 70, xp = 50 },
		citation = { credits = 120, xp = 60 },
		progress = nil,
		dispatch = { opener = "caller", response = "code2", addressee = "unit", tone = "routine" },
	},
	{
		id = "wrong_way",
		title = "Wrong-way driver",
		priority = 3,
		minRank = 2,
		difficulty = { min = 1, max = 3 },
		complianceOdds = 0.5,
		stopFleeChance = 0.05,
		startsFleeing = false,
		pair = false,
		flagOnly = false,
		ambientOneIn = nil,
		dispatchWeight = 1.5,
		-- The lane-agent contract has no "against the flow" flag yet, so the
		-- confused driver is slow and wandering rather than truly oncoming.
		behaviour = { speedFactor = 0.7, weave = 0.6, runSignals = true },
		flee = { aggression = 0.6, routeBias = "highway", weave = 0.3 },
		vehicleClasses = { "sedan", "suv", "van" },
		arrest = { credits = 320, xp = 160 },
		warning = { credits = 80, xp = 55 },
		citation = { credits = 130, xp = 65 },
		progress = nil,
		dispatch = { opener = "report", response = "code3", addressee = "all", tone = "emergency", caution = "general" },
	},
	{
		id = "stolen_vehicle",
		title = "Stolen vehicle",
		priority = 2,
		minRank = 3,
		difficulty = { min = 2, max = 4 },
		complianceOdds = 0.25,
		stopFleeChance = 0.15,
		startsFleeing = false,
		pair = false,
		flagOnly = true,
		ambientOneIn = 250,
		dispatchWeight = 2,
		behaviour = nil,
		flee = { aggression = 0.7, routeBias = "any" },
		vehicleClasses = { "suv", "sedan", "pickup" },
		arrest = { credits = 380, xp = 190 },
		warning = nil,
		citation = nil,
		progress = "stolen_recovered",
		dispatch = { opener = "plate", response = "observe", addressee = "all", tone = "priority" },
	},
	{
		id = "bolo",
		title = "BOLO match",
		priority = 2,
		minRank = 3,
		difficulty = { min = 2, max = 4 },
		complianceOdds = 0.35,
		stopFleeChance = 0.12,
		startsFleeing = false,
		pair = false,
		flagOnly = true,
		ambientOneIn = 350,
		dispatchWeight = 1.5,
		behaviour = nil,
		flee = { aggression = 0.65, routeBias = "any" },
		vehicleClasses = { "sedan", "van", "suv" },
		arrest = { credits = 360, xp = 180 },
		warning = nil,
		citation = nil,
		progress = nil,
		dispatch = { opener = "plate", response = "confirm_stop", addressee = "unit", tone = "priority" },
	},
	{
		id = "hit_and_run",
		title = "Hit and run",
		priority = 2,
		minRank = 4,
		difficulty = { min = 2, max = 4 },
		complianceOdds = 0.2,
		stopFleeChance = 0.15,
		startsFleeing = false,
		pair = false,
		flagOnly = false,
		ambientOneIn = nil,
		dispatchWeight = 2,
		behaviour = { speedFactor = 1.3, aggression = 0.7, runSignals = true },
		flee = { aggression = 0.8, routeBias = "streets" },
		vehicleClasses = { "sedan", "pickup", "suv" },
		arrest = { credits = 400, xp = 200 },
		warning = nil,
		citation = nil,
		progress = nil,
		dispatch = { opener = "report", response = "code3", addressee = "unit", tone = "priority" },
	},
	{
		id = "street_racing",
		title = "Street racing",
		priority = 2,
		minRank = 5,
		difficulty = { min = 2, max = 4 },
		complianceOdds = 0.1,
		stopFleeChance = 0.2,
		startsFleeing = false,
		pair = true,
		flagOnly = false,
		ambientOneIn = 300,
		dispatchWeight = 1.5,
		behaviour = { speedFactor = 1.7, aggression = 1, runSignals = true },
		flee = { aggression = 0.9, routeBias = "highway" },
		vehicleClasses = { "sports car", "coupe", "muscle car" },
		arrest = { credits = 420, xp = 210 },
		warning = nil,
		citation = nil,
		progress = nil,
		dispatch = { opener = "caller", response = "code3", addressee = "all", tone = "priority" },
	},
	{
		id = "evading",
		title = "Evading vehicle",
		priority = 2,
		minRank = 6,
		difficulty = { min = 2, max = 5 },
		complianceOdds = 0,
		stopFleeChance = 0,
		startsFleeing = true,
		pair = false,
		flagOnly = false,
		ambientOneIn = nil,
		dispatchWeight = 2,
		behaviour = { speedFactor = 1.5, aggression = 0.9, runSignals = true },
		flee = { aggression = 0.85, routeBias = "any" },
		vehicleClasses = { "sports car", "coupe", "sedan" },
		arrest = { credits = 450, xp = 225 },
		warning = nil,
		citation = nil,
		progress = nil,
		dispatch = { opener = "patrol", response = "assist", addressee = "all", tone = "priority" },
	},
	{
		id = "robbery_getaway",
		title = "Robbery getaway vehicle",
		priority = 3,
		minRank = 9,
		difficulty = { min = 4, max = 5 },
		complianceOdds = 0,
		stopFleeChance = 0,
		startsFleeing = true,
		pair = false,
		flagOnly = false,
		ambientOneIn = nil,
		dispatchWeight = 1,
		behaviour = { speedFactor = 1.6, aggression = 1, runSignals = true },
		flee = { aggression = 1, routeBias = "any" },
		vehicleClasses = { "van", "suv", "sports car" },
		arrest = { credits = 650, xp = 325 },
		warning = nil,
		citation = nil,
		progress = nil,
		dispatch = { opener = "report", response = "code3", addressee = "all", tone = "emergency", caution = "general" },
	},
}

local byId: { [string]: IncidentDef } = {}
for _, def in defs do
	byId[def.id] = def
end

-- The definition of an incident type, or nil.
function Incidents.get(id: string): IncidentDef?
	return byId[id]
end

-- Every incident type, in a fixed order.
function Incidents.all(): { IncidentDef }
	return defs
end

-- Rank band 1..5 of a rank (1..12).
function Incidents.rankBand(rank: number): number
	local band = 1
	for index, start in Incidents.rankBandStarts do
		if rank >= start then
			band = index
		end
	end
	return band
end

-- Whether an officer of this rank may be given this incident type.
function Incidents.eligible(def: IncidentDef, rank: number): boolean
	return rank >= def.minRank
end

-- Highest difficulty an officer with this rank band and vehicle tier is given.
function Incidents.difficultyCap(rankBand: number, vehicleTier: number): number
	return math.clamp(math.min(rankBand, vehicleTier + 1), 1, #Incidents.fleeTopMph)
end

-- Difficulty 1..5 for one incident: uniform inside the type's band, capped
-- for the officer. `roll` is a uniform number in [0, 1).
function Incidents.pickDifficulty(def: IncidentDef, rankBand: number, vehicleTier: number, roll: number): number
	local cap = Incidents.difficultyCap(rankBand, vehicleTier)
	local low = math.min(def.difficulty.min, cap)
	local high = math.min(def.difficulty.max, cap)
	return math.clamp(low + math.floor(roll * (high - low + 1)), low, high)
end

-- Flee top speed in studs/s: the difficulty's speed, but never more than the
-- tuned share of what the pursuing vehicle can reach.
function Incidents.fleeTopSpeed(difficulty: number, pursuerTopSpeed: number?): number
	local index = math.clamp(math.floor(difficulty), 1, #Incidents.fleeTopMph)
	local top = Units.fromMph(Incidents.fleeTopMph[index])
	if pursuerTopSpeed and pursuerTopSpeed > 0 then
		top = math.min(top, pursuerTopSpeed * Incidents.pursuerMargin[index])
	end
	return top
end

-- Driving override for a fleeing suspect at a pursuit level. `topSpeed` is
-- Incidents.fleeTopSpeed(...); Resolve steps and gadgets scale it afterwards
-- through TrafficService.setTopSpeed.
function Incidents.fleeProfile(
	def: IncidentDef,
	level: number,
	topSpeed: number,
	difficulty: number?
): TrafficTypes.DrivingOverride
	local levels = PursuitConfig.Levels
	local index = math.clamp(math.floor(level), 1, #levels.times)
	local skill = math.clamp(math.floor(difficulty or 1), 1, #SuspectConfig.Accel)
	local bias = levels.routeBias[index]
	local override: TrafficTypes.DrivingOverride = {
		-- far above any lane limit: the cap below is what counts
		speedFactor = 6,
		maxSpeed = topSpeed,
		weave = def.flee.weave,
		runSignals = true,
		aggression = math.max(def.flee.aggression, levels.aggression[index]),
		routeBias = if index == 1
			then def.flee.routeBias
			elseif bias == "highway" then "highway"
			elseif bias == "streets" then "streets"
			else "any",
		accel = SuspectConfig.Accel[skill],
		changeTime = SuspectConfig.ChangeTime[skill],
	}
	return override
end

-- Chance that a driver of this type complies when a stop is initiated.
function Incidents.complianceOdds(def: IncidentDef, rankBand: number): number
	if def.startsFleeing then
		return 0
	end
	return math.clamp(def.complianceOdds - Incidents.compliancePerBand * (rankBand - 1), 0, 0.9)
end

-- A dispatched incident type for an officer of this rank; nil when none is
-- eligible. `roll` is a uniform number in [0, 1).
function Incidents.pickDispatch(rank: number, roll: number): IncidentDef?
	local total = 0
	for _, def in defs do
		if def.dispatchWeight > 0 and Incidents.eligible(def, rank) then
			total += def.dispatchWeight
		end
	end
	if total <= 0 then
		return nil
	end
	local target = roll * total
	local last: IncidentDef? = nil
	for _, def in defs do
		if def.dispatchWeight > 0 and Incidents.eligible(def, rank) then
			last = def
			target -= def.dispatchWeight
			if target < 0 then
				return def
			end
		end
	end
	return last
end

-- Rolls the ambient table for one nearby car: the first type (in order)
-- whose 1-in-N chance hits, or nil. `nextRoll` returns uniform numbers.
function Incidents.rollAmbient(rank: number, nextRoll: () -> number): IncidentDef?
	for _, def in defs do
		local oneIn = def.ambientOneIn
		if oneIn and Incidents.eligible(def, rank) and nextRoll() < 1 / oneIn then
			return def
		end
	end
	return nil
end

-- Picks a civilian body for the suspect: the first preferred class that
-- exists, otherwise any body. `classOf(bodyIndex)` names a body's class.
function Incidents.pickBody(
	def: IncidentDef,
	bodyCount: number,
	classOf: (body: number) -> string,
	roll: number
): number
	for _, wanted in def.vehicleClasses do
		local matches: { number } = {}
		for body = 1, bodyCount do
			if string.lower(classOf(body)) == wanted then
				table.insert(matches, body)
			end
		end
		if #matches > 0 then
			return matches[math.clamp(1 + math.floor(roll * #matches), 1, #matches)]
		end
	end
	return math.clamp(1 + math.floor(roll * bodyCount), 1, math.max(bodyCount, 1))
end

return Incidents
