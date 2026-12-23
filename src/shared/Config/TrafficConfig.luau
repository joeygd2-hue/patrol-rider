--!strict
--[[
	TrafficConfig — tuning for the lane-agent traffic simulation
	(Traffic/TrafficModel), the server population manager (TrafficService),
	the snapshot codec and the client renderer (TrafficController).

	Units: studs, studs/second, studs/second², seconds. Speeds may be written
	with Units.fromMph. 1 m/s² ≈ 3.57 studs/s².
]]

local Units = require(script.Parent.Parent.Core.Units)

export type Personality = {
	name: string,
	weight: number, -- relative spawn weight
	speedFactor: number, -- desired speed as a multiple of the lane limit
	speedOffset: number, -- studs/s added to the desired speed
	speedOffsetMax: number?, -- when set, the offset is rolled per car in [speedOffset, speedOffsetMax]
	headway: number, -- IDM desired time headway, seconds
	minGap: number, -- IDM jam distance, studs (bumper to bumper)
	accel: number, -- IDM maximum acceleration, studs/s²
	decel: number, -- IDM comfortable deceleration, studs/s²
	politeness: number, -- MOBIL: weight of the disadvantage imposed on the new follower
	changeThreshold: number, -- MOBIL: acceleration gain needed to change lanes, studs/s²
	changeCooldown: number, -- seconds between lane changes
	changeTime: number, -- seconds to complete a lane change laterally
	keepRight: number, -- MOBIL bias toward the right lane on highways, studs/s²
	weave: number, -- 0..1 lateral wandering inside the lane
	speedWander: number, -- 0..1 slow random variation of the desired speed (attention lapses)
}

local TrafficConfig = {}

--------------------------------------------------------------------------
-- Vehicles
--------------------------------------------------------------------------
TrafficConfig.CarLength = 17.5 -- default body length (studs) when the builder gives none
TrafficConfig.CarWidth = 6.6
-- Lateral separation (centre to centre) above which two cars on the same
-- lane do not interact: body width plus a small margin.
TrafficConfig.LateralClear = 7.2

--------------------------------------------------------------------------
-- Personalities (six, measurably different; see docs/reports/traffic.md)
--------------------------------------------------------------------------
TrafficConfig.Personalities = {
	{
		name = "normal",
		weight = 45,
		speedFactor = 1.0,
		speedOffset = Units.fromMph(3),
		headway = 1.5,
		minGap = 6,
		accel = 7,
		decel = 9,
		politeness = 0.3,
		changeThreshold = 1.0,
		changeCooldown = 8,
		changeTime = 3.0,
		keepRight = 1.0,
		weave = 0,
		speedWander = 0,
	},
	{
		name = "cautious",
		weight = 15,
		speedFactor = 0.92,
		speedOffset = Units.fromMph(-2),
		headway = 2.1,
		minGap = 9,
		accel = 5,
		decel = 7,
		politeness = 0.6,
		changeThreshold = 2.0,
		changeCooldown = 14,
		changeTime = 3.8,
		keepRight = 1.5,
		weave = 0,
		speedWander = 0,
	},
	{
		name = "impatient",
		weight = 12,
		speedFactor = 1.05,
		speedOffset = Units.fromMph(6),
		headway = 1.0,
		minGap = 4.5,
		accel = 9,
		decel = 11,
		politeness = 0.1,
		changeThreshold = 0.5,
		changeCooldown = 4,
		changeTime = 2.4,
		keepRight = 0.4,
		weave = 0,
		speedWander = 0,
	},
	{
		name = "distracted",
		weight = 10,
		speedFactor = 0.95,
		speedOffset = 0,
		headway = 1.8,
		minGap = 7,
		accel = 6,
		decel = 9,
		politeness = 0.3,
		changeThreshold = 1.4,
		changeCooldown = 12,
		changeTime = 3.4,
		keepRight = 0.8,
		weave = 0.6,
		speedWander = 0.12,
	},
	{
		name = "speeder",
		weight = 12,
		speedFactor = 1.0,
		speedOffset = Units.fromMph(10),
		speedOffsetMax = Units.fromMph(25),
		headway = 1.2,
		minGap = 5,
		accel = 9,
		decel = 10,
		politeness = 0.15,
		changeThreshold = 0.6,
		changeCooldown = 5,
		changeTime = 2.6,
		keepRight = 0.5,
		weave = 0,
		speedWander = 0,
	},
	{
		name = "aggressive",
		weight = 6,
		speedFactor = 1.1,
		speedOffset = Units.fromMph(8),
		headway = 0.8,
		minGap = 3.5,
		accel = 13,
		decel = 13,
		politeness = 0.0,
		changeThreshold = 0.3,
		changeCooldown = 3,
		changeTime = 2.0,
		keepRight = 0.2,
		weave = 0.15,
		speedWander = 0,
	},
} :: { Personality }

