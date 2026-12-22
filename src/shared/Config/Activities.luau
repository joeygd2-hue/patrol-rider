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
		walk: "beltway" | "tunnel" | "targets",
		length: number, -- studs along the road (beltway / tunnel; a cap for target walks)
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
		description = "Hit every gate in order on real Meridian roads. Personal bests and a weekly board per route.",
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
				id = "beltway_sprint",
				title = "Beltway Sprint",
				description = "Flat out along the northern Beltway.",
				spawn = "beltway_north",
				reward = { credits = 340, xp = 70 },
				route = { walk = "beltway", length = 7200, gates = 6, parSpeed = 185 },
			},
			{
				id = "tunnel_run",
				title = "Tunnel Run",
				description = "Through the Eastridge tunnel and out the other side.",
				spawn = "beltway_east",
				route = { walk = "tunnel", length = 6400, gates = 6, parSpeed = 175 },
			},
			{
				id = "interchange_run",
				title = "Interchange Run",
				description = "Off the Beltway, down the ramp and into the city.",
				spawn = "beltway_west",
				-- off at the Central Boulevard West exit and into Harborside
				route = {
					walk = "targets",
					targets = { Vector3.new(-5000, 0, 0) },
					length = 6000,
					gates = 5,
					parSpeed = 120,
				},
			},
			{
				id = "downtown_circuit",
				title = "Downtown Circuit",
				description = "Signals, corners and the Downtown grid.",
				spawn = "hq_downtown", -- southbound at headquarters, toward Downtown
				reward = { credits = 300, xp = 65 },
				-- Meridian Ave -> North St -> Grand Ave -> Union St -> Federal Ave
				route = {
					walk = "targets",
					targets = {
						Vector3.new(0, 0, -1393),
						Vector3.new(479, 0, -1000),
						Vector3.new(1000, 0, -700),
						Vector3.new(1593, 0, -300),
					},
					length = 9000,
					gates = 6,
					parSpeed = 70,
				},
			},
		},
	},
	{
		id = "enforcement",
		title = "Highway Enforcement",
		short = "Six-minute radar shift on the Beltway",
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
				id = "beltway",
				title = "Beltway Shift",
				description = "Six minutes on the northern Beltway.",
				spawn = "beltway_north",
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
				description = "A speeder bolts on the southern Beltway.",
				spawn = "beltway_south",
				scenario = { kind = "speeding", difficulty = 2, timeLimit = 150 },
			},
			{
				id = "stolen_wheels",
				title = "Stolen Wheels",
				description = "A stolen car on the eastern Beltway, already running.",
				spawn = "beltway_east",
				scenario = { kind = "stolen_vehicle", difficulty = 3, timeLimit = 180 },
			},
			{
				id = "downtown_dash",
				title = "Downtown Dash",
				description = "A reckless driver weaving out of the Civic Center.",
				spawn = "hq",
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
				description = "A getaway van leaves the South Bay at speed.",
				spawn = "beltway_south",
				scenario = { kind = "robbery_getaway", difficulty = 4, startLevel = 4, timeLimit = 240 },
			},
			{
				id = "midnight_express",
				title = "Midnight Express",
				description = "The fastest getaway car in the city. Level 5 from the first second.",
				spawn = "beltway_east",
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
