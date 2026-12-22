--!strict
--[[
	PursuitHudCodec — packs a Types.PursuitHud into a small buffer for the
	unreliable PursuitHud remote (~8 Hz) and unpacks it on the client.

	A dictionary with every optional field set is close to the 900-byte
	budget of an unreliable remote; this layout is 77 bytes plus 7 per toast.
	Fractions travel as u16 (0..65535), distances and timers as f32.

		local packet = PursuitHudCodec.encode(hud)            -- server
		local hud = PursuitHudCodec.decode(packet)            -- client; nil if malformed
]]

local PursuitConfig = require(script.Parent.Parent.Config.PursuitConfig)
local SuspectConfig = require(script.Parent.Parent.Config.SuspectConfig)
local Types = require(script.Parent.Parent.Types)

local PursuitHudCodec = {}

local VERSION = 2
local HEADER = 77
local TOAST = 7
local MAX_TOASTS = 4

local PHASES: { Types.IncidentPhase } =
	{ "Reported", "Responding", "Pursuit", "Escalated", "Stopping", "Resolved", "Failed" }
local MODES = { "pursuit", "stop" }
local VISUALS = { "solid", "grace", "search" }
local AIR = { "enroute", "overhead", "holding", "searching" }
local LABELS =
	{ PursuitConfig.Precision.close.label, PursuitConfig.Precision.precision.label, SuspectConfig.Beaten.label }
local MOVES = { "run", "brake", "cut", "juke", "swipe", "exit", "slip" }
local DRIVERS: { string } = {}
for index, id in SuspectConfig.StyleOrder do
	DRIVERS[index] = SuspectConfig.Styles[id].label
end

local FLAG_CONTACT = 1
local FLAG_ARREST_OPEN = 2
local FLAG_DART_READY = 4
local FLAG_CAN_SECURE = 8
local FLAG_ESCAPE = 16
local FLAG_LAST_KNOWN = 32
local FLAG_PULSE_LOCK = 64
local FLAG_MOVE_NOW = 128

PursuitHudCodec.maxSize = HEADER + TOAST * MAX_TOASTS

local function indexOf(list: { string }, value: string?): number
	if value == nil then
		return 0
	end
	return table.find(list, value) or 0
end

local function unit(value: number?): number
	local number = value or 0
	if number ~= number then
		return 0
	end
	return math.floor(math.clamp(number, 0, 1) * 65535 + 0.5)
end

local function finite(value: number?): number
	local number = value or 0
	if number ~= number or number == math.huge or number == -math.huge then
		return 0
	end
	return number
end

