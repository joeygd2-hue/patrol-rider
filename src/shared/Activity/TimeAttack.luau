--!strict
--[[
	TimeAttack — checkpoint runs validated against the server-observed pose.

	  * Gates are taken strictly in order: only the next gate counts, so a
	    skipped gate has to be driven back to (a later gate never counts first).
	  * A gate is reached when the segment between two consecutive server
	    samples passes within `gateRadius` of its centre; the crossing time is
	    interpolated along that segment, so splits are not quantised to the
	    10 Hz tick. A client ActivityCheckpoint hint only makes the server
	    check the current pose at once (with `clientSlack` extra radius).
	  * Impossible splits are rejected: the straight-line distance between
	    gates (a lower bound on the road distance) faster than the car's top
	    speed x `speedSlack` ends the run as "rejected".
	  * A car more than Activities.FalseStartDistance from the start at GO is a
	    false start.

	Pure machine (new / observe / hint / falseStart / stats) plus the driver.
	Gates exist only as client-side visuals (ActivityUiController).
]]

local Activities = require(script.Parent.Parent.Config.Activities)
local ActivityCore = require(script.Parent.ActivityCore)
local Drivers = require(script.Parent.Drivers)
local Routes = require(script.Parent.Routes)

local TimeAttack = {}

export type Machine = {
	gates: { Vector3 },
	nextGate: number,
	splits: { number }, -- seconds since GO at each gate
	lastPosition: Vector3?,
	lastTime: number?,
	topSpeed: number, -- studs/s, the car's catalog top speed
	par: number,
	rejected: string?,
}

-- A run over `gates` in a car with `topSpeed` (studs/s).
function TimeAttack.new(gates: { Vector3 }, topSpeed: number, par: number): Machine
	return {
		gates = gates,
		nextGate = 1,
		splits = {},
		lastPosition = nil,
		lastTime = nil,
		topSpeed = topSpeed,
		par = par,
		rejected = nil,
	}
end

-- Closest approach of segment a->b to point p: (distance, parameter 0..1). Flat (XZ).
local function closest(a: Vector3, b: Vector3, p: Vector3): (number, number)
	local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local ap = Vector3.new(p.X - a.X, 0, p.Z - a.Z)
	local lengthSquared = ab:Dot(ab)
	local u = if lengthSquared > 1e-9 then math.clamp(ap:Dot(ab) / lengthSquared, 0, 1) else 0
	local nearest = Vector3.new(a.X + ab.X * u, 0, a.Z + ab.Z * u)
	return (Vector3.new(p.X, 0, p.Z) - nearest).Magnitude, u
end

local function reach(machine: Machine, split: number, start: Vector3?): string
	local index = machine.nextGate
	local previousSplit = machine.splits[index - 1] or 0
	local from = if index > 1 then machine.gates[index - 1] else start
	if from then
		local straight = Vector3.new(machine.gates[index].X - from.X, 0, machine.gates[index].Z - from.Z).Magnitude
		local seconds = math.max(split - previousSplit, 1e-3)
		if straight / seconds > machine.topSpeed * Activities.TimeAttack.speedSlack then
			machine.rejected = "impossible_split"
			return "rejected"
		end
	end
	machine.splits[index] = split
	machine.nextGate += 1
	if machine.nextGate > #machine.gates then
		return "finish"
	end
	return "gate"
end

-- One server sample of the car (position at server time `now`; GO was at
-- `startedAt`; `start` = where the run started, for the first split check).
-- Returns "gate" | "finish" | "rejected" | nil.
function TimeAttack.observe(
	machine: Machine,
	position: Vector3,
	now: number,
	startedAt: number,
	start: Vector3?
): string?
	if machine.rejected or machine.nextGate > #machine.gates then
		return nil
	end
	local from = machine.lastPosition or position
	local fromTime = machine.lastTime or now
	machine.lastPosition = position
	machine.lastTime = now
	local gate = machine.gates[machine.nextGate]
	local distance, u = closest(from, position, gate)
	if distance > Activities.TimeAttack.gateRadius then
		return nil
	end
	local crossing = fromTime + (now - fromTime) * u
	return reach(machine, math.max(0, crossing - startedAt), start)
end

