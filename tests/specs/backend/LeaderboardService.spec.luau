-- LeaderboardService: submissions in the profile, throttled ordered-store
-- writes, weekly reset key scheme, cached reads, GetLeaderboard remote.

return function(t)
	local expect = t.expect
	local Backend = t.load("specs/backend/support/Backend")
	local world, env, Boards, Data, LB

	t.beforeEach(function()
		world = Backend.start(t, { services = { "LeaderboardService" } })
		env = world.env
		Boards = world.Leaderboard
		Data = world.Data
		LB = world.shared("Progression/Leaderboards")
	end)

	local function week()
		return LB.weekIndex(math.floor(env.serverTime()))
	end

	-- ordered-store writes only (ProfileStore probes a regular store in Studio)
	local function writes()
		local found = {}
		for _, call in env.services.dataStores.calls("SetAsync") do
			if string.sub(call.store, 1, 3) == "LB_" then
				table.insert(found, call)
			end
		end
		return found
	end

	local function stored(name, userId)
		return env.services.dataStores.get(name, tostring(userId), { ordered = true })
	end

	t.it("keeps sums and bests in the profile and rejects unknown boards", function()
		local player = world.join("Rookie", 501)
		expect(Boards.submit(player, "arrests", 1)).toBe(true)
		expect(Boards.submit(player, "arrests", 2)).toBe(true)
		expect(Boards.submit(player, "timeattack.loop_a", 61.25)).toBe(true)
		expect(Boards.submit(player, "timeattack.loop_a", 64)).toBe(true) -- slower: ignored
		expect(Boards.submit(player, "nonsense", 1)).toBe(false)
		expect(Boards.submit(player, "timeattack", 50)).toBe(false) -- family needs a variant
		expect(Boards.submit(player, "arrests", 0 / 0)).toBe(false)
		expect(Boards.getOwn(player, "arrests")).toBe(3)
		expect(Boards.getOwn(player, "arrests.alltime")).toBe(3)
		expect(Boards.getOwn(player, "timeattack.loop_a")).toBe(61.25)
		local record = Data.getProfile(player).boards["timeattack.loop_a"]
		expect(record.total).toBe(61250) -- milliseconds, an integer for the ordered store
	end)

	t.it("throttles writes to once a minute per player and writes current values", function()
		local player = world.join("Rookie", 501)
		for _ = 1, 20 do
			Boards.submit(player, "arrests", 1)
		end
		expect(#writes()).toBe(0)
		env.advance(1, 65)
		local weeklyName = "LB_arrests_w" .. week()
		expect(stored(weeklyName, 501)).toBe(20)
		expect(stored("LB_arrests_all", 501)).toBe(20)
		expect(#writes()).toBe(2)
		env.advance(1, 120) -- nothing new: no writes
		expect(#writes()).toBe(2)
	end)

	t.it("waits for request budget instead of writing past it", function()
		local player = world.join("Rookie", 501)
		Boards.submit(player, "arrests", 4)
		env.services.dataStores.setBudget("OrderedWrite", 0)
		env.advance(1, 70)
		expect(#writes()).toBe(0)
		env.services.dataStores.setBudget("OrderedWrite", 100)
		env.advance(1, 70)
		expect(stored("LB_arrests_all", 501)).toBe(4)
	end)

	t.it("writes on leave even inside the throttle window", function()
		local player = world.join("Rookie", 501)
		Boards.submit(player, "clean_arrests", 2)
		world.leave(player)
		expect(stored("LB_clean_arrests_all", 501)).toBe(2)
	end)

	t.it("starts a new weekly board on Monday 00:00 UTC and keeps the all-time total", function()
		local player = world.join("Rookie", 501)
		Boards.submit(player, "arrests", 5)
		local reset = LB.secondsUntilReset(math.floor(env.serverTime()))
		local before = week()
		env.advance(reset + 1, 1)
		expect(week()).toBe(before + 1)
		expect(Boards.getOwn(player, "arrests.weekly")).toBeNil()
		Boards.submit(player, "arrests", 1)
		expect(Boards.getOwn(player, "arrests.weekly")).toBe(1)
		expect(Boards.getOwn(player, "arrests.alltime")).toBe(6)
		Boards.flush(player)
		expect(stored("LB_arrests_w" .. week(), 501)).toBe(1)
		expect(stored("LB_arrests_all", 501)).toBe(6)
	end)

	t.it("serves the top list in board order with names and the caller's rank, from cache", function()
		local all = "LB_timeattack_loop_a_all"
		env.services.dataStores.set(all, "7", 70000, { ordered = true })
		env.services.dataStores.set(all, "8", 65500, { ordered = true })
		env.services.dataStores.set(all, "501", 90000, { ordered = true })
		local player = world.join("Rookie", 501)
		local delivered, ok, entries, own = env.invokeRemote("GetLeaderboard", player, "timeattack.loop_a.alltime")
		expect(delivered).toBe(true)
		expect(ok).toBe(true)
		expect(#entries).toBe(3)
		expect(entries[1].userId).toBe(8) -- lowest time first
		expect(entries[1].value).toBe(65.5)
		expect(entries[3].name).toBe("Rookie")
		expect(own).toBe(3)
		local reads = #env.services.dataStores.calls("GetSortedAsync")
		Boards.get(player, "timeattack.loop_a.alltime")
		expect(#env.services.dataStores.calls("GetSortedAsync")).toBe(reads) -- cached
		env.advance(1, 61)
		Boards.get(player, "timeattack.loop_a.alltime")
		expect(#env.services.dataStores.calls("GetSortedAsync")).toBe(reads + 1)
		local _, bad = env.invokeRemote("GetLeaderboard", player, "nope")
		expect(bad).toBe(false)
	end)
end
