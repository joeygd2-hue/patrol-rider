--!strict
--[[
	Types — cross-system data contracts. No runtime code.

	If two systems exchange a table (over a remote, a Signal or a function
	call) its shape is declared here. System-internal types stay in the
	module that owns them.
]]

local Types = {}

--------------------------------------------------------------------------
-- Vehicles
--------------------------------------------------------------------------

export type Tier = number -- 1 Cadet, 2 Patrol, 3 Highway, 4 Interceptor, 5 Elite, 6 Exotic, 7 Legend

-- Slot id -> option id, e.g. { paint = "paint_white", rims = "rims_steel" }.
-- Valid slots and options live in Config/Customization.
export type Loadout = { [string]: string }

export type BodyStyle = "sedan" | "compact" | "suv" | "muscle" | "sport" | "gt" | "super" | "wagon" | "pickup"

-- Dimensions the vehicle builder needs (studs). The chassis collider, the
-- wheel anchors and the visual body are all derived from these.
export type BodySpec = {
	style: BodyStyle,
	length: number,
	width: number,
	height: number, -- roof height above the ground at rest
	wheelbase: number,
	trackFront: number, -- distance between left and right wheel centres
	trackRear: number,
	wheelRadius: number,
	wheelWidth: number,
	rideHeight: number, -- ground clearance under the floor at rest
}

-- What every system may know about a catalog vehicle. The catalog entry
-- itself (VehicleCatalog.VehicleDef) extends this with chassis and body data.
export type VehicleSummary = {
	id: string,
	name: string,
	tier: Tier,
	class: string,
	price: number,
	unlockRank: number,
	description: string,
	-- 1..10 bars shown in the garage
	display: { speed: number, accel: number, handling: number, braking: number },
	-- governed top speed, studs/second (UI, AI and server validation)
	topSpeed: number,
}

-- Live state of the locally driven vehicle (client only).
export type DriveState = {
	model: Model,
	vehicleId: string,
	speed: number, -- signed forward speed, studs/s
	rpm: number,
	redline: number,
	gear: number, -- -1 reverse, 0 neutral, 1..n
	gearCount: number,
	throttle: number, -- 0..1
	brake: number, -- 0..1
	steer: number, -- -1..1
	handbrake: boolean,
	slip: number, -- 0..1 worst tyre slip (tyre audio, smoke)
	drift: number, -- 0..1 a held slide (chase camera)
	grounded: boolean,
	shifting: boolean,
	transmission: "auto" | "manual",
}

--------------------------------------------------------------------------
-- Profile (persistent player data)
--------------------------------------------------------------------------

export type OwnedVehicle = {
	loadout: Loadout,
	plate: string,
	odometer: number, -- studs driven
	pursuits: number,
	parts: { [string]: number }, -- highest tuning stage owned per category (Config/Tuning)
	tuning: { [string]: number }, -- fitted stage per category
	style: { [string]: string }, -- free-form options (Config/VehicleStyle)
	builds: { SavedBuild },
}

-- Everything a build holds; `vehicleId` is the car it was made on.
export type BuildData = {
	vehicleId: string,
	loadout: Loadout,
	tuning: { [string]: number },
	style: { [string]: string },
}

export type SavedBuild = BuildData & { name: string }

-- A build someone else can load: by share code or from a player's car.
export type PublicBuild = BuildData & {
	name: string,
	author: string,
	source: string, -- "code:7K3MQ2ZD" | "player:<userId>", sent back to ApplyBuild
}

export type Settings = {
	transmission: "auto" | "manual",
	speedUnit: "mph" | "kph",
	cameraMode: string,
	masterVolume: number,
	engineVolume: number,
	sirenVolume: number,
	radioVolume: number,
	ambientVolume: number,
	musicVolume: number,
	uiVolume: number,
	radarTheme: string,
	radarAudio: boolean,
	radarThreshold: number, -- display-unit speed over the limit that alerts
	dispatcher: string,
	subtitles: boolean,
	reducedFlashing: boolean,
	cameraShake: boolean,
	steeringAssist: boolean,
	tractionControl: boolean, -- off: slides hold on the throttle
	sky: "sunset" | "sunny" | "cloudy" | "night" | "live", -- World/SkyChoice
	graphicsLow: boolean,
	graphicsChosen: boolean, -- the player set graphicsLow; until then the device decides
	hudStyle: "full" | "clean",
	hudScale: number, -- 0.75..1.25 multiplier on the HUD's automatic scale
}

