--!strict
--[[
	Leaderboards — board definitions and the key scheme. Pure; the service
	that talks to OrderedDataStores is Server/Services/LeaderboardService.

	Board ids (the GetLeaderboard remote argument, Check.id charset):
	    <board>[.<variant>][.weekly | .alltime]        default scope: weekly
	    "arrests"  "clean_arrests.alltime"  "timeattack.loop_a.weekly"

	kind
	  "sum"        submit() adds to the player's total (arrests, clean arrests)
	  "best_low"   submit() offers a result, the LOWEST is kept (lap times)
	  "best_high"  submit() offers a result, the highest is kept (scores)
	`family = true` boards take a variant ("timeattack.<route id>").
	`scale` converts the submitted value to the integer an OrderedDataStore
	needs (times in seconds are stored as milliseconds).

	Weekly boards reset on Monday 00:00 UTC: the week index is part of the
	store name, so a new week simply starts with an empty store and old weeks
	stay readable (LB_arrests_w2971, LB_arrests_all).
]]

export type BoardDef = {
	id: string,
	title: string,
	kind: "sum" | "best_low" | "best_high",
	family: boolean,
	scale: number,
	unit: string, -- UI hint: "count" | "seconds" | "points"
}

export type BoardRef = {
	def: BoardDef,
	base: string, -- "arrests", "timeattack.loop_a"
	scope: "weekly" | "alltime",
}

local Leaderboards = {}

Leaderboards.boards = {
	arrests = { id = "arrests", title = "Arrests", kind = "sum", family = false, scale = 1, unit = "count" },
	clean_arrests = {
		id = "clean_arrests",
		title = "Clean Arrests",
		kind = "sum",
		family = false,
		scale = 1,
		unit = "count",
	},
	timeattack = {
		id = "timeattack",
		title = "Time Attack",
		kind = "best_low",
		family = true,
		scale = 1000,
		unit = "seconds",
	},
	challenge = {
		id = "challenge",
		title = "Pursuit Challenge",
		kind = "best_high",
		family = true,
		scale = 1,
		unit = "points",
	},
	-- (added by modes) Highway Enforcement shift score; Elite Pursuit score per scenario
	enforcement = {
		id = "enforcement",
		title = "Highway Enforcement",
		kind = "best_high",
		family = false,
		scale = 1,
		unit = "points",
	},
	-- one highway run (HighwayService): its points, and the passes in it
	highway = {
		id = "highway",
		title = "Top Highway Runs",
		kind = "best_high",
		family = false,
		scale = 1,
		unit = "points",
	},
	highway_combo = {
		id = "highway_combo",
		title = "Top Combos",
		kind = "best_high",
		family = false,
		scale = 1,
		unit = "count",
	},
	elite = { id = "elite", title = "Elite Pursuit", kind = "best_high", family = true, scale = 1, unit = "points" },
} :: { [string]: BoardDef }

local WEEK = 7 * 86400
-- 1970-01-05 00:00:00 UTC was a Monday.
local MONDAY_EPOCH = 4 * 86400

-- Weeks elapsed since the first Monday of the Unix epoch (changes Monday 00:00 UTC).
function Leaderboards.weekIndex(unixTime: number): number
	return math.floor((unixTime - MONDAY_EPOCH) / WEEK)
end

-- Unix time at which a week index begins.
function Leaderboards.weekStart(weekIndex: number): number
	return MONDAY_EPOCH + weekIndex * WEEK
end

-- Seconds until the weekly boards reset.
function Leaderboards.secondsUntilReset(unixTime: number): number
	return Leaderboards.weekStart(Leaderboards.weekIndex(unixTime) + 1) - unixTime
end

-- Parses a board id. nil when the board is unknown or the id is malformed.
function Leaderboards.parse(boardId: string): BoardRef?
	local parts = string.split(boardId, ".")
	local scope: "weekly" | "alltime" = "weekly"
	local last = parts[#parts]
	if last == "weekly" or last == "alltime" then
		scope = last
		table.remove(parts)
	end
	local def = Leaderboards.boards[parts[1] or ""]
	if not def then
		return nil
	end
	if def.family then
		if #parts ~= 2 or #parts[2] == 0 or #parts[2] > 20 or string.find(parts[2], "[^%w_%-]") then
			return nil
		end
		return { def = def, base = def.id .. "." .. parts[2], scope = scope }
	end
	if #parts ~= 1 then
		return nil
	end
	return { def = def, base = def.id, scope = scope }
end

-- OrderedDataStore name for a board and scope (always under 50 characters).
function Leaderboards.storeName(ref: BoardRef, weekIndex: number): string
	local base = string.gsub(ref.base, "%.", "_")
	if ref.scope == "alltime" then
		return "LB_" .. base .. "_all"
	end
	return "LB_" .. base .. "_w" .. tostring(weekIndex)
end

-- Converts a submitted value to the stored integer (never negative).
function Leaderboards.encode(def: BoardDef, value: number): number
	if value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	return math.max(0, math.floor(value * def.scale + 0.5))
end

-- Converts a stored integer back to the submitted unit.
function Leaderboards.decode(def: BoardDef, stored: number): number
	return stored / def.scale
end

-- True when the board lists the smallest values first.
function Leaderboards.ascending(def: BoardDef): boolean
	return def.kind == "best_low"
end

-- Combines the stored value with a new submission (both encoded integers).
function Leaderboards.merge(def: BoardDef, current: number?, submitted: number): number
	if def.kind == "sum" then
		return (current or 0) + submitted
	elseif def.kind == "best_low" then
		if current == nil or current <= 0 then
			return submitted
		end
		return math.min(current, submitted)
	end
	return math.max(current or 0, submitted)
end

return Leaderboards
