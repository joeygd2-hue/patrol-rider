--!strict
--[[
	Activities — the game modes (GAME_DESIGN §5), their variants, rank gates,
	timing, scoring thresholds and rewards. Data only; the pure state
	machines live in Shared/Activity and ActivityService runs them.

	Every mode is an activity inside the same server and world. Free Patrol is
	"no activity". Rewards are BASE amounts (Progression/Rewards.activity
	applies the grade multiplier; EconomyService.grant then applies rank pay
	and Conduct exactly once, reason "activity").

	Pay ceiling: no mode may pay more per hour than MaxHourlyFactor x Free
	Patrol's typical rate (the Typical profile of docs/reports/economy.md) at
	the mode's rank band. A mode pays at most once per `rewardCooldown`
	seconds; faster finishes are practice runs (score and boards still count).
	tests/specs/modes/ModeEconomy.spec.luau measures it.

	Units: seconds, studs, studs/second.
]]

local Units = require(script.Parent.Parent.Core.Units)

-- Over the harbor bridge, onto the Bay Route and along it.
local BRIDGE_RUN = { Vector3.new(1922, 39, 5882), Vector3.new(180, 32, 9053) }

export type Pay = { credits: number, xp: number }

-- Grade thresholds: a score at or above `S` is S, ... ; times (lower is
-- better) are compared as a share of the par time and must be at or BELOW.
export type Grades = { S: number, A: number, B: number }

export type VariantDef = {
	id: string,
	title: string,
	description: string,
	spawn: string?, -- WorldService spawn id the run starts at
	reward: Pay?, -- overrides the mode's base reward
	-- Time Attack: route generation (Activity/Routes)
	route: {
		walk: "road" | "tunnel" | "targets",
		length: number, -- studs along the road (road / tunnel; a cap for target walks)
		gates: number, -- checkpoints including the finish
		targets: { Vector3 }?, -- "targets" walks: points visited in order
		parSpeed: number, -- studs/s average that earns an S
	}?,
	-- Pursuit Challenge / Elite: scripted incident
	scenario: {
		kind: string, -- Config/Incidents id
		difficulty: number,
		startLevel: number?,
		timeLimit: number,
	}?,
	-- Highway Enforcement
	duration: number?,
}

export type ModeDef = {
	id: string,
	title: string,
	short: string, -- one line for the Modes list
	description: string,
	kind: "training" | "enforcement" | "timeattack" | "challenge" | "elite",
	order: number,
	rankGate: number,
	needsVehicle: boolean,
	board: string?, -- Progression/Leaderboards board id (family boards take the variant)
	scoreKind: "points" | "time" | "none",
	grades: Grades?,
	reward: Pay, -- base before the grade multiplier
	rewardCooldown: number, -- seconds between paid finishes of this mode
	busy: boolean, -- unit status Busy while running (no dispatch offers)
	variants: { VariantDef },
}

local Activities = {}

Activities.CountdownSeconds = 3
Activities.TickRate = 10 -- server activity tick, Hz
Activities.FalseStartDistance = 30 -- studs moved from the start before GO
Activities.MaxHourlyFactor = 1.5
-- Free Patrol's typical hour (docs/reports/economy.md, "Typical" profile).
Activities.TypicalHour = {
	arrests = 4,
	level = 2,
	clean = 0.5,
	precision = 3,
	escapes = 1.5,
	stops = 5,
	warningShare = 0.4,
	speeders = 8,
	calls = 2,
	stolen = 0.4,
	closePasses = 24,
}

--------------------------------------------------------------------------
-- Tuning per mode kind
--------------------------------------------------------------------------

Activities.TimeAttack = {
	gateRadius = 60, -- studs from the gate centre (covers a 4-lane carriageway)
	clientSlack = 25, -- extra radius allowed when a client report triggers the check
	limitFactor = 2.5, -- time limit = par * limitFactor + limitPad
	limitPad = 20,
	speedSlack = 1.15, -- a split faster than top speed * slack is impossible
}

