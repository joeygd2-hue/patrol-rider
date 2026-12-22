--!strict
--[[
	TutorialScript — the guided first shift as a pure state machine
	(GAME_DESIGN §1 pillar 2: in a pursuit within 60 seconds of a first join).

		drive    reach the marker ahead of headquarters
		lights   light stage >= 2 (Code 2 / Code 3)       -> a speeder is placed ahead
		radar    a SERVER-verified radar lock on the speeder -> the scripted stop is set up
		stop     the stop is initiated (auto when close behind with lights, or the button)
		pursuit  the suspect flees (first stops always flee; scripted: forced)
		arrest   the arrest closes the incident            -> graduation

	The service feeds facts it observed itself (pose, light stage, the radar
	evidence record, the incident record) to `observe`, which returns the
	actions to carry out ("spawn_speeder", "create_incident", "retry", "finish")
	and the steps completed this tick (for ProgressService.advanceTutorial).
	Nothing here trusts the client; TutorialStep reports are only hints.
]]

local Activities = require(script.Parent.Parent.Config.Activities)

local TutorialScript = {}

TutorialScript.STEPS = { "drive", "lights", "radar", "stop", "pursuit", "arrest" }

export type StepText = { title: string, body: string, hint: string, action: string? }

-- On-screen text per step (client and server agree on it). `action` is the
-- InputController action whose binding the card shows.
TutorialScript.TEXT = {
	drive = {
		title = "Drive to the marker",
		body = "Follow the blue gate up Meridian Avenue, under the headquarters arch.",
		hint = "Throttle with W / RT or the right pedal; steer with A D / the left stick / the steering pad.",
		action = nil,
	},
	lights = {
		title = "Lights on",
		body = "Switch your emergency lights on.",
		hint = "Press the lights button twice for full Code 3.",
		action = "LightsUp",
	},
	radar = {
		title = "Lock the speeder",
		body = "A speeder is ahead of you. Get it in your front radar beam and lock it.",
		hint = "The radar locks fast movers by itself; you can lock the target manually too.",
		action = "RadarLock",
	},
	stop = {
		title = "Pull it over",
		body = "Close in behind the speeder with your lights on to start the stop.",
		hint = "Stay in the same lane, within a few car lengths. The stop starts by itself, or use the stop button.",
		action = "Secure",
	},
	pursuit = {
		title = "It's running!",
		body = "The driver is fleeing. Stay close behind it.",
		hint = "Close, clean driving drains the suspect's Resolve. Never ram: contact never helps.",
		action = nil,
	},
	arrest = {
		title = "Make the arrest",
		body = "Keep the pressure on until the suspect gives up, then secure the arrest.",
		hint = "When Arrest Progress fills and the suspect stops, secure the arrest.",
		action = "Secure",
	},
} :: { [string]: StepText }

export type Facts = {
	position: Vector3?, -- server-observed car position
	lightStage: number,
	lockCarId: number?, -- the radar evidence record (RadarService.getLock)
	lockTime: number?,
	speederExists: boolean, -- the speeder car is still in the simulation
	incidentMode: string?, -- "call" | "stop" | "pursuit" of the tutorial incident
	incidentClosed: boolean,
	incidentOutcome: string?, -- PursuitLogic outcome once closed ("arrested" ...)
}