export type DailyChallenge = {
	id: string,
	goal: number,
	progress: number,
	rewardCredits: number,
	rewardXp: number,
	claimed: boolean,
}

export type CareerStats = { [string]: number }

-- The subset of the profile a client is allowed to see: its own.
export type PublicProfile = {
	xp: number,
	rank: number,
	rankTitle: string,
	xpIntoRank: number,
	xpForNextRank: number,
	credits: number,
	prestige: number,
	conduct: number, -- 0..100
	vehicles: { [string]: OwnedVehicle },
	activeVehicle: string,
	items: { [string]: boolean }, -- owned customization items
	passes: { [string]: boolean }, -- owned game passes by pass key
	settings: Settings,
	stats: CareerStats,
	achievements: { [string]: number }, -- id -> unlock unix time
	daily: { day: number, streak: number, challenges: { DailyChallenge } },
	tutorial: { completed: boolean, step: string },
	garageSlots: number,
}

export type Toast = {
	kind: "info" | "success" | "warning" | "error" | "reward" | "rank" | "achievement",
	title: string,
	body: string?,
	duration: number?,
	icon: string?,
	slot: string?, -- a new toast of the same slot takes the old one's place
}

--------------------------------------------------------------------------
-- Traffic
--------------------------------------------------------------------------

-- Static description of a server-simulated car, sent once.
export type TrafficCarInfo = {
	id: number, -- 0..65535, reused after despawn
	body: number, -- index into Config/CivilianVehicles
	color: number, -- index into the civilian palette
	plate: string,
	personality: string,
	suspect: boolean,
}

-- Per-car flags (bit field in snapshots, see Logic/TrafficCodec).
export type TrafficFlags = {
	braking: boolean,
	indicatorLeft: boolean,
	indicatorRight: boolean,
	hazards: boolean,
	crashed: boolean,
	pulledOver: boolean,
	fleeing: boolean,
	headlights: boolean,
}

-- Client-side view of a traffic car after interpolation.
export type TrafficCarView = {
	id: number,
	info: TrafficCarInfo,
	cframe: CFrame,
	velocity: Vector3,
	speed: number, -- studs/s
	laneId: number,
	speedLimit: number, -- studs/s limit of the lane it is on
	flags: TrafficFlags,
	model: Model?,
}

--------------------------------------------------------------------------
-- Radar
--------------------------------------------------------------------------

export type RadarContact = {
	carId: number,
	speed: number, -- studs/s, as measured (closing-speed corrected)
	range: number, -- studs
	direction: "approaching" | "receding",
	strength: number, -- 0..1 signal strength
	overLimit: number, -- studs/s above the lane limit (<= 0 means legal)
}

export type RadarAntennaState = {
	enabled: boolean,
	strongest: RadarContact?,
	fastest: RadarContact?,
	locked: RadarContact?,
	lockedAt: number?,
}

--------------------------------------------------------------------------
-- Dispatch, incidents, pursuit
--------------------------------------------------------------------------

export type IncidentPhase =
	"Reported" -- broadcast, nobody attached
	| "Responding" -- at least one unit en route
	| "Pursuit" -- suspect fleeing, units in contact
	| "Escalated" -- prolonged / high threat pursuit
	| "Stopping" -- suspect yielding, needs to be secured
	| "Resolved"
	| "Failed"

export type IncidentPublic = {
	id: number,
	kind: string, -- Config/Incidents id
	title: string,
	phase: IncidentPhase,
	priority: number, -- 1 routine, 2 urgent, 3 emergency
	origin: "dispatch" | "radar" | "activity",
	suspectCarId: number?,
	position: Vector3, -- last reported position
	road: string,
	district: string,
	heading: string, -- "northbound" ...
	vehicleColor: string,
	vehicleClass: string,
	plate: string?,
	reportedSpeed: number?, -- studs/s
	speedLimit: number?, -- studs/s
	units: { number }, -- attached user ids
	createdAt: number, -- server time
	expiresAt: number?, -- server time the open call lapses
	difficulty: number, -- 1..5
	resolve: number, -- 0..1 remaining suspect resolve
	payout: number, -- base credit reward shown before bonuses
	-- (added by dispatch/pursuit) user ids the open call is currently offered
	-- to; the accept card shows while it lists you and `expiresAt` is ahead.
	offeredTo: { number }?,
	level: number?, -- pursuit level 1..5 once the suspect flees
	mode: string?, -- "call" | "stop" | "pursuit"
}

export type IncidentOutcome = {
	result: "resolved" | "escaped" | "expired" | "cancelled",
	duration: number,
}

