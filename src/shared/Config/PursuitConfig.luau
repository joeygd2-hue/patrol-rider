--!strict
--[[
	PursuitConfig — every tuning number of the pursuit, traffic-stop and
	credit model (GAME_DESIGN §2.2–2.3, research/02 §4.5–4.7).

	Units: studs, studs/second, seconds. Resolve is 0..Resolve.max; every
	other bar is 0..1. Measured outcomes of these numbers are recorded in
	docs/reports/pursuit.md — change a number, re-run the pursuit specs and
	update the report.

	Fiction note: nothing here models a real technique. A suspect is stopped
	by *sustained, clean, close pursuit* and by fictional gadgets; contact
	never helps.
]]

local Units = require(script.Parent.Parent.Core.Units)
local Economy = require(script.Parent.Economy)

local PursuitConfig = {}

-- Server rates.
PursuitConfig.TickRate = 10 -- PursuitLogic steps per second
PursuitConfig.HudRate = 8 -- PursuitHud packets per second per attached player

PursuitConfig.Resolve = {
	max = 100,
	-- Resolve points per second drained by ONE officer holding the pressure
	-- zone perfectly (weight 1), by difficulty 1..5.
	-- Beating the suspect's evasive moves (Config/SuspectConfig) comes on top.
	drainByDifficulty = { 1.7, 1.35, 1.1, 0.92, 0.78 },
	-- Regeneration while nobody has visual (search phase only).
	regenPerSecond = 1.2,
	-- In sight but nobody in the pressure zone: after `apartAfter` seconds the
	-- suspect catches its breath, up to `apartMax` above its lowest point so
	-- far. What gadgets and dispatch assets took stays gone. A pursuit gets
	-- longer that way, never endless.
	apartAfter = 3,
	apartPerSecond = 0.9,
	apartMax = 14,
	-- Speed steps: below `below` (fraction of max) the suspect's top speed is
	-- multiplied by `factor`. Ordered high to low; the last matching wins.
	steps = {
		{ below = 0.75, factor = 0.92 },
		{ below = 0.55, factor = 0.84 },
		{ below = 0.35, factor = 0.72 },
		{ below = 0.20, factor = 0.58 },
		{ below = 0.08, factor = 0.44 },
	},
}

-- The pressure zone, in the suspect's frame: `along` is how far the officer
-- is behind the suspect, `lateral` how far to the side.
PursuitConfig.Pressure = {
	behindMax = 130, -- further back than this is "hanging back"
	behindNear = 60, -- full weight up to here
	aheadMax = 20, -- alongside: the officer may be this far in front
	lateralMax = 36, -- about two and a half lanes
	lateralNear = 18,
	speedMargin = 55, -- |officer speed - suspect speed| must be within this
	speedNear = 25,
	distanceFloor = 0.4, -- weight at the far edge of each band
	lateralFloor = 0.6,
	speedFloor = 0.5,
	-- Diminishing returns: the n-th best officer counts teamFalloff^(n-1).
	teamFalloff = 0.6,
	contactLockout = 2, -- seconds an officer adds no pressure after a contact
}

PursuitConfig.Visual = {
	range = 520, -- an officer with line of sight inside this has visual
	graceSeconds = 4, -- marker flashes
	searchSeconds = 35, -- last-known marker and search ring, then ESCAPED
	ringBase = 140, -- search ring radius when the search starts
	ringGrowth = 38, -- studs per second
	ringMax = 1400,
	updateInterval = 13, -- seconds between direction / speed radio updates
}