-- A client's report that it reached gate `index`: checked against the
-- server's current pose with a little extra radius. Same results as observe.
function TimeAttack.hint(
	machine: Machine,
	index: number,
	position: Vector3,
	now: number,
	startedAt: number,
	start: Vector3?
): string?
	if machine.rejected or index ~= machine.nextGate or index > #machine.gates then
		return nil
	end
	local gate = machine.gates[index]
	local flat = Vector3.new(position.X - gate.X, 0, position.Z - gate.Z).Magnitude
	if flat > Activities.TimeAttack.gateRadius + Activities.TimeAttack.clientSlack then
		return nil
	end
	machine.lastPosition = position
	machine.lastTime = now
	return reach(machine, math.max(0, now - startedAt), start)
end

-- True when the car left the start before GO.
function TimeAttack.falseStart(start: Vector3?, position: Vector3?): boolean
	if not start or not position then
		return false
	end
	return Vector3.new(position.X - start.X, 0, position.Z - start.Z).Magnitude > Activities.FalseStartDistance
end

local function clock(seconds: number): string
	local tenths = math.floor(seconds * 10 + 0.5)
	return string.format("%d:%02d.%d", tenths // 600, (tenths // 10) % 60, tenths % 10)
end

-- Results card lines: time, par, the splits (up to four).
function TimeAttack.stats(machine: Machine): { { label: string, value: string } }
	local out: { { label: string, value: string } } = {}
	local count = #machine.splits
	if count > 0 then
		table.insert(out, { label = "Time", value = clock(machine.splits[count]) })
	end
	table.insert(out, { label = "S time", value = clock(machine.par) })
	local first = math.max(1, count - 3)
	for index = first, math.min(count, first + 3) do
		table.insert(out, { label = string.format("Gate %d", index), value = clock(machine.splits[index]) })
	end
	return out
end

-- The driver ActivityService runs for "timeattack".
function TimeAttack.driver(): Drivers.Driver
	local function apply(player: Player, run: ActivityCore.Run, result: string?, deps: Drivers.Deps)
		local machine = run.machine :: Machine
		if result == "gate" then
			run.nextCheckpoint = machine.nextGate
			run.progress = machine.nextGate - 1
			run.dirty = true
		elseif result == "finish" then
			run.progress = #machine.gates
			local time = machine.splits[#machine.splits]
			deps.complete(
				player,
				{ result = "completed", value = time, par = machine.par, stats = TimeAttack.stats(machine) }
			)
		elseif result == "rejected" then
			deps.complete(player, { result = "rejected", stats = { { label = "Reason", value = "Impossible split" } } })
		end
	end
	return {
		begin = function(player: Player, run: ActivityCore.Run, deps: Drivers.Deps): (boolean, string?)
			local graph = deps.graph()
			local route = Routes.forVariant(graph, graph.plan, run.variant)
			if not route then
				return false, "no_route"
			end
			local tuning = Activities.TimeAttack
			run.machine = TimeAttack.new(route.gates, deps.getTopSpeed(player), route.par)
			run.checkpoints = route.gates
			run.nextCheckpoint = 1
			run.goal = #route.gates
			run.endsAt = run.startedAt + route.par * tuning.limitFactor + tuning.limitPad
			run.objective = string.format("%d gates  ·  S under %d s", #route.gates, math.floor(route.par))
			return true, nil
		end,
		tick = function(
			player: Player,
			run: ActivityCore.Run,
			_dt: number,
			now: number,
			event: string?,
			deps: Drivers.Deps
		)
			local cframe = deps.getPose(player)
			if event == "go" and TimeAttack.falseStart(run.startPosition, if cframe then cframe.Position else nil) then
				deps.complete(player, { result = "false_start" })
				return
			end
			if run.phase ~= "running" or not cframe then
				return
			end
			apply(
				player,
				run,
				TimeAttack.observe(run.machine, cframe.Position, now, run.startedAt, run.startPosition),
				deps
			)
		end,
		stop = function(_player: Player, _run: ActivityCore.Run, _reason: string, _deps: Drivers.Deps) end,
		checkpoint = function(player: Player, run: ActivityCore.Run, index: number, deps: Drivers.Deps)
			local cframe = deps.getPose(player)
			if run.phase ~= "running" or not cframe then
				return
			end
			apply(
				player,
				run,
				TimeAttack.hint(run.machine, index, cframe.Position, deps.now(), run.startedAt, run.startPosition),
				deps
			)
		end,
	}
end

return TimeAttack