-- Packs a HUD snapshot. Never errors on out-of-range values (they are clamped).
function PursuitHudCodec.encode(hud: Types.PursuitHud): buffer
	local toasts = hud.toasts or {}
	local toastCount = math.min(#toasts, MAX_TOASTS)
	local packet = buffer.create(HEADER + TOAST * toastCount)

	local flags = 0
	if hud.inContact then
		flags += FLAG_CONTACT
	end
	if hud.arrestOpen then
		flags += FLAG_ARREST_OPEN
	end
	if hud.dartReady then
		flags += FLAG_DART_READY
	end
	if hud.canSecure then
		flags += FLAG_CAN_SECURE
	end
	if hud.escapeTimer ~= nil then
		flags += FLAG_ESCAPE
	end
	if hud.lastKnown ~= nil then
		flags += FLAG_LAST_KNOWN
	end
	if hud.pulseLock ~= nil then
		flags += FLAG_PULSE_LOCK
	end
	if hud.moveNow then
		flags += FLAG_MOVE_NOW
	end

	buffer.writeu8(packet, 0, VERSION)
	buffer.writeu16(packet, 1, math.floor(finite(hud.seq)) % 65536)
	buffer.writeu32(packet, 3, math.clamp(math.floor(finite(hud.incidentId)), 0, 4294967295))
	buffer.writeu8(packet, 7, indexOf(PHASES :: { string }, hud.phase))
	buffer.writeu8(packet, 8, indexOf(MODES, hud.mode))
	buffer.writeu8(packet, 9, math.clamp(math.floor(finite(hud.level)), 0, 255))
	buffer.writeu8(packet, 10, flags)
	buffer.writeu8(packet, 11, indexOf(VISUALS, hud.visual))
	buffer.writeu8(packet, 12, indexOf(AIR, hud.air))
	buffer.writeu8(packet, 13, math.clamp(math.floor(finite(hud.unitsInContact)), 0, 255))
	buffer.writeu8(packet, 14, math.clamp(math.floor(finite(hud.combo)), 0, 255))
	buffer.writeu8(packet, 15, toastCount)
	buffer.writeu16(packet, 16, unit(hud.resolve))
	buffer.writeu16(packet, 18, unit(hud.arrestProgress))
	buffer.writeu16(packet, 20, unit(hud.cleanScore))
	buffer.writeu16(packet, 22, unit(hud.gap))
	buffer.writeu16(packet, 24, unit(hud.focus))
	buffer.writeu16(packet, 26, unit(hud.pulseCharge))
	buffer.writeu16(packet, 28, unit(hud.pulseLock))
	buffer.writeu16(packet, 30, unit(hud.secureProgress))
	buffer.writeu16(packet, 32, math.clamp(math.floor(finite(hud.multiplier or 1) * 1000 + 0.5), 0, 65535))
	buffer.writef32(packet, 34, finite(hud.distance))
	buffer.writef32(packet, 38, finite(hud.suspectSpeed))
	buffer.writef32(packet, 42, finite(hud.elapsed))
	buffer.writef32(packet, 46, finite(hud.escapeTimer))
	buffer.writef32(packet, 50, finite(hud.boost))
	buffer.writef32(packet, 54, finite(hud.dartTimer))
	buffer.writef32(packet, 58, finite(hud.searchRadius))
	local lastKnown = hud.lastKnown
	if lastKnown then
		buffer.writef32(packet, 62, finite(lastKnown.X))
		buffer.writef32(packet, 66, finite(lastKnown.Y))
		buffer.writef32(packet, 70, finite(lastKnown.Z))
	end
	buffer.writeu8(packet, 74, indexOf(DRIVERS, hud.driver))
	buffer.writeu8(packet, 75, indexOf(MOVES, hud.move))
	buffer.writei8(packet, 76, math.sign(finite(hud.moveSide)))

	for index = 1, toastCount do
		-- the newest toasts win when there are more than fit
		local toast = toasts[#toasts - toastCount + index]
		local offset = HEADER + (index - 1) * TOAST
		buffer.writeu16(packet, offset, math.floor(finite(toast.seq)) % 65536)
		buffer.writeu8(packet, offset + 2, indexOf(LABELS, toast.label))
		buffer.writeu16(packet, offset + 3, math.clamp(math.floor(finite(toast.credits)), 0, 65535))
		buffer.writeu16(packet, offset + 5, math.clamp(math.floor(finite(toast.xp)), 0, 65535))
	end
	return packet
end

-- Unpacks a HUD snapshot; nil when the packet is not one of ours.
function PursuitHudCodec.decode(packet: any): Types.PursuitHud?
	if typeof(packet) ~= "buffer" then
		return nil
	end
	local size = buffer.len(packet)
	if size < HEADER or buffer.readu8(packet, 0) ~= VERSION then
		return nil
	end
	local toastCount = buffer.readu8(packet, 15)
	if toastCount > MAX_TOASTS or size < HEADER + TOAST * toastCount then
		return nil
	end
	local phase = PHASES[buffer.readu8(packet, 7)]
	if not phase then
		return nil
	end
	local flags = buffer.readu8(packet, 10)
	local function flag(bit: number): boolean
		return bit32.band(flags, bit) ~= 0
	end
	local function fraction(offset: number): number
		return buffer.readu16(packet, offset) / 65535
	end

	local toasts: { { seq: number, label: string, credits: number, xp: number } } = {}
	for index = 1, toastCount do
		local offset = HEADER + (index - 1) * TOAST
		toasts[index] = {
			seq = buffer.readu16(packet, offset),
			label = LABELS[buffer.readu8(packet, offset + 2)] or "BONUS",
			credits = buffer.readu16(packet, offset + 3),
			xp = buffer.readu16(packet, offset + 5),
		}
	end

	local hud: Types.PursuitHud = {
		seq = buffer.readu16(packet, 1),
		incidentId = buffer.readu32(packet, 3),
		phase = phase,
		mode = MODES[buffer.readu8(packet, 8)],
		level = buffer.readu8(packet, 9),
		inContact = flag(FLAG_CONTACT),
		arrestOpen = flag(FLAG_ARREST_OPEN),
		dartReady = flag(FLAG_DART_READY),
		canSecure = flag(FLAG_CAN_SECURE),
		visual = VISUALS[buffer.readu8(packet, 11)],
		air = AIR[buffer.readu8(packet, 12)],
		unitsInContact = buffer.readu8(packet, 13),
		combo = buffer.readu8(packet, 14),
		resolve = fraction(16),
		arrestProgress = fraction(18),
		cleanScore = fraction(20),
		gap = fraction(22),
		focus = fraction(24),
		pulseCharge = fraction(26),
		pulseLock = if flag(FLAG_PULSE_LOCK) then fraction(28) else nil,
		secureProgress = fraction(30),
		multiplier = buffer.readu16(packet, 32) / 1000,
		distance = buffer.readf32(packet, 34),
		suspectSpeed = buffer.readf32(packet, 38),
		elapsed = buffer.readf32(packet, 42),
		escapeTimer = if flag(FLAG_ESCAPE) then buffer.readf32(packet, 46) else nil,
		boost = buffer.readf32(packet, 50),
		dartTimer = buffer.readf32(packet, 54),
		searchRadius = if flag(FLAG_LAST_KNOWN) then buffer.readf32(packet, 58) else nil,
		lastKnown = if flag(FLAG_LAST_KNOWN)
			then Vector3.new(buffer.readf32(packet, 62), buffer.readf32(packet, 66), buffer.readf32(packet, 70))
			else nil,
		driver = DRIVERS[buffer.readu8(packet, 74)],
		move = MOVES[buffer.readu8(packet, 75)],
		moveSide = buffer.readi8(packet, 76),
		moveNow = flag(FLAG_MOVE_NOW),
		toasts = toasts,
	}
	return hud
end

return PursuitHudCodec
