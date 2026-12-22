--!strict
--[[
	ProgressService — the single entry point for gameplay events, and the
	owner of everything that follows from them: career stats, Conduct, daily
	challenges, the duty (login) streak, commendations (achievements), the
	tutorial record and the arrest leaderboards.

	ProgressService.event(player, name, amount?, context?)
	  name                 stat key            notes
	  "arrest"             arrest              + leaderboard "arrests"
	  "clean_arrest"       clean_arrest        + leaderboard "clean_arrests"
	  "stop"               stop (+ stop_warning / stop_citation from context.outcome)
	  "speeder_verified"   speeder_verified
	  "stolen_recovered"   stolen_recovered
	  "assist"             assist
	  "escape"             escape
	  "distance"           distance            studs; context.vehicleId adds to that car's odometer
	  "top_speed"          top_speed           studs/s, a MAXIMUM, not a sum
	  "close_pass"         close_pass
	  "call_closed"        call_closed
	  "activity_finished"  activity_finished
	  "time_on_duty"       time_on_duty        seconds; measured here while a vehicle is deployed
	  "civilian_hit"       civilian_hit        lowers Conduct
	  "highway_points"     highway_points      points of one highway run, a MAXIMUM
	  "highway_combo"      highway_combo       passes in one highway run, a MAXIMUM
	Unknown names are ignored (logged once). Amounts are clamped per call
	(MAX_PER_CALL) so a bad caller cannot corrupt a profile.

	Remotes handled here: ClaimDaily, TutorialStep. Client tutorial reports
	are hints: a step is accepted only when it is the one directly after the
	stored step (Progression/TutorialFlow) and, when the tutorial's owner has
	installed a validator, the validator agrees.
]]

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Achievements = require(Shared.Config.Achievements)
local DailyChallenges = require(Shared.Config.DailyChallenges)
local Economy = require(Shared.Config.Economy)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local AchievementLogic = require(Shared.Progression.AchievementLogic)
local Conduct = require(Shared.Progression.Conduct)
local Daily = require(Shared.Progression.Daily)
local RankMath = require(Shared.Progression.RankMath)
local Rewards = require(Shared.Progression.Rewards)
local TutorialFlow = require(Shared.Progression.TutorialFlow)
local Types = require(Shared.Types)
local AnalyticsService = require(script.Parent.AnalyticsService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local VehicleService = require(script.Parent.VehicleService)

local log = Log.scope("Progress")

local Service = {}

-- Largest amount one call may add, per event.
local MAX_PER_CALL: { [string]: number } = {
	arrest = 10,
	clean_arrest = 10,
	stop = 10,
	speeder_verified = 10,
	stolen_recovered = 10,
	assist = 10,
	escape = 10,
	distance = 100_000, -- studs (~17 miles)
	top_speed = 2_000, -- studs/s
	close_pass = 20,
	call_closed = 10,
	activity_finished = 5,
	time_on_duty = 3_600,
	civilian_hit = 10,
	highway_points = 1_000_000_000,
	highway_combo = 100_000,
}

-- Stats that keep the best value instead of a sum.
local MAXIMA: { [string]: boolean } = { top_speed = true, highway_points = true, highway_combo = true }

-- Events worth a "DutyEvent" analytics record (frequent telemetry is not).
local ANALYTICS_EVENTS: { [string]: boolean } = {
	arrest = true,
	clean_arrest = true,
	stop = true,
	stolen_recovered = true,
	escape = true,
	call_closed = true,
	activity_finished = true,
	civilian_hit = true,
}

local BOARDS: { [string]: string } = {
	arrest = "arrests",
	clean_arrest = "clean_arrests",
}

local DUTY_SAMPLE = 60 -- seconds between duty-time / rollover passes

local tutorialSteps: { string } = table.clone(TutorialFlow.defaultSteps)
local tutorialValidator: ((player: Player, step: string) -> boolean)? = nil
local warnedUnknown: { [string]: boolean } = {}
local onDutySince: { [Player]: number } = {}

local function today(): number
	return Daily.dayIndex(os.time())
end

-- Rolls today's challenges into the profile if the day changed. Call inside
-- a DataService.update mutation. True when a new set was rolled.
local function ensureDaily(profile: any, day: number): boolean
	if profile.daily.day == day and #profile.daily.challenges > 0 then
		return false
	end
	profile.daily.day = day
	profile.daily.challenges = Daily.roll(day, RankMath.rankForXp(profile.xp))
	return true
end

local function view(profile: any): AchievementLogic.View
	return {
		stats = profile.stats,
		rank = RankMath.rankForXp(profile.xp),
		conduct = profile.conduct,
		streak = profile.daily.streak,
		tutorialCompleted = profile.tutorial.completed,
	}
end

local function awardBadge(player: Player, badgeId: number)
	if badgeId == 0 then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			BadgeService:AwardBadgeAsync(player.UserId, badgeId)
		end)
		if not ok then
			log.warn("badge %d for %s failed: %s", badgeId, player.Name, tostring(err))
		end
	end)
