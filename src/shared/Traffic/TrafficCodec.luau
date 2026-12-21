--!strict
--[[
	TrafficCodec — compact `buffer` packets for the TrafficSnapshot
	unreliable remote (≤ TrafficConfig.Codec.MaxPacketBytes each).

	Packet (little-endian, offsets in bytes)
	  0  u8   version (1)
	  1  u16  sequence (wraps; per recipient)
	  3  u8   part index (1-based)
	  4  u8   part count
	  5  f64  server time of the state (workspace:GetServerTimeNow())
	  13 u8   car count n
	  14 n × 12-byte records:
	       u16 car id · u16 lane id · u16 s (SQuantum studs) · i8 lateral
	       (LateralQuantum) · u16 speed (SpeedQuantum) · i8 acceleration
	       (AccelQuantum) · u8 flags · i8 lateral velocity (0.25 studs/s)

	Flags bits: see TrafficModel.Flag (braking, indicators, hazards, crashed,
	pulled over, fleeing, headlights).
]]

local TrafficConfig = require(script.Parent.Parent.Config.TrafficConfig)
local Types = require(script.Parent.Parent.Types)

local CODEC = TrafficConfig.Codec

local TrafficCodec = {}

TrafficCodec.VERSION = 1
TrafficCodec.HEADER_BYTES = 14
TrafficCodec.RECORD_BYTES = 12
TrafficCodec.MAX_PER_PACKET = math.floor((CODEC.MaxPacketBytes - 14) / 12)
TrafficCodec.MAX_S = 65535 * CODEC.SQuantum

export type CarRecord = {
	id: number,
	laneId: number,
	s: number,
	lateral: number,
	speed: number,
	accel: number,
	flags: number,
	lateralVelocity: number,
}

export type Packet = {
	seq: number,
	part: number,
	parts: number,
	time: number,
	cars: { CarRecord },
}

local function quantize(value: number, quantum: number, low: number, high: number): number
	local q = math.floor(value / quantum + 0.5)
	if q ~= q then
		q = 0
	end
	return math.clamp(q, low, high)
end

-- Encodes records[first .. last] into one packet.
local function encodeRange(
	records: { CarRecord },
	first: number,
	last: number,
	time: number,
	seq: number,
	part: number,
	parts: number
): buffer
	local n = last - first + 1
	local b = buffer.create(TrafficCodec.HEADER_BYTES + n * TrafficCodec.RECORD_BYTES)
	buffer.writeu8(b, 0, TrafficCodec.VERSION)
	buffer.writeu16(b, 1, seq % 65536)
	buffer.writeu8(b, 3, part)
	buffer.writeu8(b, 4, parts)
	buffer.writef64(b, 5, time)
	buffer.writeu8(b, 13, n)
	local offset = TrafficCodec.HEADER_BYTES
	for index = first, last do
		local r = records[index]
		buffer.writeu16(b, offset, r.id)
		buffer.writeu16(b, offset + 2, r.laneId)
		buffer.writeu16(b, offset + 4, quantize(r.s, CODEC.SQuantum, 0, 65535))
		buffer.writei8(b, offset + 6, quantize(r.lateral, CODEC.LateralQuantum, -127, 127))
		buffer.writeu16(b, offset + 7, quantize(r.speed, CODEC.SpeedQuantum, 0, 65535))
		buffer.writei8(b, offset + 9, quantize(r.accel, CODEC.AccelQuantum, -127, 127))
		buffer.writeu8(b, offset + 10, bit32.band(r.flags, 255))
		buffer.writei8(b, offset + 11, quantize(r.lateralVelocity, 0.25, -127, 127))
		offset += TrafficCodec.RECORD_BYTES
	end
	return b
end

