--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local Types = require(Shared.Types)
local DataService = require(script.Parent.DataService)

export type Grant = { credits: number?, xp: number?, reason: string, summary: Types.RewardSummary? }

local EconomyService = {
	RankChanged = Signal.new() :: Signal.Signal<Player, number, number>,
}

-- Adds credits / XP (after bonuses), handles rank-ups and analytics. When a
-- summary is given its totals are filled in and it is sent to the player.
function EconomyService.grant(player: Player, grant: Grant): Types.RewardSummary?
	local credits = math.max(0, math.floor(grant.credits or 0))
	local xp = math.max(0, math.floor(grant.xp or 0))
	local ok = DataService.update(player, function(profile)
		profile.credits += credits
		profile.xp += xp
	end)
	if not ok then
		return nil
	end
	local summary = grant.summary
	if summary then
		summary.totalCredits = credits
		summary.totalXp = xp
		summary.rankBefore = 1
		summary.rankAfter = 1
		Net.send(player, "RewardSummary", summary)
	end
	return summary
end

-- Deducts credits if the player can afford it.
function EconomyService.spend(player: Player, credits: number, _reason: string): boolean
	local profile = DataService.getProfile(player)
	if not profile or credits < 0 or profile.credits < credits then
		return false
	end
	return DataService.update(player, function(target)
		target.credits -= credits
	end)
end

function EconomyService.getRank(_player: Player): number
	return 1
end

return EconomyService