end

-- Unlocks (once) every commendation whose condition now holds and pays it.
local function checkAchievements(player: Player)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local found = AchievementLogic.newlyUnlocked(view(profile), profile.achievements)
	if #found == 0 then
		return
	end
	local stamp = os.time()
	local unlocked: { Achievements.AchievementDef } = {}
	DataService.update(player, function(target)
		for _, def in found do
			if target.achievements[def.id] == nil then
				target.achievements[def.id] = stamp
				table.insert(unlocked, def)
			end
		end
	end)
	for _, def in unlocked do
		Net.send(player, "AchievementUnlocked", def.id)
		Net.send(
			player,
			"Notify",
			{
				kind = "achievement",
				title = def.name,
				body = def.description,
				duration = 5,
			} :: Types.Toast
		)
		AnalyticsService.custom(player, "Commendation", 1, { id = def.id })
		awardBadge(player, def.badgeId)
		if def.credits > 0 or def.xp > 0 then
			EconomyService.grant(
				player,
				{ credits = def.credits, xp = def.xp, reason = "achievement", silent = true, sku = def.id }
			)
		end
	end
end

local function clampAmount(name: string, amount: number?): number
	local value = if amount == nil then 1 else amount
	if type(value) ~= "number" or value ~= value or value <= 0 or value == math.huge then
		return 0
	end
	return math.min(value, MAX_PER_CALL[name] or 0)
end

local function creditDuty(player: Player)
	local since = onDutySince[player]
	if not since then
		return
	end
	local clock = os.clock()
	local seconds = clock - since
	onDutySince[player] = clock
	if seconds >= 1 then
		Service.event(player, "time_on_duty", math.floor(seconds))
	end
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------

-- Records one gameplay event (see the header for names, units and caps):
-- stats, Conduct, daily challenges, leaderboards, achievements, analytics.
-- Does not yield.
function Service.event(player: Player, name: string, amount: number?, context: { [string]: any }?)
	if MAX_PER_CALL[name] == nil then
		if not warnedUnknown[name] then
			warnedUnknown[name] = true
			log.warn("unknown progress event %q ignored", tostring(name))
		end
		return
	end
	local value = clampAmount(name, amount)
	if value <= 0 then
		return
	end
	local completed: { Types.DailyChallenge } = {}
	local ok = DataService.update(player, function(profile)
		local stats = profile.stats
		if MAXIMA[name] then
			stats[name] = math.max(stats[name] or 0, value)
		else
			stats[name] = (stats[name] or 0) + value
		end
		if name == "stop" then
			local warned = context ~= nil and (context.outcome == "warning" or context.warning == true)
			local key = if warned then "stop_warning" else "stop_citation"
			stats[key] = (stats[key] or 0) + value
		end
		if name == "distance" and context and type(context.vehicleId) == "string" then
			local owned = profile.vehicles[context.vehicleId]
			if owned then
				owned.odometer += value
			end
		end
		profile.conduct = Conduct.apply(profile.conduct, name, value, context)
		ensureDaily(profile, today())
		completed = Daily.applyEvent(profile.daily.challenges, name, value)
	end)
	if not ok then
		return
	end
	for _, challenge in completed do
		local template = DailyChallenges.get(challenge.id)
		Net.send(
			player,
			"Notify",
			{
				kind = "success",
				title = "Daily challenge complete",
				body = (if template then string.format(template.title, challenge.goal) else challenge.id)
					.. " - claim your reward.",
			} :: Types.Toast
		)
	end
	local board = BOARDS[name]
	if board then
		LeaderboardService.submit(player, board, value)
	end
	if ANALYTICS_EVENTS[name] then
		AnalyticsService.custom(player, "DutyEvent", value, { event = name })
	end
	checkAchievements(player)
end

