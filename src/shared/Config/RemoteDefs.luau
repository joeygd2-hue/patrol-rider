--!strict
--[[
	RemoteDefs — the single declaration of every remote in the game.

	Adding a remote means adding one entry here; Net creates and validates it.
	Client-fired remotes MUST declare `args` validators: the server handler
	only ever runs with arguments that passed them, at or below `rate` calls
	per second per player.

	Payload shapes for server-fired remotes are documented next to each entry
	and typed in Shared/Types.
]]

local Check = require(script.Parent.Parent.Core.Check)

export type RemoteDef = {
	kind: "Event" | "Unreliable" | "Function",
	from: "Client" | "Server",
	args: { Check.Validator }?,
	rate: number?,
	burst: number?,
}

local id = Check.id(48)
local int = Check.integerRange
local num = Check.numberRange

-- A vehicle loadout: slot id -> option id (see Config/Customization).
local loadout = Check.map(Check.id(32), Check.id(48), 40)

-- Tuning stages (category id -> 0..4) and style values (option id -> value).
local stages = Check.map(Check.id(24), int(0, 4), 12)
local style = Check.map(Check.id(24), Check.id(16), 24)
local buildIndex = int(1, 12)
local buildName = Check.string(20)

-- Partial settings update; values are validated per key by SettingsService.
local settingsPatch = Check.map(Check.id(32), function(value: any): boolean
	local kind = type(value)
	return kind == "boolean" or (kind == "number" and Check.isFinite(value)) or (kind == "string" and #value <= 32)
end, 24)

local defs: { [string]: RemoteDef } = {
	----------------------------------------------------------------------
	-- Session
	----------------------------------------------------------------------
	-- Client finished loading its controllers; server answers with
	-- ProfileSync, TrafficInit, IncidentSync, ActivityState.
	ClientReady = { kind = "Event", from = "Client", args = {}, rate = 0.5, burst = 2 },

	-- (profile: Types.PublicProfile)
	ProfileSync = { kind = "Event", from = "Server" },

	-- (toast: Types.Toast)
	Notify = { kind = "Event", from = "Server" },

	-- (patch) e.g. { speedUnit = "kph", engineVolume = 0.8 }
	UpdateSettings = { kind = "Event", from = "Client", args = { settingsPatch }, rate = 2, burst = 6 },

	----------------------------------------------------------------------
	-- Vehicles and garage
	----------------------------------------------------------------------
	-- (vehicleId, spawnId?) -> ok, errorCode?
	RequestDeploy = { kind = "Function", from = "Client", args = { id, Check.optional(id) }, rate = 0.5, burst = 2 },
	-- Return to the station / remove the current vehicle.
	RequestDespawn = { kind = "Event", from = "Client", args = {}, rate = 0.5, burst = 2 },
	-- Put the current vehicle back on the nearest road (stuck / flipped).
	RequestRecover = { kind = "Event", from = "Client", args = {}, rate = 0.25, burst = 1 },

	-- (vehicleId) -> ok, errorCode?
	PurchaseVehicle = { kind = "Function", from = "Client", args = { id }, rate = 1, burst = 3 },
	-- (vehicleId) -> ok
	SelectVehicle = { kind = "Function", from = "Client", args = { id }, rate = 2, burst = 4 },
	-- (itemId) -> ok, errorCode?
	PurchaseItem = { kind = "Function", from = "Client", args = { id }, rate = 2, burst = 4 },
	-- (vehicleId, loadout) -> ok, errorCode?
	ApplyLoadout = { kind = "Function", from = "Client", args = { id, loadout }, rate = 2, burst = 4 },
	-- (vehicleId, text) -> ok, filteredText?   (text is filtered server-side)
	SetPlateText = { kind = "Function", from = "Client", args = { id, Check.string(8) }, rate = 0.5, burst = 2 },

	-- (vehicleId, categoryId, stage) -> ok, errorCode?   buys and fits a part
	PurchaseTuning = {
		kind = "Function",
		from = "Client",
		args = { id, Check.id(24), int(1, 4) },
		rate = 2,
		burst = 4,
	},
	-- (vehicleId, stages) -> ok, errorCode?   fits owned stages (0 = stock)
	SetTuning = { kind = "Function", from = "Client", args = { id, stages }, rate = 2, burst = 6 },
	-- (vehicleId, style) -> ok, errorCode?   Config/VehicleStyle values
	SetStyle = { kind = "Function", from = "Client", args = { id, style }, rate = 2, burst = 6 },

	-- Saved builds. (vehicleId, index 1..n; n + 1 adds one, name) -> ok, errorCode | name
	SaveBuild = { kind = "Function", from = "Client", args = { id, buildIndex, buildName }, rate = 1, burst = 3 },
	RenameBuild = { kind = "Function", from = "Client", args = { id, buildIndex, buildName }, rate = 1, burst = 3 },
	-- (vehicleId, index) -> ok, errorCode?
	LoadBuild = { kind = "Function", from = "Client", args = { id, buildIndex }, rate = 1, burst = 3 },
	DeleteBuild = { kind = "Function", from = "Client", args = { id, buildIndex }, rate = 1, burst = 3 },
	-- (vehicleId, index) -> ok, code | errorCode
	ShareBuild = { kind = "Function", from = "Client", args = { id, buildIndex }, rate = 0.3, burst = 2 },
	-- (code as typed) -> ok, Types.PublicBuild | errorCode
	FindBuild = { kind = "Function", from = "Client", args = { Check.string(16) }, rate = 0.5, burst = 3 },
	-- () -> ok, { Types.PublicBuild }   cars out on this server
	ListBuilds = { kind = "Function", from = "Client", args = {}, rate = 0.5, burst = 2 },
	-- (vehicleId, PublicBuild.source, buyMissing) -> ok, errorCode?
	ApplyBuild = {
		kind = "Function",
		from = "Client",
		args = { id, Check.string(32), Check.boolean() },
		rate = 0.5,
		burst = 2,
	},

	-- () -> ok, errorCode?   parks the player's car for the customisation bay
	EnterBay = { kind = "Function", from = "Client", args = {}, rate = 0.5, burst = 2 },
	-- Puts it back outside the bay door with the player at the wheel.
	LeaveBay = { kind = "Event", from = "Client", args = {}, rate = 0.5, burst = 2 },
	-- (vehicleId) -> ok, errorCode | seconds   a timed drive in any car
	TestDrive = { kind = "Function", from = "Client", args = { id }, rate = 0.2, burst = 1 },

	-- (stage 0..3, tone id) emergency lighting stage + siren tone of own vehicle
	SetEmergency = { kind = "Event", from = "Client", args = { int(0, 3), id }, rate = 6, burst = 12 },
	-- (on) horn / air horn held
	SetHorn = { kind = "Event", from = "Client", args = { Check.boolean() }, rate = 8, burst = 16 },
	-- (mode) turn signal of the own car
	SetTurnSignal = {
		kind = "Event",
		from = "Client",
		args = { Check.oneOf({ "off", "left", "right", "hazard" }) },
		rate = 4,
		burst = 8,
	},

	----------------------------------------------------------------------
	-- Traffic replication (server simulated, client rendered)
	----------------------------------------------------------------------
	-- (cars: { Types.TrafficCarInfo }) full static list, sent after ClientReady
	TrafficInit = { kind = "Event", from = "Server" },
	-- (car: Types.TrafficCarInfo)
	TrafficSpawn = { kind = "Event", from = "Server" },
	-- (carId)
	TrafficDespawn = { kind = "Event", from = "Server" },
	-- (snapshot: buffer) see Logic/TrafficCodec; ~10 Hz, relevancy filtered
	TrafficSnapshot = { kind = "Unreliable", from = "Server" },
	-- (carId, flags) reliable state change (crashed, pulled over, hazards)
	TrafficFlags = { kind = "Event", from = "Server" },

	-- Highway run (Services/HighwayService): (state: HighwayRun.View?) 4 x a
	-- second while a run is on; (points, precision) for one pass; the result:
	-- { crashed, shown, points, passes, credits, best }
	HighwayRun = { kind = "Unreliable", from = "Server" },
	HighwayPass = { kind = "Event", from = "Server" },
	HighwayEnd = { kind = "Event", from = "Server" },

	-- Client-observed collision of the local vehicle. Server re-validates by
	-- proximity; only ever costs the reporter or (capped) damages a suspect.
	-- (kind, targetCarId?, relativeSpeed)
	ReportContact = {
		kind = "Event",
		from = "Client",
		args = { Check.oneOf({ "traffic", "suspect", "world" }), Check.optional(int(0, 65535)), num(0, 1000) },
		rate = 4,
		burst = 8,
	},

	----------------------------------------------------------------------
	-- Radar, dispatch, incidents, pursuit
	----------------------------------------------------------------------
	-- (carId, antenna) -> ok, verifiedSpeed?, overLimit?   server-side reading
	RadarLock = {
		kind = "Function",
		from = "Client",
		args = { int(0, 65535), Check.oneOf({ "front", "rear" }) },
		rate = 3,
		burst = 6,
	},
	-- (carId) -> ok, incidentId? | errorCode   start a stop on a locked violator
	InitiateStop = { kind = "Function", from = "Client", args = { int(0, 65535) }, rate = 1, burst = 2 },

	-- (incidents: { Types.IncidentPublic }) full list after ClientReady
	IncidentSync = { kind = "Event", from = "Server" },
	-- (incident: Types.IncidentPublic) created or changed
	IncidentUpdate = { kind = "Event", from = "Server" },
	-- (incidentId, outcome: Types.IncidentOutcome)
	IncidentClosed = { kind = "Event", from = "Server" },
	-- (incidentId, accept) respond to / decline a dispatched call
	RespondIncident = { kind = "Event", from = "Client", args = { int(0, 1e9), Check.boolean() }, rate = 2, burst = 4 },
	-- (incidentId) leave an incident you are attached to
	LeaveIncident = { kind = "Event", from = "Client", args = { int(0, 1e9) }, rate = 1, burst = 2 },

	-- (line: Types.DispatchLine) one radio transmission to display / voice
	DispatchLine = { kind = "Event", from = "Server" },

	-- (packet: buffer) a Types.PursuitHud packed by Pursuit/PursuitHudCodec,
	-- ~8 Hz while the player is in a stop or pursuit
	PursuitHud = { kind = "Unreliable", from = "Server" },
	-- (incidentId, action) "pulse" = fire the Interceptor Pulse gadget,
	-- "secure" = confirm the stop once the suspect has pulled over,
	-- "dart" = tracker dart, "boost" = spend Focus, "warning" / "citation" =
	-- conclude a traffic stop
	PursuitAction = {
		kind = "Event",
		from = "Client",
		args = { int(0, 1e9), Check.oneOf({ "pulse", "secure", "dart", "boost", "warning", "citation" }) },
		rate = 3,
		burst = 6,
	},
	-- Ask dispatch for a call now (server enforces a 20 s cooldown).
	RequestCall = { kind = "Event", from = "Client", args = {}, rate = 0.5, burst = 2 },
	-- (summary: Types.RewardSummary) end-of-incident breakdown
	RewardSummary = { kind = "Event", from = "Server" },

	----------------------------------------------------------------------
	-- Activities (game modes) and squads
	----------------------------------------------------------------------
	-- (modeId, variantId?) -> ok, errorCode?
	StartActivity = { kind = "Function", from = "Client", args = { id, Check.optional(id) }, rate = 0.5, burst = 2 },
	LeaveActivity = { kind = "Event", from = "Client", args = {}, rate = 0.5, burst = 2 },
	-- (state: Types.ActivityState?, bests: { [boardId]: number }) nil when the
	-- player returns to free patrol; a "finished" state carries the results
	ActivityState = { kind = "Event", from = "Server" },
	-- (checkpointIndex) time-attack gate reached; server validates position
	ActivityCheckpoint = { kind = "Event", from = "Client", args = { int(1, 200) }, rate = 5, burst = 10 },

	-- (targetUserId)
	SquadInvite = { kind = "Event", from = "Client", args = { int(1, 1e12) }, rate = 0.5, burst = 3 },
	-- (inviterUserId, accept)
	SquadRespond = { kind = "Event", from = "Client", args = { int(1, 1e12), Check.boolean() }, rate = 1, burst = 3 },
	SquadLeave = { kind = "Event", from = "Client", args = {}, rate = 0.5, burst = 2 },
	-- (state: Types.SquadState?)
	SquadState = { kind = "Event", from = "Server" },
	-- (fromUserId, fromName)
	SquadInvited = { kind = "Event", from = "Server" },

	----------------------------------------------------------------------
	-- Progression, onboarding, leaderboards
	----------------------------------------------------------------------
	-- (stepId) client reports a tutorial step it believes is done; server
	-- checks it against its own record before advancing.
	TutorialStep = { kind = "Event", from = "Client", args = { id }, rate = 2, burst = 6 },
	-- (challengeIndex) -> ok, errorCode?
	ClaimDaily = { kind = "Function", from = "Client", args = { int(1, 8) }, rate = 1, burst = 3 },
	-- (boardId) -> ok, entries: { Types.LeaderboardEntry }, ownRank?
	GetLeaderboard = { kind = "Function", from = "Client", args = { id }, rate = 0.5, burst = 2 },
	-- (achievementId) newly unlocked
	AchievementUnlocked = { kind = "Event", from = "Server" },
}

return {
	defs = defs,
}
