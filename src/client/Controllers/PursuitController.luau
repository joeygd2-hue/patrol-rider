--!strict
--[[
	PursuitController — the client side of a stop or pursuit (ARCHITECTURE
	§6.4). Decodes the server's PursuitHud packets (newest wins), smooths the
	bars for display, raises toasts once each, exposes gadget state and sends
	officer actions. No UI: PursuitUiController reads these.

		PursuitController.getHud(): Types.PursuitHud?      -- smoothed; nil outside a stop / pursuit
		PursuitController.getTarget(): Types.PursuitHud?   -- the latest packet, unsmoothed
		PursuitController.getGadgets(): { Gadget }          -- slot 1 Pulse Disabler, slot 2 Tracker Dart
		PursuitController.Changed: Signal<>                 -- a packet arrived or the HUD ended
		PursuitController.Toast: Signal<string, number, number>
		PursuitController.Ended: Signal<Types.RewardSummary>
		PursuitController.useGadget(slot); .secure(); .warn(); .boost()

	secure() confirms a yielded suspect in a pursuit; in a traffic stop it
	issues the citation (warn() gives the warning instead). Input actions:
	"Gadget1", "Gadget2", "Secure", "Boost". The server decides every outcome.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local PursuitHudCodec = require(Shared.Pursuit.PursuitHudCodec)
local Types = require(Shared.Types)
local DispatchController = require(script.Parent.DispatchController)
local InputController = require(script.Parent.InputController)
local VehicleController = require(script.Parent.VehicleController)

export type Gadget = { id: string, ready: boolean, charge: number, active: boolean }

local PursuitController = {
	Changed = Signal.new() :: Signal.Signal<>,
	Toast = Signal.new() :: Signal.Signal<string, number, number>,
	Ended = Signal.new() :: Signal.Signal<Types.RewardSummary>,
}

local STALE_SECONDS = 2 -- no packet for this long: the HUD is gone
local SMOOTH_RATE = 10 -- 1/s; bars close ~63% of the gap in 0.1 s
local SMOOTHED = { "resolve", "distance", "arrestProgress", "focus", "pulseCharge", "gap", "secureProgress" }
local CONTACT_SPEED = 12 -- studs/s of impact worth reporting
local CONTACT_GAP = 0.6 -- seconds between reports
local SUSPECT_REACH = 30 -- studs: an impact this close to the suspect is reported as one

local target: Types.PursuitHud? = nil
local shown: Types.PursuitHud? = nil
local lastSeq: number? = nil
local lastIncident: number? = nil
local lastPacketAt = -math.huge
local lastToastSeq = 0
local boosting = false
local lastContactAt = -math.huge

local function clear()
	if target or shown then
		target = nil
		shown = nil
		lastSeq = nil
		if boosting then
			boosting = false
			VehicleController.setBoost(false)
		end
		PursuitController.Changed:Fire()
	end
end

-- True when `seq` is newer than `last` on the 16-bit sequence circle.
local function newer(seq: number, last: number?): boolean
	if last == nil then
		return true
	end
	local delta = (seq - last) % 65536
	return delta ~= 0 and delta < 32768
end

local function onPacket(packet: any)
	local hud = PursuitHudCodec.decode(packet)
	if not hud then
		return
	end
	if hud.incidentId ~= lastIncident then
		lastIncident = hud.incidentId
		lastSeq = nil
		lastToastSeq = 0
		shown = nil
	end
	local seq = hud.seq or 0
	if not newer(seq, lastSeq) then
		return -- out of order (unreliable remote)
	end
	lastSeq = seq
	lastPacketAt = os.clock()
	target = hud
	if shown == nil then
		shown = table.clone(hud)
	else
		-- discrete fields follow at once; bars are eased in step()
		local eased: { [string]: any } = {}
		for _, key in SMOOTHED do
			eased[key] = (shown :: any)[key]
		end
		local copy = table.clone(hud) :: any
		for key, value in eased do
			copy[key] = value
		end
		shown = copy
	end
	for _, toast in hud.toasts or {} do
		if toast.seq > lastToastSeq then
			lastToastSeq = toast.seq
			PursuitController.Toast:Fire(toast.label, toast.credits, toast.xp)
		end
	end
	local boostWindow = (hud.boost or 0) > 0
	if boostWindow ~= boosting then
		boosting = boostWindow
		VehicleController.setBoost(boostWindow)
	end
	PursuitController.Changed:Fire()
end

local function send(action: string)
	local hud = target
	if hud then
		Net.fire("PursuitAction", hud.incidentId, action)
	end
end

-- Smoothed HUD state for display; nil outside a stop / pursuit.
function PursuitController.getHud(): Types.PursuitHud?
	return shown
end

-- The latest server packet, unsmoothed.
function PursuitController.getTarget(): Types.PursuitHud?
	return target
end

-- Gadget slots for the HUD: 1 Pulse Disabler (charge = cooldown ring), 2 Tracker Dart.
function PursuitController.getGadgets(): { Gadget }
	local hud = target
	if not hud or hud.mode ~= "pursuit" then
		return {
			{ id = "pulse", ready = false, charge = 0, active = false },
			{ id = "dart", ready = false, charge = 0, active = false },
		}
	end
	return {
		{ id = "pulse", ready = hud.pulseCharge >= 1, charge = hud.pulseCharge, active = hud.pulseLock ~= nil },
		{
			id = "dart",
			ready = hud.dartReady == true,
			charge = if hud.dartReady then 1 else 0,
			active = (hud.dartTimer or 0) > 0,
		},
	}
end

-- Fires gadget `slot` (1 Pulse Disabler, 2 Tracker Dart). Does not yield.
function PursuitController.useGadget(slot: number)
	if slot == 1 then
		send("pulse")
	elseif slot == 2 then
		send("dart")
	end
end

-- Confirms a yielded suspect (pursuit) or issues the citation (traffic stop).
function PursuitController.secure()
	local hud = target
	if not hud then
		return
	end
	send(if hud.mode == "stop" then "citation" else "secure")
end

-- Concludes a traffic stop with a warning.
function PursuitController.warn()
	local hud = target
	if hud and hud.mode == "stop" then
		send("warning")
	end
end

-- Spends Focus on a boost window (the server checks the Focus bar).
function PursuitController.boost()
	send("boost")
end

-- Eases the bars and drops a HUD that stopped arriving. Driven from
-- Heartbeat; does not yield.
function PursuitController.step(dt: number)
	if target and os.clock() - lastPacketAt > STALE_SECONDS then
		clear()
		return
	end
	local goal = target :: any
	local current = shown :: any
	if not goal or not current then
		return
	end
	local alpha = 1 - math.exp(-SMOOTH_RATE * dt)
	for _, key in SMOOTHED do
		local to = goal[key]
		local from = current[key]
		if type(to) == "number" and type(from) == "number" then
			current[key] = from + (to - from) * alpha
		else
			current[key] = to
		end
	end
end

local function onImpact(relativeSpeed: number, _position: Vector3)
	local hud = target
	if not hud or hud.mode ~= "pursuit" or relativeSpeed < CONTACT_SPEED then
		return
	end
	local time = os.clock()
	if time - lastContactAt < CONTACT_GAP then
		return
	end
	lastContactAt = time
	local active = DispatchController.getActive()
	local suspect = if active then active.suspectCarId else nil
	-- the server re-checks distances; a report can only cost this player
	if suspect and hud.distance <= SUSPECT_REACH then
		Net.fire("ReportContact", "suspect", suspect, math.min(relativeSpeed, 1000))
	else
		Net.fire("ReportContact", "world", nil, math.min(relativeSpeed, 1000))
	end
end

function PursuitController.Init(_self: any)
	Net.on("PursuitHud", onPacket)
	Net.on("RewardSummary", function(summary: Types.RewardSummary)
		PursuitController.Ended:Fire(summary)
		clear()
	end)
	Net.on("IncidentClosed", function(id: number)
		if target and target.incidentId == id then
			clear()
		end
	end)
end

function PursuitController.Start(_self: any)
	InputController.Action:Connect(function(actionId: string, pressed: boolean)
		if not pressed then
			return
		end
		if actionId == "Gadget1" then
			PursuitController.useGadget(1)
		elseif actionId == "Gadget2" then
			PursuitController.useGadget(2)
		elseif actionId == "Secure" then
			PursuitController.secure()
		elseif actionId == "Boost" then
			PursuitController.boost()
		end
	end)
	VehicleController.Impact:Connect(onImpact)
	RunService.Heartbeat:Connect(function(dt: number)
		PursuitController.step(dt)
	end)
end

return PursuitController