-- Claims the reward of a completed daily challenge (1-based index). Returns
-- ok and an error code: "no_profile" | "no_challenge" | "not_complete" |
-- "claimed". A day rollover replaces unclaimed challenges. Does not yield.
function Service.claimDaily(player: Player, index: number): (boolean, string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	local code: string? = nil
	local reward: Types.DailyChallenge? = nil
	DataService.update(player, function(target)
		ensureDaily(target, today())
		local challenge = target.daily.challenges[index]
		if not challenge then
			code = "no_challenge"
		elseif challenge.claimed then
			code = "claimed"
		elseif not Daily.isComplete(challenge) then
			code = "not_complete"
		else
			challenge.claimed = true
			reward = table.clone(challenge)
		end
	end)
	local claimed = reward
	if not claimed then
		return false, code
	end
	EconomyService.grant(player, {
		credits = claimed.rewardCredits,
		xp = claimed.rewardXp,
		reason = "daily",
		sku = claimed.id,
	})
	AnalyticsService.custom(player, "DailyClaimed", 1, { id = claimed.id })
	return true, nil
end

-- Advances the tutorial when `step` is the next one (server-side callers and
-- the TutorialStep remote). Returns the TutorialFlow verdict ("advance",
-- "complete", "repeat", "out_of_order", "unknown", "finished") or "rejected"
-- when the installed validator refused it, "no_profile" without a profile.
function Service.advanceTutorial(player: Player, step: string): string
	local profile = DataService.getProfile(player)
	if not profile then
		return "no_profile"
	end
	local verdict = TutorialFlow.judge(tutorialSteps, profile.tutorial.step, profile.tutorial.completed, step)
	if verdict ~= "advance" and verdict ~= "complete" then
		return verdict
	end
	local validator = tutorialValidator
	if validator then
		local ok, accepted = pcall(validator, player, step)
		if not ok or accepted ~= true then
			return "rejected"
		end
	end
	DataService.update(player, function(target)
		target.tutorial.step = step
		if verdict == "complete" then
			target.tutorial.completed = true
		end
	end)
	local index = TutorialFlow.indexOf(tutorialSteps, step) or 0
	AnalyticsService.funnel(player, "Onboarding", index + 1, step)
	if verdict == "complete" then
		EconomyService.grant(
			player,
			{ credits = Economy.Tutorial.credits, xp = Economy.Tutorial.xp, reason = "tutorial" }
		)
		checkAchievements(player)
	end
	return verdict
end

-- Installs the tutorial's step order (owner: TutorialService).
function Service.setTutorialSteps(steps: { string })
	assert(#steps > 0, "setTutorialSteps: empty list")
	tutorialSteps = table.clone(steps)
end

-- Installs a server-side check for client tutorial reports: called with
-- (player, stepId), must return true to accept. Must not yield.
function Service.setTutorialValidator(validator: ((player: Player, step: string) -> boolean)?)
	tutorialValidator = validator
end

-- Re-checks commendations (after changes made outside event()).
function Service.checkAchievements(player: Player)
	checkAchievements(player)
end

-- Today's challenges for a player, rolling a new set if the day changed.
function Service.getDaily(player: Player): { Types.DailyChallenge }?
	local profile = DataService.getProfile(player)
	if not profile then
		return nil
	end
	DataService.update(player, function(target)
		ensureDaily(target, today())
	end)
	return profile.daily.challenges
end

--------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------

local function onProfileLoaded(player: Player, profile: any)
	local day = today()
	local newDay = false
	local streak = profile.daily.streak
	DataService.update(player, function(target)
		local nextStreak, isNew = Daily.streakAfter(target.daily.lastDutyDay, target.daily.streak, day)
		newDay = isNew
		streak = nextStreak
		target.daily.streak = nextStreak
		target.daily.lastDutyDay = day
		ensureDaily(target, day)
	end)
	if profile.sessions == 1 then
		AnalyticsService.funnel(player, "Onboarding", 1, "joined")
	end
	if newDay then
		local credits = Rewards.streak(streak, RankMath.rankForXp(profile.xp))
		EconomyService.grant(
			player,
			{ credits = credits, reason = "streak", sku = "day_" .. tostring(math.min(streak, 7)) }
		)
		AnalyticsService.custom(player, "DutyStreak", streak)
	end
	checkAchievements(player)
end

function Service.Init(_self: any)
	DataService.ProfileLoaded:Connect(onProfileLoaded)
	DataService.ProfileReleasing:Connect(function(player: Player)
		creditDuty(player)
		onDutySince[player] = nil
	end)
	EconomyService.RankChanged:Connect(function(player: Player)
		checkAchievements(player)
	end)
	VehicleService.Deployed:Connect(function(player: Player)
		if not onDutySince[player] then
			onDutySince[player] = os.clock()
		end
	end)
	VehicleService.Driven:Connect(function(player: Player, vehicleId: string, studs: number, fastest: number)
		Service.event(player, "distance", studs, { vehicleId = vehicleId })
		if fastest > 0 then
			Service.event(player, "top_speed", fastest, { vehicleId = vehicleId })
		end
	end)
	VehicleService.Removed:Connect(function(player: Player)
		creditDuty(player)
		onDutySince[player] = nil
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		task.defer(function()
			onDutySince[player] = nil
		end)
	end)
	Net.handle("ClaimDaily", function(player: Player, index: number)
		return Service.claimDaily(player, index)
	end)
	Net.on("TutorialStep", function(player: Player, step: string)
		Service.advanceTutorial(player, step)
	end)
end

function Service.Start(_self: any)
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator < DUTY_SAMPLE then
			return
		end
		accumulator = 0
		local day = today()
		for _, player in Players:GetPlayers() do
			creditDuty(player)
			local profile = DataService.getProfile(player)
			if profile and profile.daily.day ~= day then
				-- midnight UTC passed while online: new challenges and a duty day
				onProfileLoaded(player, profile)
			end
		end
	end)
end

return Service
