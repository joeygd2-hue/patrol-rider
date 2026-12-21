-- DispatchService in the harness: call signs, unit status, and the per-player
-- radio channel (no overlap, priority pre-emption, stale lines dropped).

return function(t)
	local expect = t.expect
	local env, DispatchService, CallSign

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		local Net = env.require("ReplicatedStorage/Shared/Core/Net")
		Net.setup()
		DispatchService = env.require("ServerScriptService/Server/Services/DispatchService")
		CallSign = env.require("ReplicatedStorage/Shared/Dispatch/CallSign")
		DispatchService:Init()
		DispatchService:Start()
	end)

	local function info(extra: any?): any
		local data = {
			kind = "speeding",
			incidentId = 7,
			color = "blue",
			class = "coupe",
			plate = "MC0412",
			road = "Harbor Way",
			cross = "Fifth Street",
			district = "Old Town",
			heading = "northbound",
			speed = 170,
		}
		for key, value in extra or {} do
			data[key] = value
		end
		return data
	end

	local function lines(player: any): { any }
		local out = {}
		for _, sent in env.sent("DispatchLine", player) do
			table.insert(out, sent.args[1])
		end
		return out
	end

	local function voiced(player: any): { any }
		local out = {}
		for _, line in lines(player) do
			if line.speaker ~= "system" then
				table.insert(out, line)
			end
		end
		return out
	end

	t.describe("call signs and status", function()
		t.it("gives every unit a unique call sign that never contains the username", function()
			local seen = {}
			for index = 1, 60 do
				local player = env.addPlayer("Officer" .. index, 1000 + index)
				local sign = DispatchService.getCallSign(player)
				expect(CallSign.parse(sign)).toBeTruthy()
				expect(string.find(sign, player.Name, 1, true)).toBeNil()
				expect(seen[sign]).toBeNil()
				seen[sign] = true
			end
		end)

		t.it("keeps the same sign for the same user id and frees it on leave", function()
			local player = env.addPlayer("Rookie", 4242)
			local sign = DispatchService.getCallSign(player)
			expect(sign).toBe(CallSign.format(CallSign.derive(4242)))
			env.removePlayer(player)
			local again = env.addPlayer("Rookie", 4242)
			expect(DispatchService.getCallSign(again)).toBe(sign)
		end)

		t.it("reports status changes as system lines and returns from Busy by itself", function()
			local player = env.addPlayer("Rookie", 77)
			local changes = {}
			DispatchService.StatusChanged:Connect(function(_who, status)
				table.insert(changes, status)
			end)
			expect(DispatchService.isAvailable(player)).toBe(true)
			DispatchService.setStatus(player, "EnRoute")
			DispatchService.setStatus(player, "EnRoute") -- no duplicate
			DispatchService.setStatus(player, "Busy", 3)
			env.advance(0.1, 20)
			expect(DispatchService.getStatus(player)).toBe("Busy")
			env.advance(0.1, 15)
			expect(DispatchService.getStatus(player)).toBe("Available")
			expect(changes).toEqual({ "EnRoute", "Busy", "Available" })
			local system = {}
			for _, line in lines(player) do
				if line.speaker == "system" then
					table.insert(system, line)
				end
			end
			expect(#system).toBe(3)
			expect(system[1].segments).toContain("status.EnRoute")
		end)
	end)

	t.describe("radio channel", function()
		t.it("never overlaps two lines on one channel", function()
			local player = env.addPlayer("Rookie", 81)
			DispatchService.call(player, info())
			DispatchService.update(player, "direction", info())
			DispatchService.ack(player, "enroute", info())
			local times = {}
			for _ = 1, 200 do
				local before = #voiced(player)
				env.advance(0.05)
				if #voiced(player) > before then
					table.insert(times, env.serverTime())
				end
			end
			local said = voiced(player)
			expect(#said).toBe(3)
			for index = 2, #said do
				local RadioQueue = env.require("ReplicatedStorage/Shared/Dispatch/RadioQueue")
				local gap = times[index] - times[index - 1]
				expect(gap).toBeGreaterOrEqual(RadioQueue.estimateDuration(said[index - 1].text) - 0.11)
			end
			-- line ids increase
			for index = 2, #said do
				expect(said[index].id).toBeGreaterThan(said[index - 1].id)
			end
		end)

		t.it("lets a higher priority line go ahead of queued routine ones", function()
			local player = env.addPlayer("Rookie", 82)
			DispatchService.call(player, info()) -- goes on air at the next pump
			env.advance(0.1, 2)
			DispatchService.update(player, "ai_unit", info(), { ttl = 40 }) -- priority 2
			DispatchService.update(player, "visual_lost", info()) -- urgent, priority 3
			env.advance(0.1, 300)
			local said = voiced(player)
			expect(#said).toBe(3)
			expect(said[2].priority).toBe(3)
			expect(said[3].priority).toBe(2)
		end)

		t.it("drops stale lines and lets a newer position report replace the older", function()
			local player = env.addPlayer("Rookie", 83)
			DispatchService.call(player, info({ speed = 300 })) -- long line occupies the channel
			env.advance(0.1, 2)
			DispatchService.update(player, "speeds", info({ heading = "eastbound" }), { ttl = 1 })
			DispatchService.update(player, "direction", info({ heading = "westbound" }), { ttl = 30 })
			expect(DispatchService.getQueueSize(player)).toBe(1) -- same "position" family
			-- the call is still on air for well over a second: this one goes stale
			DispatchService.update(player, "level", info({ level = 2 }), { ttl = 0.5 })
			env.advance(0.1, 150)
			local said = voiced(player)
			expect(#said).toBe(2)
			expect(string.find(said[2].text, "westbound", 1, true)).toBeTruthy()
		end)

		t.it("ignores players who already left", function()
			local player = env.addPlayer("Rookie", 84)
			env.removePlayer(player)
			DispatchService.call(player, info())
			env.advance(0.1, 30)
			expect(#lines(player)).toBe(0)
			expect(env.errors()).toEqual({})
		end)
	end)
end
