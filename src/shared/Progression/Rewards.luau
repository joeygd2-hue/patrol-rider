--!strict
--[[
	Rewards — pure payout formulas over Config/Economy and Config/Ranks.

	Two layers:

	1. BASE amounts, for the system that owns the event (incidents, stops,
	   activities) — `Rewards.arrest`, `stop`, `escape`, `pass`, `activity`,
	   `share`. They depend on what happened (difficulty, pursuit level, clean
	   score, precision passes), never on who the player is.

	2. `Rewards.finalize`, applied once by EconomyService.grant to duty pay:
	   rank pay grade and Conduct on credits, squad bonus on credits and XP.
	   Gameplay code must NOT pre-apply these (they would be counted twice);
	   it passes the base amount and, for co-op, `squadmates`.

	Everything is deterministic, integer-valued on output, and safe on garbage
	input (NaN / negative / out-of-range arguments are clamped), because the
	numbers end up in a saved profile.
]]

local Economy = require(script.Parent.Parent.Config.Economy)
local Types = require(script.Parent.Parent.Types)
local RankMath = require(script.Parent.RankMath)

export type Amount = { credits: number, xp: number, lines: { Types.RewardLine } }

export type ArrestParams = {
	difficulty: number, -- incident difficulty band 1..5
	level: number?, -- pursuit level reached, 1..5 (default 1)
	cleanScore: number?, -- 0..1 clean score held at the arrest (default 0)
	passes: number?, -- clean close passes in the current precision combo (default 0)
	share: number?, -- this unit's contribution 0..1 in a shared arrest (default 1)
}

export type FinalizeContext = {
	rank: number,
	conduct: number,
	squadmates: number?, -- other squad members on the same incident
}

local Rewards = {}

local function finite(value: number?, fallback: number): number
	if value == nil or value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end
	return value
end

local function clamp01(value: number?): number
	return math.clamp(finite(value, 0), 0, 1)
end

local function round(value: number): number
	return math.floor(value + 0.5)
end

