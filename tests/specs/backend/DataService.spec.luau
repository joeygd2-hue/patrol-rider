-- DataService: in-memory backend, persistent backend against the DataStore
-- mock, failure injection, corrupt data, session locking, shutdown.

return function(t)
	local expect = t.expect
	local Backend = t.load("specs/backend/support/Backend")
	local world, env, Data

	local function start(options)
		world = Backend.start(t, options)
		env = world.env
		Data = world.Data
	end

	t.describe("in-memory backend (Studio / tests default)", function()
		t.beforeEach(function()
			start()
		end)

		t.it("loads a fresh profile for a joining player and announces it", function()
			local loaded = {}
			Data.ProfileLoaded:Connect(function(player, profile)
				table.insert(loaded, { player, profile })
			end)
			expect(Data.getBackend()).toBe("memory")
			local player = env.addPlayer("Rookie", 501)
			expect(Data.getProfile(player)).toBeNil() -- loading yields at least a frame
			env.advance(0.1, 2)
			local profile = Data.getProfile(player)
			expect(profile).toBeTruthy()
			expect(#loaded).toBe(1)
			expect(loaded[1][1]).toBe(player)
			expect(loaded[1][2]).toBe(profile)
			expect(profile.sessions).toBe(1)
			expect(profile.credits).toBeGreaterThan(0)
			expect(profile.createdAt).toBeNear(env.serverTime(), 2)
			expect(env.kicked(player)).toBeFalsy()
		end)

		t.it("never touches the real profile store", function()
			world.join("Rookie", 501)
			world.leave(world.join("Second", 502))
			expect(#env.services.dataStores.calls(nil, world.STORE)).toBe(0)
			expect(world.record(501)).toBeNil()
		end)

		t.it("sends the public snapshot after ClientReady and after changes, at most 4 times a second", function()
			local player = world.join("Rookie", 501)
			env.fireRemote("ClientReady", player)
			env.advance(0.1, 3)
			local sync = env.lastSent("ProfileSync", player)
			expect(sync).toBeTruthy()
			local public = sync.args[1]
			expect(public.rank).toBe(1)
			expect(public.rankTitle).toBe("Cadet")
			expect(public.receipts).toBeNil() -- private fields never leave the server
			expect(public.version).toBeNil()

			-- a burst of updates inside one tick collapses into one snapshot
			env.clearSent()
			for index = 1, 25 do
				Data.update(player, function(profile)
					profile.credits = 5000 + index
				end)
			end
			env.advance(0.05, 5)
			expect(#env.sent("ProfileSync", player)).toBe(1)
			expect(env.lastSent("ProfileSync", player).args[1].credits).toBe(5025)

			-- constant updates for two seconds: no more than 4 per second
			env.clearSent()
			for _ = 1, 120 do
				Data.update(player, function(profile)
					profile.credits += 1
				end)
				env.advance(1 / 60)
			end
			local count = #env.sent("ProfileSync", player)
			expect(count).toBeLessOrEqual(8)
			expect(count).toBeGreaterOrEqual(6)

			-- nothing changes, nothing is sent
			env.advance(0.3)
			env.clearSent()
			env.advance(0.1, 20)
			expect(#env.sent("ProfileSync", player)).toBe(0)
		end)

		t.it("sends snapshots that later changes cannot alter", function()
			local player = world.join("Rookie", 501)
			env.advance(0.3)
			local first = env.lastSent("ProfileSync", player).args[1]
			local credits = first.credits
			Data.update(player, function(profile)
				profile.credits += 777
				profile.stats.arrest = 3
				profile.settings.speedUnit = "kph"
			end)
			expect(first.credits).toBe(credits)
			expect(first.stats.arrest).toBeNil()
			expect(first.settings.speedUnit).toBe("mph")
		end)

		t.it("refuses updates without a loaded profile", function()
			local player = env.addPlayer("Rookie", 501)
			local called = false
			expect(Data.update(player, function()
				called = true
			end)).toBe(false)
			expect(called).toBe(false)
			env.advance(0.1, 2)
			expect(Data.update(player, function(profile)
				profile.credits = 1
			end)).toBe(true)
			world.leave(player)
			expect(Data.update(player, function() end)).toBe(false)
			expect(Data.getProfile(player)).toBeNil()
			expect(Data.getPublic(player)).toBeNil()
		end)

		t.it("waitForProfile yields until the profile is there and gives up for departed players", function()
			local player = env.addPlayer("Rookie", 501)
			local result = "pending"
			env.task.spawn(function()
				result = Data.waitForProfile(player, 5)
			end)
			expect(result).toBe("pending")
			env.advance(0.1, 3)
			expect(result).toBe(Data.getProfile(player))

			local gone = env.roblox.Instance.new("Player")
			expect(Data.waitForProfile(gone, 5)).toBeNil()
		end)

		t.it(
			"keeps data across leave and rejoin, counts sessions and playtime, and fires ProfileReleasing once",
			function()
				local releasing = {}
				Data.ProfileReleasing:Connect(function(player, profile)
					table.insert(releasing, profile.credits)
					-- a synchronous last-second change is still saved
					profile.stats.released = 1
				end)
				local player = world.join("Rookie", 501)
				Data.update(player, function(profile)
					profile.credits = 43210
					profile.xp = 1800
				end)
				env.advance(1, 30)
				world.leave(player)
				expect(releasing).toEqual({ 43210 })

				local again = world.join("Rookie", 501)
				local profile = Data.getProfile(again)
				expect(profile.credits).toBe(43210)
				expect(profile.xp).toBe(1800)
				expect(profile.stats.released).toBe(1)
				expect(profile.sessions).toBe(2)
				expect(profile.playtime).toBeBetween(30, 33)
				expect(#releasing).toBe(1)
			end
		)

		t.it("keeps players apart", function()
			local a = world.join("A", 501)
			local b = world.join("B", 502)
			Data.update(a, function(profile)
				profile.credits = 1
			end)
			expect(Data.getProfile(b).credits).never.toBe(1)
			expect(Data.getProfile(a)).never.toBe(Data.getProfile(b))
			expect(Data.getProfile(a).vehicles).never.toBe(Data.getProfile(b).vehicles)
		end)

		t.it("kicks a second connection of the same account and leaves the first alone", function()
			local reasons = {}
			Data.LoadFailed:Connect(function(_, reason)
				table.insert(reasons, reason)
			end)
			local first = world.join("Rookie", 501)
			local second = env.addPlayer("RookieAgain", 501)
			env.advance(0.1, 3)
			expect(env.kicked(second)).toBeTruthy()
			expect(reasons).toEqual({ "duplicate" })
			expect(Data.getProfile(second)).toBeNil()
			expect(Data.getProfile(first)).toBeTruthy()
			expect(env.kicked(first)).toBeFalsy()
			-- the duplicate leaving must not release the real session
			env.removePlayer(second)
			env.advance(0.1, 3)
			expect(Data.getProfile(first)).toBeTruthy()
		end)

		t.it("shows session-only pass info in the public profile without saving it", function()
			local player = world.join("Rookie", 501)
			Data.setSessionInfo(player, { passes = { vip = true }, garageSlots = 6 })
			env.advance(0.3)
			local public = env.lastSent("ProfileSync", player).args[1]
			expect(public.passes).toEqual({ vip = true })
			expect(public.garageSlots).toBe(6)
			expect(Data.getProfile(player).passes).toBeNil()
		end)

		t.it("persist reports durability", function()
			local player = world.join("Rookie", 501)
			Data.update(player, function(profile)
				table.insert(profile.receipts, "purchase-1")
			end)
			local result
			env.task.spawn(function()
				result = Data.persist(player, function(saved)
					return table.find(saved.receipts, "purchase-1") ~= nil
				end, 5)
			end)
			env.advance(0.1, 10)
			expect(result).toBe(true)
		end)
	end)

	t.describe("persistent backend", function()
		t.beforeEach(function()
			start({ datastore = true })
		end)

		t.it("creates the key under a session lock, tags it with the user id and releases it on leave", function()
			expect(Data.getBackend()).toBe("datastore")
			local player = world.join("Rookie", 501)
			expect(Data.getProfile(player)).toBeTruthy()
			local record = world.record(501)
			expect(record.MetaData.ActiveSession).toBeTruthy() -- locked while online
			Data.update(player, function(profile)
				profile.credits = 24680
			end)
			world.leave(player)
			record = world.record(501)
			expect(record.MetaData.ActiveSession).toBeNil()
			expect(record.Data.credits).toBe(24680)
			expect(record.Data.version).toBe(world.shared("Progression/ProfileTemplate").VERSION)
			expect(env.services.dataStores.entry(world.STORE, world.key(501)).userIds).toEqual({ 501 })
		end)

		t.it("loads what was saved on the next join", function()
			local player = world.join("Rookie", 501)
			Data.update(player, function(profile)
				profile.credits = 1357
				profile.vehicles.cruiser =
					{ loadout = { paint = "paint_black" }, plate = "", odometer = 12, pursuits = 2 }
				profile.settings.speedUnit = "kph"
			end)
			world.leave(player)
			local again = world.join("Rookie", 501)
			local profile = Data.getProfile(again)
			expect(profile.credits).toBe(1357)
			expect(profile.vehicles.cruiser.loadout.paint).toBe("paint_black")
			expect(profile.settings.speedUnit).toBe("kph")
			expect(profile.sessions).toBe(2)
		end)

		t.it("loads a seeded profile and migrates an old schema version on the way", function()
			local Catalog = world.shared("Config/VehicleCatalog")
			world.seed(777, {
				version = 1,
				createdAt = 1700000000,
				lastSeenAt = 1700000500,
				playtime = 120,
				xp = 2000,
				credits = 9100,
				prestige = 0,
				conduct = 81,
				vehicles = { [Catalog.starterIds[1]] = { loadout = {}, plate = "", odometer = 0, pursuits = 0 } },
				activeVehicle = Catalog.starterIds[1],
				items = {},
				settings = {},
				stats = { arrest = 5, top_speed = 99999 },
				achievements = {},
				daily = { day = 0, streak = 0, challenges = {} },
				tutorial = { completed = true, step = "" },
			})
			local player = world.join("Veteran", 777)
			local profile = Data.getProfile(player)
			expect(profile.xp).toBe(2000)
			expect(profile.credits).toBe(9100)
			expect(profile.conduct).toBe(81)
			expect(profile.stats.top_speed).toBeNil()
			expect(profile.createdAt).toBe(1700000000)
			expect(#world.quarantined(777)).toBe(0) -- a migration is not damage
			world.leave(player)
			expect(world.saved(777).version).toBe(world.shared("Progression/ProfileTemplate").VERSION)
			expect(world.saved(777).stats.arrest).toBe(5)
		end)

		t.it("gives new and existing profiles every starter in the catalog's list", function()
			local Catalog = world.shared("Config/VehicleCatalog")
			expect(#Catalog.starterIds).toBeGreaterOrEqual(2) -- the real catalog has two free starters
			-- an existing profile saved when only the first starter existed
			local only = world.profile()
			only.vehicles = { [Catalog.starterIds[1]] = { loadout = {}, plate = "", odometer = 500, pursuits = 2 } }
			world.seed(501, only)
			local veteran = world.join("Veteran", 501)
			local fresh = world.join("Rookie", 502)
			for _, vehicleId in Catalog.starterIds do
				expect(Data.getProfile(veteran).vehicles[vehicleId]).toBeTruthy()
				expect(Data.getProfile(fresh).vehicles[vehicleId]).toBeTruthy()
			end
			expect(Data.getProfile(veteran).vehicles[Catalog.starterIds[1]].odometer).toBe(500) -- kept
			expect(#world.quarantined(501)).toBe(0) -- granting a starter is not a repair
			world.leave(veteran)
			expect(world.saved(501).vehicles[Catalog.starterIds[2]]).toBeTruthy()
		end)

		t.it("auto-saves without the player leaving", function()
			local player = world.join("Rookie", 501)
			Data.update(player, function(profile)
				profile.credits = 11111
			end)
			expect(world.saved(501).credits).never.toBe(11111)
			env.advance(1, 310)
			expect(world.saved(501).credits).toBe(11111)
			expect(world.record(501).MetaData.ActiveSession).toBeTruthy() -- still locked: still online
			expect(world.saved(501).playtime).toBeGreaterThan(100)
		end)

		t.it("flushes and releases every profile on shutdown", function()
			local a = world.join("A", 501)
			local b = world.join("B", 502)
			Data.update(a, function(profile)
				profile.credits = 111
			end)
			Data.update(b, function(profile)
				profile.credits = 222
			end)
			env.services.dataStores.setLatency(0.3)
			env.services.shutdown({ keepPlayers = true }) -- BindToClose alone must be enough
			expect(env.services.closed()).toBe(false)
			env.advance(0.1, 30)
			expect(env.services.closed()).toBe(true)
			expect(world.saved(501).credits).toBe(111)
			expect(world.saved(502).credits).toBe(222)
			expect(world.record(501).MetaData.ActiveSession).toBeNil()
			expect(world.record(502).MetaData.ActiveSession).toBeNil()
			expect(env.kicked(a)).toBeFalsy()
		end)

		t.it("saves once when shutdown and PlayerRemoving both hit the same player", function()
			local releases = 0
			Data.ProfileReleasing:Connect(function()
				releases += 1
			end)
			local player = world.join("Rookie", 501)
			Data.update(player, function(profile)
				profile.credits = 999
			end)
			env.services.shutdown() -- fires PlayerRemoving, then BindToClose
			env.advance(0.1, 20)
			expect(env.services.closed()).toBe(true)
			expect(releases).toBe(1)
			expect(world.saved(501).credits).toBe(999)
			expect(world.record(501).MetaData.ActiveSession).toBeNil()
			expect(Data.getProfile(player)).toBeNil()
		end)

		t.it("retries a failing load with back-off and does not kick", function()
			world.seed(501, world.profile({ credits = 5555 }))
			env.services.dataStores.failNext(3, { method = "UpdateAsync", store = world.STORE })
			local player = env.addPlayer("Rookie", 501)
			env.advance(0.1, 20)
			expect(Data.getProfile(player)).toBeNil() -- still backing off (1 + 2 + 4 s)
			expect(env.kicked(player)).toBeFalsy()
			env.advance(0.5, 14)
			expect(Data.getProfile(player)).toBeTruthy()
			expect(Data.getProfile(player).credits).toBe(5555)
			expect(env.kicked(player)).toBeFalsy()
			expect(#env.services.dataStores.calls("UpdateAsync", world.STORE)).toBe(4)
		end)

		t.it("kicks with a clear message when the profile cannot be loaded, and writes nothing", function()
			world.seed(501, world.profile({ credits = 5555 }))
			local before = env.services.dataStores.entry(world.STORE, world.key(501)).version
			env.services.dataStores.failAll({ store = world.STORE })
			local reasons = {}
			Data.LoadFailed:Connect(function(_, reason)
				table.insert(reasons, reason)
			end)
			local player = env.addPlayer("Rookie", 501)
			env.advance(1, 60)
			expect(env.kicked(player)).toBeFalsy() -- still inside the 90 s budget
			env.advance(1, 60)
			local message = env.kicked(player)
			expect(message).toBeType("string")
			expect(message).toContain("could not load your saved data")
			expect(message).toContain("rejoin")
			expect(reasons).toEqual({ "load_failed" })
			expect(Data.getProfile(player)).toBeNil()
			expect(Data.update(player, function() end)).toBe(false)
			-- the stored profile is exactly as it was
			expect(env.services.dataStores.entry(world.STORE, world.key(501)).version).toBe(before)
			expect(world.saved(501).credits).toBe(5555)

			-- once the stores are back the same player loads normally
			env.removePlayer(player)
			env.services.dataStores.clearFailures()
			local again = world.join("Rookie", 501)
			expect(Data.getProfile(again).credits).toBe(5555)
		end)

		t.it("keeps retrying the final save until it lands", function()
			local player = world.join("Rookie", 501)
			Data.update(player, function(profile)
				profile.credits = 31337
			end)
			env.services.dataStores.failNext(3, { method = "UpdateAsync", store = world.STORE })
			env.removePlayer(player)
			env.advance(0.1, 20)
			expect(world.saved(501).credits).never.toBe(31337) -- first attempts failed
			expect(world.record(501).MetaData.ActiveSession).toBeTruthy()
			env.advance(0.5, 20)
			expect(world.saved(501).credits).toBe(31337)
			expect(world.record(501).MetaData.ActiveSession).toBeNil()
		end)

		t.it("does not lose an update when the player rejoins before the save landed", function()
			env.services.dataStores.setLatency(1.5)
			local player = world.join("Rookie", 501, 5)
			expect(Data.getProfile(player)).toBeTruthy()
			Data.update(player, function(profile)
				profile.credits = 86420
			end)
			env.removePlayer(player)
			local again = env.addPlayer("Rookie", 501) -- immediately, save still in flight
			env.advance(0.1, 60)
			expect(Data.getProfile(again)).toBeTruthy()
			expect(Data.getProfile(again).credits).toBe(86420)
			expect(env.kicked(again)).toBeFalsy()
		end)

		t.it("hands the profile back when the player leaves while it is still loading", function()
			env.services.dataStores.setLatency(2)
			local loaded = 0
			Data.ProfileLoaded:Connect(function()
				loaded += 1
			end)
			local player = env.addPlayer("Rookie", 501)
			env.advance(0.5)
			env.removePlayer(player)
			env.advance(0.5, 30)
			expect(loaded).toBe(0)
			expect(Data.getProfile(player)).toBeNil()
			local record = world.record(501)
			expect(record == nil or record.MetaData.ActiveSession == nil).toBe(true)
			expect(env.kicked(player)).toBeFalsy()
		end)

		t.it("persist only reports true once the data is really in the store", function()
			local player = world.join("Rookie", 501)
			Data.update(player, function(profile)
				table.insert(profile.receipts, "purchase-9")
			end)
			local function durable(saved)
				return table.find(saved.receipts, "purchase-9") ~= nil
			end
			env.services.dataStores.failAll({ method = "UpdateAsync", store = world.STORE })
			local failed
			env.task.spawn(function()
				failed = Data.persist(player, durable, 6)
			end)
			env.advance(0.5, 16)
			expect(failed).toBe(false)
			-- the key holds only what ProfileStore wrote when the session started
			-- (no receipts field yet): the purchase is not in it
			expect(table.find(world.saved(501).receipts or {}, "purchase-9")).toBeNil()

			env.services.dataStores.clearFailures()
			local ok
			env.task.spawn(function()
				ok = Data.persist(player, durable, 6)
			end)
			env.advance(0.5, 16)
			expect(ok).toBe(true)
			expect(world.saved(501).receipts).toEqual({ "purchase-9" })
		end)

		t.it("survives an UpdateAsync write conflict (transform run twice)", function()
			local player = world.join("Rookie", 501)
			Data.update(player, function(profile)
				profile.credits = 4242
			end)
			env.services.dataStores.setConflicts(3)
			world.leave(player)
			expect(world.saved(501).credits).toBe(4242)
			local again = world.join("Rookie", 501)
			expect(Data.getProfile(again).credits).toBe(4242)
			expect(Data.getProfile(again).sessions).toBe(2)
		end)
	end)

	t.describe("corrupt data", function()
		t.beforeEach(function()
			start({ datastore = true })
		end)

		t.it("quarantines a value that is not a profile at all and starts fresh", function()
			env.services.dataStores.set(world.STORE, world.key(501), "garbage written by something else")
			local player = world.join("Rookie", 501)
			local profile = Data.getProfile(player)
			expect(profile).toBeTruthy()
			expect(profile.xp).toBe(0)
			expect(env.kicked(player)).toBeFalsy()
			local kept = world.quarantined(501)
			expect(#kept).toBe(1)
			expect(kept[1].data).toBe("garbage written by something else")
			expect(kept[1].reason).toBe("envelope")
		end)

		t.it("quarantines unreadable profile data and falls back to a fresh profile", function()
			local bad = { version = 2, xp = "a lot", credits = { 1, 2, 3 }, vehicles = "all of them", note = "keep me" }
			world.seed(501, bad)
			local player = world.join("Rookie", 501)
			local profile = Data.getProfile(player)
			expect(profile.xp).toBe(0)
			expect(profile.credits).toBe(world.shared("Config/Economy").StartingCredits)
			expect(env.kicked(player)).toBeFalsy()
			local kept = world.quarantined(501)
			expect(#kept).toBe(1)
			expect(kept[1].reason).toBe("corrupt")
			expect(kept[1].data).toEqual(bad) -- the bad copy is kept whole
			expect(kept[1].at).toBeGreaterThan(0)
			world.leave(player)
			expect(world.saved(501).xp).toBe(0) -- the fresh profile replaced it
			expect(#world.quarantined(501)).toBe(1)
		end)

		t.it("repairs out-of-range fields, keeps the rest and still stores the original", function()
			local damaged = world.profile({ xp = 7000, credits = -500, conduct = 9000 })
			damaged.stats = { arrest = 12, bogus = "x" }
			world.seed(501, damaged)
			local player = world.join("Rookie", 501)
			local profile = Data.getProfile(player)
			expect(profile.xp).toBe(7000)
			expect(profile.credits).toBe(0)
			expect(profile.conduct).toBe(100)
			expect(profile.stats.arrest).toBe(12)
			expect(profile.stats.bogus).toBeNil()
			local kept = world.quarantined(501)
			expect(#kept).toBe(1)
			expect(kept[1].reason).toBe("repaired")
			expect(kept[1].data.credits).toBe(-500)
			expect(#kept[1].issues).toBeGreaterOrEqual(3)
		end)

		t.it("does not quarantine or rewrite a healthy profile", function()
			world.seed(501, world.profile({ credits = 4321 }))
			local player = world.join("Rookie", 501)
			expect(Data.getProfile(player).credits).toBe(4321)
			expect(#world.quarantined(501)).toBe(0)
		end)

		t.it("refuses to replace corrupt data it could not copy away", function()
			local bad = { version = 2, xp = "a lot", credits = 1, vehicles = {} }
			world.seed(501, bad)
			env.services.dataStores.failAll({ store = world.QUARANTINE })
			local reasons = {}
			Data.LoadFailed:Connect(function(_, reason)
				table.insert(reasons, reason)
			end)
			local player = env.addPlayer("Rookie", 501)
			env.advance(0.5, 20)
			expect(reasons).toEqual({ "quarantine_failed" })
			expect(env.kicked(player)).toContain("left untouched")
			expect(Data.getProfile(player)).toBeNil()
			expect(world.saved(501)).toEqual(bad) -- still there for a human to recover
			expect(world.record(501).MetaData.ActiveSession).toBeNil() -- and not left locked
		end)

		t.it("refuses a non-profile value it could not copy away, before anything overwrites it", function()
			env.services.dataStores.set(world.STORE, world.key(501), { 1, 2, 3 })
			env.services.dataStores.failAll({ store = world.QUARANTINE })
			local player = env.addPlayer("Rookie", 501)
			env.advance(0.5, 20)
			expect(env.kicked(player)).toBeTruthy()
			expect(world.record(501)).toEqual({ 1, 2, 3 })
		end)

		t.it("never loads or overwrites data saved by a newer build", function()
			local future = world.profile({ credits = 987654 })
			future.version = 99
			future.somethingNew = { a = 1 }
			world.seed(501, future)
			local reasons = {}
			Data.LoadFailed:Connect(function(_, reason)
				table.insert(reasons, reason)
			end)
			local player = env.addPlayer("Rookie", 501)
			env.advance(0.5, 10)
			expect(reasons).toEqual({ "newer_version" })
			expect(env.kicked(player)).toContain("newer version")
			expect(Data.getProfile(player)).toBeNil()
			expect(world.saved(501)).toEqual(future)
			expect(world.record(501).MetaData.ActiveSession).toBeNil()
		end)
	end)

	t.describe("session locking", function()
		t.beforeEach(function()
			start({ datastore = true })
		end)

		t.it("waits for the server that holds the profile, then loads what that server saved", function()
			world.seed(501, world.profile({ credits = 100 }), { jobId = "server-A", sessionId = "session-A" })
			-- Play the other server: when asked to end its session it saves its
			-- latest data and releases the lock.
			env.game:GetService("MessagingService"):SubscribeAsync("PS_session-A", function(message)
				if message.Data.EndSession then
					local record = world.record(501)
					record.Data.credits = 150 -- progress made on server A after our first read
					record.MetaData.ActiveSession = nil
					env.services.dataStores.set(world.STORE, world.key(501), record)
				end
			end)
			local player = env.addPlayer("Rookie", 501)
			env.advance(0.1, 20)
			expect(Data.getProfile(player)).toBeNil() -- must not run on the stale copy
			expect(env.kicked(player)).toBeFalsy()
			env.advance(0.5, 10)
			local profile = Data.getProfile(player)
			expect(profile).toBeTruthy()
			expect(profile.credits).toBe(150)
			expect(#env.services.messaging.published("PS_session-A")).toBeGreaterOrEqual(1)
		end)

		t.it("takes over a session whose server never answers, after the steal timeout", function()
			world.seed(501, world.profile({ credits = 100 }), { jobId = "dead-server" })
			local player = env.addPlayer("Rookie", 501)
			env.advance(1, 30)
			expect(Data.getProfile(player)).toBeNil()
			expect(env.kicked(player)).toBeFalsy()
			env.advance(1, 30)
			expect(Data.getProfile(player)).toBeTruthy()
			expect(Data.getProfile(player).credits).toBe(100)
			expect(world.record(501).MetaData.ActiveSession[2]).never.toBe("dead-server")
		end)

		t.it("takes over at once when the other session has not saved for a long time", function()
			world.seed(
				501,
				world.profile({ credits = 100 }),
				{ jobId = "crashed", lastUpdate = math.floor(env.serverTime()) - 3600 }
			)
			local player = world.join("Rookie", 501)
			expect(Data.getProfile(player)).toBeTruthy()
		end)

		t.it("kicks the player and stops writing when another server takes the profile", function()
			local player = world.join("Rookie", 501)
			Data.update(player, function(profile)
				profile.credits = 5000
			end)
			-- Another server stole the session and has already written newer data.
			local record = world.record(501)
			record.MetaData.ActiveSession = { 0, "server-B", "session-B" }
			record.MetaData.SessionLoadCount += 1
			record.Data.credits = 77777
			env.services.dataStores.set(world.STORE, world.key(501), record)

			local reasons = {}
			Data.LoadFailed:Connect(function(_, reason)
				table.insert(reasons, reason)
			end)
			env.advance(1, 310) -- next auto-save discovers it
			expect(reasons).toEqual({ "session_lost" })
			expect(env.kicked(player)).toContain("another server")
			expect(Data.getProfile(player)).toBeNil()
			expect(Data.update(player, function() end)).toBe(false)
			env.removePlayer(player)
			env.advance(1, 5)
			-- our stale copy never overwrote server B's data
			expect(world.saved(501).credits).toBe(77777)
			expect(world.record(501).MetaData.ActiveSession[2]).toBe("server-B")
		end)

		t.it("saves and steps aside when another server asks for the profile", function()
			local player = world.join("Rookie", 501)
			Data.update(player, function(profile)
				profile.credits = 6060
			end)
			-- ProfileStore ignores session messages within 6 s of os.clock() = 0
			-- (its debounce); a live server's os.clock() is never that small.
			env.advance(1, 7)
			local record = world.record(501)
			local sessionId = record.MetaData.ActiveSession[3]
			local releases = 0
			Data.ProfileReleasing:Connect(function()
				releases += 1
			end)
			-- The other server marks its request in the key and pings our session.
			record.MetaData.ForceLoadSession = { 0, "server-B" }
			env.services.dataStores.set(world.STORE, world.key(501), record)
			env.services.messaging.publish(
				"PS_" .. sessionId,
				{ LoadCount = record.MetaData.SessionLoadCount, EndSession = true }
			)
			env.advance(0.1, 20)
			expect(releases).toBe(1)
			expect(world.saved(501).credits).toBe(6060) -- our progress was saved first
			expect(world.record(501).MetaData.ActiveSession).toBeNil()
			expect(env.kicked(player)).toContain("another server")
			expect(Data.getProfile(player)).toBeNil()
		end)
	end)
end
