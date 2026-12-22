--!strict
--[[
	EconomyService — the only code that changes a player's credits or XP.

	grant()     duty pay and fixed rewards. Duty reasons (Config/Economy
	            Reasons[*].duty, and any reason not listed there) get the
	            player-level modifiers of Progression/Rewards.finalize — rank pay
	            grade and Conduct on credits, squad bonus on both — exactly once,
	            here. Fixed reasons (daily, streak, achievement, tutorial) are
	            paid as given. Rank-ups fire RankChanged, toast and log a
	            progression event.
	spend()     deducts credits if (and only if) the balance covers them.
	setUnpaid() duty pay is worth nothing while it is on (test drives).
	purchase()  spend + apply in ONE profile mutation, so a purchase can never
	            charge without delivering or deliver without charging.

	Amounts are integers, never negative, capped per grant
	(Economy.MaxGrantCredits / MaxGrantXp) and in the balance
	(Economy.MaxCredits / Ranks.MaxXp). The client never sends an amount.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared.Config.Economy)
local Ranks = require(Shared.Config.Ranks)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local RankMath = require(Shared.Progression.RankMath)
local Rewards = require(Shared.Progression.Rewards)
local Types = require(Shared.Types)
local AnalyticsService = require(script.Parent.AnalyticsService)
local DataService = require(script.Parent.DataService)

local log = Log.scope("Economy")

export type Grant = {
	credits: number?,
	xp: number?,
	reason: string,
	summary: Types.RewardSummary?,
	squadmates: number?, -- other squad members on the same incident (duty pay only)
	silent: boolean?, -- no toast when no summary is sent (frequent small grants)
	sku: string?, -- analytics item sku (defaults to the reason)
}

local EconomyService = {
	RankChanged = Signal.new() :: Signal.Signal<Player, number, number>,
}

local unpaid: { [Player]: string } = {} -- why duty pays nothing right now

-- Duty pay is worth nothing while `reason` is set (shown in the summary);
-- nil: pay again. Fixed rewards are paid either way.
function EconomyService.setUnpaid(player: Player, reason: string?)
	unpaid[player] = reason :: any
end

local function wholeNonNegative(value: number?, cap: number): number
	if type(value) ~= "number" or value ~= value or value <= 0 then
		return 0
	end
	return math.min(cap, math.floor(value))
end

local function reasonDef(reason: string): Economy.ReasonDef
	local def = Economy.Reasons[reason]
	if def then
		return def
	end
	local label = string.gsub(string.gsub(reason, "^incident_", ""), "_", " ")
	label = string.upper(string.sub(label, 1, 1)) .. string.sub(label, 2)
	return { label = label, transaction = "Gameplay", duty = true }
end

local function formatNumber(value: number): string
	local text = tostring(math.floor(value))
	local formatted = text
	repeat
		local count
		formatted, count = string.gsub(formatted, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return formatted
end

local function onRankChanged(player: Player, before: number, after: number)
	EconomyService.RankChanged:Fire(player, before, after)
	local title = RankMath.title(after)
	Net.send(
		player,
		"Notify",
		{
			kind = "rank",
			title = "Promoted to " .. title,
			body = "New vehicles and equipment may now be available in the garage.",
			duration = 6,
		} :: Types.Toast
	)
	AnalyticsService.progression(player, "Rank", "Complete", after, title)
	log.info("%s promoted %d -> %d (%s)", player.Name, before, after, title)
end

-- Adds credits / XP for `grant.reason`, applying rank pay, Conduct and squad
-- bonuses to duty pay. Fills in and sends `grant.summary` when given (its
-- lines gain one line per modifier); otherwise toasts unless `silent`.
-- Returns the summary actually applied (a new one when none was given), or
-- nil when the player has no loaded profile. Does not yield.
function EconomyService.grant(player: Player, grant: Grant): Types.RewardSummary?
	local profile = DataService.getProfile(player)
	if not profile then
		return nil
	end
	local def = reasonDef(grant.reason)
	local baseCredits = wholeNonNegative(grant.credits, Economy.MaxGrantCredits)
	local baseXp = wholeNonNegative(grant.xp, Economy.MaxGrantXp)

	local rankBefore = RankMath.rankForXp(profile.xp)
	local credits, xp = baseCredits, baseXp
	local extraLines: { Types.RewardLine } = {}
	local noPay = if def.duty then unpaid[player] else nil
	if noPay then
		baseCredits, baseXp, credits, xp = 0, 0, 0, 0
		extraLines = { { label = noPay, credits = 0, xp = 0 } }
	elseif def.duty then
		local final = Rewards.finalize(baseCredits, baseXp, {
			rank = rankBefore,
			conduct = profile.conduct,
			squadmates = grant.squadmates,
		})
		credits = math.min(Economy.MaxGrantCredits, final.credits)
		xp = math.min(Economy.MaxGrantXp, final.xp)
		extraLines = final.lines
	end

	local balance = profile.credits
	local applied = DataService.update(player, function(target)
		target.credits = math.min(Economy.MaxCredits, target.credits + credits)
		target.xp = math.min(Ranks.MaxXp, target.xp + xp)
		target.prestige = RankMath.prestigeForXp(target.xp)
		balance = target.credits
	end)
	if not applied then
		return nil
	end
	local rankAfter = RankMath.rankForXp(profile.xp)

	local summary = grant.summary
	local sendSummary = summary ~= nil
	local result: Types.RewardSummary
	if summary then
		for _, line in extraLines do
			table.insert(summary.lines, line)
		end
		result = summary
	else
		local lines: { Types.RewardLine } = { { label = def.label, credits = baseCredits, xp = baseXp } }
		for _, line in extraLines do
			table.insert(lines, line)
		end
		local built: Types.RewardSummary = {
			title = def.label,
			result = "completed",
			lines = lines,
			totalCredits = 0,
			totalXp = 0,
			rankBefore = rankBefore,
			rankAfter = rankAfter,
		}
		result = built
	end
	result.totalCredits = credits
	result.totalXp = xp
	result.rankBefore = rankBefore
	result.rankAfter = rankAfter

	if credits > 0 then
		AnalyticsService.economy(
			player,
			"Source",
			Economy.CurrencyName,
			credits,
			balance,
			def.transaction,
			grant.sku or grant.reason
		)
	end
	if sendSummary then
		Net.send(player, "RewardSummary", result)
	elseif not grant.silent and (credits > 0 or xp > 0) then
		local parts: { string } = {}
		if credits > 0 then
			table.insert(parts, "+" .. formatNumber(credits) .. " " .. Economy.CurrencyName)
		end
		if xp > 0 then
			table.insert(parts, "+" .. formatNumber(xp) .. " XP")
		end
		Net.send(
			player,
			"Notify",
			{ kind = "reward", title = def.label, body = table.concat(parts, "  ") } :: Types.Toast
		)
	end
	if rankAfter ~= rankBefore then
		onRankChanged(player, rankBefore, rankAfter)
	end
	return result
end

-- Deducts `credits` (a positive whole number) if the balance covers it.
-- False, with nothing changed, otherwise. Does not yield.
function EconomyService.spend(player: Player, credits: number, reason: string, sku: string?): boolean
	return EconomyService.purchase(player, credits, reason, sku, nil) == nil
end

-- Atomically checks the price, deducts it and runs `apply(profile)` inside the
-- same profile mutation. Returns nil on success, or an error code:
-- "no_profile" | "invalid_price" | "insufficient_funds". `apply` must not
-- yield. A price of 0 just applies. Does not yield.
function EconomyService.purchase(
	player: Player,
	price: number,
	reason: string,
	sku: string?,
	apply: ((profile: any) -> ())?
): string?
	if type(price) ~= "number" or price ~= price or price < 0 or price == math.huge or price ~= math.floor(price) then
		return "invalid_price"
	end
	local profile = DataService.getProfile(player)
	if not profile then
		return "no_profile"
	end
	if profile.credits < price then
		return "insufficient_funds"
	end
	local balance = profile.credits
	local ok = DataService.update(player, function(target)
		target.credits -= price
		balance = target.credits
		if apply then
			apply(target)
		end
	end)
	if not ok then
		return "no_profile"
	end
	if price > 0 then
		local def = reasonDef(reason)
		AnalyticsService.economy(player, "Sink", Economy.CurrencyName, price, balance, def.transaction, sku or reason)
	end
	return nil
end

-- True when the player's balance covers `credits`.
function EconomyService.canAfford(player: Player, credits: number): boolean
	local profile = DataService.getProfile(player)
	return profile ~= nil and profile.credits >= credits
end

-- Current rank (1..12) derived from XP; 1 while the profile is loading.
function EconomyService.getRank(player: Player): number
	local profile = DataService.getProfile(player)
	if not profile then
		return 1
	end
	return RankMath.rankForXp(profile.xp)
end

return EconomyService