export type Machine = {
	stepIndex: number, -- index into STEPS of the step being worked on (> #STEPS: done)
	stepStartedAt: number,
	startedAt: number,
	marker: Vector3,
	speederId: number?,
	incidentId: number?,
	spawnRetryAt: number?, -- next attempt to place a speeder
	retryAt: number?, -- a new runner after an escape
	pursuitAt: number?, -- server time the pursuit started (the 60 s measure)
	finished: boolean,
	escapes: number,
}

-- "spawn_speeder" | "create_incident" | "retry" | "finish"
export type Action = string

-- A new first shift starting at `now` with the drive marker at `marker`.
function TutorialScript.new(now: number, marker: Vector3): Machine
	return {
		stepIndex = 1,
		stepStartedAt = now,
		startedAt = now,
		marker = marker,
		speederId = nil,
		incidentId = nil,
		spawnRetryAt = nil,
		retryAt = nil,
		pursuitAt = nil,
		finished = false,
		escapes = 0,
	}
end

-- Id of the step being worked on, or "done".
function TutorialScript.step(machine: Machine): string
	return TutorialScript.STEPS[machine.stepIndex] or "done"
end

-- True once `step` has been completed in this run (validator for client reports).
function TutorialScript.completed(machine: Machine, step: string): boolean
	local index = table.find(TutorialScript.STEPS, step)
	return index ~= nil and index < machine.stepIndex
end

-- Seconds spent on the current step.
function TutorialScript.stepAge(machine: Machine, now: number): number
	return now - machine.stepStartedAt
end

local function complete(machine: Machine, now: number, done: { string })
	table.insert(done, TutorialScript.STEPS[machine.stepIndex])
	machine.stepIndex += 1
	machine.stepStartedAt = now
end

-- Records that the speeder was placed (nil: try again shortly).
function TutorialScript.speederPlaced(machine: Machine, carId: number?, now: number)
	machine.speederId = carId
	machine.spawnRetryAt = if carId then nil else now + 2
end

-- Records the tutorial incident (nil: back to placing a speeder).
function TutorialScript.incidentCreated(machine: Machine, incidentId: number?, now: number)
	machine.incidentId = incidentId
	if not incidentId and machine.stepIndex <= 4 then
		machine.speederId = nil
		machine.spawnRetryAt = now + 2
	end
end

-- One tick: returns the actions to carry out and the steps completed now.
function TutorialScript.observe(machine: Machine, facts: Facts, now: number): ({ Action }, { string })
	local actions: { Action } = {}
	local done: { string } = {}
	if machine.finished then
		return actions, done
	end
	local tuning = Activities.Tutorial
	local step = TutorialScript.step(machine)

	if step == "drive" then
		local position = facts.position
		if position and (position - machine.marker).Magnitude <= tuning.markerRadius then
			complete(machine, now, done)
			step = TutorialScript.step(machine)
		end
	end
	if step == "lights" and facts.lightStage >= tuning.lightStage then
		complete(machine, now, done)
		table.insert(actions, "spawn_speeder")
		return actions, done
	end
	if step == "radar" then
		if machine.speederId == nil or not facts.speederExists then
			if machine.spawnRetryAt == nil or now >= machine.spawnRetryAt then
				machine.speederId = nil
				machine.spawnRetryAt = now + 2
				table.insert(actions, "spawn_speeder")
			end
		elseif
			facts.lockCarId == machine.speederId and (facts.lockTime or -math.huge) >= machine.stepStartedAt - 0.5
		then
			complete(machine, now, done)
			table.insert(actions, "create_incident")
		end
		return actions, done
	end
	if step == "stop" then
		if machine.incidentId == nil then
			return actions, done
		end
		if facts.incidentClosed then
			-- the suspect vanished before the stop: start over with a new speeder
			machine.stepIndex = 3
			machine.stepStartedAt = now
			machine.incidentId = nil
			machine.speederId = nil
			table.insert(actions, "spawn_speeder")
			return actions, done
		end
		local mode = facts.incidentMode
		if mode == "stop" or mode == "pursuit" then
			complete(machine, now, done)
			step = TutorialScript.step(machine)
		end
	end
	if step == "pursuit" and facts.incidentMode == "pursuit" and not facts.incidentClosed then
		complete(machine, now, done)
		machine.pursuitAt = machine.pursuitAt or now
		return actions, done
	end
	if step == "pursuit" or step == "arrest" then
		if machine.retryAt then
			if now >= machine.retryAt then
				machine.retryAt = nil
				table.insert(actions, "retry")
			end
			return actions, done
		end
		if facts.incidentClosed then
			if step == "arrest" and facts.incidentOutcome == "arrested" then
				complete(machine, now, done)
				machine.finished = true
				table.insert(actions, "finish")
			else
				-- escaped (or a complying driver / cancelled): a forgiving retry
				machine.escapes += 1
				machine.incidentId = nil
				machine.retryAt = now + tuning.retrySeconds
			end
		end
	end
	return actions, done
end

-- Records the retry runner (already fleeing): the shift continues at the
-- arrest step. Returns the steps this completed ("pursuit" when the first
-- driver never ran).
function TutorialScript.retried(machine: Machine, incidentId: number?, now: number): { string }
	local done: { string } = {}
	machine.incidentId = incidentId
	if not incidentId then
		machine.retryAt = now + 2
	elseif machine.stepIndex < 6 then
		while machine.stepIndex < 6 do
			complete(machine, now, done)
		end
		machine.pursuitAt = machine.pursuitAt or now
	end
	return done
end

return TutorialScript
