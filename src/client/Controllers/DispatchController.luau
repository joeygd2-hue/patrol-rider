--!strict
--[[
	DispatchController — the client's mirror of incidents, the call offer, the
	unit status and the radio line stream (ARCHITECTURE §6.4). No UI: the
	DispatchUiController reads these getters and Signals.

		DispatchController.getIncidents(): { Types.IncidentPublic }
		DispatchController.getActive(): Types.IncidentPublic?
		DispatchController.getOffer(): { incident, expiresAt }?
		DispatchController.IncidentChanged / IncidentClosed / OfferChanged / Line / UnitStatusChanged
		DispatchController.respond(accept); .leave(); .requestCall(); .attach(id)
		DispatchController.getRoute(): { Vector3 }?
		DispatchController.getStatus(): string; DispatchController.getCallSign(): string?

	Input actions "Respond" / "Decline" answer the current offer.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local RoutePath = require(Shared.Dispatch.RoutePath)
local Types = require(Shared.Types)
local WorldData = require(Shared.World.WorldData)
local InputController = require(script.Parent.InputController)
local VehicleController = require(script.Parent.VehicleController)

export type Offer = { incident: Types.IncidentPublic, expiresAt: number }

local DispatchController = {
	IncidentChanged = Signal.new() :: Signal.Signal<Types.IncidentPublic>,
	IncidentClosed = Signal.new() :: Signal.Signal<number, Types.IncidentOutcome>,
	OfferChanged = Signal.new() :: Signal.Signal<>,
	Line = Signal.new() :: Signal.Signal<Types.DispatchLine>,
	UnitStatusChanged = Signal.new() :: Signal.Signal<string>,
}

local ROUTE_REFRESH = 1.5 -- seconds between route rebuilds
local ROUTE_MOVE = 120 -- or when the target moved this far

local incidents: { [number]: Types.IncidentPublic } = {}
local activeId: number? = nil
local offer: Offer? = nil
local declined: { [number]: boolean } = {}
local status = "Available"
local callSign: string? = nil
local route: { Vector3 }? = nil
local routeAt = -math.huge
local routeTarget: Vector3? = nil

local function now(): number
	return workspace:GetServerTimeNow()
end

local function myId(): number
	local player = Players.LocalPlayer
	return if player then player.UserId else 0
end

local function lists(list: { number }?, id: number): boolean
	return list ~= nil and table.find(list, id) ~= nil
end

local function refreshOffer()
	local me = myId()
	local best: Types.IncidentPublic? = nil
	for id, incident in incidents do
		if
			incident.phase == "Reported"
			and lists(incident.offeredTo, me)
			and incident.expiresAt ~= nil
			and incident.expiresAt > now()
			and not declined[id]
		then
			if best == nil or incident.priority > best.priority then
				best = incident
			end
		end
	end
	local current = offer
	if best then
		if current == nil or current.incident.id ~= best.id or current.expiresAt ~= best.expiresAt then
			offer = { incident = best, expiresAt = best.expiresAt :: number }
			DispatchController.OfferChanged:Fire()
		end
	elseif current then
		offer = nil
		DispatchController.OfferChanged:Fire()
	end
end

local function store(incident: Types.IncidentPublic)
	incidents[incident.id] = incident
	local me = myId()
	if lists(incident.units, me) then
		if activeId ~= incident.id then
			route = nil
			routeAt = -math.huge
		end
		activeId = incident.id
	elseif activeId == incident.id then
		activeId = nil
		route = nil
	end
	DispatchController.IncidentChanged:Fire(incident)
end

local function onSync(list: { Types.IncidentPublic })
	table.clear(incidents)
	activeId = nil
	route = nil
	for _, incident in list do
		store(incident)
	end
	refreshOffer()
end

local function onUpdate(incident: Types.IncidentPublic)
	store(incident)
	refreshOffer()
end

local function onClosed(id: number, outcome: Types.IncidentOutcome)
	incidents[id] = nil
	declined[id] = nil
	if activeId == id then
		activeId = nil
		route = nil
	end
	DispatchController.IncidentClosed:Fire(id, outcome)
	refreshOffer()
end

local function onLine(line: Types.DispatchLine)
	if line.speaker == "system" then
		-- unit status: segments { "status.<Status>", "callsign.<sign>" }
		for _, segment in line.segments do
			local newStatus = string.match(segment, "^status%.(%a+)$")
			local sign = string.match(segment, "^callsign%.(.+)$")
			if sign then
				callSign = sign
			end
			if newStatus and newStatus ~= status then
				status = newStatus
				DispatchController.UnitStatusChanged:Fire(status)
			end
		end
		return
	end
	DispatchController.Line:Fire(line)
end

-- Every incident the server has shared, in id order. Do not mutate.
function DispatchController.getIncidents(): { Types.IncidentPublic }
	local list: { Types.IncidentPublic } = {}
	for _, incident in incidents do
		table.insert(list, incident)
	end
	table.sort(list, function(a: Types.IncidentPublic, b: Types.IncidentPublic): boolean
		return a.id < b.id
	end)
	return list
end

-- The incident this player is attached to.
function DispatchController.getActive(): Types.IncidentPublic?
	return if activeId then incidents[activeId] else nil
end

-- The call currently offered to this player, with its server-time expiry.
function DispatchController.getOffer(): Offer?
	return offer
end

-- "Available" | "EnRoute" | "OnScene" | "Busy"
function DispatchController.getStatus(): string
	return status
end

-- This unit's call sign once the server sent it (e.g. "4-Henry-21").
function DispatchController.getCallSign(): string?
	return callSign
end

-- Accepts or declines the current offer. Does not yield.
function DispatchController.respond(accept: boolean)
	local current = offer
	if not current then
		return
	end
	Net.fire("RespondIncident", current.incident.id, accept)
	if not accept then
		declined[current.incident.id] = true
	end
	offer = nil
	DispatchController.OfferChanged:Fire()
end

-- Attaches to an incident from the calls board as an assisting unit.
function DispatchController.attach(incidentId: number)
	if incidents[incidentId] then
		Net.fire("RespondIncident", incidentId, true)
	end
end

-- Leaves the active incident.
function DispatchController.leave()
	if activeId then
		Net.fire("LeaveIncident", activeId)
	end
end

-- Asks dispatch for a call now (the server enforces the cooldown).
function DispatchController.requestCall()
	Net.fire("RequestCall")
end

-- Road polyline from the player's car to the active incident; nil when not
-- attached, not driving, or no route exists. Rebuilt at most every 1.5 s.
function DispatchController.getRoute(): { Vector3 }?
	local active = DispatchController.getActive()
	local model = VehicleController.getModel()
	if not active or not model then
		return nil
	end
	local target = active.position
	local time = os.clock()
	local moved = routeTarget == nil or (routeTarget - target).Magnitude > ROUTE_MOVE
	if route == nil or moved or time - routeAt >= ROUTE_REFRESH then
		local pivot = model:GetPivot()
		route = RoutePath.build(WorldData.get().graph, pivot.Position, pivot.LookVector, target)
		routeAt = time
		routeTarget = target
	end
	return route
end

-- Drops an offer whose ring ran out. Driven from Heartbeat; does not yield.
function DispatchController.step()
	local current = offer
	if current and now() >= current.expiresAt then
		offer = nil
		DispatchController.OfferChanged:Fire()
	end
end

function DispatchController.Init(_self: any)
	Net.on("IncidentSync", onSync)
	Net.on("IncidentUpdate", onUpdate)
	Net.on("IncidentClosed", onClosed)
	Net.on("DispatchLine", onLine)
end

function DispatchController.Start(_self: any)
	InputController.Action:Connect(function(actionId: string, pressed: boolean)
		if not pressed then
			return
		end
		if actionId == "Respond" then
			DispatchController.respond(true)
		elseif actionId == "Decline" then
			DispatchController.respond(false)
		end
	end)
	RunService.Heartbeat:Connect(function()
		DispatchController.step()
	end)
end

return DispatchController