-- One radio transmission. `segments` drives voice assembly; `text` is the
-- subtitle. Segment ids map to Config/DispatchLexicon.
export type DispatchLine = {
	id: number,
	speaker: "dispatch" | "unit" | "system",
	voice: string, -- dispatcher personality id
	priority: number, -- 1..3, 3 plays an alert tone first
	text: string,
	segments: { string },
	incidentId: number?,
	tone: string?, -- "alert" | "ack" | "code4" | nil
}

export type PursuitHud = {
	incidentId: number,
	phase: IncidentPhase,
	resolve: number, -- 0..1
	distance: number, -- studs to suspect
	inContact: boolean, -- within pressure range
	pulseCharge: number, -- 0..1
	escapeTimer: number?, -- seconds left before the suspect is lost
	elapsed: number,
	cleanScore: number, -- 0..1 clean driving bonus still available
	suspectSpeed: number, -- studs/s
	unitsInContact: number,
	-- Added by dispatch/pursuit (all optional so older readers keep working).
	seq: number?, -- increases per packet; discard anything older
	mode: string?, -- "pursuit" | "stop"
	level: number?, -- 1..5
	arrestProgress: number?, -- 0..1
	arrestOpen: boolean?, -- Resolve is low enough for Arrest Progress
	visual: string?, -- "solid" | "grace" | "search"
	gap: number?, -- 0 in contact .. 1 at the edge of visual range
	lastKnown: Vector3?, -- last reported suspect position (search)
	searchRadius: number?, -- studs, expanding search ring
	air: string?, -- "enroute" | "overhead" | "holding" | "searching"
	focus: number?, -- 0..1
	boost: number?, -- seconds of boost window left
	combo: number?, -- precision combo count
	multiplier: number?, -- arrest payout multiplier from the combo
	pulseLock: number?, -- 0..1 lock progress while locking
	dartReady: boolean?,
	dartTimer: number?, -- seconds the tracker dart still holds
	canSecure: boolean?, -- "secure" (pursuit) or warning/citation (stop) is available
	secureProgress: number?, -- 0..1 standstill confirm
	driver: string?, -- the suspect's temperament (SuspectConfig labels)
	move: string?, -- evasive move announced or under way ("slip": it lost control)
	moveSide: number?, -- -1 left, 1 right, 0 neither
	moveNow: boolean?, -- false while it is only announced
	-- recent toasts, deduplicated by seq: { seq, label, credits, xp }
	toasts: { { seq: number, label: string, credits: number, xp: number } }?,
}

export type RewardLine = { label: string, credits: number, xp: number }

export type RewardSummary = {
	title: string,
	result: "resolved" | "escaped" | "expired" | "cancelled" | "completed" | "failed",
	lines: { RewardLine },
	totalCredits: number,
	totalXp: number,
	rankBefore: number,
	rankAfter: number,
	grade: string?, -- "S" | "A" | "B" | "C"
	newBest: boolean?,
}

--------------------------------------------------------------------------
-- Activities (modes), squads, leaderboards
--------------------------------------------------------------------------

export type ActivityState = {
	modeId: string,
	variantId: string?,
	title: string,
	phase: "countdown" | "running" | "finished",
	startedAt: number, -- server time
	endsAt: number?, -- server time
	objective: string,
	progress: number,
	goal: number,
	score: number,
	checkpoints: { Vector3 }?,
	nextCheckpoint: number?,
	best: number?,
	-- Added by modes (all optional so older readers keep working).
	scoreKind: string?, -- "points" | "time" | "none": how score / best read
	step: string?, -- training: current step id
	target: Vector3?, -- objective marker (training)
	result: string?, -- finished: "completed" | "failed" | "timeout" | "false_start" | "rejected"
	grade: string?, -- finished: "S" | "A" | "B" | "C"
	newBest: boolean?,
	boardId: string?, -- leaderboard the run was submitted to
	boardRank: number?, -- weekly position (nil while unknown / outside the top)
	reward: RewardSummary?, -- what the finish paid (silent grant; the results card shows it)
	practiceFor: number?, -- seconds until this mode pays again (practice run)
	stats: { { label: string, value: string } }?, -- results card lines
}

export type SquadState = {
	leader: number,
	-- (added by modes) per member, optional: the incident they are attached
	-- to (squadmates can join it) and the mode they are playing
	members: { { userId: number, name: string, incidentId: number?, activity: string? } },
}

export type LeaderboardEntry = {
	rank: number,
	userId: number,
	name: string,
	value: number,
}

return Types
