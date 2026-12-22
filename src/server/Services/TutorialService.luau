--!strict
--[[
	TutorialService — the guided first shift ("training" activity) on the
	server: Activity/TutorialScript fed with facts the server observed itself.

		drive to a marker -> lights on -> radar lock on a scripted speeder ->
		initiate the stop -> the suspect flees -> a short, forgiving pursuit at
		difficulty 1 -> arrest -> graduation (Economy.Tutorial, paid once by
		ProgressService) -> the client shows the reward card and a garage hint

	  * registers the "training" driver with ActivityService and installs the
	    step order and a validator in ProgressService: a TutorialStep report
	    (client hint) is accepted only for a step this player's running shift
	    has completed on server facts — never on the report alone;
	  * the speeder is a car ahead in the player's direction converted by
	    TrafficService (or a spawned one); the stop is a scripted incident
	    (IncidentService.createScripted, forceFlee) so even a replay flees;
	  * replays (tutorial already completed) pay nothing: the incident is
	    unpaid and ProgressService ignores the steps;
	  * LeaveActivity during a first shift (the SKIP button) records the skip
	    (profile tutorial.step = "skipped"); the client then stops offering it
	    on PATROL. Training stays replayable from the Modes page.

	Public API
		TutorialService.getMachine(player): TutorialScript.Machine?
		TutorialService.isReplay(player): boolean
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Activities = require(Shared.Config.Activities)
local ActivityCore = require(Shared.Activity.ActivityCore)
local Drivers = require(Shared.Activity.Drivers)
local TutorialScript = require(Shared.Activity.TutorialScript)
local TrafficTypes = require(Shared.Traffic.TrafficTypes)
local Log = require(Shared.Core.Log)
local Staging = require(Shared.World.Build.Staging)
local ActivityService = require(script.Parent.ActivityService)
local DataService = require(script.Parent.DataService)
local ProgressService = require(script.Parent.ProgressService)
local TrafficService = require(script.Parent.TrafficService)

local log = Log.scope("Tutorial")

local TutorialService = { Priority = 100 }

type Data = {
	script: TutorialScript.Machine,
	replay: boolean,
	record: any, -- IncidentService record of the current tutorial incident
	stepsDone: { [string]: boolean },
}

local function dataOf(player: Player): Data?
	local run = ActivityService.getRun(player)
	if run and run.mode.id == "training" then
		return run.machine :: Data
	end
	return nil
end

-- The running shift's machine, or nil.
function TutorialService.getMachine(player: Player): TutorialScript.Machine?
	local data = dataOf(player)
	return if data then data.script else nil
end

-- True when the running shift is a replay (tutorial already completed).
function TutorialService.isReplay(player: Player): boolean
	local data = dataOf(player)
	return data ~= nil and data.replay
end

-- The drive marker: `markerAhead` studs along the road from the car.
local function markerFor(graph: any, cframe: CFrame): Vector3
	local hit = graph:nearest(cframe.Position, 80, cframe.LookVector)
	if not hit then
		-- still in the motor pool yard: count from its gate
		local plan = graph.plan
		local block = if plan and Staging.inside(plan, cframe.Position) then Staging.find(plan) else nil
		if block then
			local out = Staging.exit(block)
			hit = graph:nearest(out.Position, 80, out.LookVector)
		end
	end
	if not hit then
		return (cframe * CFrame.new(0, 0, -Activities.Tutorial.markerAhead)).Position
	end
	local laneId, s = graph:advance(hit.laneId, hit.s, Activities.Tutorial.markerAhead, nil)
	local position = graph:sample(laneId, s)
	return position
end

-- A car ahead of the player going the same way (converted), else a spawned one.
local function placeSpeeder(player: Player, deps: Drivers.Deps): number?
	local cframe = deps.getPose(player)
	if not cframe then
		return nil
	end
	local tuning = Activities.Tutorial
	local look = Vector3.new(cframe.LookVector.X, 0, cframe.LookVector.Z).Unit
	local best: number? = nil
	local bestDistance = math.huge
	for _, car in TrafficService.getCarsNear(cframe.Position, 650) do
		if car.info.suspect or car.crashed then
			continue
		end
		local pose = TrafficService.getPose(car.id)
		if pose then
			local offset = pose.Position - cframe.Position
			local flat = Vector3.new(offset.X, 0, offset.Z)
			local distance = flat.Magnitude
			local heading = Vector3.new(pose.LookVector.X, 0, pose.LookVector.Z)
			if
				distance >= 120
				and distance <= 600
				and flat.Unit:Dot(look) > 0.8
				and heading.Magnitude > 0
				and heading.Unit:Dot(look) > 0.8
				and distance < bestDistance
			then
				best, bestDistance = car.id, distance
			end
		end
	end
	local override: TrafficTypes.DrivingOverride = {
		speedFactor = tuning.speeder.speedFactor,
		maxSpeed = tuning.speeder.maxSpeed,
		aggression = tuning.speeder.aggression,
	}
	if best then
		return TrafficService.spawnSuspect({ convert = best, override = override })
	end
	return TrafficService.spawnSuspect({
		near = cframe.Position,
		minDistance = tuning.speederMin,
		maxDistance = tuning.speederMax,
		ahead = cframe.LookVector,
		override = override,
	})
end

local function advance(player: Player, data: Data, steps: { string })
	for _, step in steps do
		data.stepsDone[step] = true
		if not data.replay then
			local verdict = ProgressService.advanceTutorial(player, step)
			log.debug("%s tutorial %s: %s", player.Name, step, verdict)
		end
	end
end

local function refresh(run: ActivityCore.Run, data: Data)
	local step = TutorialScript.step(data.script)
	local text = TutorialScript.TEXT[step]
	local progress = data.script.stepIndex - 1
	if run.step ~= step or run.progress ~= progress then
		run.step = step
		run.progress = progress
		run.objective = if text then text.title else "Shift complete"
		run.target = if step == "drive" then data.script.marker else nil
		run.dirty = true
	end
end

local function facts(player: Player, data: Data, deps: Drivers.Deps): TutorialScript.Facts
	local cframe = deps.getPose(player)
	local stage = deps.getEmergency(player)
	local lock = deps.getLock(player)
	local machine = data.script
	local record = data.record
	local state = if record then record.state else nil
	return {
		position = if cframe then cframe.Position else nil,
		lightStage = stage,
		lockCarId = if lock then lock.carId else nil,
		lockTime = if lock then lock.time else nil,
		speederExists = machine.speederId ~= nil and TrafficService.getCar(machine.speederId :: number) ~= nil,
		incidentMode = if state then state.mode else nil,
		incidentClosed = record ~= nil and record.closed == true,
		incidentOutcome = if state then state.outcome else nil,
	}
end

local function statsOf(data: Data, now: number): { { label: string, value: string } }
	local machine = data.script
	local function clock(seconds: number): string
		local whole = math.max(0, math.floor(seconds + 0.5))
		return string.format("%d:%02d", whole // 60, whole % 60)
	end
	local out = { { label = "Shift time", value = clock(now - machine.startedAt) } }
	if machine.pursuitAt then
		table.insert(out, { label = "In pursuit after", value = clock(machine.pursuitAt - machine.startedAt) })
	end
	if machine.escapes > 0 then
		table.insert(out, { label = "Second chances", value = tostring(machine.escapes) })
	end
	return out
end

local driver: Drivers.Driver = {
	countdown = 0,
	begin = function(player: Player, run: ActivityCore.Run, deps: Drivers.Deps): (boolean, string?)
		local cframe = deps.getPose(player)
		local profile = DataService.getProfile(player)
		if not cframe or not profile then
			return false, "not_driving"
		end
		local data: Data = {
			script = TutorialScript.new(deps.now(), markerFor(deps.graph(), cframe)),
			replay = profile.tutorial.completed == true,
			record = nil,
			stepsDone = {},
		}
		run.machine = data
		run.goal = #TutorialScript.STEPS
		refresh(run, data)
		return true, nil
	end,
	tick = function(
		player: Player,
		run: ActivityCore.Run,
		_dt: number,
		now: number,
		_event: string?,
		deps: Drivers.Deps
	)
		local data = run.machine :: Data
		local machine = data.script
		local actions, done = TutorialScript.observe(machine, facts(player, data, deps), now)
		advance(player, data, done)
		for _, action in actions do
			if action == "spawn_speeder" then
				TutorialScript.speederPlaced(machine, placeSpeeder(player, deps), now)
			elseif action == "create_incident" then
				local id = deps.createScripted({
					kind = "speeding",
					player = player,
					carId = machine.speederId,
					difficulty = Activities.Tutorial.difficulty,
					flee = false,
					forceFlee = true,
					rewards = not data.replay,
				})
				data.record = if id then deps.getIncidentRecord(id) else nil
				TutorialScript.incidentCreated(machine, id, now)
			elseif action == "retry" then
				local id = deps.createScripted({
					kind = "speeding",
					player = player,
					difficulty = Activities.Tutorial.difficulty,
					flee = true,
					rewards = not data.replay,
					minDistance = 150,
					maxDistance = 320,
				})
				data.record = if id then deps.getIncidentRecord(id) else nil
				advance(player, data, TutorialScript.retried(machine, id, now))
			elseif action == "finish" then
				refresh(run, data)
				deps.complete(player, { result = "completed", stats = statsOf(data, now) })
				return
			end
		end
		refresh(run, data)
	end,
	stop = function(player: Player, run: ActivityCore.Run, reason: string, deps: Drivers.Deps)
		local data = run.machine :: Data?
		if not data then
			return
		end
		local machine = data.script
		if machine.speederId and data.record == nil then
			TrafficService.release(machine.speederId :: number)
		end
		if reason ~= "completed" and machine.incidentId then
			deps.cancelScripted(machine.incidentId :: number) -- left mid-shift: no outcome, no pay
		end
		if reason == "abandoned" and not data.replay and player.Parent ~= nil then
			DataService.update(player, function(profile: any)
				if not profile.tutorial.completed then
					profile.tutorial.step = "skipped"
				end
			end)
			log.info("%s skipped the first shift at %s", player.Name, TutorialScript.step(machine))
		end
	end,
}

function TutorialService.Init(_self: any)
	ActivityService.register("training", driver)
end

function TutorialService.Start(_self: any)
	ProgressService.setTutorialSteps(TutorialScript.STEPS)
	ProgressService.setTutorialValidator(function(player: Player, step: string): boolean
		local data = dataOf(player)
		return data ~= nil and data.stepsDone[step] == true
	end)
end

return TutorialService