local function band(difficulty: number): number
	return math.clamp(math.floor(finite(difficulty, 1)), 1, #Economy.Arrest.credits)
end

-- Base credits and XP of an arrest at a difficulty band, before any modifier.
function Rewards.arrestBase(difficulty: number): (number, number)
	local index = band(difficulty)
	return Economy.Arrest.credits[index], Economy.Arrest.xp[index]
end

-- Multiplier for the pursuit level reached (1 at L1).
function Rewards.levelMultiplier(level: number?): number
	local value = math.clamp(math.floor(finite(level, 1)), 1, Economy.PursuitLevel.max)
	return 1 + (value - 1) * Economy.PursuitLevel.perLevel
end

-- Multiplier from the precision combo (clean close passes), capped.
function Rewards.precisionMultiplier(passes: number?): number
	local count = math.max(0, math.floor(finite(passes, 0)))
	return 1 + math.min(Economy.Precision.max, count * Economy.Precision.perPass)
end

-- A unit's share of a co-op reward: its contribution with a floor.
function Rewards.share(contribution: number?): number
	if contribution == nil then
		return 1
	end
	return math.clamp(finite(contribution, 0), Economy.Share.floor, 1)
end

-- Squad bonus fraction (0..Economy.Squad.max) for this many squadmates on the incident.
function Rewards.squadBonus(squadmates: number?): number
	local mates = math.max(0, math.floor(finite(squadmates, 0)))
	return math.min(Economy.Squad.max, mates * Economy.Squad.perMate)
end

-- Conduct tier for a Conduct value: { min, bonus, title }.
function Rewards.conductTier(conduct: number): { min: number, bonus: number, title: string }
	local value = math.clamp(finite(conduct, 0), Economy.Conduct.min, Economy.Conduct.max)
	for _, tier in Economy.Conduct.tiers do
		if value >= tier.min then
			return tier
		end
	end
	return Economy.Conduct.tiers[#Economy.Conduct.tiers]
end

-- Itemised base reward for an arrest. `lines` are ready for a RewardSummary.
function Rewards.arrest(params: ArrestParams): Amount
	local baseCredits, baseXp = Rewards.arrestBase(params.difficulty)
	local share = Rewards.share(params.share)
	local lines: { Types.RewardLine } = {}

	local arrestCredits = round(baseCredits * share)
	local arrestXp = round(baseXp * share)
	table.insert(lines, {
		label = if share < 1 then "Arrest (shared)" else "Arrest",
		credits = arrestCredits,
		xp = arrestXp,
	})

	local levelBonus = Rewards.levelMultiplier(params.level) - 1
	if levelBonus > 0 then
		table.insert(lines, {
			label = "Pursuit level "
				.. tostring(math.clamp(math.floor(finite(params.level, 1)), 1, Economy.PursuitLevel.max)),
			credits = round(arrestCredits * levelBonus),
			xp = round(arrestXp * levelBonus),
		})
	end

	local clean = clamp01(params.cleanScore)
	if clean > 0 then
		table.insert(lines, {
			label = if clean >= 1 then "Clean pursuit" else "Careful driving",
			credits = round(arrestCredits * Economy.Clean.credits * clean),
			xp = round(arrestXp * Economy.Clean.xp * clean),
		})
	end

	local precision = Rewards.precisionMultiplier(params.passes) - 1
	if precision > 0 then
		table.insert(lines, {
			label = "Precision combo",
			credits = round(arrestCredits * precision),
			xp = 0,
		})
	end

	local credits, xp = 0, 0
	for _, line in lines do
		credits += line.credits
		xp += line.xp
	end
	return { credits = credits, xp = xp, lines = lines }
end

-- Consolation when the suspect escapes: a share of the arrest XP, no credits.
function Rewards.escape(difficulty: number): Amount
	local _, baseXp = Rewards.arrestBase(difficulty)
	local xp = round(baseXp * Economy.Escape.xpShare)
	return { credits = 0, xp = xp, lines = { { label = "Pursuit effort", credits = 0, xp = xp } } }
end

-- Traffic stop closed with a warning or a citation.
function Rewards.stop(outcome: "warning" | "citation"): Amount
	local def = if outcome == "citation" then Economy.Stop.citation else Economy.Stop.warning
	return {
		credits = def.credits,
		xp = def.xp,
		lines = {
			{
				label = if outcome == "citation" then "Citation issued" else "Warning issued",
				credits = def.credits,
				xp = def.xp,
			},
		},
	}
end

-- Toast for a clean pass while running Code 3 ("close" or "precision").
function Rewards.pass(kind: "close" | "precision"): Amount
	local def = if kind == "precision" then Economy.Pass.precision else Economy.Pass.close
	return {
		credits = def.credits,
		xp = def.xp,
		lines = {
			{ label = if kind == "precision" then "Precision" else "Close pass", credits = def.credits, xp = def.xp },
		},
	}
end

-- Reward for a graded activity from base amounts the mode defines.
function Rewards.activity(grade: string?, baseCredits: number, baseXp: number): Amount
	local multiplier = (Economy.ActivityGrade :: { [string]: number })[grade or "B"] or 1
	local credits = round(math.max(0, finite(baseCredits, 0)) * multiplier)
	local xp = round(math.max(0, finite(baseXp, 0)) * multiplier)
	return {
		credits = credits,
		xp = xp,
		lines = { { label = if grade then "Grade " .. grade else "Completed", credits = credits, xp = xp } },
	}
end

-- Applies the player-level modifiers to base duty pay: rank pay grade and
-- Conduct on credits, squad bonus on credits and XP. Returns the final
-- amounts and one RewardLine per modifier that changed something.
function Rewards.finalize(baseCredits: number, baseXp: number, context: FinalizeContext): Amount
	local credits = math.max(0, round(finite(baseCredits, 0)))
	local xp = math.max(0, round(finite(baseXp, 0)))
	local lines: { Types.RewardLine } = {}

	local rank = RankMath.clampRank(context.rank)
	local pay = RankMath.pay(rank)
	local payBonus = round(credits * (pay - 1))
	if payBonus ~= 0 then
		table.insert(lines, { label = RankMath.title(rank) .. " pay grade", credits = payBonus, xp = 0 })
	end
	local graded = credits + payBonus

	local tier = Rewards.conductTier(context.conduct)
	local conductBonus = round(graded * tier.bonus)
	if conductBonus ~= 0 then
		table.insert(lines, { label = "Conduct: " .. tier.title, credits = conductBonus, xp = 0 })
	end

	local squad = Rewards.squadBonus(context.squadmates)
	local squadCredits = round(graded * squad)
	local squadXp = round(xp * squad)
	if squadCredits ~= 0 or squadXp ~= 0 then
		table.insert(lines, { label = "Squad bonus", credits = squadCredits, xp = squadXp })
	end

	return {
		credits = math.max(0, graded + conductBonus + squadCredits),
		xp = xp + squadXp,
		lines = lines,
	}
end

-- Credits for the Nth consecutive duty day at a rank (login streak).
function Rewards.streak(day: number, rank: number): number
	local table_ = Economy.Streak.credits
	local index = math.clamp(math.floor(finite(day, 1)), 1, #table_)
	return round(table_[index] * RankMath.pay(rank))
end

return Rewards
