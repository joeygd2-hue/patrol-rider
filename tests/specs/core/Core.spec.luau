-- Core utilities: Signal, Trove, Rng, Check, Spring, Units, Net, Loader.

return function(t)
	local expect = t.expect
	local env

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
	end)

	t.describe("Rng", function()
		t.it("is deterministic for a seed and differs across seeds", function()
			local Rng = env.require("ReplicatedStorage/Shared/Core/Rng")
			local a, b, c = Rng.new(42), Rng.new(42), Rng.new(43)
			local same, different = true, false
			for _ = 1, 200 do
				local x, y, z = a:NextNumber(), b:NextNumber(), c:NextNumber()
				same = same and x == y
				different = different or x ~= z
				expect(x).toBeBetween(0, 1)
				expect(x).toBeLessThan(1)
			end
			expect(same).toBe(true)
			expect(different).toBe(true)
		end)

		t.it("matches the reference mulberry32 sequence", function()
			local Rng = env.require("ReplicatedStorage/Shared/Core/Rng")
			-- Reference values computed with the canonical JS implementation:
			-- mulberry32(1)() => 0.6270739405881613, 0.002735721180215478, 0.5274470399599522
			local rng = Rng.new(1)
			expect(rng:NextNumber()).toBeNear(0.6270739405881613, 1e-12)
			expect(rng:NextNumber()).toBeNear(0.002735721180215478, 1e-12)
			expect(rng:NextNumber()).toBeNear(0.5274470399599522, 1e-12)
		end)

		t.it("produces integers in the inclusive range with a fair spread", function()
			local Rng = env.require("ReplicatedStorage/Shared/Core/Rng")
			local rng = Rng.new(7)
			local counts = table.create(6, 0)
			for _ = 1, 6000 do
				local n = rng:NextInteger(1, 6)
				expect(n).toBeBetween(1, 6)
				counts[n] += 1
			end
			for face = 1, 6 do
				expect(counts[face]).toBeBetween(850, 1150)
			end
		end)

		t.it("forks reproducible independent streams", function()
			local Rng = env.require("ReplicatedStorage/Shared/Core/Rng")
			local a = Rng.new(5):Fork("roads"):NextNumber()
			local b = Rng.new(5):Fork("roads"):NextNumber()
			local c = Rng.new(5):Fork("buildings"):NextNumber()
			expect(a).toBe(b)
			expect(a).never.toBe(c)
		end)

		t.it("picks by weight", function()
			local Rng = env.require("ReplicatedStorage/Shared/Core/Rng")
			local rng = Rng.new(9)
			local hits = { a = 0, b = 0 }
			for _ = 1, 4000 do
				local pick = rng:PickWeighted({ "a", "b" }, { 3, 1 })
				hits[pick] += 1
			end
			expect(hits.a / hits.b).toBeBetween(2.5, 3.6)
		end)
	end)

	t.describe("Signal", function()
		t.it("fires connected handlers with arguments", function()
			local Signal = env.require("ReplicatedStorage/Shared/Core/Signal")
			local signal = Signal.new()
			local got = {}
			signal:Connect(function(a, b)
				table.insert(got, a + b)
			end)
			signal:Fire(1, 2)
			signal:Fire(10, 20)
			expect(got).toEqual({ 3, 30 })
		end)

		t.it("supports disconnect during fire and Once", function()
			local Signal = env.require("ReplicatedStorage/Shared/Core/Signal")
			local signal = Signal.new()
			local calls = 0
			local conn
			conn = signal:Connect(function()
				calls += 1
				conn:Disconnect()
			end)
			local onceCalls = 0
			signal:Once(function()
				onceCalls += 1
			end)
			signal:Fire()
			signal:Fire()
			expect(calls).toBe(1)
			expect(onceCalls).toBe(1)
			expect(conn.Connected).toBe(false)
		end)

		t.it("isolates a handler that errors or yields", function()
			t.expectErrors()
			local Signal = env.require("ReplicatedStorage/Shared/Core/Signal")
			local signal = Signal.new()
			local reached = {}
			signal:Connect(function()
				table.insert(reached, "c")
			end)
			signal:Connect(function()
				env.task.wait(1)
				table.insert(reached, "b-after-wait")
			end)
			signal:Connect(function()
				error("boom")
			end)
			signal:Fire()
			expect(reached).toEqual({ "c" })
			env.advance(1.1)
			expect(reached).toEqual({ "c", "b-after-wait" })
			-- the signal still works after a handler error
			signal:Fire()
			expect(#reached).toBe(3)
		end)

		t.it("Wait resumes with the fired values", function()
			local Signal = env.require("ReplicatedStorage/Shared/Core/Signal")
			local signal = Signal.new()
			local result
			env.task.spawn(function()
				result = table.pack(signal:Wait())
			end)
			signal:Fire("x", 5)
			expect(result[1]).toBe("x")
			expect(result[2]).toBe(5)
		end)
	end)

	t.describe("Trove", function()
		t.it("cleans instances, connections, functions and child troves", function()
			local Signal = env.require("ReplicatedStorage/Shared/Core/Signal")
			local Trove = env.require("ReplicatedStorage/Shared/Core/Trove")
			local trove = Trove.new()
			local part = env.roblox.Instance.new("Part")
			part.Parent = env.workspace
			trove:Add(part)
			local signal = Signal.new()
			local fired = 0
			trove:Add(signal:Connect(function()
				fired += 1
			end))
			local called = false
			trove:Add(function()
				called = true
			end)
			local childCalled = false
			trove:Extend():Add(function()
				childCalled = true
			end)
			trove:Clean()
			signal:Fire()
			expect(part.Parent).toBeNil()
			expect(fired).toBe(0)
			expect(called).toBe(true)
			expect(childCalled).toBe(true)
		end)
	end)

	t.describe("Check", function()
		t.it("rejects non-finite numbers and out-of-range values", function()
			local Check = env.require("ReplicatedStorage/Shared/Core/Check")
			expect(Check.number()(1.5)).toBe(true)
			expect(Check.number()(0 / 0)).toBe(false)
			expect(Check.number()(math.huge)).toBe(false)
			expect(Check.number()("1")).toBe(false)
			expect(Check.integerRange(0, 3)(2)).toBe(true)
			expect(Check.integerRange(0, 3)(2.5)).toBe(false)
			expect(Check.integerRange(0, 3)(4)).toBe(false)
		end)

		t.it("validates ids, shapes and bounded tables", function()
			local Check = env.require("ReplicatedStorage/Shared/Core/Check")
			expect(Check.id()("cv_patrol-2")).toBe(true)
			expect(Check.id()("bad id")).toBe(false)
			expect(Check.id()("")).toBe(false)
			expect(Check.id(4)("toolong")).toBe(false)
			local shape = Check.shape({ a = Check.number(), b = Check.optional(Check.string(4)) })
			expect(shape({ a = 1 })).toBe(true)
			expect(shape({ a = 1, b = "xy" })).toBe(true)
			expect(shape({ a = 1, b = "toolong" })).toBe(false)
			expect(shape({ a = 1, c = 2 })).toBe(false)
			expect(shape("no")).toBe(false)
			local arr = Check.array(Check.integer(), 3)
			expect(arr({ 1, 2, 3 })).toBe(true)
			expect(arr({ 1, 2, 3, 4 })).toBe(false)
			expect(arr({ 1, "x" })).toBe(false)
			expect(arr({ a = 1 })).toBe(false)
			local map = Check.map(Check.id(), Check.id(), 2)
			expect(map({ paint = "red" })).toBe(true)
			expect(map({ paint = 5 })).toBe(false)
			expect(map({ a = "x", b = "y", c = "z" })).toBe(false)
		end)

		t.it("validates positional args and rejects extras", function()
			local Check = env.require("ReplicatedStorage/Shared/Core/Check")
			local validators = { Check.id(), Check.optional(Check.boolean()) }
			expect(Check.args(validators, "abc")).toBe(true)
			expect(Check.args(validators, "abc", true)).toBe(true)
			expect(Check.args(validators, "abc", true, 1)).toBe(false)
			expect(Check.args(validators)).toBe(false)
			expect(Check.args({})).toBe(true)
			expect(Check.args({}, 1)).toBe(false)
		end)
	end)

	t.describe("Spring", function()
		t.it("converges to the target and is frame-rate independent", function()
			local Spring = env.require("ReplicatedStorage/Shared/Core/Spring")
			local function run(dt: number): number
				local spring = Spring.new(0, 3, 1)
				spring.Target = 10
				local elapsed = 0
				while elapsed < 0.5 - 1e-9 do
					spring:Step(dt)
					elapsed += dt
				end
				return spring.Value
			end
			local coarse, fine = run(1 / 20), run(1 / 240)
			expect(coarse).toBeNear(fine, 1e-6)
			local spring = Spring.new(0, 3, 1)
			spring.Target = 10
			for _ = 1, 600 do
				spring:Step(1 / 60)
			end
			expect(spring.Value).toBeNear(10, 1e-4)
		end)

		t.it("handles under- and over-damped cases without diverging", function()
			local Spring = env.require("ReplicatedStorage/Shared/Core/Spring")
			for _, damping in { 0.3, 1.7 } do
				local spring = Spring.new(0, 5, damping)
				spring.Target = 1
				local peak = 0
				for _ = 1, 600 do
					peak = math.max(peak, math.abs(spring:Step(1 / 30)))
				end
				expect(peak).toBeLessThan(2)
				expect(spring.Value).toBeNear(1, 1e-3)
			end
		end)

		t.it("works with Vector3 values", function()
			local Spring = env.require("ReplicatedStorage/Shared/Core/Spring")
			local Vector3 = env.roblox.Vector3
			local spring = Spring.new(Vector3.new(0, 0, 0), 4, 1)
			spring.Target = Vector3.new(1, 2, 3)
			for _ = 1, 300 do
				spring:Step(1 / 60)
			end
			expect((spring.Value - Vector3.new(1, 2, 3)).Magnitude).toBeLessThan(1e-3)
		end)
	end)

	t.describe("Units", function()
		t.it("round-trips speeds and formats distances", function()
			local Units = env.require("ReplicatedStorage/Shared/Core/Units")
			expect(Units.toMph(Units.fromMph(60))).toBeNear(60, 1e-9)
			expect(Units.toKph(Units.fromKph(100))).toBeNear(100, 1e-9)
			-- 100 studs/s = 28 m/s = 62.6 mph
			expect(Units.toMph(100)).toBeNear(62.634, 0.01)
			expect(Units.formatDistance(Units.metersToStuds(1609.344), "mph")).toBe("1.0 mi")
			expect(Units.formatDistance(Units.metersToStuds(500), "kph")).toBe("500 m")
		end)
	end)

	t.describe("Net (server)", function()
		t.it("creates every declared remote with the right class", function()
			local Net = env.require("ReplicatedStorage/Shared/Core/Net")
			local RemoteDefs = env.require("ReplicatedStorage/Shared/Config/RemoteDefs")
			Net.setup()
			local folder = env.find("ReplicatedStorage/Remotes")
			local count = 0
			for name, def in RemoteDefs.defs do
				count += 1
				local remote = folder:FindFirstChild(name)
				expect(remote).toBeTruthy()
				local expected = if def.kind == "Function"
					then "RemoteFunction"
					elseif def.kind == "Unreliable" then "UnreliableRemoteEvent"
					else "RemoteEvent"
				expect(remote.ClassName).toBe(expected)
				if def.from == "Client" then
					expect(def.args).toBeTruthy()
				end
			end
			expect(count).toBeGreaterThan(20)
		end)

		t.it("drops malformed and rate-limited client calls", function()
			local Net = env.require("ReplicatedStorage/Shared/Core/Net")
			Net.setup()
			local player = env.addPlayer("Tester", 77)
			local received = {}
			Net.on("SetEmergency", function(_player, stage, tone)
				table.insert(received, { stage, tone })
			end)
			env.fireRemote("SetEmergency", player, 2, "wail")
			env.fireRemote("SetEmergency", player, 9, "wail") -- out of range
			env.fireRemote("SetEmergency", player, "2", "wail") -- wrong type
			env.fireRemote("SetEmergency", player, 2, "wail", "extra") -- extra arg
			env.fireRemote("SetEmergency", player, 2) -- missing arg
			expect(received).toEqual({ { 2, "wail" } })
			expect(Net.violations(player)).toBe(4)

			-- burst is 12 and the 5 calls above each spent a token (rate limiting
			-- runs before validation), so 7 more pass within the same instant
			table.clear(received)
			for _ = 1, 40 do
				env.fireRemote("SetEmergency", player, 1, "yelp")
			end
			expect(#received).toBe(7)
			env.advance(1) -- 6 tokens per second refill
			table.clear(received)
			for _ = 1, 40 do
				env.fireRemote("SetEmergency", player, 1, "yelp")
			end
			expect(#received).toBe(6)
		end)

		t.it("runs every listener of a remote on one rate-limit token (B-009)", function()
			t.expectErrors()
			local Net = env.require("ReplicatedStorage/Shared/Core/Net")
			local RemoteDefs = env.require("ReplicatedStorage/Shared/Config/RemoteDefs")
			Net.setup()
			local player = env.addPlayer("Tester", 80)
			local calls = {}
			for i = 1, 6 do
				Net.on("ClientReady", function(_player)
					table.insert(calls, i)
					if i == 2 then
						error("listener failure") -- must not stop listeners 3..6
					end
				end)
			end
			env.fireRemote("ClientReady", player)
			expect(calls).toEqual({ 1, 2, 3, 4, 5, 6 })
			expect(Net.violations(player)).toBe(0)

			-- the bucket counts calls, not listeners: burst calls pass, the next is dropped
			local burst = RemoteDefs.defs.ClientReady.burst
			table.clear(calls)
			for _ = 2, burst do
				env.fireRemote("ClientReady", player)
			end
			expect(#calls).toBe(6 * (burst - 1))
			env.fireRemote("ClientReady", player)
			expect(#calls).toBe(6 * (burst - 1))
			expect(Net.violations(player)).toBe(1)
		end)

		t.it("validates RemoteFunction calls and isolates handler errors", function()
			local Net = env.require("ReplicatedStorage/Shared/Core/Net")
			Net.setup()
			local player = env.addPlayer("Tester", 78)
			Net.handle("PurchaseVehicle", function(_player, vehicleId)
				if vehicleId == "explode" then
					error("handler failure")
				end
				return true, vehicleId
			end)
			local ok, a, b = env.invokeRemote("PurchaseVehicle", player, "cv_patrol")
			expect(ok).toBe(true)
			expect(a).toBe(true)
			expect(b).toBe("cv_patrol")
			expect((env.invokeRemote("PurchaseVehicle", player, 12345))).toBe(false)
			expect((env.invokeRemote("PurchaseVehicle", player, "explode"))).toBe(false)
		end)

		t.it("sends to clients", function()
			local Net = env.require("ReplicatedStorage/Shared/Core/Net")
			Net.setup()
			local player = env.addPlayer("Tester", 79)
			Net.send(player, "Notify", { kind = "info", title = "Hello" })
			Net.broadcast("TrafficDespawn", 5)
			expect(#env.sent("Notify", player)).toBe(1)
			expect(env.lastSent("Notify", player).args[1].title).toBe("Hello")
			expect(env.lastSent("TrafficDespawn").args[1]).toBe(5)
		end)
	end)

	t.describe("Loader", function()
		t.it("runs Init in priority order, then Start, and survives a broken module", function()
			t.expectErrors()
			local Loader = env.require("ReplicatedStorage/Shared/Core/Loader")
			local Instance = env.roblox.Instance
			local folder = Instance.new("Folder")
			folder.Parent = env.game:GetService("ReplicatedStorage")
			local order = {}
			env.setGlobal("__order", order)
			local function add(name: string, source: string)
				local module = Instance.new("ModuleScript")
				module.Name = name
				module.Source = source
				module.Parent = folder
			end
			add(
				"B",
				[[
				local M = { Priority = 10 }
				function M.Init() table.insert(__order, "B.Init") end
				function M.Start() table.insert(__order, "B.Start") end
				return M
			]]
			)
			add(
				"A",
				[[
				local M = { Priority = 50 }
				function M.Init() table.insert(__order, "A.Init") end
				function M.Start() task.wait(1) table.insert(__order, "A.Start") end
				return M
			]]
			)
			add("Broken", [[ error("cannot load") ]])
			add(
				"C",
				[[
				local M = {}
				function M.Init() error("init failed") end
				function M.Start() table.insert(__order, "C.Start") end
				return M
			]]
			)
			local failures = {}
			local loaded = Loader.loadFolder(folder, function(name, phase)
				table.insert(failures, name .. "." .. phase)
			end)
			expect(loaded.A).toBeTruthy()
			expect(loaded.Broken).toBeNil()
			expect(order).toEqual({ "B.Init", "A.Init", "B.Start", "C.Start" })
			expect(failures).toEqual({ "Broken.require", "C.Init" })
			env.advance(1.1)
			expect(order[#order]).toBe("A.Start")
		end)
	end)
end
