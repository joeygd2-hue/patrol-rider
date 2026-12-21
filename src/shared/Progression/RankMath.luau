--!strict
--[[
	RankMath — pure rank / prestige arithmetic over Config/Ranks.

	The server derives rank from XP every time (it is never stored), and the
	client uses the same functions to draw progress bars, so they cannot
	disagree. Nothing here yields or touches the engine.
]]

local Ranks = require(script.Parent.Parent.Config.Ranks)

export type Progress = {
	rank: number, -- 1..RankMath.count
	title: string,
	xpIntoRank: number, -- XP earned since the current rank (or prestige level) began
	xpForNextRank: number, -- size of the current step; 0 when nothing is left to earn
	isMax: boolean, -- true at the top rank
	prestige: number, -- 0 below the top rank
}

local RankMath = {}

local list = Ranks.list
for index, def in list do
	assert(def.index == index, "Config/Ranks: index mismatch at " .. tostring(index))
	assert(index == 1 or def.xp > list[index - 1].xp, "Config/Ranks: thresholds must increase")
	assert(index == 1 or def.pay >= list[index - 1].pay, "Config/Ranks: pay grades must not decrease")
end
assert(list[1].xp == 0, "Config/Ranks: the first rank must start at 0 XP")

RankMath.count = #list
RankMath.maxXp = Ranks.MaxXp

local function cleanXp(xp: number): number
	if xp ~= xp then
		return 0
	end
	return math.clamp(math.floor(xp), 0, Ranks.MaxXp)
end

-- Rank index (1..count) held with this much XP. Garbage input counts as 0 XP.
function RankMath.rankForXp(xp: number): number
	local value = cleanXp(xp)
	local rank = 1
	for index = 2, #list do
		if value >= list[index].xp then
			rank = index
		else
			break
		end
	end
	return rank
end

-- Rank index clamped into the valid range (for values that come from data).
function RankMath.clampRank(rank: number): number
	if rank ~= rank then
		return 1
	end
	return math.clamp(math.floor(rank), 1, #list)
end

-- Cumulative XP needed to hold a rank.
function RankMath.xpForRank(rank: number): number
	return list[RankMath.clampRank(rank)].xp
end

function RankMath.title(rank: number): string
	return list[RankMath.clampRank(rank)].title
end

function RankMath.short(rank: number): string
	return list[RankMath.clampRank(rank)].short
end

-- Duty-pay multiplier of a rank (Config/Ranks `pay`).
function RankMath.pay(rank: number): number
	return list[RankMath.clampRank(rank)].pay
end

-- Prestige level (0..Prestige.max) earned with this much XP.
function RankMath.prestigeForXp(xp: number): number
	local over = cleanXp(xp) - list[#list].xp
	if over < 0 then
		return 0
	end
	return math.min(Ranks.Prestige.max, math.floor(over / Ranks.Prestige.xpPerLevel))
end

-- Everything a progress bar needs for this much XP.
function RankMath.progress(xp: number): Progress
	local value = cleanXp(xp)
	local rank = RankMath.rankForXp(value)
	local def = list[rank]
	if rank < #list then
		return {
			rank = rank,
			title = def.title,
			xpIntoRank = value - def.xp,
			xpForNextRank = list[rank + 1].xp - def.xp,
			isMax = false,
			prestige = 0,
		}
	end
	local prestige = RankMath.prestigeForXp(value)
	local step = Ranks.Prestige.xpPerLevel
	local capped = prestige >= Ranks.Prestige.max
	return {
		rank = rank,
		title = def.title,
		xpIntoRank = if capped then 0 else value - def.xp - prestige * step,
		xpForNextRank = if capped then 0 else step,
		isMax = true,
		prestige = prestige,
	}
end

return RankMath