--------------------------------------------------------------------------
-- Model constants
--------------------------------------------------------------------------
TrafficConfig.Model = {
	Capacity = 128, -- simulation slots (agents) per model
	MaxDecel = 30, -- physical braking limit, studs/s² (≈ 8.4 m/s²)
	SafeDecel = 12, -- MOBIL: the most a lane change may force anyone to brake
	HardGap = 1.5, -- studs: hard bumper-to-bumper floor enforced every step
	LookaheadMin = 140, -- studs
	LookaheadTime = 4.5, -- seconds of travel looked ahead
	LookaheadMax = 800,
	ConflictDistance = 9.5, -- connector centre lines closer than this conflict
	DivergeDistance = 9.5, -- siblings closer than this share road space
	MergeHorizon = 220, -- studs before a merge where the other branch counts
	MergePriorityMargin = 60, -- studs: a yielding branch gives the main branch this much
	LaneChangeCheck = 0.5, -- seconds between lane-change evaluations per car
	LaneChangeMinRemaining = 70, -- no lane change this close to the lane end
	LaneChangeOffset = 5, -- studs off the lane centre beyond which nobody starts a change
	LaneChangeMargin = 4, -- extra studs required in both gaps
	GhostClear = 3.0, -- |lateral| below which a lane-changer stops occupying its old lane
	StopServeTime = 1.0, -- seconds stopped at a stop sign before proceeding
	YellowDecelFactor = 2.0, -- × comfortable decel a driver accepts to stop for a yellow
	StopLineSetback = 1.0, -- studs between the front bumper and the stop line
	ExitChance = 0.12, -- per interchange: highway car decides to take the exit
	ExitPlanDistance = 2200, -- start positioning for a planned exit this far ahead
	KerbOffset = 4.5, -- street pull-over lateral offset (lane width 14)
	ShoulderOffset = 11, -- highway shoulder centre, where the shoulder is wide enough
	ShoulderReach = 3.9, -- a standing car's middle to the end of the paving, at least
	NudgeOffset = -3, -- lateral used to squeeze past a car stopped at the kerb
	NudgeDelay = 1.5, -- seconds behind a stopped kerbside car before nudging
	LateralRate = 3.0, -- studs/s for non-lane-change lateral moves
	PullOverLateralRate = 6.0, -- studs/s toward the kerb / shoulder when pulling over
	PullOverDecel = 1.6, -- × comfortable decel once at the kerb (a firm, deliberate stop)
	CrashDecel = 25,
	IndicatorTurnDistance = 60, -- studs before a turn connector to signal
	HighwayStyleMinLimit = Units.fromMph(50), -- Ramp-class lanes at or above this behave like highway
}

