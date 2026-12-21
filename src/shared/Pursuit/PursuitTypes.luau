--!strict
--[[
	PursuitTypes — data shapes of the pursuit state machine (PursuitLogic and
	its helpers). Types only.

	Everything the reducer knows about the world arrives as numbers: one
	Suspect sample and one Observation per officer per step, both computed by
	the server from poses it observed itself.
]]

local PursuitConfig = require(script.Parent.Parent.Config.PursuitConfig)
local Rng = require(script.Parent.Parent.Core.Rng)
local Types = require(script.Parent.Parent.Types)

export type Config = typeof(PursuitConfig)

-- What the server saw of one officer relative to the suspect this step.
export type Observation = {
	id: number, -- officer key (UserId)
	distance: number, -- studs between the two cars
	along: number, -- studs the officer is BEHIND the suspect along its heading (negative = ahead)
	lateral: number, -- studs to the side of the suspect's heading (signed)
	relativeSpeed: number, -- officer speed minus suspect speed along the suspect's heading
	speed: number, -- officer speed, studs/s
	lineOfSight: boolean,
}

export type Suspect = {
	position: Vector3,
	speed: number, -- studs/s
	covered: boolean?, -- under cover (tunnel): the air unit cannot see it
}

-- One thing that happened during a step. `kind` values are listed in the
-- PursuitLogic header.
export type Event = {
	kind: string,
	officer: number?,
	phase: Types.IncidentPhase?,
	level: number?,
	asset: string?,
	label: string?,
	credits: number?,
	xp: number?,
	value: number?,
	position: Vector3?,
}

export type PulseState = "ready" | "locking" | "cooldown"

export type Officer = {
	id: number,
	attached: boolean,
	joinedAt: number, -- state.elapsed when first attached
	-- last observation
	observed: boolean,
	distance: number,
	along: number,
	lateral: number,
	relativeSpeed: number,
	speed: number,
	lineOfSight: boolean,
	hasVisual: boolean,
	weight: number, -- pressure weight this step, 0..1
	inRadius: boolean, -- inside the box-in / stop radius
	onScene: boolean,
	firstContact: boolean,
	-- conduct
	lockout: number, -- seconds without pressure after a contact
	cleanScore: number, -- 0..1
	contacts: number, -- suspect / civilian contacts
	worldHits: number,
	-- precision combo
	combo: number,
	bestCombo: number,
	passes: number,
	multiplier: number, -- arrest payout multiplier, 1..cap
	-- focus
	focus: number, -- 0..1
	boostLeft: number,
	-- gadgets
	pulseState: PulseState,
	pulseLock: number,
	pulseCooldown: number,
	pulseCooldownTotal: number,
	dartUsed: boolean,
	secure: boolean, -- asked to secure the yielded suspect
	-- credit
	contribution: number,
	pressureTime: number,
}

export type Assets = {
	aiUnitAt: number?, -- pursuit time the AI unit arrives
	aiUnit: boolean,
	airAt: number?,
	air: boolean,
	airHold: number, -- seconds of unassisted visual the air unit has left
	airHolding: boolean,
	airReacquired: boolean, -- used its one re-acquire since ground visual
	roadblockSetAt: number?,
	roadblockHitAt: number?,
	roadblocks: number,
	stripSetAt: number?,
	stripHitAt: number?,
	strips: number,
}

export type Effects = {
	cutLeft: number, -- pulse power cut
	cutFactor: number,
	slowLeft: number, -- roadblock / strip slowdown
	slowFactor: number,
	lasting: number, -- permanent multiplier (tyre strip)
}

export type Stop = {
	ready: boolean,
	readyTime: number,
	heldTime: number, -- seconds since ready
	timeLeft: number,
	awayTime: number,
	fleeAt: number?, -- heldTime at which the driver changes their mind
}

export type Mode = "call" | "stop" | "pursuit"
export type VisualState = "solid" | "grace" | "search"
export type Outcome = "arrested" | "escaped" | "warning" | "citation" | "abandoned" | "cancelled"

export type State = {
	config: Config,
	rng: Rng.Rng,
	difficulty: number, -- 1..5
	topSpeed: number, -- flee top speed, studs/s
	stopFleeChance: number,
	phase: Types.IncidentPhase,
	mode: Mode,
	outcome: Outcome?,
	elapsed: number, -- seconds since creation
	pursuitTime: number, -- seconds since the suspect fled
	suspectSpeed: number,
	-- bars
	resolve: number, -- 0..Resolve.max
	stepIndex: number, -- resolve speed step currently applied (0 = none)
	speedFactor: number, -- output: multiplier for TrafficService.setSpeedFactor
	arrestOpen: boolean,
	arrestProgress: number, -- 0..1
	confirm: number, -- standstill confirm seconds
	positionHeld: number,
	alone: number, -- seconds the yielded suspect has had nobody near
	secureStarted: boolean,
	-- levels and assets
	level: number,
	peakLevel: number,
	levelUps: number,
	lastLevelAt: number,
	escalate: boolean, -- a level-up was requested (honours minGap)
	assets: Assets,
	effects: Effects,
	-- visual
	visual: VisualState,
	graceLeft: number,
	searchLeft: number,
	searchElapsed: number,
	airSearch: boolean, -- this search ends in an air re-acquire, not an escape
	lastKnown: Vector3?,
	dartLeft: number,
	visualLosses: number,
	updateTimer: number,
	-- team
	teamPressure: number,
	unitsInContact: number,
	unitsInRadius: number,
	officers: { [number]: Officer },
	order: { number }, -- officer ids in attach order
	stop: Stop?,
}

return {}
