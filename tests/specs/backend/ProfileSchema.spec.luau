-- Loading, validating, migrating and publishing profiles (pure).

return function(t)
	local expect = t.expect
	local env
	local Schema, Template, Catalog
	local NOW = 1800000000

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		Schema = env.require("ReplicatedStorage/Shared/Progression/ProfileSchema")
		Template = env.require("ReplicatedStorage/Shared/Progression/ProfileTemplate")
		Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
	end)

	-- A valid current-version profile as it would come back from a DataStore.
	local function saved(overrides)
		local profile = Template.new(NOW - 5000)
		profile.xp = 7000
		profile.credits = 12345
		profile.stats = { arrest = 12, top_speed = 240.5 }
		profile.items = { paint_white = true }
		for key, value in overrides or {} do
			profile[key] = value
		end
		return profile
	end

	t.describe("ProfileTemplate", function()
		t.it("creates a fresh profile that owns the starters and survives a DataStore round trip", function()
			local profile = Template.new(NOW)
			expect(profile.version).toBe(Template.VERSION)
			expect(profile.credits).toBeGreaterThan(0)
			expect(profile.xp).toBe(0)
			expect(profile.conduct).toBe(70)
			expect(profile.createdAt).toBe(NOW)
			for _, vehicleId in Catalog.starterIds do
				expect(profile.vehicles[vehicleId]).toBeTruthy()
			end
			expect(profile.vehicles[profile.activeVehicle]).toBeTruthy()
			expect(profile.settings.transmission).toBe("auto")
			-- fresh tables every time
			local other = Template.new(NOW)
			expect(other.vehicles).never.toBe(profile.vehicles)
			expect(other.settings).never.toBe(profile.settings)
			-- storable as is (the DataStore mock rejects anything non-serialisable)
			local store = env.game:GetService("DataStoreService"):GetDataStore("RoundTrip")
			store:SetAsync("p", profile)
			local result = Schema.load(store:GetAsync("p"), NOW)
			expect(result.status).toBe("ok")
			expect(result.profile).toEqual(profile)
		end)
	end)

	t.describe("load", function()
		t.it("treats nothing saved as a new profile", function()
			for _, raw in { false, {} } do
				local result = Schema.load(if raw == false then nil else raw, NOW)
				expect(result.status).toBe("new")
				expect(result.profile.credits).toBeGreaterThan(0)
				expect(result.profile.createdAt).toBe(NOW)
				expect(#result.issues).toBe(0)
			end
		end)

		t.it("returns a validated copy of a healthy profile without touching the input", function()
			local raw = saved()
			local result = Schema.load(raw, NOW)
			expect(result.status).toBe("ok")
			expect(result.issues).toEqual({})
			expect(result.profile).toEqual(raw)
			expect(result.profile).never.toBe(raw)
			result.profile.vehicles[Catalog.starterIds[1]].odometer = 999
			expect(raw.vehicles[Catalog.starterIds[1]].odometer).toBe(0)
		end)

		t.it("fills in fields a newer build added, silently", function()
			local raw = saved()
			raw.boards = nil
			raw.receipts = nil
			raw.plates = nil
			raw.settings.graphicsLow = nil
			raw.settings.removedSetting = "x"
			local result = Schema.load(raw, NOW)
			expect(result.status).toBe("ok")
			expect(result.profile.boards).toEqual({})
			expect(result.profile.receipts).toEqual({})
			expect(result.profile.settings.graphicsLow).toBe(false)
			expect(result.profile.settings.removedSetting).toBeNil()
		end)

		t.it("migrates the walking-skeleton shape (version 1) to the current version", function()
			local v1 = {
				version = 1,
				createdAt = NOW - 100,
				lastSeenAt = NOW - 50,
				playtime = 600,
				xp = 1800,
				credits = 5200,
				prestige = 0,
				conduct = 74,
				vehicles = {
					[Catalog.starterIds[1]] = {
						loadout = { paint = "paint_white" },
						plate = "",
						odometer = 3000,
						pursuits = 4,
					},
				},
				activeVehicle = Catalog.starterIds[1],
				items = { paint_white = true },
				settings = Template.defaultSettings(),
				stats = { arrest = 4, top_speed = 13370, distance = 3000 }, -- top_speed was a sum in v1
				achievements = {},
				daily = { day = 0, streak = 0, challenges = {} },
				tutorial = { completed = true, step = "" },
			}
			local result = Schema.load(v1, NOW)
			expect(result.status).toBe("migrated")
			expect(result.fromVersion).toBe(1)
			local profile = result.profile
			expect(profile.version).toBe(Template.VERSION)
			expect(profile.xp).toBe(1800)
			expect(profile.credits).toBe(5200)
			expect(profile.stats.arrest).toBe(4)
			expect(profile.stats.top_speed).toBeNil() -- the meaningless sum is gone
			expect(profile.stats.distance).toBe(3000)
			expect(profile.vehicles[Catalog.starterIds[1]].loadout.paint).toBe("paint_white")
			expect(profile.tutorial.completed).toBe(true)
			expect(profile.receipts).toEqual({})
			expect(profile.daily.lastDutyDay).toBe(0)
			expect(v1.version).toBe(1) -- input untouched
			expect(v1.stats.top_speed).toBe(13370)
		end)

		t.it("migrates version 2 without touching cars, and validates the garage fields", function()
			local raw = saved({
				version = 2,
				vehicles = {
					sentinel = { loadout = { paint = "paint_white" }, plate = "MHP 7", odometer = 900, pursuits = 1 },
				},
			})
			local result = Schema.load(raw, NOW)
			expect(result.status).toBe("migrated")
			local car = result.profile.vehicles.sentinel
			expect(car.loadout.paint).toBe("paint_white")
			expect(car.plate).toBe("MHP 7")
			expect(car.odometer).toBe(900)
			expect(car.parts).toEqual({})
			expect(car.tuning).toEqual({})
			expect(car.style).toEqual({})
			expect(car.builds).toEqual({})

			raw = saved({})
			raw.vehicles.sentinel.parts = { engine = 2, turbo = 9 }
			raw.vehicles.sentinel.tuning = { engine = 4, brakes = 3 }
			raw.vehicles.sentinel.style = { unit = "417", paint = "<hex>" }
			raw.vehicles.sentinel.builds = { { name = "<b>", tuning = { engine = 1 } }, "junk" }
			result = Schema.load(raw, NOW)
			expect(result.status).toBe("repaired")
			car = result.profile.vehicles.sentinel
			expect(car.parts).toEqual({ engine = 2, turbo = 4 })
			expect(car.tuning).toEqual({ engine = 2 }) -- never more than owned
			expect(car.style).toEqual({ unit = "417" })
			expect(#car.builds).toBe(1)
			expect(car.builds[1].name).toBe("Build 1")
			expect(car.builds[1].vehicleId).toBe("sentinel")
		end)

		t.it("refuses data written by a newer schema version", function()
			local raw = saved({ version = Template.VERSION + 1 })
			raw.futureField = { anything = true }
			local result = Schema.load(raw, NOW)
			expect(result.status).toBe("newer")
			expect(result.profile).toBeNil()
			expect(result.fromVersion).toBe(Template.VERSION + 1)
		end)

		t.it("clamps and repairs invalid fields, listing every issue", function()
			local raw = saved({
				xp = -40,
				credits = 9e18,
				conduct = 400,
				playtime = 0 / 0,
				activeVehicle = 42,
			})
			raw.stats.arrest = -7
			raw.stats.bogus = "many"
			raw.items.weird = "yes"
			raw.items[17] = true
			raw.achievements = "none"
			raw.vehicles.ghost = "not a record"
			raw.vehicles[Catalog.starterIds[1]].odometer = -5
			raw.vehicles[Catalog.starterIds[1]].loadout = { paint = 12, ["bad slot!"] = "x", rims = "rims_steel" }
			raw.vehicles[Catalog.starterIds[1]].plate = "WAY TOO LONG PLATE"
			raw.receipts = { "ok-1", 55, "" }
			raw.daily.challenges = { { id = "arrests", goal = 0 / 0 } }

			local result = Schema.load(raw, NOW)
			expect(result.status).toBe("repaired")
			expect(#result.issues).toBeGreaterOrEqual(10)
			local profile = result.profile
			local Economy = env.require("ReplicatedStorage/Shared/Config/Economy")
			expect(profile.xp).toBe(0)
			expect(profile.credits).toBe(Economy.MaxCredits)
			expect(profile.conduct).toBe(100)
			expect(profile.playtime).toBe(0)
			expect(profile.activeVehicle).toBe(Catalog.starterIds[1])
			expect(profile.stats.arrest).toBe(0)
			expect(profile.stats.bogus).toBeNil()
			expect(profile.items.paint_white).toBe(true)
			expect(profile.items.weird).toBeNil()
			expect(profile.achievements).toEqual({})
			expect(profile.vehicles.ghost).toBeNil()
			local starter = profile.vehicles[Catalog.starterIds[1]]
			expect(starter.odometer).toBe(0)
			expect(starter.loadout).toEqual({ rims = "rims_steel" })
			expect(starter.plate).toBe("")
			expect(profile.receipts).toEqual({ "ok-1" })
			expect(profile.daily.challenges).toEqual({})
			-- whatever comes out can be saved
			env.game:GetService("DataStoreService"):GetDataStore("RoundTrip"):SetAsync("p", profile)
		end)

		t.it("keeps vehicles and items the catalogue no longer knows", function()
			local raw = saved()
			raw.vehicles.retired_cruiser = { loadout = {}, plate = "", odometer = 12, pursuits = 1 }
			raw.items.retired_decal = true
			raw.activeVehicle = "retired_cruiser"
			local result = Schema.load(raw, NOW)
			expect(result.status).toBe("ok")
			expect(result.profile.vehicles.retired_cruiser.odometer).toBe(12)
			expect(result.profile.items.retired_decal).toBe(true)
			-- but the active vehicle falls back to something deployable
			expect(result.profile.activeVehicle).toBe(Catalog.starterIds[1])
		end)

		t.it("gives back the starters if they went missing", function()
			local raw = saved()
			raw.vehicles = {}
			local result = Schema.load(raw, NOW)
			for _, vehicleId in Catalog.starterIds do
				expect(result.profile.vehicles[vehicleId]).toBeTruthy()
			end
		end)

		t.it("classifies unreadable data as corrupt and answers with a fresh profile", function()
			local cases = {
				"a string",
				12345,
				true,
				{ version = 2 }, -- no economy core at all
				{ version = 2, xp = "lots", credits = 5, vehicles = {} },
				{ version = 2, xp = 10, credits = 5, vehicles = "garage" },
				{ xp = "?", note = "no version either" },
				{ version = 2, xp = 0 / 0, credits = 5, vehicles = {} },
			}
			for _, raw in cases do
				local result = Schema.load(raw, NOW)
				expect(result.status).toBe("corrupt")
				expect(result.profile.xp).toBe(0)
				expect(result.profile.credits).toBeGreaterThan(0)
				expect(#result.issues).toBe(1)
			end
		end)

		t.it("recovers a profile whose version field is damaged but whose economy is intact", function()
			local raw = saved()
			raw.version = "two"
			local result = Schema.load(raw, NOW)
			expect(result.status).toBe("repaired")
			expect(result.profile.xp).toBe(7000)
			expect(result.profile.credits).toBe(12345)
			expect(result.issues[1]).toContain("version")
		end)

		t.it("never throws on hostile shapes", function()
			local deep = {}
			local cursor = deep
			for _ = 1, 60 do
				cursor.next = {}
				cursor = cursor.next
			end
			local hostile = {
				saved({ vehicles = { a = { loadout = deep } } }),
				saved({ daily = "tomorrow" }),
				saved({ daily = { day = "x", streak = {}, challenges = "none" } }),
				saved({ tutorial = 5 }),
				saved({ settings = 9 }),
				saved({ stats = { [1] = 1, [2] = 2 } }),
				saved({ boards = { arrests = { week = "now" } } }),
				saved({ plates = { sentinel = "lower case!" } }),
				saved({ products = { [true] = 1 } }),
				saved({ receipts = "abc" }),
				saved({ items = 3 }),
			}
			for _, raw in hostile do
				local result = Schema.load(raw, NOW)
				expect(result.profile).toBeTruthy()
				expect(result.profile.xp).toBe(7000)
				env.game:GetService("DataStoreService"):GetDataStore("RoundTrip"):SetAsync("p", result.profile)
			end
		end)

		t.it("is idempotent: loading its own output changes nothing", function()
			local raw = saved({ credits = -1 })
			raw.items.bad = 0
			local once = Schema.load(raw, NOW)
			local twice = Schema.load(once.profile, NOW)
			expect(twice.status).toBe("ok")
			expect(twice.profile).toEqual(once.profile)
		end)

		t.it("bounds the receipt history", function()
			local Monetization = env.require("ReplicatedStorage/Shared/Config/Monetization")
			local raw = saved()
			raw.receipts = {}
			for index = 1, Monetization.ReceiptHistory + 30 do
				raw.receipts[index] = "purchase-" .. index
			end
			local result = Schema.load(raw, NOW)
			expect(#result.profile.receipts).toBe(Monetization.ReceiptHistory)
			expect(result.profile.receipts[#result.profile.receipts]).toBe(
				"purchase-" .. (Monetization.ReceiptHistory + 30)
			)
		end)
	end)

	t.describe("toPublic", function()
		t.it("derives rank fields and exposes only the public shape", function()
			local profile = saved()
			profile.receipts = { "secret-purchase" }
			profile.plates = { sentinel = "RAW" }
			local public = Schema.toPublic(profile, { passes = { vip = true }, garageSlots = 6 })
			expect(public.rank).toBe(5)
			expect(public.rankTitle).toBe("Corporal")
			expect(public.xpIntoRank).toBe(500)
			expect(public.xpForNextRank).toBe(4500)
			expect(public.credits).toBe(12345)
			expect(public.passes).toEqual({ vip = true })
			expect(public.garageSlots).toBe(6)
			expect(public.settings.transmission).toBe("auto")
			local allowed = {
				xp = true,
				rank = true,
				rankTitle = true,
				xpIntoRank = true,
				xpForNextRank = true,
				credits = true,
				prestige = true,
				conduct = true,
				vehicles = true,
				activeVehicle = true,
				items = true,
				passes = true,
				settings = true,
				stats = true,
				achievements = true,
				daily = true,
				tutorial = true,
				garageSlots = true,
			}
			for key in public do
				expect(allowed[key]).toBe(true)
			end
			for key in allowed do
				expect(public[key]).never.toBeNil()
			end
			expect(public.daily.lastDutyDay).toBeNil()
		end)

		t.it("is a deep copy", function()
			local profile = saved()
			local public = Schema.toPublic(profile)
			public.vehicles[Catalog.starterIds[1]].odometer = 777
			public.settings.speedUnit = "kph"
			public.stats.arrest = 0
			expect(profile.vehicles[Catalog.starterIds[1]].odometer).toBe(0)
			expect(profile.settings.speedUnit).toBe("mph")
			expect(profile.stats.arrest).toBe(12)
			expect(public.passes).toEqual({})
			expect(public.garageSlots).toBe(4)
		end)
	end)
end
