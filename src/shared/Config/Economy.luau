--!strict
--[[
	Economy — every tunable number of the credit / XP economy.

	Formulas live in Progression/Rewards (payouts), Progression/Conduct and
	Progression/Daily; this module is data only. All of it is server-side
	truth: the client never sends an amount.

	Credits are the only currency. They are earned by playing and are not sold
	(GAME_DESIGN §7): there is no currency pack, multiplier pass, boost or
	loss-recovery product, and nothing here reads a game pass.

	The numbers were tuned with the pacing simulator in tools/economy against
	the garage prices; the outcome is in docs/reports/economy.md. Change a
	number, re-run `lune run tools/economy/simulate.luau`, read the flags.
]]

local Economy = {}

Economy.CurrencyName = "Credits"

-- New profile.
Economy.StartingCredits = 5_000
Economy.StartingConduct = 70

-- Hard limits (sanity, not design): one grant, and the stored balance.
Economy.MaxCredits = 2_000_000_000
Economy.MaxGrantCredits = 5_000_000
Economy.MaxGrantXp = 60_000

--------------------------------------------------------------------------
-- Duty pay (base amounts, before rank pay / conduct / squad — Rewards.finalize)
--------------------------------------------------------------------------

-- Arrest at the end of a pursuit, by incident difficulty band 1..5.
Economy.Arrest = {
	credits = { 1_300, 1_800, 2_300, 3_000, 3_800 },
	xp = { 200, 210, 220, 235, 250 },
}

-- The suspect got away: a consolation share of the arrest XP, no credits.
Economy.Escape = {
	xpShare = 0.15,
}

-- Pursuit level reached (L1..L5): +8% of the arrest base per level above 1.
Economy.PursuitLevel = {
	perLevel = 0.08,
	max = 5,
}

-- Clean pursuit: scales with the clean score still held at the arrest
-- (1 = no contact at all). Any collision reduces it; it never goes negative.
Economy.Clean = {
	credits = 0.25,
	xp = 0.15,
}

-- Precision combo: each clean close pass during the pursuit adds to the
-- arrest multiplier, up to a cap. A collision resets the count (gameplay).
Economy.Precision = {
	perPass = 0.02,
	max = 0.30,
}

-- Immediate toasts while running Code 3 (GAME_DESIGN §2.3).
Economy.Pass = {
	close = { credits = 15, xp = 10 },
	precision = { credits = 40, xp = 20 },
}

-- Traffic stop outcomes. The citation pays more; the warning builds Conduct
-- faster (see Conduct.deltas).
Economy.Stop = {
	warning = { credits = 150, xp = 70 },
	citation = { credits = 260, xp = 55 },
}

Economy.SpeederVerified = { credits = 40, xp = 15 }
Economy.CallClosed = { credits = 200, xp = 60 }
Economy.StolenRecovered = { credits = 500, xp = 120 }

-- Co-op split: a unit's share of an arrest is its contribution (0..1), but
-- never less than the floor, so a late assist still pays.
Economy.Share = {
	floor = 0.25,
}

-- Squad bonus: +5% credits and XP per squadmate on the same incident, capped.
Economy.Squad = {
	perMate = 0.05,
	max = 0.20,
}

-- Graded activities (Time Attack, Pursuit Challenge, Enforcement shift).
Economy.ActivityGrade = { S = 1.5, A = 1.2, B = 1.0, C = 0.7 }

--------------------------------------------------------------------------
-- Conduct (0..100)
--------------------------------------------------------------------------

Economy.Conduct = {
	min = 0,
	max = 100,
	-- Change per event (ProgressService event names; "stop" is split by outcome).
	deltas = {
		clean_arrest = 2,
		arrest = 0.5,
		stop_warning = 2,
		stop_citation = 1,
		call_closed = 0.5,
		assist = 0.5,
		civilian_hit = -4,
	},
	-- First matching tier (highest `min` first). `bonus` applies to duty-pay
	-- credits only.
	tiers = {
		{ min = 90, bonus = 0.10, title = "Exemplary" },
		{ min = 75, bonus = 0.05, title = "Commended" },
		{ min = 25, bonus = 0, title = "Good standing" },
		{ min = 0, bonus = -0.10, title = "Under review" },
	},
}

--------------------------------------------------------------------------
-- One-off and timed rewards (fixed: no rank pay, conduct or squad bonus)
--------------------------------------------------------------------------

-- Completing the guided first shift (the "academy graduation" down payment).
-- Together with the starting credits, the first commendations and ~30 minutes
-- of duty pay it puts the first paid vehicle (42,000 cr at rank 3) inside a
-- 45-minute first session (docs/reports/economy.md).
Economy.Tutorial = { credits = 27_000, xp = 400 }

-- Login streak: credits for the Nth consecutive day (the last entry repeats),
-- multiplied by the rank's pay grade so it stays worth collecting.
Economy.Streak = {
	credits = { 400, 600, 800, 1_000, 1_200, 1_500, 2_500 },
}

-- Daily challenge rewards by difficulty bucket. Credits are multiplied by the
-- pay grade of the rank held when the set is rolled; XP is fixed.
Economy.Daily = {
	count = 3,
	easy = { credits = 400, xp = 100 },
	medium = { credits = 700, xp = 160 },
	hard = { credits = 1_100, xp = 240 },
}

--------------------------------------------------------------------------
-- Grant reasons
--------------------------------------------------------------------------

export type ReasonDef = {
	label: string, -- toast / summary title
	transaction: string, -- Enum.AnalyticsEconomyTransactionType item NAME
	duty: boolean, -- true: rank pay, conduct and squad bonuses apply
}

-- Reasons EconomyService.grant / spend know about. An unknown reason is treated
-- as duty pay ("Gameplay") with a label made from the reason string, so other
-- systems can introduce their own without touching this table.
Economy.Reasons = {
	arrest = { label = "Arrest", transaction = "Gameplay", duty = true },
	escape = { label = "Suspect lost", transaction = "Gameplay", duty = true },
	stop = { label = "Traffic stop", transaction = "Gameplay", duty = true },
	speeder_verified = { label = "Speed verified", transaction = "Gameplay", duty = true },
	close_pass = { label = "Close pass", transaction = "Gameplay", duty = true },
	highway = { label = "Highway run", transaction = "Gameplay", duty = true },
	precision = { label = "Precision", transaction = "Gameplay", duty = true },
	call_closed = { label = "Call closed", transaction = "Gameplay", duty = true },
	stolen_recovered = { label = "Vehicle recovered", transaction = "Gameplay", duty = true },
	assist = { label = "Assist", transaction = "Gameplay", duty = true },
	activity = { label = "Activity", transaction = "Gameplay", duty = true },
	daily = { label = "Daily challenge", transaction = "TimedReward", duty = false },
	streak = { label = "Duty streak", transaction = "TimedReward", duty = false },
	achievement = { label = "Commendation", transaction = "Gameplay", duty = false },
	tutorial = { label = "Academy complete", transaction = "Onboarding", duty = false },
	starting = { label = "Signing bonus", transaction = "Onboarding", duty = false },
	vehicle = { label = "Vehicle", transaction = "Shop", duty = false },
	item = { label = "Customization", transaction = "Shop", duty = false },
	tuning = { label = "Performance part", transaction = "Shop", duty = false },
	build = { label = "Build parts", transaction = "Shop", duty = false },
	admin = { label = "Adjustment", transaction = "Gameplay", duty = false },
} :: { [string]: ReasonDef }

return Economy