--------------------------------------------------------------------------
-- Emergency response (player at Code 2/3) and fleeing suspects
--------------------------------------------------------------------------
TrafficConfig.Emergency = {
	MinStage = 2, -- GameConfig.LightStage.Code2
	RangeBehind = 450, -- studs behind a car where an emergency vehicle is noticed
	CorridorHalfWidth = 30, -- lateral corridor around the emergency vehicle's path
	HighwaySpeedFactor = 0.72, -- highway: slow to this fraction while moving right
	ResumeDelay = 1.5, -- seconds after the emergency vehicle passed / left
	FleeAwareness = 160, -- studs: cars this close to a fleeing car brake and hold lane
	FleeSpeedFactor = 0.8,
	FleeHoldTime = 1.6, -- further ahead (seconds of the suspect's driving) they only hold their lane
	-- making room for a car that is pulling over (studs around it)
	GiveWayBehind = 90,
	GiveWayAhead = 14,
	GiveWaySide = 34,
	GiveWayFactor = 0.45,
	-- the car that is pulling over: share of the limit it does on its way
	-- across, and while the next lane is blocked (it drops back into a gap)
	CrossFactor = 0.85,
	BlockedFactor = 0.5,
}

TrafficConfig.Flee = {
	SpeedFactor = 1.7, -- default flee desired speed (× limit) without maxSpeed
	TurnFactor = 1.6, -- flee speed through turn connectors (× connector limit)
	-- threading through traffic (TrafficLaneChange)
	ChangeThreshold = 0.05,
	ChangeCooldown = 0.25,
	ChangeTime = 1.0, -- unless the override names one
	Check = 0.15, -- seconds between two looks
	Horizon = 1100, -- studs a suspect looks up each lane
	Eagerness = 35, -- studs/s above its present speed it plans with
	Clear = 9, -- "nobody in reach", seconds
	Content = 5, -- seconds of open road that are good enough to stay
	Worthwhile = 0.3, -- seconds of open road a change must gain
	Blocked = 0.7, -- less than this everywhere: make for the shoulder
	ShoulderRate = 11, -- studs/s sideways onto the shoulder and back
	ShoulderNotice = 2, -- seconds before the shoulder ends it starts back
	Decel = 38, -- brakes late and hard
	MaxDecel = 55, -- studs/s²
	Accel = 16, -- unless the override names one
	Headway = 0.3,
	MinGap = 3,
	-- Sideways grip a suspect uses in bends, studs/s² (1.7 g). Player cars
	-- have 2.1 to 3 g, so an officer can always follow through a corner.
	CornerGrip = 60,
}

-- Evasive moves of a suspect (Traffic/TrafficManeuver). How often and how
-- hard they come is decided by Config/SuspectConfig.
TrafficConfig.Maneuver = {
	RunHeadway = 0.35, -- seconds kept to the car in front while flooring it
	JukeOffset = 4.2, -- studs the car first jumps the wrong way
	JukeTime = 0.35, -- seconds of that jump
	JukeRate = 16, -- studs/s
	SwipeOffset = 6.5, -- studs toward the officer alongside
	SwipeTime = 0.5, -- seconds out before it steers back
	SwipeRate = 17,
	SwipeClear = 45, -- studs of the next lane that must be free of other traffic
	SlipOffset = 3.2, -- studs the car slides about while out of control
	SlipRate = 13,
	SlipSwing = 8.5, -- rad/s
	ExitReach = 55, -- studs before the end of an exit lane: last place to dive in
}

--------------------------------------------------------------------------
-- Server population (TrafficService)
--------------------------------------------------------------------------
TrafficConfig.Service = {
	StepRate = 20, -- Hz, fixed-step accumulator
	SnapshotRate = 10, -- Hz
	MaxCars = 70, -- total ambient + suspects
	TargetPerPlayer = 42, -- ambient cars wanted around each player (shared when crowded)
	SpawnMinDistance = 650, -- out of sight: never spawn closer than this to any player
	SpawnMaxDistance = 1400,
	SpawnAheadBias = 0.7, -- fraction of spawn attempts inside the forward cone
	SpawnAttemptsPerStep = 3,
	SpawnClearance = 45, -- studs to the nearest car at a spawn point
	DespawnDistance = 2100, -- removed when farther than this from every player
	RelevanceRadius = 1500, -- snapshot relevancy per player
	CrashedLifetime = 25, -- seconds a crashed car stays before it is removed
	ContactMaxDistance = 34, -- ReportContact: car centres must be this close (server poses)
	ContactMinSpeed = 18, -- relative speed (studs/s) that counts as a crash
	GridCell = 128, -- spatial index cell size
	PlayerProbeDistance = 24, -- projecting a player car onto a lane
	PlatePrefix = "MC",
}

--------------------------------------------------------------------------
-- Snapshots (TrafficCodec)
--------------------------------------------------------------------------
TrafficConfig.Codec = {
	MaxPacketBytes = 900,
	SQuantum = 0.25, -- studs per unit of s (u16: up to 16383 studs)
	LateralQuantum = 0.125, -- studs per unit (i8: ±15.9 studs)
	SpeedQuantum = 0.01, -- studs/s per unit (u16: up to 655 studs/s)
	AccelQuantum = 0.5, -- studs/s² per unit (i8)
}

--------------------------------------------------------------------------
-- Client rendering (TrafficController)
--------------------------------------------------------------------------
TrafficConfig.Client = {
	RenderRadius = 1100,
	MaxModels = 40,
	MaxModelsLow = 20,
	MaxExtrapolation = 1.0, -- seconds past the last snapshot
	CorrectionTime = 0.25, -- seconds: error decays with this time constant
	SnapDistance = 40, -- studs: larger errors teleport instead of blending
	TurnSmoothing = 10, -- 1/s orientation blend rate
	ContactCooldown = 1.0,
	ContactPadding = 0.6,
	IndicatorHz = 1.5,
	CullInterval = 0.5, -- seconds between model assignment passes
	-- Lamp parts looked up (by name, anywhere in the model) when present.
	-- Names follow the CivilianBuilder contract; a role may drive several parts.
	LampParts = {
		Brake = { "BrakeL", "BrakeR" },
		Left = { "IndicatorL" },
		Right = { "IndicatorR" },
		Head = { "Head" },
	},
}

return TrafficConfig