PursuitConfig.Arrest = {
	openBelow = 0.35, -- Resolve fraction under which Arrest Progress opens
	closeAbove = 0.42, -- and closes again if Resolve regenerates past this
	slowFraction = 0.62, -- "slow" = at most this share of the flee top speed...
	slowSpeedMin = Units.fromMph(60), -- ...but never stricter than this
	radius = 75, -- box-in radius
	fillPerSecond = 0.12, -- one officer in the radius, suspect slow
	extraUnitBonus = 0.35, -- per additional officer in the radius
	maxUnitFactor = 2,
	decayPerSecond = 0.04, -- nobody in the radius
	confirmSeconds = 2.5, -- standstill confirm
	standstillSpeed = Units.fromMph(4),
	autoSecureDelay = 4, -- confirm starts by itself after this long in position
	boltSeconds = 14, -- yielded suspect left alone this long drives off again
	boltProgress = 0.5,
	boltResolve = 15,
}

PursuitConfig.Levels = {
	-- Pursuit time at which each level is reached.
	times = { 0, 30, 90, 150, 240 },
	minGap = 60, -- minimum seconds between two level-ups (after the first)
	escalatedFrom = 3, -- phase "Escalated" from this level
	-- Share of the flee top speed the suspect uses per level.
	speedScale = { 0.9, 0.93, 0.96, 0.98, 1.0 },
	aggression = { 0.35, 0.5, 0.65, 0.8, 1.0 },
	-- Route preference per level ("suspect" column of the level table).
	routeBias = { "highway", "any", "streets", "any", "highway" },
}

PursuitConfig.Assets = {
	-- Assets never take Resolve below this fraction: officers finish the job.
	resolveFloor = 0.22,
	aiUnit = {
		level = 2,
		arrival = 8, -- seconds after the level-up
		weight = 0.5, -- pressure weight of the AI unit while it is near
		nearRange = 300, -- it trails the closest officer; counts within this
	},
	air = {
		level = 3,
		arrival = 8,
		holdSeconds = 20, -- keeps visual this long without a ground unit
		searchFactor = 0.5, -- search timer multiplier; it re-acquires once
	},
	roadblock = {
		level = 4,
		setup = 10, -- seconds from the level-up (or the previous one) to "set"
		reach = 8, -- seconds until the suspect reaches it
		chunk = 12,
		slowFactor = 0.6,
		slowSeconds = 6,
		interval = 75, -- between roadblocks (at least 60)
	},
	strip = {
		level = 5,
		setup = 12,
		reach = 8,
		chunk = 15,
		slowFactor = 0.45,
		slowSeconds = 8,
		lasting = 0.9, -- permanent top speed multiplier per hit
		lastingMin = 0.75,
		interval = 90,
	},
}

PursuitConfig.Gadgets = {
	pulse = {
		range = 170,
		lockSeconds = 2.5,
		cooldown = 22,
		breakCooldown = 5, -- after a broken lock
		chunk = 10,
		cutFactor = 0.35,
		cutSeconds = 3.5,
	},
	dart = {
		range = 120,
		duration = 60, -- suspect cannot be lost for this long
	},
}

PursuitConfig.Focus = {
	perSecond = 1 / 20, -- at pressure weight 1
	perClosePass = 0.05,
	perPrecisionPass = 0.1,
	contactFactor = 0.5, -- kept share after a contact
	boostCost = 0.5,
	boostSeconds = 3.5,
}

PursuitConfig.Precision = {
	requireCode3 = true,
	minSpeed = Units.fromMph(80), -- officer speed
	minRelativeSpeed = 30, -- must actually be overtaking
	closeLateral = 16, -- centre-to-centre sideways gap for CLOSE PASS
	precisionLateral = 10.5, -- for PRECISION
	contactLateral = 5, -- closer than this is a collision, not a pass
	settleSeconds = 1, -- a pass pays only if no contact arrives within this
	scanRadius = 90,
	close = { label = "CLOSE PASS", credits = 15, xp = 10, multiplier = 0.02 },
	precision = { label = "PRECISION", credits = 40, xp = 20, multiplier = 0.05 },
	multiplierCap = 1.5,
}

PursuitConfig.Clean = {
	worldPenalty = 0.34, -- clean score lost per wall / barrier contact
	contactCooldown = 0.5, -- one crash is one report
	suspectRange = 34, -- a "suspect" report needs the cars this close
	trafficRange = 34,
}

