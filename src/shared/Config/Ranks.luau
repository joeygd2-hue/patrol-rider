--!strict
--[[
	Ranks — the 12-step Meridian Highway Patrol ladder (GAME_DESIGN §6).

	`xp` is the PUBLIC cumulative XP needed to hold the rank. Ranks 5–8 use the
	curve observed in the closest competitor's career file (6,500 → 11,000 →
	17,000 → 25,000, research/01 §B.3); ranks 2–3 use its observed first two
	motor-pool gates (500 and 1,500 XP). The rest continues the same shape
	(each step 1.3–1.5× the previous one) up to 100,000 XP, the figure that
	competitor uses for its top division.

	`pay` is the rank's pay grade: a multiplier on duty pay (credits only, never
	XP), applied in one place — Progression/Rewards.finalize. It is how income
	keeps pace with a garage whose prices span three orders of magnitude; it is
	earned, never sold. Values were tuned with tools/economy (see
	docs/reports/economy.md).

	Maths lives in Progression/RankMath.
]]

export type RankDef = {
	index: number,
	id: string,
	title: string,
	short: string, -- callsign / nameplate abbreviation
	xp: number, -- cumulative XP threshold
	pay: number, -- duty-pay multiplier
}

local Ranks = {}

Ranks.list = {
	{ index = 1, id = "cadet", title = "Cadet", short = "CDT", xp = 0, pay = 1.00 },
	{ index = 2, id = "trooper", title = "Trooper", short = "TPR", xp = 500, pay = 1.10 },
	{ index = 3, id = "trooper_first_class", title = "Trooper First Class", short = "TFC", xp = 1_500, pay = 1.20 },
	{ index = 4, id = "senior_trooper", title = "Senior Trooper", short = "STP", xp = 3_500, pay = 1.30 },
	{ index = 5, id = "corporal", title = "Corporal", short = "CPL", xp = 6_500, pay = 1.40 },
	{ index = 6, id = "sergeant", title = "Sergeant", short = "SGT", xp = 11_000, pay = 1.50 },
	{ index = 7, id = "staff_sergeant", title = "Staff Sergeant", short = "SSG", xp = 17_000, pay = 1.60 },
	{ index = 8, id = "lieutenant", title = "Lieutenant", short = "LT", xp = 25_000, pay = 1.70 },
	{ index = 9, id = "captain", title = "Captain", short = "CPT", xp = 36_000, pay = 1.80 },
	{ index = 10, id = "major", title = "Major", short = "MAJ", xp = 50_000, pay = 1.90 },
	{ index = 11, id = "commander", title = "Commander", short = "CDR", xp = 70_000, pay = 2.00 },
	{ index = 12, id = "colonel", title = "Colonel", short = "COL", xp = 100_000, pay = 2.10 },
} :: { RankDef }

-- Prestige after Colonel: one star per `xpPerLevel` XP beyond the top
-- threshold. Cosmetic only (nameplate / career file); it changes no payout,
-- gate or stat, and XP is never reset.
Ranks.Prestige = {
	xpPerLevel = 40_000,
	max = 50,
}

-- Hard cap on stored XP (top rank + every prestige level). Keeps a corrupted
-- or abused value from overflowing anything downstream.
Ranks.MaxXp = 100_000 + 40_000 * 50

return Ranks