-- Splits `records[1..count]` into as few packets as the size budget allows.
-- An empty list still yields one (empty) packet so clients see time pass.
function TrafficCodec.encode(records: { CarRecord }, count: number, time: number, seq: number): { buffer }
	local perPacket = TrafficCodec.MAX_PER_PACKET
	local parts = math.max(1, math.ceil(count / perPacket))
	local packets: { buffer } = {}
	for part = 1, parts do
		local first = (part - 1) * perPacket + 1
		local last = math.min(count, part * perPacket)
		table.insert(packets, encodeRange(records, first, last, time, seq, part, parts))
	end
	return packets
end

-- Decodes one packet. Returns nil for malformed input (wrong version or size).
function TrafficCodec.decode(b: buffer): Packet?
	local size = buffer.len(b)
	if size < TrafficCodec.HEADER_BYTES or buffer.readu8(b, 0) ~= TrafficCodec.VERSION then
		return nil
	end
	local n = buffer.readu8(b, 13)
	if size < TrafficCodec.HEADER_BYTES + n * TrafficCodec.RECORD_BYTES then
		return nil
	end
	local cars: { CarRecord } = {}
	local offset = TrafficCodec.HEADER_BYTES
	for _ = 1, n do
		table.insert(cars, {
			id = buffer.readu16(b, offset),
			laneId = buffer.readu16(b, offset + 2),
			s = buffer.readu16(b, offset + 4) * CODEC.SQuantum,
			lateral = buffer.readi8(b, offset + 6) * CODEC.LateralQuantum,
			speed = buffer.readu16(b, offset + 7) * CODEC.SpeedQuantum,
			accel = buffer.readi8(b, offset + 9) * CODEC.AccelQuantum,
			flags = buffer.readu8(b, offset + 10),
			lateralVelocity = buffer.readi8(b, offset + 11) * 0.25,
		})
		offset += TrafficCodec.RECORD_BYTES
	end
	return {
		seq = buffer.readu16(b, 1),
		part = buffer.readu8(b, 3),
		parts = buffer.readu8(b, 4),
		time = buffer.readf64(b, 5),
		cars = cars,
	}
end

-- Bit field -> Types.TrafficFlags.
function TrafficCodec.flagsToTable(flags: number): Types.TrafficFlags
	local function bit(mask: number): boolean
		return bit32.band(flags, mask) ~= 0
	end
	return {
		braking = bit(1),
		indicatorLeft = bit(2),
		indicatorRight = bit(4),
		hazards = bit(8),
		crashed = bit(16),
		pulledOver = bit(32),
		fleeing = bit(64),
		headlights = bit(128),
	}
end

-- Writes the bits of `flags` into an existing Types.TrafficFlags table.
function TrafficCodec.applyFlags(target: Types.TrafficFlags, flags: number)
	target.braking = bit32.band(flags, 1) ~= 0
	target.indicatorLeft = bit32.band(flags, 2) ~= 0
	target.indicatorRight = bit32.band(flags, 4) ~= 0
	target.hazards = bit32.band(flags, 8) ~= 0
	target.crashed = bit32.band(flags, 16) ~= 0
	target.pulledOver = bit32.band(flags, 32) ~= 0
	target.fleeing = bit32.band(flags, 64) ~= 0
	target.headlights = bit32.band(flags, 128) ~= 0
end

-- Types.TrafficFlags -> bit field.
function TrafficCodec.tableToFlags(t: Types.TrafficFlags): number
	local n = 0
	if t.braking then
		n += 1
	end
	if t.indicatorLeft then
		n += 2
	end
	if t.indicatorRight then
		n += 4
	end
	if t.hazards then
		n += 8
	end
	if t.crashed then
		n += 16
	end
	if t.pulledOver then
		n += 32
	end
	if t.fleeing then
		n += 64
	end
	if t.headlights then
		n += 128
	end
	return n
end

-- Signed difference a - b of two 16-bit sequence numbers (wrap-aware).
function TrafficCodec.seqDelta(a: number, b: number): number
	local d = (a - b) % 65536
	if d >= 32768 then
		d -= 65536
	end
	return d
end

return TrafficCodec
