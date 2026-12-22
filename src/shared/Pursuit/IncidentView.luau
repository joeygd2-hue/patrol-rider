--!strict
--[[
	IncidentView — the incident record IncidentService keeps, and the pure
	translations around it:

		IncidentView.public(incident)           -> Types.IncidentPublic (replicated)
		IncidentView.info(incident, callsign?)  -> DispatchComposer.Info (radio)
		IncidentView.radio(event)               -> what to say for a PursuitLogic event
		IncidentView.result(outcome)            -> Types.IncidentOutcome result + Code 4 phrase
		IncidentView.rewardContext(def, mates)  -> PursuitRewards.Context
		IncidentView.progress(incident, id, summary) -> ProgressService events

	No Instances are touched, so all of it is unit-tested offline.
]]

local Economy = require(script.Parent.Parent.Config.Economy)
local Incidents = require(script.Parent.Parent.Config.Incidents)
local Types = require(script.Parent.Parent.Types)
local DispatchComposer = require(script.Parent.Parent.Dispatch.DispatchComposer)
local PursuitLogic = require(script.Parent.PursuitLogic)
local PursuitPasses = require(script.Parent.PursuitPasses)
local PursuitRewards = require(script.Parent.PursuitRewards)
local PursuitTypes = require(script.Parent.PursuitTypes)

export type Toast = { seq: number, label: string, credits: number, xp: number, expires: number }

export type Location = { road: string, cross: string?, district: string, heading: string }

export type Incident = {
	id: number,
	def: Incidents.IncidentDef,
	state: PursuitTypes.State,
	origin: "dispatch" | "radar" | "activity",
	carId: number?,
	createdAt: number,
	expiresAt: number?, -- open call lapses (or the offer runs out)
	offeredTo: Player?, -- who the open call is offered to right now
	declined: { [number]: boolean }, -- user ids that declined / let it lapse
	units: { Player }, -- attached officers, in join order
	position: Vector3, -- last reported position
	location: Location,
	color: string,
	class: string,
	plate: string?,
	reportedSpeed: number?,
	speedLimit: number?,
	difficulty: number,
	topSpeed: number, -- flee top speed, studs/s
	-- bookkeeping (IncidentService)
	dirty: boolean, -- IncidentUpdate pending
	publicAt: number, -- last IncidentUpdate
	positionAt: number, -- last position refresh
	appliedLevel: number, -- flee profile sent to TrafficService
	appliedFactor: number,
	appliedCommand: number, -- SuspectDriver command handed to TrafficService
	pulled: boolean, -- pullOver sent
	emptyFor: number, -- seconds with nobody attached
	acceptedAt: number?,
	ambientFor: number?, -- user id whose ambient slot this violation uses
	behind: { [number]: number }, -- seconds each unit has sat in position to auto-initiate
	toasts: { [number]: { Toast } }, -- per user id, for the HUD packets
	toastSeq: number,
	hudSeq: number,
	updateFlip: boolean, -- alternates direction / speeds updates
	passes: PursuitPasses.Tracker,
	scripted: boolean,
	closed: boolean,
}

export type Radio = {
	form: "update" | "stop" | "ack",
	kind: string,
	to: "all" | "officer",
}

local IncidentView = {}

local MODE_OF: { [string]: string } = { call = "call", stop = "stop", pursuit = "pursuit" }

-- The replicated snapshot of an incident.
function IncidentView.public(incident: Incident): Types.IncidentPublic
	local state = incident.state
	local units: { number } = {}
	for _, player in incident.units do
		table.insert(units, player.UserId)
	end
	local offered: { number }? = nil
	if incident.offeredTo and state.phase == "Reported" then
		offered = { incident.offeredTo.UserId }
	end
	local base = PursuitRewards.basePay(state, IncidentView.rewardContext(incident.def, nil))
	local fleeing = PursuitLogic.isFleeing(state) or (state.mode == "pursuit" and state.phase == "Stopping")
	local snapshot: Types.IncidentPublic = {
		id = incident.id,
		kind = incident.def.id,
		title = incident.def.title,
		phase = state.phase,
		priority = incident.def.priority,
		origin = incident.origin,
		suspectCarId = incident.carId,
		position = incident.position,
		road = incident.location.road,
		district = incident.location.district,
		heading = incident.location.heading,
		vehicleColor = incident.color,
		vehicleClass = incident.class,
		plate = incident.plate,
		reportedSpeed = incident.reportedSpeed,
		speedLimit = incident.speedLimit,
		units = units,
		createdAt = incident.createdAt,
		expiresAt = if state.phase == "Reported" then incident.expiresAt else nil,
		difficulty = incident.difficulty,
		resolve = state.resolve / state.config.Resolve.max,
		payout = base.credits,
		offeredTo = offered,
		level = if fleeing then state.level else nil,
		mode = MODE_OF[state.mode],
	}
	return snapshot
end

-- Radio data for the composer. Map names are bounded by the composer;
-- the plate is the server-generated one, never player text.
function IncidentView.info(incident: Incident, callsign: string?): DispatchComposer.Info
	return {
		kind = incident.def.id,
		incidentId = incident.id,
		callsign = callsign,
		color = incident.color,
		class = incident.class,
		plate = incident.plate,
		road = incident.location.road,
		cross = incident.location.cross,
		district = incident.location.district,
		heading = incident.location.heading,
		speed = if incident.state.mode == "pursuit" then incident.state.suspectSpeed else incident.reportedSpeed,
		level = incident.state.level,
	}
end

