--[[
	Economy pacing simulator.

		tools/check.sh build && lune run tools/economy/simulate.luau

	Loads the REAL shipped modules from the built place through the offline
	harness — Config/Economy, Config/Ranks, Config/VehicleCatalog,
	Config/Achievements, Config/DailyChallenges, Config/Incidents, the
	Progression formulas (Rewards, Conduct, Daily, AchievementLogic, RankMath)
	and the pursuit pay path (IncidentView.rewardContext +
	PursuitRewards.summary) — and plays a deterministic model player through
	them: the same payouts the server makes, achievements and daily challenges
	fed from the simulated events, the login streak, and a greedy garage (buy
	the cheapest vehicle of the next tier as soon as it is both unlocked and
	affordable).

	There is no randomness: every activity has an hourly rate and fires when
	its accumulator reaches 1, so a run is reproducible and a config change
	shows up as a clean difference. All assumptions are in PROFILES / MODEL
	below and are printed with the results. Output: Markdown on stdout
	(copied into docs/reports/economy.md).
]]

local Env = require("../../tests/harness/Env")

local env = Env.new({ side = "server" })
local function shared(name: string): any
	return env.require("ReplicatedStorage/Shared/" .. name)
end

local Economy = shared("Config/Economy")
local Ranks = shared("Config/Ranks")
local VehicleCatalog = shared("Config/VehicleCatalog")
local Rewards = shared("Progression/Rewards")
local Conduct = shared("Progression/Conduct")
local Daily = shared("Progression/Daily")
local AchievementLogic = shared("Progression/AchievementLogic")
local RankMath = shared("Progression/RankMath")
local Incidents = shared("Config/Incidents")
local PursuitConfig = shared("Config/PursuitConfig")
local IncidentView = shared("Pursuit/IncidentView")
local PursuitRewards = shared("Pursuit/PursuitRewards")
local Units = shared("Core/Units")

local MILE = Units.metersToStuds(1609.344)

--------------------------------------------------------------------------
-- Assumptions
--------------------------------------------------------------------------

type Profile = {
	name: string,
	sessionMinutes: number, -- one session per calendar day
	arrests: number, -- pursuits ending in an arrest, per hour on duty
	escapes: number, -- pursuits lost, per hour
	stops: number, -- traffic stops closed, per hour
	warningShare: number, -- share of stops closed with a warning
	speeders: number, -- radar verifications, per hour
	calls: number, -- dispatch calls closed (non-pursuit), per hour
	stolen: number, -- stolen vehicles recovered, per hour
	closePasses: number, -- clean close passes (toast pay), per hour
	chase: { number }, -- seconds to an arrest by difficulty (docs/reports/pursuit.md, medians)
	contacts: { number }, -- cars touched in a pursuit that is not clean, by difficulty (same table)
	clean: number, -- share of the arrests without any contact
	precision: number, -- close passes in the precision combo at a clean arrest
	civilianHits: number, -- per hour
	activities: number, -- graded activities finished, per hour
	activityGrade: string,
	milesPerHour: number, -- distance driven per hour on duty
}

local PROFILES: { Profile } = {
	{
		name = "Typical",
		sessionMinutes = 45,
		arrests = 4,
		escapes = 1.5,
		stops = 5,
		warningShare = 0.4,
		speeders = 8,
		calls = 2,
		stolen = 0.4,
		closePasses = 24,
		chase = { 79, 103, 117, 138, 199 },
		contacts = { 1, 2, 3, 6, 8 },
		clean = 0.5,
		precision = 3,
		civilianHits = 1,
		activities = 0.5,
		activityGrade = "B",
		milesPerHour = 25,
	},
	{
		name = "Casual",
		sessionMinutes = 25,
		arrests = 2.5,
		escapes = 2,
		stops = 4,
		warningShare = 0.3,
		speeders = 5,
		calls = 1.5,
		stolen = 0.2,
		closePasses = 12,
		chase = { 90, 132, 156, 204, 200 },
		contacts = { 1, 4, 6, 7, 10 },
		clean = 0.3,
		precision = 1,
		civilianHits = 2,
		activities = 0.25,
		activityGrade = "C",
		milesPerHour = 20,
	},
	{
		name = "Skilled",
		sessionMinutes = 90,
		arrests = 6,
		escapes = 0.8,
		stops = 5,
		warningShare = 0.5,
		speeders = 10,
		calls = 2.5,
		stolen = 0.6,
		closePasses = 40,
		chase = { 66, 74, 83, 101, 132 },
		contacts = { 1, 1, 3, 2, 6 },
		clean = 0.8,
		precision = 6,
		civilianHits = 0.3,
		activities = 1,
		activityGrade = "A",
		milesPerHour = 32,
	},
}

