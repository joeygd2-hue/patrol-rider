--!strict
--[[
	Achievements — commendations in the career file ("Badges" tab).

	Each one unlocks once, when its condition first holds (checked by
	Progression/AchievementLogic after every progress event), pays a fixed
	reward and — when `badgeId` is set — awards the Roblox badge with that id.
	`badgeId = 0` means "no badge configured yet": the commendation still
	unlocks in game and the badge call is skipped. Badge ids are created in the
	Creator Dashboard (docs/RELEASE_CHECKLIST.md) and pasted here.

	kind:
	  "stat"     profile.stats[stat] >= goal   (stat keys: ProgressService header)
	  "rank"     rank >= goal
	  "conduct"  conduct >= goal, and stats.arrest >= `minArrests`
	  "streak"   login streak >= goal
	  "tutorial" the guided first shift is complete

	`funnel = true` marks the commendations whose badges make the two retention
	KPIs readable from outside (GAME_DESIGN §6): first arrest and rank 5.
]]

local Units = require(script.Parent.Parent.Core.Units)

export type AchievementDef = {
	id: string,
	name: string,
	description: string,
	kind: "stat" | "rank" | "conduct" | "streak" | "tutorial",
	stat: string?,
	goal: number,
	minArrests: number?,
	credits: number,
	xp: number,
	badgeId: number,
	funnel: boolean?,
	hidden: boolean?,
}

local MILE = Units.metersToStuds(1609.344) -- studs in one mile

local Achievements = {}

