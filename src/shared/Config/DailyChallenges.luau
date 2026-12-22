--!strict
--[[
	DailyChallenges — the pool the three daily challenges are drawn from.

	Every day (UTC) each player gets one easy, one medium and one hard
	challenge. The draw depends on the day only, so everybody has the same
	three on the same day; the goal depends on the player's rank band when the
	set is rolled (Progression/Daily).

	event   ProgressService event name that advances the challenge
	mode    "sum": progress += amount / per     "max": progress = max(progress, amount / per)
	per     event units per one unit of progress (studs per mile, seconds per minute, ...)
	goals   goal per rank band: { ranks 1–2, 3–5, 6–8, 9–12 }
	title   string.format pattern taking the goal (use DailyChallenges.describe)

	A Types.DailyChallenge stores `id` = template id, so the UI can look the
	text up here; progress and goal are already in display units.
]]

local Units = require(script.Parent.Parent.Core.Units)

export type Bucket = "easy" | "medium" | "hard"

export type Template = {
	id: string,
	bucket: Bucket,
	event: string,
	mode: "sum" | "max",
	per: number,
	goals: { number },
	title: string,
}

local MILE = Units.metersToStuds(1609.344)

local DailyChallenges = {}

DailyChallenges.templates = {
	-- easy: happens in any session
	{
		id = "stops",
		bucket = "easy",
		event = "stop",
		mode = "sum",
		per = 1,
		goals = { 2, 3, 3, 4 },
		title = "Complete %d traffic stops",
	},
	{
		id = "speeders",
		bucket = "easy",
		event = "speeder_verified",
		mode = "sum",
		per = 1,
		goals = { 4, 6, 8, 10 },
		title = "Verify %d speeders on radar",
	},
	{
		id = "distance",
		bucket = "easy",
		event = "distance",
		mode = "sum",
		per = MILE,
		goals = { 5, 8, 12, 15 },
		title = "Drive %d miles on duty",
	},
	{
		id = "duty_time",
		bucket = "easy",
		event = "time_on_duty",
		mode = "sum",
		per = 60,
		goals = { 10, 15, 20, 20 },
		title = "Spend %d minutes on duty",
	},

	-- medium: the core loop
	{
		id = "arrests",
		bucket = "medium",
		event = "arrest",
		mode = "sum",
		per = 1,
		goals = { 2, 3, 4, 5 },
		title = "Arrest %d suspects",
	},
	{
		id = "calls",
		bucket = "medium",
		event = "call_closed",
		mode = "sum",
		per = 1,
		goals = { 2, 3, 4, 5 },
		title = "Close %d dispatch calls",
	},
	{
		id = "close_passes",
		bucket = "medium",
		event = "close_pass",
		mode = "sum",
		per = 1,
		goals = { 10, 15, 25, 40 },
		title = "Make %d clean close passes",
	},
	{
		id = "top_speed",
		bucket = "medium",
		event = "top_speed",
		mode = "max",
		per = Units.fromMph(1),
		goals = { 130, 150, 170, 190 },
		title = "Reach %d mph",
	},

	{
		id = "highway_combo",
		bucket = "medium",
		event = "highway_combo",
		mode = "max",
		per = 1,
		goals = { 8, 12, 18, 25 },
		title = "Pass %d cars in one highway run",
	},

	-- hard: needs clean or sustained play
	{
		id = "clean_arrests",
		bucket = "hard",
		event = "clean_arrest",
		mode = "sum",
		per = 1,
		goals = { 1, 2, 2, 3 },
		title = "Make %d clean arrests",
	},
	{
		id = "stolen",
		bucket = "hard",
		event = "stolen_recovered",
		mode = "sum",
		per = 1,
		goals = { 1, 1, 2, 2 },
		title = "Recover %d stolen vehicles",
	},
	{
		id = "arrest_streak",
		bucket = "hard",
		event = "arrest",
		mode = "sum",
		per = 1,
		goals = { 4, 6, 8, 10 },
		title = "Arrest %d suspects in one day",
	},
	{
		id = "activities",
		bucket = "hard",
		event = "activity_finished",
		mode = "sum",
		per = 1,
		goals = { 1, 2, 2, 3 },
		title = "Finish %d activities from the mode menu",
	},
} :: { Template }

local byId: { [string]: Template } = {}
for _, template in DailyChallenges.templates do
	assert(byId[template.id] == nil, "duplicate daily challenge id " .. template.id)
	assert(#template.goals == 4, "daily challenge " .. template.id .. " needs four goals")
	byId[template.id] = template
end

-- The template for an id, or nil.
function DailyChallenges.get(id: string): Template?
	return byId[id]
end

-- Player-facing text for a rolled challenge, e.g. "Arrest 3 suspects".
function DailyChallenges.describe(id: string, goal: number): string
	local template = byId[id]
	if not template then
		return "Daily challenge"
	end
	return string.format(template.title, goal)
end

return DailyChallenges
