--!strict
--[[
	ActivityService — game modes as activities inside the same server and
	world (GAME_DESIGN §5). One activity per player; Free Patrol is "no
	activity".

	The service owns the lifecycle, remotes and every reward; each mode is a
	DRIVER (thin glue over a pure state machine in Shared/Activity) that it
	calls: begin -> tick (TickRate Hz, server clock) -> stop. Drivers end a run
	with ActivityService.complete(player, outcome). The server decides
	everything: start gates (rank, vehicle, not in an incident), timing,
	checkpoint validation against VehicleService poses, scores, grades,
	rewards (EconomyService.grant, reason "activity", silent: the results card
	shows it), leaderboards and progress events. Leaving, dying (the car is
	removed), despawning or disconnecting ends the run cleanly.

	Remotes: StartActivity, LeaveActivity, ActivityCheckpoint (handled);
	ActivityState(state?, bests) sent when the profile loads, after
	ClientReady, on every change and at the end (a finished state carries the
	results).

	Public API
		ActivityService.start(player, modeId, variantId?, options?): (ok, errorCode?)   -- yields (deploys)
		ActivityService.leave(player, reason?)
		ActivityService.getState(player): Types.ActivityState?
		ActivityService.isActive(player): boolean
		ActivityService.complete(player, outcome)                 -- drivers end a run
		ActivityService.register(modeId, driver)                  -- TutorialService adds "training"
		ActivityService.getBests(player): { [boardId]: number }
		ActivityService.Started: Signal<Player, string>           -- player, modeId
		ActivityService.Ended: Signal<Player, string, Types.ActivityState>
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Activities = require(Shared.Config.Activities)
local ActivityCore = require(Shared.Activity.ActivityCore)
local Drivers = require(Shared.Activity.Drivers)
local Enforcement = require(Shared.Activity.Enforcement)
local PursuitScenario = require(Shared.Activity.PursuitScenario)
local TimeAttack = require(Shared.Activity.TimeAttack)
local Leaderboards = require(Shared.Progression.Leaderboards)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local Types = require(Shared.Types)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local WorldData = require(Shared.World.WorldData)
local DataService = require(script.Parent.DataService)
local DispatchService = require(script.Parent.DispatchService)
local EconomyService = require(script.Parent.EconomyService)
local IncidentService = require(script.Parent.IncidentService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local ProgressService = require(script.Parent.ProgressService)
local RadarService = require(script.Parent.RadarService)
local VehicleService = require(script.Parent.VehicleService)
local WorldService = require(script.Parent.WorldService)

type Run = ActivityCore.Run
export type Driver = Drivers.Driver
export type StartOptions = { keepVehicle: boolean? }

local log = Log.scope("Activity")

local ActivityService = {
	Priority = 100,
	Started = Signal.new() :: Signal.Signal<Player, string>,
	Ended = Signal.new() :: Signal.Signal<Player, string, Types.ActivityState>,
}

ActivityService.SEND_INTERVAL = 0.25 -- seconds between state sends of one run
ActivityService.KEEP_RADIUS = 80 -- a car already this close to the start spawn (at the staging area: any bay) is kept

local runs: { [Player]: Run } = {}
local starting: { [Player]: boolean } = {}
local redeploying: { [Player]: boolean } = {}
local lastPaid: { [Player]: { [string]: number } } = {}
local lastSent: { [Player]: number } = {}
local drivers: { [string]: Driver } = {}
local accumulator = 0

local function now(): number
	return workspace:GetServerTimeNow()
end

--------------------------------------------------------------------------
-- Replication
--------------------------------------------------------------------------

-- All-time personal bests of every board a mode submits to.
function ActivityService.getBests(player: Player): { [string]: number }
	local bests: { [string]: number } = {}
	for _, mode in Activities.all() do
		for _, variant in mode.variants do
			local boardId = Activities.boardId(mode, variant)
			if boardId then
				local value = LeaderboardService.getOwn(player, boardId .. ".alltime")
				if value then
					bests[boardId] = value
				end
			end
		end
	end
	return bests
end

local function send(player: Player, run: Run?)
	if player.Parent == nil then
		return
	end
	if run then
		run.dirty = false
		lastSent[player] = os.clock()
		Net.send(player, "ActivityState", ActivityCore.toState(run), ActivityService.getBests(player))
	else
		Net.send(player, "ActivityState", nil, ActivityService.getBests(player))
	end
end

local function restoreStatus(player: Player, run: Run)
	if run.mode.busy and player.Parent ~= nil and IncidentService.getActiveFor(player) == nil then
		if DispatchService.getStatus(player) == "Busy" then
			DispatchService.setStatus(player, "Available")
		end
	end
end

--------------------------------------------------------------------------
-- Driver dependencies (everything a mode may touch on the server)
--------------------------------------------------------------------------

local deps: Drivers.Deps = {
	now = now,
	graph = function(): any
		return WorldData.get().graph
	end,
	getPose = VehicleService.getPose,
	getEmergency = VehicleService.getEmergency,
	getTopSpeed = function(player: Player): number
		local id = VehicleService.getVehicleId(player)
		local def = if id then VehicleCatalog.get(id) else nil
		return if def then def.topSpeed else 0
	end,
	getLock = RadarService.getLock,
	getActiveIncident = IncidentService.getActiveFor,
	getIncidentRecord = IncidentService.getRecord,
	createScripted = IncidentService.createScripted,
	cancelScripted = IncidentService.cancelScripted,
	complete = function(player: Player, outcome: ActivityCore.Outcome)
		ActivityService.complete(player, outcome)
	end,
}

--------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------

-- Installs the driver of a mode (built-ins at require time; TutorialService
-- adds "training" in its Init).
function ActivityService.register(modeId: string, driver: Driver)
	drivers[modeId] = driver
end

-- The player's current run as replicated, or nil in Free Patrol.
function ActivityService.getState(player: Player): Types.ActivityState?
	local run = runs[player]
	return if run then ActivityCore.toState(run) else nil
end

-- True while the player is in (or starting) an activity.
function ActivityService.isActive(player: Player): boolean
	return runs[player] ~= nil or starting[player] == true
end

-- Server-side run record (tests, diagnostics). Treat as read-only.
function ActivityService.getRun(player: Player): Run?
	return runs[player]
end

-- Starts a mode for the player. Checks the mode, variant, rank gate and that
-- the player is not in an activity or an incident, deploys the active
-- vehicle at the variant's spawn (unless options.keepVehicle) and begins the
-- countdown. Yields while deploying. Returns ok, errorCode
-- ("active" | "unknown_mode" | "unknown_variant" | "rank" | "unavailable" |
-- "busy" | "no_profile" | deploy codes | driver codes).
function ActivityService.start(
	player: Player,
	modeId: string,
	variantId: string?,
	options: StartOptions?
): (boolean, string?)
	if runs[player] or starting[player] then
		return false, "active"
	end
	local mode = Activities.get(modeId)
	if not mode then
		return false, "unknown_mode"
	end
	local variant = Activities.variant(mode, variantId)
	local ok, code = ActivityCore.canStart(mode, variant, EconomyService.getRank(player))
	if not ok or not variant then
		return false, code
	end
	local driver = drivers[modeId]
	if not driver then
		return false, "unavailable"
	end
	if IncidentService.getActiveFor(player) then
		return false, "busy"
	end
	local profile = DataService.getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	starting[player] = true
	local keep = options ~= nil and options.keepVehicle == true and VehicleService.getVehicle(player) ~= nil
	local pose = VehicleService.getPose(player)
	if pose and variant.spawn then
		local start = WorldService.getSpawn(variant.spawn)
		for _, spawn in WorldService.getSpawns() do
			-- every bay of the staging area is as good as the first one
			local same = spawn == start or (start.kind == "Staging" and spawn.kind == "Staging")
			keep = keep or (same and (pose.Position - spawn.cframe.Position).Magnitude <= ActivityService.KEEP_RADIUS)
		end
	end
	if mode.needsVehicle and not keep then
		redeploying[player] = true
		local deployed, deployCode = VehicleService.deploy(player, profile.activeVehicle, variant.spawn)
		redeploying[player] = nil
		if not deployed then
			starting[player] = nil
			return false, deployCode or "deploy"
		end
	end
	if player.Parent == nil then
		starting[player] = nil
		return false, "left"
	end
	local run = ActivityCore.newRun(mode, variant, player.UserId, now(), driver.countdown)
	if run.boardId then
		run.best = LeaderboardService.getOwn(player, run.boardId .. ".alltime")
	end
	local cframe = VehicleService.getPose(player)
	run.startPosition = if cframe then cframe.Position else nil
	local began, reason = driver.begin(player, run, deps)
	starting[player] = nil
	if not began then
		return false, reason or "failed"
	end
	runs[player] = run
	if mode.busy then
		DispatchService.setStatus(player, "Busy")
	end
	send(player, run)
	log.info("%s started %s/%s", player.Name, modeId, variant.id)
	ActivityService.Started:Fire(player, modeId)
	return true, nil
end

local function summaryFor(run: Run, amount: any, applied: Types.RewardSummary): Types.RewardSummary
	local lines: { Types.RewardLine } = {}
	for _, line in amount.lines do
		table.insert(lines, line)
	end
	-- applied.lines[1] is the base line EconomyService built; the rest are its modifiers
	for index = 2, #applied.lines do
		table.insert(lines, applied.lines[index])
	end
	return {
		title = ActivityCore.toState(run).title,
		result = "completed",
		lines = lines,
		totalCredits = applied.totalCredits,
		totalXp = applied.totalXp,
		rankBefore = applied.rankBefore,
		rankAfter = applied.rankAfter,
		grade = run.grade,
		newBest = run.newBest,
	}
end

local function fetchRank(player: Player, run: Run)
	local boardId = run.boardId
	if not boardId then
		return
	end
	local ref = Leaderboards.parse(boardId)
	local weekly = LeaderboardService.getOwn(player, boardId)
	if not ref or not weekly then
		return
	end
	local ok, entries = LeaderboardService.get(nil, boardId)
	if not ok or not entries or player.Parent == nil or runs[player] ~= nil then
		return
	end
	run.boardRank = ActivityCore.boardPosition(entries, player.UserId, weekly, Leaderboards.ascending(ref.def))
	send(player, run)
end

-- Ends the player's run with a mode outcome: grade, personal best, board,
-- reward (once per mode cooldown), progress event, results to the client.
-- Does not yield (the board position is fetched afterwards).
function ActivityService.complete(player: Player, outcome: ActivityCore.Outcome)
	local run = runs[player]
	if not run or run.phase == "finished" then
		return
	end
	local time = now()
	local mode = run.mode
	ActivityCore.finish(run, outcome, time)
	runs[player] = nil
	local driver = drivers[mode.id]
	if driver then
		driver.stop(player, run, outcome.result, deps)
	end
	local completed = outcome.result == "completed"
	if completed and outcome.value and run.boardId then
		local value = outcome.value :: number
		run.newBest = ActivityCore.isBetter(mode.scoreKind, value, run.best)
		LeaderboardService.submit(player, run.boardId, value)
		if run.newBest then
			run.best = value
		end
	end
	if run.grade then
		local paid = lastPaid[player]
		if not paid then
			paid = {}
			lastPaid[player] = paid
		end
		local wait = ActivityCore.rewardWait(paid[mode.id], mode.rewardCooldown, time)
		if wait > 0 then
			run.practiceFor = math.ceil(wait)
		else
			local amount = ActivityCore.reward(mode, run.variant, run.grade)
			if amount.credits > 0 or amount.xp > 0 then
				local applied = EconomyService.grant(player, {
					credits = amount.credits,
					xp = amount.xp,
					reason = "activity",
					silent = true,
					sku = mode.id,
				})
				if applied then
					paid[mode.id] = time
					run.reward = summaryFor(run, amount, applied)
				end
			end
		end
	end
	if completed then
		ProgressService.event(player, "activity_finished", 1, { mode = mode.id, variant = run.variant.id })
	end
	restoreStatus(player, run)
	send(player, run)
	local state = ActivityCore.toState(run)
	log.info("%s finished %s/%s: %s %s", player.Name, mode.id, run.variant.id, outcome.result, run.grade or "-")
	ActivityService.Ended:Fire(player, mode.id, state)
	if completed and run.boardId then
		task.spawn(fetchRank, player, run)
	end
end

-- Abandons the player's run (no reward). `reason` is "abandoned" by default;
-- "despawned" / "disconnected" for the automatic clean-ups.
function ActivityService.leave(player: Player, reason: string?)
	local run = runs[player]
	if not run then
		return
	end
	runs[player] = nil
	run.phase = "finished"
	run.result = "abandoned"
	run.finishedAt = now()
	local driver = drivers[run.mode.id]
	if driver then
		driver.stop(player, run, reason or "abandoned", deps)
	end
	restoreStatus(player, run)
	if player.Parent ~= nil then
		send(player, nil)
	end
	ActivityService.Ended:Fire(player, run.mode.id, ActivityCore.toState(run))
end

-- Advances every run; driven from Heartbeat at Activities.TickRate. Does not yield.
function ActivityService.step(dt: number)
	accumulator += dt
	local interval = 1 / Activities.TickRate
	if accumulator < interval then
		return
	end
	local elapsed = math.min(accumulator, 0.5)
	accumulator = 0
	local time = now()
	local list: { Player } = {}
	for player in runs do
		table.insert(list, player)
	end
	for _, player in list do
		local run = runs[player]
		if not run then
			continue
		end
		local event = ActivityCore.advance(run, time)
		local driver = drivers[run.mode.id]
		if driver then
			driver.tick(player, run, elapsed, time, event, deps)
		end
		if runs[player] == run and event == "expired" then
			ActivityService.complete(player, { result = "timeout" })
		end
		if
			runs[player] == run
			and run.dirty
			and os.clock() - (lastSent[player] or -math.huge) >= ActivityService.SEND_INTERVAL
		then
			send(player, run)
		end
	end
end

--------------------------------------------------------------------------
-- Remotes and lifecycle
--------------------------------------------------------------------------

local function onCheckpoint(player: Player, index: number)
	local run = runs[player]
	local driver = if run then drivers[run.mode.id] else nil
	if run and driver and driver.checkpoint then
		driver.checkpoint(player, run, index, deps)
	end
end

local function onIncidentClosed(id: number, outcome: Types.IncidentOutcome, participants: { Player })
	for player, run in runs do
		local driver = drivers[run.mode.id]
		if driver and driver.incidentClosed and table.find(participants, player) then
			driver.incidentClosed(player, run, id, outcome, deps)
		end
	end
end

function ActivityService.Init(_self: any)
	drivers.enforcement = Enforcement.driver()
	drivers.timeattack = TimeAttack.driver()
	drivers.challenge = PursuitScenario.driver()
	drivers.elite = PursuitScenario.driver()
	Net.handle("StartActivity", function(player: Player, modeId: string, variantId: string?)
		return ActivityService.start(player, modeId, variantId)
	end)
	Net.on("LeaveActivity", function(player: Player)
		ActivityService.leave(player, "abandoned")
	end)
	Net.on("ActivityCheckpoint", onCheckpoint)
	-- The initial state goes out when the profile loads (remote events queue
	-- until the client connects) and again on ClientReady.
	DataService.ProfileLoaded:Connect(function(player: Player)
		send(player, runs[player])
	end)
	Net.on("ClientReady", function(player: Player)
		send(player, runs[player])
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		ActivityService.leave(player, "disconnected")
		task.defer(function()
			lastPaid[player] = nil
			lastSent[player] = nil
			starting[player] = nil
			redeploying[player] = nil
		end)
	end)
end

function ActivityService.Start(_self: any)
	VehicleService.Removed:Connect(function(player: Player)
		if not redeploying[player] then
			ActivityService.leave(player, "despawned")
		end
	end)
	IncidentService.Closed:Connect(onIncidentClosed)
	RunService.Heartbeat:Connect(function(dt: number)
		ActivityService.step(dt)
	end)
end

return ActivityService