local MODEL = {
	tutorialMinutes = 8, -- the guided first shift: no other income meanwhile
	activityBase = { credits = 900, xp = 220 }, -- base reward of a graded activity
	stepMinutes = 0.25,
	maxHours = 400,
}

-- One arrest or lost pursuit as the server pays it. The incident types come
-- half from dispatch (dispatchWeight) and half from traffic around the player
-- (ambientOneIn), times the chance that the driver runs. Types, difficulties
-- and clean runs follow fixed low-discrepancy sequences, so runs repeat.
local function sequence(index: number, step: number): number
	return (index * step) % 1
end

local function incidentFor(rank: number, roll: number): any
	local band = Incidents.rankBand(rank)
	local dispatched, ambient = 0, 0
	for _, def in Incidents.all() do
		if Incidents.eligible(def, rank) then
			dispatched += def.dispatchWeight
			ambient += if def.ambientOneIn then 1 / def.ambientOneIn else 0
		end
	end
	local weights, total = {}, 0
	for _, def in Incidents.all() do
		if Incidents.eligible(def, rank) then
			local complies = Incidents.complianceOdds(def, band) * (1 - def.stopFleeChance)
			local share = def.dispatchWeight / dispatched
				+ (if def.ambientOneIn then 1 / def.ambientOneIn else 0) / ambient
			table.insert(weights, { def = def, weight = share * (1 - complies) })
			total += share * (1 - complies)
		end
	end
	local at = roll * total
	for _, entry in weights do
		at -= entry.weight
		if at < 0 then
			return entry.def
		end
	end
	return weights[#weights].def
end

local function pursuitPay(
	profile: Profile,
	rank: number,
	tier: number,
	index: number,
	outcome: string
): (any, boolean, string)
	local def = incidentFor(rank, sequence(index, 0.618034))
	local difficulty = Incidents.pickDifficulty(def, Incidents.rankBand(rank), tier, sequence(index, 0.414214))
	local clean = outcome == "arrested" and sequence(index, 0.732051) < profile.clean
	local seconds = profile.chase[difficulty]
	local level = 1
	for step, at in PursuitConfig.Levels.times do
		if seconds >= at then
			level = step
		end
	end
	local officer = {
		id = 1,
		attached = true,
		contribution = 1,
		cleanScore = if clean then 1 else 0,
		contacts = if clean then 0 else profile.contacts[difficulty],
		multiplier = if clean then 1 + profile.precision * PursuitConfig.Precision.close.multiplier else 1,
	}
	local state = {
		config = PursuitConfig,
		difficulty = difficulty,
		outcome = outcome,
		pursuitTime = seconds,
		peakLevel = level,
		resolve = PursuitConfig.Resolve.max * 0.5, -- lost pursuits: half worn down
		order = { 1 },
		officers = { [1] = officer },
	}
	local summary = PursuitRewards.summary(state, 1, IncidentView.rewardContext(def, nil))
	return { credits = summary.totalCredits, xp = summary.totalXp }, clean, def.id
end

--------------------------------------------------------------------------
-- Simulation
--------------------------------------------------------------------------

type Result = {
	profile: Profile,
	rankHours: { number },
	tierHours: { [number]: number },
	tierUnlockHours: { [number]: number },
	firstUpgrade: { hours: number, vehicle: string, price: number }?,
	creditsAt: { [number]: number },
	income: { [string]: number },
	firstSession: { earned: number, rank: number },
}

local vehicles = VehicleCatalog.all()
local cheapestByTier: { [number]: any } = {}
for _, def in vehicles do
	if def.price > 0 then
		local best = cheapestByTier[def.tier]
		if not best or def.price < best.price then
			cheapestByTier[def.tier] = def
		end
	end
end

local function simulate(profile: Profile): Result
	local state = {
		xp = 0,
		credits = Economy.StartingCredits,
		conduct = Economy.StartingConduct,
		stats = {} :: { [string]: number },
		achievements = {} :: { [string]: number },
		streak = 0,
		lastDay = -10,
		tutorial = false,
		bestTier = 1,
	}
	local result: Result = {
		profile = profile,
		rankHours = { 0 },
		tierHours = {},
		tierUnlockHours = {},
		firstUpgrade = nil,
		creditsAt = {},
		income = { ["starting credits"] = Economy.StartingCredits },
		firstSession = { earned = 0, rank = 1 },
	}
	local earned = Economy.StartingCredits
	local played = 0 -- minutes
	local challenges: { any } = {}

	local function rank(): number
		return RankMath.rankForXp(state.xp)
	end

	local function checkRank()
		local now = rank()
		for index = #result.rankHours + 1, now do
			result.rankHours[index] = played / 60
		end
		for tier, def in cheapestByTier do
			if result.tierUnlockHours[tier] == nil and now >= def.unlockRank then
				result.tierUnlockHours[tier] = played / 60
			end
		end
	end

	local function fixed(source: string, credits: number, xp: number)
		state.credits = math.min(Economy.MaxCredits, state.credits + credits)
		state.xp = math.min(Ranks.MaxXp, state.xp + xp)
		result.income[source] = (result.income[source] or 0) + credits
		earned += credits
		checkRank()
	end

	local function achievements()
		local view = {
			stats = state.stats,
			rank = rank(),
			conduct = state.conduct,
			streak = state.streak,
			tutorialCompleted = state.tutorial,
		}
		for _, def in AchievementLogic.newlyUnlocked(view, state.achievements) do
			state.achievements[def.id] = played
			fixed("achievements", def.credits, def.xp)
		end
	end

	local function duty(source: string, credits: number, xp: number)
		local final = Rewards.finalize(credits, xp, { rank = rank(), conduct = state.conduct, squadmates = 0 })
		fixed(source, final.credits, final.xp)
	end

	local function event(name: string, amount: number, context: any?)
		if name == "top_speed" then
			state.stats.top_speed = math.max(state.stats.top_speed or 0, amount)
		else
			state.stats[name] = (state.stats[name] or 0) + amount
		end
		state.conduct = Conduct.apply(state.conduct, name, amount, context)
		Daily.applyEvent(challenges, name, amount)
		achievements()
	end

	local function claimDailies()
		for _, challenge in challenges do
			if not challenge.claimed and Daily.isComplete(challenge) then
				challenge.claimed = true
				fixed("daily challenges", challenge.rewardCredits, challenge.rewardXp)
			end
		end
	end

	local function shop()
		local nextTier = state.bestTier + 1
		local def = cheapestByTier[nextTier]
		while def and rank() >= def.unlockRank and state.credits >= def.price do
			state.credits -= def.price
			state.bestTier = nextTier
			result.tierHours[nextTier] = played / 60
			if not result.firstUpgrade then
				result.firstUpgrade = { hours = played / 60, vehicle = def.name, price = def.price }
			end
			nextTier += 1
			def = cheapestByTier[nextTier]
		end
	end

	local rates = {
		{ key = "arrest", perHour = profile.arrests },
		{ key = "escape", perHour = profile.escapes },
		{ key = "stop", perHour = profile.stops },
		{ key = "speeder", perHour = profile.speeders },
		{ key = "call", perHour = profile.calls },
		{ key = "stolen", perHour = profile.stolen },
		{ key = "pass", perHour = profile.closePasses },
		{ key = "hit", perHour = profile.civilianHits },
		{ key = "activity", perHour = profile.activities },
	}
	local acc: { [string]: number } = {}
	local stopCount, pursuits = 0, 0
	local marks = { 1, 5, 10, 25, 50, 100 }
	local nextMark = 1
	local day = 0

	local function fire(key: string)
		if key == "arrest" then
			pursuits += 1
			local amount, clean, kind = pursuitPay(profile, rank(), state.bestTier, pursuits, "arrested")
			duty("arrests", amount.credits, amount.xp)
			event("arrest", 1, { incident = kind })
			if clean then
				event("clean_arrest", 1)
			end
		elseif key == "escape" then
			pursuits += 1
			local amount = pursuitPay(profile, rank(), state.bestTier, pursuits, "escaped")
			duty("escapes", amount.credits, amount.xp)
			event("escape", 1)
		elseif key == "stop" then
			stopCount += 1
			local warning = (stopCount * profile.warningShare) % 1 < profile.warningShare
			local amount = Rewards.stop(if warning then "warning" else "citation")
			duty("stops", amount.credits, amount.xp)
			event("stop", 1, { outcome = if warning then "warning" else "citation" })
		elseif key == "speeder" then
			duty("radar", Economy.SpeederVerified.credits, Economy.SpeederVerified.xp)
			event("speeder_verified", 1)
		elseif key == "call" then
			duty("calls", Economy.CallClosed.credits, Economy.CallClosed.xp)
			event("call_closed", 1)
		elseif key == "stolen" then
			duty("stolen vehicles", Economy.StolenRecovered.credits, Economy.StolenRecovered.xp)
			event("stolen_recovered", 1)
		elseif key == "pass" then
			local amount = Rewards.pass("close")
			duty("close passes", amount.credits, amount.xp)
			event("close_pass", 1)
		elseif key == "hit" then
			event("civilian_hit", 1)
		elseif key == "activity" then
			local amount = Rewards.activity(profile.activityGrade, MODEL.activityBase.credits, MODEL.activityBase.xp)
			duty("activities", amount.credits, amount.xp)
			event("activity_finished", 1)
		end
	end

	while played < MODEL.maxHours * 60 do
		day += 1 -- one session per UTC day
		state.streak = Daily.streakAfter(state.lastDay, state.streak, day)
		state.lastDay = day
		fixed("login streak", Rewards.streak(state.streak, rank()), 0)
		challenges = Daily.roll(day, rank())
		achievements()

		local sessionLeft = profile.sessionMinutes
		if not state.tutorial then
			played += MODEL.tutorialMinutes
			sessionLeft -= MODEL.tutorialMinutes
			local warning = Rewards.stop("warning")
			duty("stops", warning.credits, warning.xp)
			event("stop", 1, { outcome = "warning" })
			local arrest = Rewards.arrest({ difficulty = 1, level = 1, cleanScore = 1 })
			duty("arrests", arrest.credits, arrest.xp)
			event("arrest", 1)
			event("clean_arrest", 1)
			state.tutorial = true
			fixed("tutorial", Economy.Tutorial.credits, Economy.Tutorial.xp)
			achievements()
			shop()
		end

		local step = MODEL.stepMinutes
		while sessionLeft > 0 do
			played += step
			sessionLeft -= step
			local hours = step / 60
			event("time_on_duty", step * 60)
			event("distance", profile.milesPerHour * hours * MILE)
			for _, rate in rates do
				acc[rate.key] = (acc[rate.key] or 0) + rate.perHour * hours
				while acc[rate.key] >= 1 do
					acc[rate.key] -= 1
					fire(rate.key)
				end
			end
			event("top_speed", Units.fromMph(110 + 20 * state.bestTier))
			claimDailies()
			shop()
			while marks[nextMark] and played >= marks[nextMark] * 60 do
				result.creditsAt[marks[nextMark]] = earned
				nextMark += 1
			end
		end
		if day == 1 then
			result.firstSession = { earned = earned, rank = rank() }
		end
		if rank() >= RankMath.count and state.bestTier >= #VehicleCatalog.TIER_NAMES and played >= 100 * 60 then
			break
		end
	end
	return result
end

--------------------------------------------------------------------------
-- Report
--------------------------------------------------------------------------

local function hours(value: number?): string
	if value == nil then
		return "not reached"
	end
	if value < 1 then
		return string.format("%d min", math.floor(value * 60 + 0.5))
	end
	return string.format("%.1f h", value)
end

local function money(value: number): string
	local text = tostring(math.floor(value + 0.5))
	repeat
		local count
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return text
end

local results: { Result } = {}
for _, profile in PROFILES do
	table.insert(results, simulate(profile))
end

print(
	string.format(
		"Catalog: %d vehicles (%d free starters: %s).",
		#vehicles,
		#VehicleCatalog.starterIds,
		table.concat(VehicleCatalog.starterIds, ", ")
	)
)
local tierLine = {}
for tier = 2, #VehicleCatalog.TIER_NAMES do
	local def = cheapestByTier[tier]
	if def then
		table.insert(
			tierLine,
			string.format("T%d %s %s cr (rank %d)", tier, def.name, money(def.price), def.unlockRank)
		)
	end
end
print("Cheapest paid vehicle per tier: " .. (if #tierLine > 0 then table.concat(tierLine, "; ") else "none") .. ".")
print("")

local header = { "Milestone (hours played)" }
local divider = { "---" }
for _, result in results do
	table.insert(header, string.format("%s (%d min/day)", result.profile.name, result.profile.sessionMinutes))
	table.insert(divider, "---")
end
print("| " .. table.concat(header, " | ") .. " |")
print("| " .. table.concat(divider, " | ") .. " |")

local function row(label: string, pick: (Result) -> string)
	local cells = { label }
	for _, result in results do
		table.insert(cells, pick(result))
	end
	print("| " .. table.concat(cells, " | ") .. " |")
end

row("First upgrade (first paid vehicle)", function(r)
	if not r.firstUpgrade then
		return "not reached"
	end
	return string.format("%s (%s)", hours(r.firstUpgrade.hours), r.firstUpgrade.vehicle)
end)
row("End of first session: rank / credits earned", function(r)
	return string.format("rank %d / %s", r.firstSession.rank, money(r.firstSession.earned))
end)
for index = 2, RankMath.count do
	row(string.format("Rank %d %s (%s XP)", index, RankMath.title(index), money(RankMath.xpForRank(index))), function(r)
		return hours(r.rankHours[index])
	end)
end
for tier = 2, #VehicleCatalog.TIER_NAMES do
	if cheapestByTier[tier] then
		row(string.format("Tier %d: unlocked / first bought", tier), function(r)
			return hours(r.tierUnlockHours[tier]) .. " / " .. hours(r.tierHours[tier])
		end)
	end
end
for _, mark in { 1, 5, 10, 25, 50, 100 } do
	row(string.format("Credits earned by %d h", mark), function(r)
		return if r.creditsAt[mark] then money(r.creditsAt[mark]) else "-"
	end)
end
print("")
print("Income share, Typical profile, whole run:")
print("")
local typical = results[1]
local total = 0
local sources = {}
for source, credits in typical.income do
	total += credits
	table.insert(sources, { source = source, credits = credits })
end
table.sort(sources, function(a: any, b: any): boolean
	return a.credits > b.credits
end)
for _, entry in sources do
	print(string.format("- %s: %.1f%%", entry.source, 100 * entry.credits / math.max(1, total)))
end