Activities.Enforcement = {
	verifyMargin = Units.fromMph(10), -- studs/s over the limit that counts as a violator
	points = { verified = 100, stop = 250, arrest = 600, unverifiedStop = -150, falseReading = -40 },
	accuracyFloor = 0.5, -- score multiplier at 0 % accuracy (1 at 100 %)
}

Activities.Pursuit = {
	base = 500, -- points for the arrest
	time = 900, -- x share of the time limit left
	clean = 600, -- x clean score held at the arrest
	spawnMin = 260,
	spawnMax = 520,
}

Activities.Tutorial = {
	markerAhead = 320, -- studs along the road from the HQ spawn
	markerRadius = 45,
	lightStage = 2,
	speederMin = 180,
	speederMax = 320,
	speeder = { speedFactor = 1.6, maxSpeed = Units.fromMph(55), aggression = 0.2 },
	difficulty = 1,
	retrySeconds = 4, -- after an escape a new runner appears this much later
	hintSeconds = 12, -- a step taking longer than this shows its extra hint
}

Activities.Squad = {
	maxMembers = 4,
	inviteSeconds = 30,
	shareRange = 3000, -- squadmates within this many studs get the incident offer
}

--------------------------------------------------------------------------
-- Modes
--------------------------------------------------------------------------

