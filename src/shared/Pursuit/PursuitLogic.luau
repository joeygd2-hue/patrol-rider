--!strict
--[[
	PursuitLogic — the incident / stop / pursuit state machine
	(GAME_DESIGN §2.2–2.3, research/02 §4.5–4.6). Pure and deterministic: no
	Instances, no services, explicit `dt`, randomness only through the
	injected Core/Rng. The server (IncidentService) feeds it observations it
	measured itself and turns the returned events into TrafficService calls,
	remotes and radio lines.

		local state = PursuitLogic.new({ difficulty = 2, topSpeed = 230, rng = Rng.new(7) })
		PursuitLogic.respond(state, userId)                        -- Reported -> Responding
		local result = PursuitLogic.initiate(state, userId, { odds = 0.55 })   -- "comply" | "flee"
		local events = PursuitLogic.step(state, 0.1, suspect, observations)

	Phases (Types.IncidentPhase)
		Reported -> Responding -> [initiate]
		   comply: Stopping (mode "stop") -> Resolved (warning / citation) | Failed (abandoned)
		   flee:   Pursuit -> Escalated (L3+) -> Stopping (yielded) -> Resolved (arrested)
		                                      \-> Failed (escaped)

	Event kinds
		phase(phase)  pursuit_started(level)  level(level)  asset(asset)
		first_contact(officer)  on_scene(officer)
		visual_grace  visual_lost(position)  visual_regained(value 1 = announce)  escaped
		resolve_step(value)  resolve_recover(value)  arrest_open  stopping  bolted
		secure_started  arrested
		pulse_lock(officer)  pulse_broken(officer)  pulse_hit(officer)  dart_hit(officer)  boost(officer)
		contact(officer, label)  toast(officer, label, credits, xp, value = combo)
		update                       -- time for a direction / speed radio update
		stop_complied  stop_ready(officer)  stop_fled  stop_done(officer, label)  stop_abandoned
		cancelled
		move(label, value = side)  move_beaten(officer, label)  move_won(label)  slip(value = side)
		swiped(officer)              -- the suspect hit the officer: nobody's fault
	asset values: ai_unit_enroute ai_unit air_enroute air air_hold air_reacquire
		roadblock_set roadblock_hit strip_set strip_hit

	Contact never helps: PursuitLogic.contact only removes pressure, clean
	score, combo and focus from the officer who made it.
]]

local PursuitConfig = require(script.Parent.Parent.Config.PursuitConfig)
local Rng = require(script.Parent.Parent.Core.Rng)
local Types = require(script.Parent.Parent.Types)
local PursuitAssets = require(script.Parent.PursuitAssets)
local PursuitPressure = require(script.Parent.PursuitPressure)
local PursuitTypes = require(script.Parent.PursuitTypes)
local PursuitVisual = require(script.Parent.PursuitVisual)
local SuspectDriver = require(script.Parent.SuspectDriver)

type State = PursuitTypes.State
type Officer = PursuitTypes.Officer
type Event = PursuitTypes.Event
type Suspect = PursuitTypes.Suspect
type Observation = PursuitTypes.Observation

export type Params = {
	difficulty: number, -- 1..5
	topSpeed: number, -- flee top speed, studs/s
	rng: Rng.Rng,
	stopFleeChance: number?, -- chance a complying driver changes their mind
	style: string?, -- the suspect's temperament (SuspectDriver.pickStyle)
	config: PursuitTypes.Config?,
}

export type InitiateOptions = {
	odds: number?, -- chance to comply, 0..1
	forceFlee: boolean?,
	forceComply: boolean?,
	startLevel: number?,
}

local PursuitLogic = {}

local NO_ROAD: PursuitTypes.Road = {
	highway = true,
	left = false,
	right = false,
	leftClear = false,
	rightClear = false,
	exitIn = nil,
	exitCuts = 0,
}

--------------------------------------------------------------------------
-- Construction and membership
--------------------------------------------------------------------------

