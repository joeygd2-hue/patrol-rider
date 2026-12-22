-- BuildService: saved slots, share codes, builds of other players, applying
-- with and without buying the missing parts. Plus the pure Garage/BuildCode.

return function(t)
	local expect = t.expect
	local Backend = t.load("specs/backend/support/Backend")
	local world, env, Data, player, Builds, BuildCode

	local function start(datastore)
		world = Backend.start(t, {
			datastore = datastore,
			services = { "GarageService", "MonetizationService", "BuildService" },
		})
		env, Data, Builds = world.env, world.Data, world.Build
		BuildCode = world.shared("Garage/BuildCode")
		player = world.join("Rookie", 501)
		Data.update(player, function(p)
			p.xp = 1e6
			p.credits = 1e6
			p.items = { paint_white = true, kit_calipers = true }
			local car = p.vehicles.sentinel
			car.loadout = { paint = "paint_white" }
			car.parts = { engine = 3, brakes = 2 }
			car.tuning = { engine = 3 }
			car.style = { caliper = "red", unit = "12" }
		end)
	end
	local function car(p, id)
		return Data.getProfile(p or player).vehicles[id or "sentinel"]
	end
	local function call(name, who, ...)
		env.advance(1, 4)
		local results = table.pack(env.invokeRemote(name, who, ...))
		expect(results[1]).toBe(true)
		return table.unpack(results, 2, results.n)
	end

	t.describe("codes", function()
		t.it("are stable, order independent and typo tolerant", function()
			start(false)
			local a =
				{ vehicleId = "sentinel", loadout = { paint = "a", tint = "b" }, tuning = { engine = 2 }, style = {} }
			local b =
				{ vehicleId = "sentinel", loadout = { tint = "b", paint = "a" }, tuning = { engine = 2 }, style = {} }
			local code = BuildCode.encode(a)
			expect(code).toBe(BuildCode.encode(b))
			expect(#code).toBe(8)
			expect(BuildCode.parse(" " .. string.lower(BuildCode.format(code)) .. " ")).toBe(code)
			expect(BuildCode.parse("OIL2-3456")).toBe("01123456")
			expect(BuildCode.parse("ABC")).toBeNil()
			expect(BuildCode.parse("ABCD-EF!H")).toBeNil()
			local seen = {}
			for stage = 0, 4 do
				for index = 1, 200 do
					a.tuning, a.style = { engine = stage }, { unit = tostring(index) }
					local each = BuildCode.encode(a)
					expect(seen[each]).toBeNil()
					seen[each] = true
				end
			end
		end)

		t.it("clean drops anything malformed", function()
			start(false)
			expect(BuildCode.clean(nil)).toBeNil()
			expect(BuildCode.clean({ vehicleId = "a b" })).toBeNil()
			expect(BuildCode.clean({
				vehicleId = "dart",
				loadout = { paint = "paint_white", [3] = "x", tint = "no spaces" },
				tuning = { engine = 9, junk = 1 },
				style = { paint = "zzz", unit = "77" },
			})).toEqual({
				vehicleId = "dart",
				loadout = { paint = "paint_white" },
				tuning = { engine = 4 },
				style = { unit = "77" },
			})
		end)
	end)

	t.describe("slots", function()
		t.it("saves, renames, loads and deletes", function()
			start(false)
			expect(select(2, call("SaveBuild", player, "sentinel", 1, "  Night   Shift "))).toBe("Night Shift")
			expect(#car().builds).toBe(1)
			expect(car().builds[1].tuning).toEqual({ engine = 3 })
			-- change the car, then load the build back
			Data.update(player, function(p)
				p.vehicles.sentinel.tuning = {}
				p.vehicles.sentinel.loadout = {}
				p.vehicles.sentinel.style = {}
			end)
			expect((call("LoadBuild", player, "sentinel", 1))).toBe(true)
			expect(car().tuning).toEqual({ engine = 3 })
			expect(car().loadout.paint).toBe("paint_white")
			expect(car().style).toEqual({ caliper = "red", unit = "12" })
			expect(select(2, call("RenameBuild", player, "sentinel", 1, "Day"))).toBe("Day")
			expect(car().builds[1].name).toBe("Day")
			expect(select(2, call("LoadBuild", player, "sentinel", 2))).toBe("no_build")
			expect((call("DeleteBuild", player, "sentinel", 1))).toBe(true)
			expect(#car().builds).toBe(0)
		end)

		t.it("stops at the player's slot count and refuses bad names", function()
			start(false)
			for index = 1, 4 do
				expect((call("SaveBuild", player, "sentinel", index, "B" .. index))).toBe(true)
			end
			expect(select(2, call("SaveBuild", player, "sentinel", 5, "B5"))).toBe("slots_full")
			expect((call("SaveBuild", player, "sentinel", 4, "Again"))).toBe(true) -- overwrite
			expect(select(2, call("SaveBuild", player, "sentinel", 1, "<b>hi</b>"))).toBe("bad_name")
			expect(select(2, call("SaveBuild", player, "sentinel", 1, "   "))).toBe("bad_name")
			expect(car().builds[1].name).toBe("B1")
		end)

		t.it("loading never grants a part that is no longer owned", function()
			start(false)
			call("SaveBuild", player, "sentinel", 1, "Fast")
			Data.update(player, function(p)
				p.items = {}
				p.vehicles.sentinel.parts = { engine = 1 }
				p.vehicles.sentinel.tuning = {}
			end)
			expect((call("LoadBuild", player, "sentinel", 1))).toBe(true)
			expect(car().tuning).toEqual({ engine = 1 })
			expect(car().loadout.paint).toBe("paint_black")
			expect(car().style).toEqual({ unit = "12" })
			expect(Data.getProfile(player).credits).toBe(1e6)
		end)
	end)

	t.describe("sharing", function()
		t.it("stores a code another server can read; the reader buys what is missing at once", function()
			start(true)
			call("SaveBuild", player, "sentinel", 1, "Night")
			local ok, code = call("ShareBuild", player, "sentinel", 1)
			expect(ok).toBe(true)
			expect(select(2, call("ShareBuild", player, "sentinel", 1))).toBe(code)

			local other = world.join("Second", 777)
			Data.update(other, function(p)
				p.xp = 1e6
				p.credits = 1e6
			end)
			local found, build = call("FindBuild", other, BuildCode.format(code))
			expect(found).toBe(true)
			expect(build.author).toBe("Rookie")
			expect(build.name).toBe("Night")
			expect(build.source).toBe("code:" .. code)
			expect(select(2, call("FindBuild", other, "0000-0000"))).toBe("not_found")
			expect(select(2, call("FindBuild", other, "hey"))).toBe("bad_code")

			-- without buying: only what they own
			expect((call("ApplyBuild", other, "sentinel", build.source, false))).toBe(true)
			expect(car(other).tuning).toEqual({})
			expect(car(other).style).toEqual({ unit = "12" })
			expect(Data.getProfile(other).credits).toBe(1e6)

			-- buying: one charge for paint, engine stage 3 and the caliper kit
			local Tuning = world.shared("Config/Tuning")
			local tier = world.shared("Config/VehicleCatalog").get("sentinel").tier
			local price = Tuning.price("engine", 3, tier)
				+ world.shared("Config/Customization").getItem("paint_white").price
				+ world.shared("Config/VehicleStyle").getKit("kit_calipers").price
			expect((call("ApplyBuild", other, "sentinel", build.source, true))).toBe(true)
			expect(Data.getProfile(other).credits).toBe(1e6 - price)
			expect(car(other).parts.engine).toBe(3)
			expect(car(other).tuning).toEqual({ engine = 3 })
			expect(car(other).loadout.paint).toBe("paint_white")
			expect(Data.getProfile(other).items.kit_calipers).toBe(true)
		end)

		t.it("charges nothing and changes nothing when the credits do not cover it", function()
			start(false)
			call("SaveBuild", player, "sentinel", 1, "Night")
			local _, code = call("ShareBuild", player, "sentinel", 1)
			local other = world.join("Second", 777)
			Data.update(other, function(p)
				p.xp = 1e6
				p.credits = 100
			end)
			expect(select(2, call("ApplyBuild", other, "sentinel", "code:" .. code, true))).toBe("insufficient_funds")
			expect(car(other).parts).toEqual({})
			expect(Data.getProfile(other).credits).toBe(100)
			expect(select(2, call("ApplyBuild", other, "sentinel", "player:1", false))).toBe("not_found")
			expect(select(2, call("ApplyBuild", other, "apex", "code:" .. code, false))).toBe("not_owned")
		end)

		t.it("skips parts that need a rank or do not fit the car", function()
			start(false)
			call("SaveBuild", player, "sentinel", 1, "Night")
			local build = car().builds[1]
			build.loadout.pushbar = "pushbar_bar"
			local Plan = world.shared("Garage/Builds")
			local Catalog = world.shared("Config/VehicleCatalog")
			local owner = {
				rank = 1,
				items = {},
				parts = {},
				odometer = 0,
				hasPass = function()
					return false
				end,
			}
			local plan = Plan.plan(Catalog.get("dart"), build, owner, true)
			expect(plan.loadout.pushbar).toBeNil() -- no push bar slot on the dart
			expect(table.find(plan.blocked, "Painted Calipers") ~= nil).toBe(true)
			expect(plan.style).toEqual({ unit = "12" })
			local sum = 0
			for _, purchase in plan.buy do
				sum += purchase.price
			end
			expect(plan.price).toBe(sum)
		end)
	end)
end