local modes: { ModeDef } = {
	{
		id = "training",
		title = "Training",
		short = "Guided first shift",
		description = "Drive, lights, radar, a traffic stop and your first pursuit, step by step.",
		kind = "training",
		order = 1,
		rankGate = 1,
		needsVehicle = true,
		board = nil,
		scoreKind = "none",
		grades = nil,
		reward = { credits = 0, xp = 0 }, -- first completion pays Economy.Tutorial via ProgressService
		rewardCooldown = 0,
		busy = true,
		variants = { { id = "academy", title = "Academy", description = "The first shift.", spawn = "start" } },
	},
	{
		id = "timeattack",
		title = "Time Attack",
		short = "Checkpoint routes against the clock",
		description = "Hit every gate in order on the Meridian expressways. Personal bests and a weekly board per route.",
		kind = "timeattack",
		order = 2,
		rankGate = 1,
		needsVehicle = true,
		board = "timeattack",
		scoreKind = "time",
		grades = { S = 1.0, A = 1.12, B = 1.3 },
		reward = { credits = 320, xp = 70 },
		rewardCooldown = 150,
		busy = true,
		variants = {
			{
				id = "loop_sprint",
				title = "Inner Loop Sprint",
				description = "The bends of the Inner Loop, between the towers.",
				spawn = "loop_north",
				reward = { credits = 340, xp = 70 },
				route = { walk = "road", length = 9600, gates = 7, parSpeed = 185 },
			},
			{
				id = "bay_straight",
				title = "Bay Straight",
				description = "Three wide lanes beside the water. Top speed decides.",
				spawn = "bay_east",
				reward = { credits = 340, xp = 70 },
				route = { walk = "road", length = 14000, gates = 6, parSpeed = 260 },
			},
			{
				id = "tunnel_run",
				title = "Harbor Tunnel Run",
				description = "Under the harbor and out the other side.",
				spawn = "tunnel_east",
				route = { walk = "tunnel", length = 6400, gates = 6, parSpeed = 210 },
			},
			{
				id = "bridge_run",
				title = "Bridge Run",
				description = "Over the harbor bridge and round the ramp onto the Bay Route.",
				spawn = "bridge_west",
				route = {
					walk = "targets",
					targets = BRIDGE_RUN,
					length = 14000,
					gates = 7,
					parSpeed = 170,
				},
			},
		},
	},
	{
		id = "enforcement",
		title = "Highway Enforcement",
		short = "Six-minute radar shift on the Bay Route",
		description = "Verify speeders with radar and stop them. Arrests score big; stops without radar evidence and false readings cost points.",
		kind = "enforcement",
		order = 3,
		rankGate = 2,
		needsVehicle = true,
		board = "enforcement",
		scoreKind = "points",
		grades = { S = 3200, A = 2200, B = 1200 },
		reward = { credits = 280, xp = 55 },
		rewardCooldown = 0,
		busy = false,
		variants = {
			{
				id = "bay",
				title = "Bay Route Shift",
				description = "Six minutes on the long straight beside the water.",
				spawn = "bay_straight",
				duration = 360,
			},
		},
	},
	{
		id = "challenge",
		title = "Pursuit Challenge",
		short = "Fixed pursuit scenarios, graded S to C",
		description = "A set suspect, a set start and a time limit. Fast, clean arrests score highest.",
		kind = "challenge",
		order = 4,
		rankGate = 3,
		needsVehicle = true,
		board = "challenge",
		scoreKind = "points",
		grades = { S = 1600, A = 1350, B = 1100 },
		reward = { credits = 760, xp = 120 },
		rewardCooldown = 240,
		busy = true,
		variants = {
			{
				id = "rush_hour",
				title = "Rush Hour Runner",
				description = "A speeder bolts on the Inner Loop.",
				spawn = "loop_south",
				scenario = { kind = "speeding", difficulty = 2, timeLimit = 150 },
			},
			{
				id = "stolen_wheels",
				title = "Stolen Wheels",
				description = "A stolen car on the Bay Route, already running.",
				spawn = "bay_east",
				scenario = { kind = "stolen_vehicle", difficulty = 3, timeLimit = 180 },
			},
			{
				id = "bridge_dash",
				title = "Bridge Dash",
				description = "A reckless driver weaving across the harbor bridge.",
				spawn = "bridge_west",
				scenario = { kind = "reckless", difficulty = 2, timeLimit = 150 },
			},
		},
	},
	{
		id = "elite",
		title = "Elite Pursuit",
		short = "Level 4-5 suspects, full asset ladder",
		description = "Robbery getaways at the top of the ladder: roadblocks, spike strips and air support from the start.",
		kind = "elite",
		order = 5,
		rankGate = 9,
		needsVehicle = true,
		board = "elite",
		scoreKind = "points",
		grades = { S = 1600, A = 1350, B = 1100 },
		reward = { credits = 1700, xp = 195 },
		rewardCooldown = 360,
		busy = true,
		variants = {
			{
				id = "vault_run",
				title = "Vault Run",
				description = "A getaway van leaves Southline at speed.",
				spawn = "bay_south",
				scenario = { kind = "robbery_getaway", difficulty = 4, startLevel = 4, timeLimit = 240 },
			},
			{
				id = "midnight_express",
				title = "Midnight Express",
				description = "The fastest getaway car in the city. Level 5 from the first second.",
				spawn = "loop_north",
				scenario = { kind = "robbery_getaway", difficulty = 5, startLevel = 5, timeLimit = 240 },
			},
		},
	},
}

local byId: { [string]: ModeDef } = {}
for _, mode in modes do
	byId[mode.id] = mode
end

-- Mode definition by id, or nil.
function Activities.get(modeId: string): ModeDef?
	return byId[modeId]
end

-- Every mode in menu order.
function Activities.all(): { ModeDef }
	return modes
end

-- A variant of a mode (default: the first), or nil when unknown.
function Activities.variant(mode: ModeDef, variantId: string?): VariantDef?
	if variantId == nil then
		return mode.variants[1]
	end
	for _, variant in mode.variants do
		if variant.id == variantId then
			return variant
		end
	end
	return nil
end

-- Leaderboard id (without scope) a run of this mode / variant submits to.
function Activities.boardId(mode: ModeDef, variant: VariantDef?): string?
	local board = mode.board
	if not board then
		return nil
	end
	if mode.kind == "timeattack" or mode.kind == "challenge" or mode.kind == "elite" then
		return board .. "." .. (if variant then variant.id else "default")
	end
	return board
end

-- Base reward of a variant (its own, else the mode's).
function Activities.rewardOf(mode: ModeDef, variant: VariantDef?): Pay
	return (variant and variant.reward) or mode.reward
end

return Activities
