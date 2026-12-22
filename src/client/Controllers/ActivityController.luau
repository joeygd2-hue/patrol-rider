--!strict
--[[
	ActivityController — the client's mirror of the local player's activity
	(game mode). No UI: ActivityUiController and TutorialUiController read
	these getters and Signals and call the actions.

		ActivityController.getState(): Types.ActivityState?      -- live run (countdown / running), nil in Free Patrol
		ActivityController.getResult(): Types.ActivityState?     -- the last finished run (results card)
		ActivityController.getBests(): { [boardId]: number }     -- all-time personal bests
		ActivityController.Changed: Signal<>                      -- state, result or bests changed
		ActivityController.Finished: Signal<Types.ActivityState>  -- a run ended with results
		ActivityController.start(modeId, variantId?): (ok, errorCode?)   -- yields
		ActivityController.leave()
		ActivityController.clearResult()
		ActivityController.fetchBoard(boardId): (ok, entries?, ownRank?) -- yields
		ActivityController.nextCheckpoint(): (Vector3?, number?)  -- position, studs from the car
		ActivityController.secondsLeft(): number?; ActivityController.countdown(): number?

	Checkpoints: the server detects gates from the poses it observes; the
	client only sends an ActivityCheckpoint hint once per gate when its car
	is inside the gate radius, which makes the server check at once.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Activities = require(Shared.Config.Activities)
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local Types = require(Shared.Types)
local VehicleController = require(script.Parent.VehicleController)

local ActivityController = {
	Priority = 60,
	Changed = Signal.new() :: Signal.Signal<>,
	Finished = Signal.new() :: Signal.Signal<Types.ActivityState>,
}

local state: Types.ActivityState? = nil
local result: Types.ActivityState? = nil
local bests: { [string]: number } = {}
local hinted: { [number]: boolean } = {}
local hintKey = ""

local function now(): number
	return workspace:GetServerTimeNow()
end

local function onState(incoming: Types.ActivityState?, incomingBests: { [string]: number }?)
	if type(incomingBests) == "table" then
		bests = incomingBests
	end
	if incoming and incoming.phase == "finished" then
		local wasLive = state ~= nil
		state = nil
		local same = result ~= nil
			and (result :: Types.ActivityState).modeId == incoming.modeId
			and (result :: Types.ActivityState).variantId == incoming.variantId
			and (result :: Types.ActivityState).result == incoming.result
		result = incoming
		ActivityController.Changed:Fire()
		if wasLive or not same then
			ActivityController.Finished:Fire(incoming)
		end
		return
	end
	if incoming then
		local key = incoming.modeId .. "/" .. tostring(incoming.variantId) .. "/" .. tostring(incoming.startedAt)
		if key ~= hintKey then
			hintKey = key
			table.clear(hinted)
			result = nil
		end
	end
	state = incoming
	ActivityController.Changed:Fire()
end

-- The live run, or nil in Free Patrol. Read-only.
function ActivityController.getState(): Types.ActivityState?
	return state
end

-- The last finished run (results), or nil. Read-only.
function ActivityController.getResult(): Types.ActivityState?
	return result
end

-- Forgets the last results (the card was dismissed).
function ActivityController.clearResult()
	if result then
		result = nil
		ActivityController.Changed:Fire()
	end
end

-- All-time personal bests by board id ("timeattack.beltway_sprint" -> seconds).
function ActivityController.getBests(): { [string]: number }
	return bests
end

-- Personal best of a mode / variant, or nil.
function ActivityController.bestFor(modeId: string, variantId: string?): number?
	local mode = Activities.get(modeId)
	if not mode then
		return nil
	end
	local boardId = Activities.boardId(mode, Activities.variant(mode, variantId))
	return if boardId then bests[boardId] else nil
end

-- Asks the server to start a mode. Yields. Returns ok, errorCode.
function ActivityController.start(modeId: string, variantId: string?): (boolean, string?)
	local ok, accepted, code = Net.call("StartActivity", modeId, variantId)
	if not ok then
		return false, "no_response"
	end
	return accepted == true, code
end

-- Leaves the current activity (back to Free Patrol). Does not yield.
function ActivityController.leave()
	Net.fire("LeaveActivity")
end

-- Reads a leaderboard. Yields. Returns ok, entries, own position.
function ActivityController.fetchBoard(boardId: string): (boolean, { Types.LeaderboardEntry }?, number?)
	local ok, accepted, entries, ownRank = Net.call("GetLeaderboard", boardId)
	if not ok or accepted ~= true then
		return false, nil, nil
	end
	return true, entries, ownRank
end

-- Seconds until GO while counting down, else nil.
function ActivityController.countdown(): number?
	local current = state
	if not current or current.phase ~= "countdown" then
		return nil
	end
	return math.max(0, current.startedAt - now())
end

-- Seconds left on a timed run, else nil.
function ActivityController.secondsLeft(): number?
	local current = state
	if not current or not current.endsAt then
		return nil
	end
	return math.max(0, current.endsAt - now())
end

-- Seconds since GO (0 during the countdown), or nil without a run.
function ActivityController.elapsed(): number?
	local current = state
	if not current then
		return nil
	end
	return math.max(0, now() - current.startedAt)
end

-- The next objective point (gate or marker) and its distance from the car.
function ActivityController.nextCheckpoint(): (Vector3?, number?)
	local current = state
	if not current then
		return nil, nil
	end
	local point: Vector3? = current.target
	local list = current.checkpoints
	local index = current.nextCheckpoint
	if list and index and list[index] then
		point = list[index]
	end
	if not point then
		return nil, nil
	end
	local model = VehicleController.getModel()
	if not model then
		return point, nil
	end
	return point, (model:GetPivot().Position - point).Magnitude
end

-- Sends the gate hint when the car is inside the next gate. Per frame; does not yield.
function ActivityController.update(_dt: number)
	local current = state
	if not current or current.phase ~= "running" then
		return
	end
	local list = current.checkpoints
	local index = current.nextCheckpoint
	if not list or not index or hinted[index] or not list[index] then
		return
	end
	local _, distance = ActivityController.nextCheckpoint()
	if distance and distance <= Activities.TimeAttack.gateRadius then
		hinted[index] = true
		Net.fire("ActivityCheckpoint", index)
	end
end

function ActivityController.Init(_self: any)
	Net.on("ActivityState", onState)
end

function ActivityController.Start(_self: any)
	RunService.Heartbeat:Connect(ActivityController.update)
end

return ActivityController
