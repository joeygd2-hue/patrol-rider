--!strict
--[[
	Daily — daily challenge rotation, progress and the duty (login) streak.
	Pure: every function takes the day or the time as an argument.

	A "day" is a UTC day index (floor(unix / 86400)). The three challenges of a
	day are a function of the day alone — one per difficulty bucket, walking a
	seeded shuffle of the bucket so a template does not come back until the
	whole bucket has been used — which makes the rotation identical on every
	server and reproducible in tests. Goals depend on the player's rank band
	and credit rewards on the pay grade at the moment the set is rolled.
]]

local DailyChallenges = require(script.Parent.Parent.Config.DailyChallenges)
local Economy = require(script.Parent.Parent.Config.Economy)
local Rng = require(script.Parent.Parent.Core.Rng)
local Types = require(script.Parent.Parent.Types)
local RankMath = require(script.Parent.RankMath)

local Daily = {}

local DAY = 86400
local BUCKETS: { DailyChallenges.Bucket } = { "easy", "medium", "hard" }

local byBucket: { [string]: { DailyChallenges.Template } } = { easy = {}, medium = {}, hard = {} }
for _, template in DailyChallenges.templates do
	table.insert(byBucket[template.bucket], template)
end
for _, bucket in BUCKETS do
	assert(#byBucket[bucket] > 0, "Config/DailyChallenges: bucket '" .. bucket .. "' is empty")
end

-- UTC day index for a Unix time.
function Daily.dayIndex(unixTime: number): number
	return math.floor(unixTime / DAY)
end

-- Seconds until the next UTC midnight.
function Daily.secondsUntilRollover(unixTime: number): number
	return (Daily.dayIndex(unixTime) + 1) * DAY - unixTime
end

-- Rank band 1..4 used to scale goals: ranks 1–2, 3–5, 6–8, 9+.
function Daily.rankBand(rank: number): number
	local value = RankMath.clampRank(rank)
	if value <= 2 then
		return 1
	elseif value <= 5 then
		return 2
	elseif value <= 8 then
		return 3
	end
	return 4
end

-- The day's three templates (easy, medium, hard). Depends on the day only.
function Daily.templatesFor(day: number): { DailyChallenges.Template }
	local picked: { DailyChallenges.Template } = {}
	for _, bucket in BUCKETS do
		local pool = byBucket[bucket]
		local cycle = math.floor(day / #pool)
		local order: { number } = {}
		for index = 1, #pool do
			order[index] = index
		end
		Rng.new(bit32.bxor(Rng.hashString(bucket), bit32.band(cycle * 2654435761, 0xFFFFFFFF))):Shuffle(order)
		table.insert(picked, pool[order[day % #pool + 1]])
	end
	return picked
end

-- A fresh set of challenges for a day and rank.
function Daily.roll(day: number, rank: number): { Types.DailyChallenge }
	local band = Daily.rankBand(rank)
	local pay = RankMath.pay(rank)
	local rewards = Economy.Daily :: { [string]: any }
	local challenges: { Types.DailyChallenge } = {}
	for _, template in Daily.templatesFor(day) do
		local reward = rewards[template.bucket]
		table.insert(challenges, {
			id = template.id,
			goal = template.goals[band],
			progress = 0,
			rewardCredits = math.floor(reward.credits * pay + 0.5),
			rewardXp = reward.xp,
			claimed = false,
		})
	end
	return challenges
end

function Daily.isComplete(challenge: Types.DailyChallenge): boolean
	return challenge.progress >= challenge.goal
end

-- Feeds a progress event into a set of challenges (mutates them). Returns the
-- challenges that became complete because of this event.
function Daily.applyEvent(
	challenges: { Types.DailyChallenge },
	eventName: string,
	amount: number
): { Types.DailyChallenge }
	local completed: { Types.DailyChallenge } = {}
	if amount ~= amount or amount <= 0 or amount == math.huge then
		return completed
	end
	for _, challenge in challenges do
		local template = DailyChallenges.get(challenge.id)
		if not template or template.event ~= eventName or challenge.claimed or Daily.isComplete(challenge) then
			continue
		end
		local units = amount / template.per
		local progress = if template.mode == "max"
			then math.max(challenge.progress, units)
			else challenge.progress + units
		-- two decimals are plenty for miles / minutes and keep the saved value tidy
		challenge.progress = math.min(challenge.goal, math.floor(progress * 100 + 0.5) / 100)
		if Daily.isComplete(challenge) then
			table.insert(completed, challenge)
		end
	end
	return completed
end

-- Duty streak after reporting on `today`, given the last duty day and the
-- streak held then. Returns the new streak and whether today is a new duty
-- day (false when the player already reported today).
function Daily.streakAfter(lastDay: number, streak: number, today: number): (number, boolean)
	if today <= lastDay then
		return math.max(streak, 1), false
	end
	if today == lastDay + 1 and streak >= 1 then
		return streak + 1, true
	end
	return 1, true
end

return Daily