local UPDATES: { [string]: Radio } = {
	pursuit_started = { form = "update", kind = "pursuit_start", to = "all" },
	level = { form = "update", kind = "level", to = "all" },
	first_contact = { form = "update", kind = "first_contact", to = "officer" },
	visual_lost = { form = "update", kind = "visual_lost", to = "all" },
	arrest_open = { form = "update", kind = "arrest_open", to = "all" },
	stopping = { form = "update", kind = "yielding", to = "all" },
	bolted = { form = "update", kind = "bolted", to = "all" },
	update = { form = "update", kind = "position", to = "all" },
	stop_complied = { form = "stop", kind = "complied", to = "officer" },
	stop_fled = { form = "stop", kind = "fled", to = "all" },
	stop_abandoned = { form = "stop", kind = "abandoned", to = "all" },
	on_scene = { form = "ack", kind = "on_scene", to = "officer" },
}

local ASSETS: { [string]: boolean } = {}
for _, kind in DispatchComposer.updateKinds do
	ASSETS[kind] = true
end

-- What the radio says for one PursuitLogic event, or nil for silence.
-- "position" means: alternate the direction and speeds updates.
function IncidentView.radio(event: PursuitTypes.Event): Radio?
	local kind = event.kind
	if kind == "asset" then
		local asset = event.asset
		if asset and ASSETS[asset] then
			return { form = "update", kind = asset, to = "all" }
		end
		return nil
	elseif kind == "visual_regained" then
		return if event.value == 1 then { form = "update", kind = "visual_regained", to = "all" } else nil
	elseif kind == "resolve_step" then
		-- one "slowing" call when the suspect is clearly tiring, not every step
		return if event.value == 2 then { form = "update", kind = "slowing", to = "all" } else nil
	elseif kind == "stop_done" then
		return { form = "stop", kind = event.label or "warning", to = "officer" }
	end
	return UPDATES[kind]
end

-- Replicated result and Code 4 phrase for a PursuitLogic outcome.
function IncidentView.result(outcome: string?): (string, string)
	if outcome == "arrested" then
		return "resolved", "custody"
	elseif outcome == "warning" or outcome == "citation" then
		return "resolved", "stop"
	elseif outcome == "escaped" then
		return "escaped", "lost"
	elseif outcome == "abandoned" then
		return "expired", "cancelled"
	end
	return "cancelled", "cancelled"
end

-- Payout context for PursuitRewards. Incident types without a traffic-stop
-- outcome (stolen, BOLO, ...) that comply anyway are concluded at the
-- arrest payout.
-- Pay for this incident in Economy units. Config/Incidents gives each
-- incident type its RELATIVE value (its pay divided by the reference
-- incident's, "speeding" = 1); Config/Economy gives the size (Arrest band 1,
-- Stop.warning, Stop.citation). Economy is the single source of truth, so the
-- economy simulator's pacing holds in the live game.
local REFERENCE_INCIDENT = "speeding"

local function weighted(
	base: { credits: number, xp: number },
	value: PursuitRewards.Pay?,
	reference: PursuitRewards.Pay?
): PursuitRewards.Pay
	local creditWeight, xpWeight = 1, 1
	if value and reference and reference.credits > 0 and reference.xp > 0 then
		creditWeight = value.credits / reference.credits
		xpWeight = value.xp / reference.xp
	end
	return { credits = math.floor(base.credits * creditWeight + 0.5), xp = math.floor(base.xp * xpWeight + 0.5) }
end

function IncidentView.rewardContext(def: Incidents.IncidentDef, squadMates: number?): PursuitRewards.Context
	local reference = Incidents.get(REFERENCE_INCIDENT)
	local referenceArrest = if reference then reference.arrest else def.arrest
	local referenceWarning = if reference then reference.warning or reference.arrest else def.arrest
	local referenceCitation = if reference then reference.citation or reference.arrest else def.arrest
	local arrest =
		weighted({ credits = Economy.Arrest.credits[1], xp = Economy.Arrest.xp[1] }, def.arrest, referenceArrest)
	return {
		title = def.title,
		arrest = arrest,
		warning = weighted(Economy.Stop.warning, def.warning or def.arrest, referenceWarning),
		citation = weighted(Economy.Stop.citation, def.citation or def.arrest, referenceCitation),
		squadMates = squadMates,
	}
end

export type ProgressEvent = { name: string, amount: number? }

-- ProgressService events for one officer once the incident is over.
function IncidentView.progress(incident: Incident, officerId: number, summary: Types.RewardSummary): { ProgressEvent }
	local state = incident.state
	local officer = state.officers[officerId]
	local events: { ProgressEvent } = {}
	if not officer or not officer.attached then
		return events
	end
	local outcome = state.outcome
	if outcome == "arrested" then
		if summary.totalCredits > 0 or summary.totalXp > 0 then
			table.insert(events, { name = "arrest" })
			if officer.contacts == 0 and officer.cleanScore >= 0.999 then
				table.insert(events, { name = "clean_arrest" })
			end
			if PursuitRewards.primary(state) ~= officerId then
				table.insert(events, { name = "assist" })
			end
		end
	elseif outcome == "warning" or outcome == "citation" then
		table.insert(events, { name = "stop" })
	elseif outcome == "escaped" then
		table.insert(events, { name = "escape" })
	end
	if (outcome == "arrested" or outcome == "warning" or outcome == "citation") and incident.def.progress then
		table.insert(events, { name = incident.def.progress :: string })
	end
	if outcome ~= nil and outcome ~= "cancelled" and incident.origin == "dispatch" then
		table.insert(events, { name = "call_closed" })
	end
	return events
end

return IncidentView
