-- Snapshot codec: round trip within quantisation, packet size budget,
-- splitting, flags, malformed input, sequence wrap.

return function(t)
	local expect = t.expect
	local TrafficCodec, TrafficConfig, TrafficModel, WorldData

	t.beforeEach(function()
		local env = t.newEnv({ side = "server" })
		TrafficCodec = env.require("ReplicatedStorage/Shared/Traffic/TrafficCodec")
		TrafficConfig = env.require("ReplicatedStorage/Shared/Config/TrafficConfig")
		TrafficModel = env.require("ReplicatedStorage/Shared/Traffic/TrafficModel")
		WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
	end)

	local function record(id: number): any
		return {
			id = id,
			laneId = 1000 + id,
			s = 12.3 + id * 41.7,
			lateral = -10.6 + id * 0.3,
			speed = 98.76 + id,
			accel = -3.2,
			flags = id % 256,
			lateralVelocity = 2.5,
		}
	end

	t.describe("TrafficCodec", function()
		t.it("round-trips every field within its quantum", function()
			local records = {}
			for id = 1, 40 do
				records[id] = record(id)
			end
			local packets = TrafficCodec.encode(records, 40, 12345.678, 77)
			expect(#packets).toBe(1)
			local decoded = TrafficCodec.decode(packets[1])
			expect(decoded).toBeTruthy()
			expect(decoded.seq).toBe(77)
			expect(decoded.part).toBe(1)
			expect(decoded.parts).toBe(1)
			expect(decoded.time).toBeNear(12345.678, 1e-9)
			expect(#decoded.cars).toBe(40)
			local codec = TrafficConfig.Codec
			for index, car in decoded.cars do
				local source = records[index]
				expect(car.id).toBe(source.id)
				expect(car.laneId).toBe(source.laneId)
				expect(car.s).toBeNear(source.s, codec.SQuantum / 2 + 1e-9)
				expect(car.lateral).toBeNear(source.lateral, codec.LateralQuantum / 2 + 1e-9)
				expect(car.speed).toBeNear(source.speed, codec.SpeedQuantum / 2 + 1e-9)
				expect(car.accel).toBeNear(source.accel, codec.AccelQuantum / 2 + 1e-9)
				expect(car.flags).toBe(source.flags)
				expect(car.lateralVelocity).toBeNear(2.5, 0.125)
			end
		end)

		t.it("keeps every packet within the unreliable budget and splits large sets", function()
			local records = {}
			for id = 1, 200 do
				records[id] = record(id)
			end
			local max = TrafficConfig.Codec.MaxPacketBytes
			local packets = TrafficCodec.encode(records, 200, 1, 5)
			expect(#packets).toBe(math.ceil(200 / TrafficCodec.MAX_PER_PACKET))
			local seen = {}
			for index, packet in packets do
				expect(buffer.len(packet)).toBeLessOrEqual(max)
				local decoded = TrafficCodec.decode(packet)
				expect(decoded.part).toBe(index)
				expect(decoded.parts).toBe(#packets)
				for _, car in decoded.cars do
					expect(seen[car.id]).toBeNil()
					seen[car.id] = true
				end
			end
			for id = 1, 200 do
				expect(seen[id]).toBe(true)
			end
			-- a full server (70 cars) fits in one packet
			local one = TrafficCodec.encode(records, TrafficConfig.Service.MaxCars, 1, 5)
			expect(#one).toBe(1)
			print(string.format("snapshot: 70 cars = %d bytes (budget %d)", buffer.len(one[1]), max))
			-- an empty set still produces a (header-only) packet
			local empty = TrafficCodec.encode({}, 0, 1, 5)
			expect(#empty).toBe(1)
			expect(#TrafficCodec.decode(empty[1]).cars).toBe(0)
		end)

		t.it("covers the real plan: every lane length fits the s field", function()
			local graph = WorldData.get().graph
			local info = TrafficModel.laneInfo(graph)
			expect(info.maxLength).toBeLessThan(TrafficCodec.MAX_S)
			expect(graph.laneCount).toBeLessThan(65536)
		end)

		t.it("clamps out-of-range and NaN values instead of erroring", function()
			local bad = {
				id = 3,
				laneId = 4,
				s = 0 / 0,
				lateral = 1e9,
				speed = -5,
				accel = -1e9,
				flags = 511,
				lateralVelocity = 0 / 0,
			}
			local decoded = TrafficCodec.decode(TrafficCodec.encode({ bad }, 1, 0, 0)[1])
			local car = decoded.cars[1]
			expect(car.s).toBe(0)
			expect(car.lateral).toBeNear(127 * TrafficConfig.Codec.LateralQuantum, 1e-9)
			expect(car.speed).toBe(0)
			expect(car.flags).toBe(255)
		end)

		t.it("rejects malformed packets", function()
			expect(TrafficCodec.decode(buffer.create(3))).toBeNil()
			local packet = TrafficCodec.encode({ record(1) }, 1, 0, 0)[1]
			buffer.writeu8(packet, 0, 99)
			expect(TrafficCodec.decode(packet)).toBeNil()
			local truncated = buffer.create(TrafficCodec.HEADER_BYTES)
			buffer.writeu8(truncated, 0, TrafficCodec.VERSION)
			buffer.writeu8(truncated, 13, 5)
			expect(TrafficCodec.decode(truncated)).toBeNil()
		end)

		t.it("converts flags both ways and compares wrapping sequence numbers", function()
			for n = 0, 255 do
				expect(TrafficCodec.tableToFlags(TrafficCodec.flagsToTable(n))).toBe(n)
			end
			local flags = TrafficCodec.flagsToTable(0)
			TrafficCodec.applyFlags(flags, 8 + 16)
			expect(flags.hazards).toBe(true)
			expect(flags.crashed).toBe(true)
			expect(flags.braking).toBe(false)
			expect(TrafficCodec.seqDelta(2, 65534)).toBe(4)
			expect(TrafficCodec.seqDelta(65534, 2)).toBe(-4)
			expect(TrafficCodec.seqDelta(10, 10)).toBe(0)
		end)
	end)
end
