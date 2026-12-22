--!strict
--[[
	ActivityEconomy — the pay ceiling every mode is held to (Config/Activities
	header): no mode may pay more per hour than Activities.MaxHourlyFactor x
	Free Patrol's typical hour at the mode's rank band.

	Free Patrol's typical hour is the "Typical" profile of
	docs/reports/economy.md (Activities.TypicalHour) priced with the real
	formulas (Progression/Rewards over Config/Economy), BEFORE rank pay and
	Conduct (EconomyService applies those equally to modes and patrol).

	A mode's worst-case hour assumes every run earns an S and runs back to
	back as fast as the server allows: one paid finish per
	max(rewardCooldown, fastest run + countdown). Modes that keep dispatch
	(Highway Enforcement) also earn Free Patrol pay meanwhile, so the typical
	hour is added to theirs. Pure.
]]

local Activities = require(script.Parent.Parent.Config.Activities)
local Economy = require(script.Parent.Parent.Config.Economy)
local Rewards = require(script.Parent.Parent.Progression.Rewards)

local ActivityEconomy = {}

-- Incident difficulty band for a rank (the economy simulator's mapping).
function ActivityEconomy.band(rank: number): number
	if rank <= 2 then
		return 1
	elseif rank <= 4 then
		return 2
	elseif rank <= 7 then
		return 3
	elseif rank <= 10 then
		return 4
	end
	return 5
end

-- Free Patrol's typical hour at an incident band: base credits, base XP.
function ActivityEconomy.typicalHour(band: number): (number, number)
	local hour = Activities.TypicalHour
	local arrest =
		Rewards.arrest({ difficulty = band, level = hour.level, cleanScore = hour.clean, passes = hour.precision })
	local escape = Rewards.escape(band)
	local warning = Rewards.stop("warning")
	local citation = Rewards.stop("citation")
	local pass = Rewards.pass("close")
	local credits = hour.arrests * arrest.credits
		+ hour.escapes * escape.credits
		+ hour.stops * (hour.warningShare * warning.credits + (1 - hour.warningShare) * citation.credits)
		+ hour.speeders * Economy.SpeederVerified.credits
		+ hour.calls * Economy.CallClosed.credits
		+ hour.stolen * Economy.StolenRecovered.credits
		+ hour.closePasses * pass.credits
	local xp = hour.arrests * arrest.xp
		+ hour.escapes * escape.xp
		+ hour.stops * (hour.warningShare * warning.xp + (1 - hour.warningShare) * citation.xp)
		+ hour.speeders * Economy.SpeederVerified.xp
		+ hour.calls * Economy.CallClosed.xp
		+ hour.stolen * Economy.StolenRecovered.xp
		+ hour.closePasses * pass.xp
	return credits, xp
end

-- Worst-case paid finishes per hour for a mode whose fastest valid run takes
-- `fastest` seconds.
function ActivityEconomy.runsPerHour(mode: Activities.ModeDef, fastest: number): number
	local cycle = math.max(mode.rewardCooldown, fastest + Activities.CountdownSeconds)
	if cycle <= 0 then
		return 0
	end
	return 3600 / cycle
end

-- Worst-case base credits and XP per hour of a mode / variant (every run an S).
function ActivityEconomy.modeHour(
	mode: Activities.ModeDef,
	variant: Activities.VariantDef,
	fastest: number
): (number, number)
	local base = Activities.rewardOf(mode, variant)
	local s = Rewards.activity("S", base.credits, base.xp)
	local runs = ActivityEconomy.runsPerHour(mode, fastest)
	local credits, xp = s.credits * runs, s.xp * runs
	if not mode.busy then
		local patrolCredits, patrolXp = ActivityEconomy.typicalHour(ActivityEconomy.band(mode.rankGate))
		credits += patrolCredits
		xp += patrolXp
	end
	return credits, xp
end

-- The ceiling for a mode: factor x the typical hour at its rank band.
function ActivityEconomy.ceiling(mode: Activities.ModeDef): (number, number)
	local credits, xp = ActivityEconomy.typicalHour(ActivityEconomy.band(mode.rankGate))
	return credits * Activities.MaxHourlyFactor, xp * Activities.MaxHourlyFactor
end

return ActivityEconomy