PursuitConfig.Credit = {
	floor = 0.4, -- least share of the payout an assisting officer receives
	visualPerSecond = 0.05, -- credit points for simply keeping visual
	arrestPoints = 30, -- credit points shared by officers filling the bar
	squadPerMate = 0.05,
	squadCap = 0.2,
}

-- Arrest pay scale by difficulty is DERIVED from Config/Economy (the single
-- source of truth for the size of every payout), so live pay and the economy
-- simulator agree. Per-incident relative value comes from Config/Incidents
-- (see IncidentView.rewardContext).
local function ratios(values: { number }): { number }
	local result: { number } = {}
	for index, value in values do
		result[index] = value / values[1]
	end
	return result
end

PursuitConfig.Reward = {
	difficultyScale = ratios(Economy.Arrest.credits), -- credits
	xpScale = ratios(Economy.Arrest.xp),
	levelBonus = 0.08, -- of base, per level above 1
	cleanBonus = 0.35, -- of base, times the clean score
	speedBonus = 0.25, -- of base at or under par; fades to 0 at 2x par
	parSeconds = { 75, 90, 105, 125, 150 },
	contactPenalty = 0.1, -- of base per suspect / civilian contact
	contactPenaltyCap = 0.5,
	escapeXp = 0.15, -- of base XP, times the Resolve taken off
}

PursuitConfig.Stop = {
	range = 140, -- InitiateStop: at most this far behind the target
	minAlignment = 0.3, -- cos of the angle between the two headings
	minLightStage = 2,
	radius = 70, -- stand behind the stopped car within this
	officerStandstill = Units.fromMph(8),
	readySeconds = 1,
	timeout = 75, -- a complying driver waits this long
	leaveRange = 450,
	autoInitiateSeconds = 0.6, -- responding unit in position this long
	onSceneRange = 350,
	engageRange = 400, -- fleeing-from-the-start suspects: pursuit begins here
	releaseDelay = 3,
	arrestHoldSeconds = 8, -- arrested car stays put this long (sting)
}

-- IncidentService bookkeeping.
PursuitConfig.Service = {
	maxUnits = 4, -- officers attached to one incident
	emptyGrace = 10, -- a stop / pursuit with nobody attached is called off after this
	quietSeconds = 6, -- Busy after Code 4 before the unit is Available again
	positionInterval = 2, -- seconds between "last reported position" refreshes
	publicInterval = 0.5, -- least seconds between IncidentUpdate sends of one incident
	respondTimeout = 240, -- an accepted call nobody engages lapses after this
	contactRange = 34, -- a reported contact needs the cars this close
	speedingMargin = 16, -- studs/s over the lane limit that makes a car a violator (10 mph)
	evidenceSeconds = 30, -- a radar lock over the margin still justifies the stop this long after
	toastSeconds = 2.5, -- how long a toast stays in the HUD packets
}

-- Ambient violators and dispatch calls (research/02 §4.7), per player
-- unless stated.
PursuitConfig.Schedule = {
	interval = 1, -- seconds between scheduler passes
	ambientRadius = 400, -- cars this close to an available unit get rolled once
	ambientMaxCars = 15, -- rolls per player per pass
	ambientGap = 45, -- seconds after an ambient violation ends
	violatorLoseRange = 1000, -- an unattended violator this far from every unit ends silently
	rookieAidStops = 3, -- until this many stops + arrests the violator is pointed out
	callInterval = { 90, 180 }, -- seconds between call offers while Available
	firstCall = { 25, 45 }, -- the first offer of a session comes sooner
	acceptWindow = 12,
	requestCooldown = 20, -- "Request call"
	retryDelay = 15, -- when no suspect could be spawned
	spawnDistance = { 800, 2500 },
	-- server-wide limits
	activePerPlayer = 0.75, -- incidents in progress per player on the server...
	minActive = 2, -- ...but at least this many
	playersPerOpenCall = 4, -- unanswered dispatch calls: one per this many players, at least one
}

return PursuitConfig