Achievements.list = {
	-- Onboarding
	{
		id = "academy_graduate",
		name = "Academy Graduate",
		description = "Complete the guided first shift.",
		kind = "tutorial",
		goal = 1,
		credits = 0, -- the tutorial bonus itself is paid by Economy.Tutorial
		xp = 0,
		badgeId = 0,
	},
	{
		id = "first_arrest",
		name = "First Arrest",
		description = "Bring your first pursuit to a stop.",
		kind = "stat",
		stat = "arrest",
		goal = 1,
		credits = 1_500,
		xp = 150,
		badgeId = 0,
		funnel = true,
	},
	{
		id = "first_stop",
		name = "License and Registration",
		description = "Complete your first traffic stop.",
		kind = "stat",
		stat = "stop",
		goal = 1,
		credits = 500,
		xp = 50,
		badgeId = 0,
	},

	-- Arrests
	{
		id = "arrests_10",
		name = "On the Board",
		description = "Make 10 arrests.",
		kind = "stat",
		stat = "arrest",
		goal = 10,
		credits = 2_500,
		xp = 200,
		badgeId = 0,
	},
	{
		id = "arrests_50",
		name = "Interceptor",
		description = "Make 50 arrests.",
		kind = "stat",
		stat = "arrest",
		goal = 50,
		credits = 8_000,
		xp = 400,
		badgeId = 0,
	},
	{
		id = "arrests_250",
		name = "Pursuit Specialist",
		description = "Make 250 arrests.",
		kind = "stat",
		stat = "arrest",
		goal = 250,
		credits = 30_000,
		xp = 800,
		badgeId = 0,
	},
	{
		id = "arrests_1000",
		name = "Highway Legend",
		description = "Make 1,000 arrests.",
		kind = "stat",
		stat = "arrest",
		goal = 1_000,
		credits = 100_000,
		xp = 1_500,
		badgeId = 0,
	},

	-- Clean driving
	{
		id = "clean_5",
		name = "No Scratches",
		description = "Make 5 arrests without a single collision.",
		kind = "stat",
		stat = "clean_arrest",
		goal = 5,
		credits = 3_000,
		xp = 250,
		badgeId = 0,
	},
	{
		id = "clean_25",
		name = "Clean Catch",
		description = "Make 25 clean arrests.",
		kind = "stat",
		stat = "clean_arrest",
		goal = 25,
		credits = 12_000,
		xp = 500,
		badgeId = 0,
	},
	{
		id = "clean_100",
		name = "Surgical",
		description = "Make 100 clean arrests.",
		kind = "stat",
		stat = "clean_arrest",
		goal = 100,
		credits = 50_000,
		xp = 1_000,
		badgeId = 0,
	},
	{
		id = "passes_100",
		name = "Threading Traffic",
		description = "Make 100 clean close passes.",
		kind = "stat",
		stat = "close_pass",
		goal = 100,
		credits = 2_000,
		xp = 200,
		badgeId = 0,
	},
	{
		id = "passes_1000",
		name = "Needle and Thread",
		description = "Make 1,000 clean close passes.",
		kind = "stat",
		stat = "close_pass",
		goal = 1_000,
		credits = 15_000,
		xp = 600,
		badgeId = 0,
	},

	{
		id = "combo_50",
		name = "Lane Surgeon",
		description = "Pass 50 cars in one highway run without a hit.",
		kind = "stat",
		stat = "highway_combo",
		goal = 50,
		credits = 5_000,
		xp = 300,
		badgeId = 0,
	},

	-- Patrol work
	{
		id = "stops_25",
		name = "Traffic Division",
		description = "Complete 25 traffic stops.",
		kind = "stat",
		stat = "stop",
		goal = 25,
		credits = 4_000,
		xp = 300,
		badgeId = 0,
	},
	{
		id = "stops_100",
		name = "Roadside Regular",
		description = "Complete 100 traffic stops.",
		kind = "stat",
		stat = "stop",
		goal = 100,
		credits = 15_000,
		xp = 600,
		badgeId = 0,
	},
	{
		id = "speeders_50",
		name = "Radar Operator",
		description = "Verify 50 speeders on radar.",
		kind = "stat",
		stat = "speeder_verified",
		goal = 50,
		credits = 3_000,
		xp = 250,
		badgeId = 0,
	},
	{
		id = "stolen_10",
		name = "Recovered",
		description = "Recover 10 stolen vehicles.",
		kind = "stat",
		stat = "stolen_recovered",
		goal = 10,
		credits = 8_000,
		xp = 400,
		badgeId = 0,
	},
	{
		id = "calls_100",
		name = "Veteran",
		description = "Close 100 dispatch calls.",
		kind = "stat",
		stat = "call_closed",
		goal = 100,
		credits = 20_000,
		xp = 700,
		badgeId = 0,
	},
	{
		id = "assists_10",
		name = "Backup",
		description = "Assist on 10 pursuits started by another unit.",
		kind = "stat",
		stat = "assist",
		goal = 10,
		credits = 4_000,
		xp = 300,
		badgeId = 0,
	},

	-- Driving
	{
		id = "distance_100",
		name = "Road Miles",
		description = "Drive 100 miles on duty.",
		kind = "stat",
		stat = "distance",
		goal = 100 * MILE,
		credits = 3_000,
		xp = 250,
		badgeId = 0,
	},
	{
		id = "distance_1000",
		name = "Long Haul",
		description = "Drive 1,000 miles on duty.",
		kind = "stat",
		stat = "distance",
		goal = 1_000 * MILE,
		credits = 25_000,
		xp = 800,
		badgeId = 0,
	},
	{
		id = "speed_200",
		name = "Double Century",
		description = "Reach 200 mph.",
		kind = "stat",
		stat = "top_speed",
		goal = Units.fromMph(200),
		credits = 10_000,
		xp = 500,
		badgeId = 0,
	},
	{
		id = "duty_10h",
		name = "Ten Hours on Duty",
		description = "Spend 10 hours on duty.",
		kind = "stat",
		stat = "time_on_duty",
		goal = 36_000,
		credits = 10_000,
		xp = 500,
		badgeId = 0,
	},

	-- Career
	{
		id = "rank_3",
		name = "Off Probation",
		description = "Reach Trooper First Class.",
		kind = "rank",
		goal = 3,
		credits = 1_000,
		xp = 0,
		badgeId = 0,
	},
	{
		id = "rank_5",
		name = "Corporal",
		description = "Reach Corporal.",
		kind = "rank",
		goal = 5,
		credits = 5_000,
		xp = 0,
		badgeId = 0,
		funnel = true,
	},
	{
		id = "rank_8",
		name = "Lieutenant",
		description = "Reach Lieutenant.",
		kind = "rank",
		goal = 8,
		credits = 20_000,
		xp = 0,
		badgeId = 0,
	},
	{
		id = "rank_12",
		name = "Top of the Ladder",
		description = "Reach Colonel.",
		kind = "rank",
		goal = 12,
		credits = 100_000,
		xp = 0,
		badgeId = 0,
	},
	{
		id = "conduct_exemplary",
		name = "Exemplary Conduct",
		description = "Hold a Conduct of 90 or more with at least 25 arrests.",
		kind = "conduct",
		goal = 90,
		minArrests = 25,
		credits = 10_000,
		xp = 500,
		badgeId = 0,
	},
	{
		id = "streak_7",
		name = "Full Week",
		description = "Report for duty seven days in a row.",
		kind = "streak",
		goal = 7,
		credits = 5_000,
		xp = 300,
		badgeId = 0,
	},
} :: { AchievementDef }

local byId: { [string]: AchievementDef } = {}
for _, def in Achievements.list do
	assert(byId[def.id] == nil, "duplicate achievement id " .. def.id)
	byId[def.id] = def
end

-- The definition for an id, or nil.
function Achievements.get(id: string): AchievementDef?
	return byId[id]
end

return Achievements