-- A new incident in phase "Reported" with nobody attached.
function PursuitLogic.new(params: Params): State
	local config = params.config or PursuitConfig
	local state: State = {
		config = config,
		rng = params.rng,
		difficulty = math.clamp(math.floor(params.difficulty), 1, #config.Resolve.drainByDifficulty),
		topSpeed = params.topSpeed,
		stopFleeChance = params.stopFleeChance or 0,
		phase = "Reported",
		mode = "call",
		outcome = nil,
		elapsed = 0,
		pursuitTime = 0,
		suspectSpeed = 0,
		resolve = config.Resolve.max,
		lowest = config.Resolve.max,
		worn = 0,
		apart = 0,
		stepIndex = 0,
		speedFactor = 1,
		arrestOpen = false,
		arrestProgress = 0,
		confirm = 0,
		positionHeld = 0,
		alone = 0,
		secureStarted = false,
		level = 1,
		peakLevel = 1,
		levelUps = 0,
		lastLevelAt = 0,
		escalate = false,
		assets = PursuitAssets.new(),
		effects = { cutLeft = 0, cutFactor = 1, slowLeft = 0, slowFactor = 1, lasting = 1 },
		driver = SuspectDriver.new(params.style or "runner"),
		visual = "solid",
		graceLeft = 0,
		searchLeft = 0,
		searchElapsed = 0,
		airSearch = false,
		lastKnown = nil,
		dartLeft = 0,
		visualLosses = 0,
		updateTimer = 0,
		teamPressure = 0,
		unitsInContact = 0,
		unitsInRadius = 0,
		officers = {},
		order = {},
		stop = nil,
	}
	return state
end

-- True until the incident is Resolved or Failed.
function PursuitLogic.isActive(state: State): boolean
	return state.phase ~= "Resolved" and state.phase ~= "Failed"
end

-- True while the suspect is fleeing (bars, levels and visual are live).
function PursuitLogic.isFleeing(state: State): boolean
	return state.mode == "pursuit" and (state.phase == "Pursuit" or state.phase == "Escalated")
end

-- Adds an officer (or re-attaches one that left; their record is kept).
function PursuitLogic.attach(state: State, officerId: number): Officer
	local officer = state.officers[officerId]
	if officer then
		officer.attached = true
		return officer
	end
	local created: Officer = {
		id = officerId,
		attached = true,
		joinedAt = state.elapsed,
		observed = false,
		distance = math.huge,
		along = 0,
		lateral = 0,
		relativeSpeed = 0,
		speed = 0,
		lineOfSight = false,
		hasVisual = false,
		weight = 0,
		inRadius = false,
		onScene = false,
		firstContact = false,
		lockout = 0,
		cleanScore = 1,
		contacts = 0,
		worldHits = 0,
		combo = 0,
		bestCombo = 0,
		passes = 0,
		multiplier = 1,
		focus = 0,
		boostLeft = 0,
		pulseState = "ready",
		pulseLock = 0,
		pulseCooldown = 0,
		pulseCooldownTotal = 1,
		dartUsed = false,
		secure = false,
		contribution = 0,
		pressureTime = 0,
	}
	state.officers[officerId] = created
	table.insert(state.order, officerId)
	return created
end

-- Detaches an officer. Their record stays (credit is not transferred).
function PursuitLogic.detach(state: State, officerId: number)
	local officer = state.officers[officerId]
	if officer then
		officer.attached = false
		officer.observed = false
		officer.hasVisual = false
		officer.weight = 0
		officer.inRadius = false
		officer.secure = false
		officer.boostLeft = 0
		if officer.pulseState == "locking" then
			officer.pulseState = "ready"
			officer.pulseLock = 0
		end
	end
end

-- Number of officers currently attached.
function PursuitLogic.attachedCount(state: State): number
	local count = 0
	for _, officer in state.officers do
		if officer.attached then
			count += 1
		end
	end
	return count
end

--------------------------------------------------------------------------
-- Transitions driven by the service
--------------------------------------------------------------------------

local function setPhase(state: State, phase: Types.IncidentPhase, events: { Event })
	if state.phase ~= phase then
		state.phase = phase
		table.insert(events, { kind = "phase", phase = phase })
	end
end

local function beginPursuit(state: State, startLevel: number?, events: { Event })
	local config = state.config
	local levelCount = #config.Levels.times
	state.mode = "pursuit"
	state.stop = nil
	state.pursuitTime = 0
	state.resolve = config.Resolve.max
	state.stepIndex = 0
	state.arrestOpen = false
	state.arrestProgress = 0
	state.level = math.clamp(math.floor(startLevel or 1), 1, levelCount)
	state.peakLevel = state.level
	state.levelUps = 0
	state.lastLevelAt = 0
	state.visual = "solid"
	state.updateTimer = config.Visual.updateInterval
	table.insert(events, { kind = "pursuit_started", level = state.level })
	setPhase(state, if state.level >= config.Levels.escalatedFrom then "Escalated" else "Pursuit", events)
	for level = 2, state.level do
		PursuitAssets.schedule(state, level, 0, events)
	end
	state.speedFactor = PursuitAssets.speedFactor(state)
end

-- An officer accepts the call: attaches and moves Reported -> Responding.
function PursuitLogic.respond(state: State, officerId: number): { Event }
	local events: { Event } = {}
	if not PursuitLogic.isActive(state) then
		return events
	end
	PursuitLogic.attach(state, officerId)
	if state.phase == "Reported" then
		setPhase(state, "Responding", events)
	end
	return events
end

-- A stop is initiated on the suspect: rolls compliance. Returns "comply",
-- "flee", or nil when the incident is past that point.
function PursuitLogic.initiate(state: State, officerId: number, options: InitiateOptions?): (string?, { Event })
	local events: { Event } = {}
	if state.mode ~= "call" or not PursuitLogic.isActive(state) then
		return nil, events
	end
	local opts: InitiateOptions = options or {}
	PursuitLogic.attach(state, officerId)
	-- Always consume the roll so the stream does not depend on the options.
	local roll = state.rng:NextNumber()
	local comply = roll < (opts.odds or 0)
	if opts.forceFlee then
		comply = false
	elseif opts.forceComply then
		comply = true
	end
	if comply then
		local stop = state.config.Stop
		local fleeRoll = state.rng:NextNumber()
		local fleeDelay = state.rng:Range(1.5, 4)
		state.mode = "stop"
		state.stop = {
			ready = false,
			readyTime = 0,
			heldTime = 0,
			timeLeft = stop.timeout,
			awayTime = 0,
			fleeAt = if fleeRoll < state.stopFleeChance and not opts.forceComply then fleeDelay else nil,
		}
		state.speedFactor = 0
		table.insert(events, { kind = "stop_complied", officer = officerId })
		setPhase(state, "Stopping", events)
		return "comply", events
	end
	beginPursuit(state, opts.startLevel, events)
	return "flee", events
end

-- Starts the pursuit without a compliance roll (suspects that are already
-- fleeing, scripted scenarios). No-op unless the incident is still a call.
function PursuitLogic.engage(state: State, officerId: number?, startLevel: number?): { Event }
	local events: { Event } = {}
	if state.mode ~= "call" or not PursuitLogic.isActive(state) then
		return events
	end
	if officerId then
		PursuitLogic.attach(state, officerId)
	end
	beginPursuit(state, startLevel, events)
	return events
end

-- Asks for the next pursuit level now (it still honours Levels.minGap).
function PursuitLogic.escalate(state: State)
	if PursuitLogic.isFleeing(state) then
		state.escalate = true
	end
end

-- Ends the incident without an outcome for anybody (suspect vanished, call lapsed).
function PursuitLogic.cancel(state: State): { Event }
	local events: { Event } = {}
	if PursuitLogic.isActive(state) then
		state.outcome = "cancelled"
		table.insert(events, { kind = "cancelled" })
		setPhase(state, "Failed", events)
	end
	return events
end

--------------------------------------------------------------------------
-- Officer actions
--------------------------------------------------------------------------

local function breakLock(state: State, officer: Officer, events: { Event })
	if officer.pulseState == "locking" then
		local pulse = state.config.Gadgets.pulse
		officer.pulseState = "cooldown"
		officer.pulseLock = 0
		officer.pulseCooldown = pulse.breakCooldown
		officer.pulseCooldownTotal = pulse.breakCooldown
		table.insert(events, { kind = "pulse_broken", officer = officer.id })
	end
end

-- Pulse Disabler: starts the lock. Needs line of sight inside range and a ready gadget.
function PursuitLogic.pulse(state: State, officerId: number): (boolean, { Event })
	local events: { Event } = {}
	local officer = state.officers[officerId]
	local pulse = state.config.Gadgets.pulse
	if
		not officer
		or not officer.attached
		or not PursuitLogic.isFleeing(state)
		or officer.pulseState ~= "ready"
		or not officer.observed
		or not officer.lineOfSight
		or officer.distance > pulse.range
	then
		return false, events
	end
	officer.pulseState = "locking"
	officer.pulseLock = 0
	table.insert(events, { kind = "pulse_lock", officer = officerId })
	return true, events
end

-- Tracker Dart: one per officer per pursuit, fired from close behind.
function PursuitLogic.dart(state: State, officerId: number): (boolean, { Event })
	local events: { Event } = {}
	local officer = state.officers[officerId]
	local dart = state.config.Gadgets.dart
	if
		not officer
		or not officer.attached
		or not PursuitLogic.isFleeing(state)
		or officer.dartUsed
		or not officer.observed
		or not officer.lineOfSight
		or officer.distance > dart.range
		or officer.along <= 0
	then
		return false, events
	end
	officer.dartUsed = true
	officer.contribution += 5
	state.dartLeft = math.max(state.dartLeft, dart.duration)
	table.insert(events, { kind = "dart_hit", officer = officerId, value = dart.duration })
	return true, events
end

-- Spends Focus on a boost window.
function PursuitLogic.boost(state: State, officerId: number): (boolean, { Event })
	local events: { Event } = {}
	local officer = state.officers[officerId]
	local focus = state.config.Focus
	if
		not officer
		or not officer.attached
		or state.mode ~= "pursuit"
		or not PursuitLogic.isActive(state)
		or officer.boostLeft > 0
		or officer.focus < focus.boostCost
	then
		return false, events
	end
	officer.focus -= focus.boostCost
	officer.boostLeft = focus.boostSeconds
	table.insert(events, { kind = "boost", officer = officerId, value = focus.boostSeconds })
	return true, events
end

-- Asks to secure a yielded suspect; the standstill confirm then runs while
-- the officer stays in the radius. False unless the suspect has yielded.
function PursuitLogic.secure(state: State, officerId: number): boolean
	local officer = state.officers[officerId]
	if not officer or not officer.attached or state.mode ~= "pursuit" or state.phase ~= "Stopping" then
		return false
	end
	officer.secure = true
	return true
end

-- Concludes a traffic stop with "warning" or "citation". The officer must
-- be standing behind the stopped car.
function PursuitLogic.concludeStop(state: State, officerId: number, choice: string): (boolean, { Event })
	local events: { Event } = {}
	local officer = state.officers[officerId]
	local stop = state.stop
	if
		not officer
		or not officer.attached
		or state.mode ~= "stop"
		or state.phase ~= "Stopping"
		or not stop
		or not stop.ready
		or not officer.inRadius
		or (choice ~= "warning" and choice ~= "citation")
	then
		return false, events
	end
	state.outcome = if choice == "warning" then "warning" else "citation"
	table.insert(events, { kind = "stop_done", officer = officerId, label = choice })
	setPhase(state, "Resolved", events)
	return true, events
end

-- A collision involving this officer ("suspect" | "traffic" | "world").
-- It only ever costs them.
function PursuitLogic.contact(state: State, officerId: number, kind: string): { Event }
	local events: { Event } = {}
	local officer = state.officers[officerId]
	if not officer or not officer.attached or state.mode ~= "pursuit" or not PursuitLogic.isActive(state) then
		return events
	end
	local config = state.config
	local driver = state.driver
	if kind == "suspect" and driver.move == "swipe" and driver.stage ~= "tell" then
		-- the suspect came over: that costs the officer nothing
		table.insert(events, { kind = "swiped", officer = officerId })
		return events
	end
	if kind == "world" then
		officer.worldHits += 1
		officer.cleanScore = math.max(0, officer.cleanScore - config.Clean.worldPenalty)
	else
		officer.contacts += 1
		officer.cleanScore = 0
	end
	officer.combo = 0
	officer.multiplier = 1
	officer.lockout = config.Pressure.contactLockout
	officer.weight = 0
	officer.focus *= config.Focus.contactFactor
	officer.boostLeft = 0
	breakLock(state, officer, events)
	table.insert(events, { kind = "contact", officer = officerId, label = kind })
	return events
end

-- A clean close pass of a civilian ("close" | "precision"), detected by the service.
function PursuitLogic.pass(state: State, officerId: number, kind: string): { Event }
	local events: { Event } = {}
	local officer = state.officers[officerId]
	if not officer or not officer.attached or not PursuitLogic.isFleeing(state) then
		return events
	end
	local precision = state.config.Precision
	local focus = state.config.Focus
	local def = if kind == "precision" then precision.precision else precision.close
	officer.combo += 1
	officer.bestCombo = math.max(officer.bestCombo, officer.combo)
	officer.passes += 1
	officer.multiplier = math.min(precision.multiplierCap, officer.multiplier + def.multiplier)
	officer.focus =
		math.min(1, officer.focus + (if kind == "precision" then focus.perPrecisionPass else focus.perClosePass))
	table.insert(events, {
		kind = "toast",
		officer = officerId,
		label = def.label,
		credits = def.credits,
		xp = def.xp,
		value = officer.combo,
	})
	return events
end

--------------------------------------------------------------------------
-- Step
--------------------------------------------------------------------------

local function applyObservations(state: State, observations: { Observation }, radius: number)
	local visualRange = state.config.Visual.range
	for _, officer in state.officers do
		officer.observed = false
		officer.hasVisual = false
		officer.lineOfSight = false
		officer.inRadius = false
		officer.weight = 0
	end
	for _, observation in observations do
		local officer = state.officers[observation.id]
		-- NaN never compares equal to itself: drop broken samples
		if officer and officer.attached and observation.distance == observation.distance then
			officer.observed = true
			officer.distance = observation.distance
			officer.along = observation.along
			officer.lateral = observation.lateral
			officer.relativeSpeed = observation.relativeSpeed
			officer.speed = observation.speed
			officer.lineOfSight = observation.lineOfSight
			officer.hasVisual = observation.lineOfSight and observation.distance <= visualRange
			officer.inRadius = observation.lineOfSight and observation.distance <= radius
		end
	end
end

local function stepOfficerTimers(state: State, dt: number, events: { Event })
	local pulse = state.config.Gadgets.pulse
	local fleeing = PursuitLogic.isFleeing(state)
	for _, officerId in state.order do
		local officer = state.officers[officerId]
		if officer.lockout > 0 then
			officer.lockout = math.max(0, officer.lockout - dt)
		end
		if officer.boostLeft > 0 then
			officer.boostLeft = math.max(0, officer.boostLeft - dt)
		end
		if officer.pulseState == "cooldown" then
			officer.pulseCooldown -= dt
			if officer.pulseCooldown <= 0 then
				officer.pulseCooldown = 0
				officer.pulseState = "ready"
			end
		elseif officer.pulseState == "locking" then
			local held = fleeing
				and officer.attached
				and officer.observed
				and officer.lineOfSight
				and officer.distance <= pulse.range
			if not held then
				breakLock(state, officer, events)
			else
				officer.pulseLock += dt
				if officer.pulseLock >= pulse.lockSeconds then
					officer.pulseState = "cooldown"
					officer.pulseLock = 0
					officer.pulseCooldown = pulse.cooldown
					officer.pulseCooldownTotal = pulse.cooldown
					officer.contribution += pulse.chunk
					state.resolve = math.max(0, state.resolve - pulse.chunk)
					state.worn += pulse.chunk
					state.effects.cutLeft = pulse.cutSeconds
					state.effects.cutFactor = pulse.cutFactor
					table.insert(events, { kind = "pulse_hit", officer = officerId })
				end
			end
		end
	end
end

local function updateResolveStep(state: State, events: { Event })
	local resolve = state.config.Resolve
	local fraction = state.resolve / resolve.max
	local index = 0
	for stepIndex, step in resolve.steps do
		if fraction < step.below then
			index = stepIndex
		end
	end
	if index > state.stepIndex then
		table.insert(events, { kind = "resolve_step", value = index })
	elseif index < state.stepIndex then
		table.insert(events, { kind = "resolve_recover", value = index })
	end
	state.stepIndex = index
end

local function stepPressure(state: State, dt: number, events: { Event })
	local config = state.config
	local entries: { PursuitPressure.Entry } = {}
	local aiNear = false
	local inRadius = 0
	for _, officerId in state.order do
		local officer = state.officers[officerId]
		if officer.attached and officer.observed then
			if officer.lockout <= 0 then
				officer.weight = PursuitPressure.weight(
					config,
					officer.along,
					officer.lateral,
					officer.relativeSpeed,
					officer.lineOfSight
				)
			end
			if officer.weight > 0 then
				table.insert(entries, { id = officerId, weight = officer.weight, share = 0 })
				if not officer.firstContact then
					officer.firstContact = true
					table.insert(events, { kind = "first_contact", officer = officerId })
				end
			end
			if officer.hasVisual then
				officer.contribution += config.Credit.visualPerSecond * dt
				if officer.distance <= config.Assets.aiUnit.nearRange then
					aiNear = true
				end
			end
			if officer.inRadius then
				inRadius += 1
			end
		end
	end
	state.unitsInContact = #entries
	state.unitsInRadius = inRadius
	if state.assets.aiUnit and aiNear then
		table.insert(entries, { id = 0, weight = config.Assets.aiUnit.weight, share = 0 })
	end

	local total = PursuitPressure.team(config, entries)
	state.teamPressure = total
	state.lowest = math.min(state.lowest, state.resolve)
	state.apart = if total > 0 then 0 else state.apart + dt
	local opening = SuspectDriver.pressureFactor(state.driver)
	if state.visual == "search" then
		state.resolve = math.min(config.Resolve.max, state.resolve + config.Resolve.regenPerSecond * dt)
	elseif total > 0 then
		local rate = config.Resolve.drainByDifficulty[state.difficulty] * opening
		local floor = config.Assets.resolveFloor * config.Resolve.max
		for _, entry in entries do
			local drain = rate * entry.share * dt
			local officer = state.officers[entry.id]
			if officer then
				state.resolve = math.max(0, state.resolve - drain)
				officer.contribution += drain
				officer.pressureTime += dt
				officer.focus = math.min(1, officer.focus + config.Focus.perSecond * entry.weight * dt)
			elseif state.unitsInContact > 0 then
				-- the AI unit backs up an officer who is pressing
				state.resolve = math.max(0, state.resolve - drain)
			else
				-- on its own it is a dispatch asset: it cannot finish the job
				state.resolve = math.max(state.resolve - drain, math.min(state.resolve, floor))
			end
		end
	elseif state.apart > config.Resolve.apartAfter and state.dartLeft <= 0 then
		-- left alone it recovers; a tracker on the car does not let it
		local ceiling = math.min(config.Resolve.max - state.worn, state.lowest + config.Resolve.apartMax)
		if state.resolve < ceiling then
			state.resolve = math.min(ceiling, state.resolve + config.Resolve.apartPerSecond * dt)
		end
	end
end

-- Returns true when the bar filled and the suspect yields.
local function stepArrest(state: State, dt: number, suspect: Suspect, events: { Event }): boolean
	local config = state.config
	local arrest = config.Arrest
	local fraction = state.resolve / config.Resolve.max
	if not state.arrestOpen and fraction < arrest.openBelow then
		state.arrestOpen = true
		table.insert(events, { kind = "arrest_open" })
	elseif state.arrestOpen and fraction > arrest.closeAbove then
		state.arrestOpen = false
	end

	local units = state.unitsInRadius
	if state.arrestOpen and units > 0 then
		local slowSpeed = math.max(arrest.slowSpeedMin, arrest.slowFraction * state.topSpeed)
		if suspect.speed <= slowSpeed then
			local factor = math.min(arrest.maxUnitFactor, 1 + arrest.extraUnitBonus * (units - 1))
			local gain = math.min(arrest.fillPerSecond * factor * dt, 1 - state.arrestProgress)
			state.arrestProgress += gain
			local credit = config.Credit.arrestPoints * gain / units
			for _, officer in state.officers do
				if officer.attached and officer.inRadius then
					officer.contribution += credit
				end
			end
		end
		-- a faster suspect only pauses the bar
	else
		state.arrestProgress = math.max(0, state.arrestProgress - arrest.decayPerSecond * dt)
	end
	return state.arrestProgress >= 1 - 1e-9
end

local function stepYielded(state: State, dt: number, suspect: Suspect, events: { Event })
	local arrest = state.config.Arrest
	local units = 0
	local asked = false
	for _, officer in state.officers do
		if officer.attached and officer.inRadius then
			units += 1
			asked = asked or officer.secure
		end
	end
	state.unitsInRadius = units
	state.unitsInContact = 0
	state.teamPressure = 0

	if units > 0 then
		state.alone = 0
	else
		state.alone += dt
	end
	local inPosition = units > 0 and suspect.speed <= arrest.standstillSpeed
	if inPosition then
		state.positionHeld += dt
	else
		state.positionHeld = 0
	end

	if inPosition and (asked or state.positionHeld >= arrest.autoSecureDelay) then
		if not state.secureStarted then
			state.secureStarted = true
			table.insert(events, { kind = "secure_started" })
		end
		state.confirm += dt
		if state.confirm >= arrest.confirmSeconds - 1e-9 then
			state.outcome = "arrested"
			state.arrestProgress = 1
			table.insert(events, { kind = "arrested" })
			setPhase(state, "Resolved", events)
		end
	else
		state.confirm = 0
		state.secureStarted = false
	end

	if state.phase == "Stopping" and state.alone >= arrest.boltSeconds then
		-- nobody came to secure the car: it drives off again
		state.alone = 0
		state.confirm = 0
		state.positionHeld = 0
		state.arrestProgress = arrest.boltProgress
		state.resolve = math.max(state.resolve, arrest.boltResolve)
		for _, officer in state.officers do
			officer.secure = false
		end
		table.insert(events, { kind = "bolted" })
		setPhase(state, if state.level >= state.config.Levels.escalatedFrom then "Escalated" else "Pursuit", events)
	end
end

local function stepPursuit(state: State, dt: number, suspect: Suspect, events: { Event })
	local config = state.config
	state.pursuitTime += dt
	stepOfficerTimers(state, dt, events)
	PursuitAssets.stepEffects(state, dt)

	if state.phase == "Stopping" then
		stepYielded(state, dt, suspect, events)
		state.speedFactor = PursuitAssets.speedFactor(state)
		return
	end

	PursuitAssets.step(state, events)

	local groundVisual = false
	for _, officer in state.officers do
		if officer.attached and officer.hasVisual then
			groundVisual = true
			break
		end
	end
	if PursuitVisual.step(state, dt, suspect, groundVisual, events) then
		state.outcome = "escaped"
		table.insert(events, { kind = "escaped", position = state.lastKnown })
		setPhase(state, "Failed", events)
		return
	end

	stepPressure(state, dt, events)
	SuspectDriver.step(state, dt, suspect.speed, suspect.road or NO_ROAD, events)
	updateResolveStep(state, events)

	if stepArrest(state, dt, suspect, events) then
		state.confirm = 0
		state.positionHeld = 0
		state.alone = 0
		state.secureStarted = false
		for _, officer in state.officers do
			officer.secure = false
			if officer.pulseState == "locking" then
				officer.pulseState = "ready"
				officer.pulseLock = 0
			end
		end
		SuspectDriver.reset(state)
		table.insert(events, { kind = "stopping" })
		setPhase(state, "Stopping", events)
	elseif state.visual == "solid" then
		state.updateTimer -= dt
		if state.updateTimer <= 0 then
			state.updateTimer = config.Visual.updateInterval
			table.insert(events, { kind = "update" })
		end
	end
	state.speedFactor = PursuitAssets.speedFactor(state)
end

local function stepStop(state: State, dt: number, suspect: Suspect, events: { Event })
	local stop = state.stop
	if not stop then
		return
	end
	local config = state.config
	local standing: number? = nil
	local anyNear = false
	for _, officerId in state.order do
		local officer = state.officers[officerId]
		if officer.attached and officer.observed then
			if officer.distance <= config.Stop.leaveRange then
				anyNear = true
			end
			if officer.inRadius and officer.speed <= config.Stop.officerStandstill and not standing then
				standing = officerId
			end
		end
	end
	state.unitsInRadius = if standing then 1 else 0

	if not stop.ready then
		if standing and suspect.speed <= config.Arrest.standstillSpeed then
			stop.readyTime += dt
			if stop.readyTime >= config.Stop.readySeconds - 1e-9 then
				stop.ready = true
				table.insert(events, { kind = "stop_ready", officer = standing })
			end
		else
			stop.readyTime = 0
		end
	else
		stop.heldTime += dt
		if stop.fleeAt and stop.heldTime >= stop.fleeAt then
			table.insert(events, { kind = "stop_fled" })
			beginPursuit(state, nil, events)
			return
		end
	end

	stop.timeLeft -= dt
	stop.awayTime = if anyNear then 0 else stop.awayTime + dt
	if stop.timeLeft <= 0 or stop.awayTime >= 6 then
		state.outcome = "abandoned"
		table.insert(events, { kind = "stop_abandoned" })
		setPhase(state, "Failed", events)
	end
end

local function stepCall(state: State, events: { Event })
	local range = state.config.Stop.onSceneRange
	for _, officerId in state.order do
		local officer = state.officers[officerId]
		if officer.attached and officer.observed and not officer.onScene and officer.distance <= range then
			officer.onScene = true
			table.insert(events, { kind = "on_scene", officer = officerId })
		end
	end
end

-- Advances the incident by `dt` seconds using what the server observed.
-- Returns the events of this step (possibly empty). Does nothing once the
-- incident is Resolved or Failed.
function PursuitLogic.step(state: State, dt: number, suspect: Suspect, observations: { Observation }): { Event }
	local events: { Event } = {}
	if not PursuitLogic.isActive(state) or dt <= 0 then
		return events
	end
	state.elapsed += dt
	state.suspectSpeed = suspect.speed
	local radius = if state.mode == "stop" then state.config.Stop.radius else state.config.Arrest.radius
	applyObservations(state, observations, radius)
	if state.mode == "pursuit" then
		stepPursuit(state, dt, suspect, events)
	elseif state.mode == "stop" then
		stepStop(state, dt, suspect, events)
	else
		stepCall(state, events)
	end
	return events
end

--------------------------------------------------------------------------
-- Views
--------------------------------------------------------------------------

-- HUD snapshot for one officer; nil while the incident is still a call.
function PursuitLogic.hud(state: State, officerId: number, incidentId: number): Types.PursuitHud?
	local officer = state.officers[officerId]
	if not officer or state.mode == "call" then
		return nil
	end
	local config = state.config
	local pulse = config.Gadgets.pulse
	local zone = config.Pressure
	local distance = if officer.observed then officer.distance else config.Visual.range
	local stop = state.stop

	local pulseCharge = 1
	if officer.pulseState == "cooldown" then
		pulseCharge = 1 - math.clamp(officer.pulseCooldown / math.max(officer.pulseCooldownTotal, 1e-3), 0, 1)
	end

	local canSecure = false
	if state.mode == "stop" then
		canSecure = stop ~= nil and stop.ready and officer.inRadius
	elseif state.phase == "Stopping" then
		canSecure = officer.inRadius and state.suspectSpeed <= config.Arrest.standstillSpeed
	end

	local searching = state.mode == "pursuit" and state.visual == "search"
	local move = if PursuitLogic.isFleeing(state) then SuspectDriver.current(state.driver) else nil
	local hud: Types.PursuitHud = {
		incidentId = incidentId,
		phase = state.phase,
		resolve = state.resolve / config.Resolve.max,
		distance = distance,
		inContact = officer.weight > 0,
		pulseCharge = pulseCharge,
		escapeTimer = if state.mode == "pursuit" then PursuitVisual.escapeTimer(state) else nil,
		elapsed = if state.mode == "pursuit" then state.pursuitTime else state.elapsed,
		cleanScore = officer.cleanScore,
		suspectSpeed = state.suspectSpeed,
		unitsInContact = state.unitsInContact,
		mode = state.mode,
		level = state.level,
		arrestProgress = state.arrestProgress,
		arrestOpen = state.arrestOpen,
		visual = state.visual,
		gap = math.clamp((distance - zone.behindNear) / (config.Visual.range - zone.behindNear), 0, 1),
		lastKnown = if searching then state.lastKnown else nil,
		searchRadius = if searching then PursuitVisual.searchRadius(state) else nil,
		air = if state.mode == "pursuit" then PursuitVisual.airStatus(state) else nil,
		focus = officer.focus,
		boost = officer.boostLeft,
		combo = officer.combo,
		multiplier = officer.multiplier,
		pulseLock = if officer.pulseState == "locking" then officer.pulseLock / pulse.lockSeconds else nil,
		dartReady = not officer.dartUsed,
		dartTimer = state.dartLeft,
		driver = if state.mode == "pursuit" then SuspectDriver.label(state.driver) else nil,
		move = move,
		moveSide = if move then state.driver.side else nil,
		moveNow = move ~= nil and state.driver.stage ~= "tell",
		canSecure = canSecure,
		secureProgress = math.clamp(state.confirm / config.Arrest.confirmSeconds, 0, 1),
	}
	return hud
end

return PursuitLogic
