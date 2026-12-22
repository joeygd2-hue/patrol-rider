-- GarageService: purchases (codes, atomicity, idempotency), selection,
-- loadouts through Customization.sanitize, filtered pass-gated plates.

return function(t)
	local expect = t.expect
	local Backend = t.load("specs/backend/support/Backend")
	local world, env, Garage, Data, PackLibrary

	local PLATES = 9002

	t.beforeEach(function()
		world = Backend.start(t, {
			services = { "GarageService", "MonetizationService" },
			configure = function(e)
				local Monetization = e.require("ReplicatedStorage/Shared/Config/Monetization")
				Monetization.passes[2].id = PLATES -- custom_plates
				Monetization.passes[3].id = 9003 -- lighting_lab
				-- A paid, rank-gated vehicle next to the stub catalog's starter.
				local Catalog = e.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
				local baseGet = Catalog.get
				local starter = baseGet(Catalog.starterIds[1])
				local interceptor = table.clone(starter)
				interceptor.id = "interceptor"
				interceptor.price = 20_000
				interceptor.unlockRank = 3
				Catalog.get = function(id)
					if id == "interceptor" then
						return interceptor
					end
					return baseGet(id)
				end
				-- Items the stub catalogue does not have: rank-locked and pass-gated.
				local Customization = e.require("ReplicatedStorage/Shared/Config/Customization")
				local baseItem = Customization.getItem
				local extra = {
					paint_gold = {
						id = "paint_gold",
						slot = "paint",
						name = "Gold",
						price = 9_000,
						unlockRank = 5,
						rarity = "rare",
					},
					lights_lab = {
						id = "lights_lab",
						slot = "lightbar",
						name = "Lab",
						price = 0,
						unlockRank = 1,
						passKey = "lighting_lab",
						rarity = "rare",
					},
				}
				Customization.getItem = function(id)
					return extra[id] or baseItem(id)
				end
			end,
		})
		env = world.env
		Garage = world.Garage
		Data = world.Data
		-- the mock catalog's cars have no mesh packs; treat them as finished
		PackLibrary = env.require("ReplicatedStorage/Shared/Vehicle/Mesh/PackLibrary")
		PackLibrary.modelled = function()
			return true
		end
	end)

	local function call(name, player, ...)
		env.advance(1, 2) -- keep every call under the remote rate limits
		local results = table.pack(env.invokeRemote(name, player, ...))
		expect(results[1]).toBe(true) -- delivered (validators and rate limit passed)
		return table.unpack(results, 2, results.n)
	end

	local function setCredits(player, credits, xp)
		Data.update(player, function(profile)
			profile.credits = credits
			if xp then
				profile.xp = xp
			end
		end)
	end

	t.describe("vehicles", function()
		t.it("rejects with the right code when unknown, locked, unaffordable or owned", function()
			local player = world.join("Rookie", 501)
			setCredits(player, 50_000)
			local ok, code = call("PurchaseVehicle", player, "batmobile")
			expect(ok).toBe(false)
			expect(code).toBe("unknown_vehicle")
			ok, code = call("PurchaseVehicle", player, "interceptor")
			expect(code).toBe("locked")
			setCredits(player, 19_999, 1_500) -- rank 3, one credit short
			ok, code = call("PurchaseVehicle", player, "interceptor")
			expect(code).toBe("insufficient_funds")
			expect(Data.getProfile(player).credits).toBe(19_999)
			ok, code = call("PurchaseVehicle", player, "sentinel")
			expect(code).toBe("owned")
		end)

		t.it("does not sell a car that has no modelled body yet", function()
			local player = world.join("Rookie", 501)
			setCredits(player, 45_000, 1_500)
			PackLibrary.modelled = function()
				return false
			end
			local ok, code = call("PurchaseVehicle", player, "interceptor")
			expect(ok).toBe(false)
			expect(code).toBe("coming_soon")
			expect(Data.getProfile(player).credits).toBe(45_000)
		end)

		t.it("charges once and delivers, then answers owned without charging again", function()
			local player = world.join("Rookie", 501)
			setCredits(player, 45_000, 1_500)
			local ok, code = call("PurchaseVehicle", player, "interceptor")
			expect(ok).toBe(true)
			expect(code).toBeNil()
			expect(Data.getProfile(player).credits).toBe(25_000)
			expect(Garage.ownsVehicle(player, "interceptor")).toBe(true)
			ok, code = call("PurchaseVehicle", player, "interceptor")
			expect(ok).toBe(false)
			expect(code).toBe("owned")
			expect(Data.getProfile(player).credits).toBe(25_000)
			local sink = env.services.analytics.calls("LogEconomyEvent")
			expect(sink[#sink].itemSku).toBe("interceptor")
		end)

		t.it("cannot spend the same credits twice when two purchases race", function()
			local player = world.join("Rookie", 501)
			setCredits(player, 20_000, 1_500)
			local a = table.pack(Garage.purchaseVehicle(player, "interceptor"))
			local b = table.pack(Garage.purchaseVehicle(player, "interceptor"))
			expect(a[1]).toBe(true)
			expect(b[1]).toBe(false)
			expect(Data.getProfile(player).credits).toBe(0)
		end)

		t.it("selects only owned vehicles", function()
			local player = world.join("Rookie", 501)
			local ok, code = call("SelectVehicle", player, "interceptor")
			expect(ok).toBe(false)
			expect(code).toBe("not_owned")
			ok = call("SelectVehicle", player, "sentinel")
			expect(ok).toBe(true)
			expect(Data.getProfile(player).activeVehicle).toBe("sentinel")
		end)
	end)

	t.describe("items and loadouts", function()
		t.it("sells items with rank and pass gates", function()
			local player = world.join("Rookie", 501)
			setCredits(player, 10_000)
			local ok, code = call("PurchaseItem", player, "paint_gold")
			expect(code).toBe("locked")
			ok, code = call("PurchaseItem", player, "lights_lab")
			expect(code).toBe("pass_required")
			ok, code = call("PurchaseItem", player, "nope")
			expect(code).toBe("unknown_item")
			ok = call("PurchaseItem", player, "paint_white")
			expect(ok).toBe(true)
			expect(Data.getProfile(player).credits).toBe(9_500)
			ok, code = call("PurchaseItem", player, "paint_white")
			expect(code).toBe("owned")
			expect(Data.getProfile(player).credits).toBe(9_500)
		end)

		t.it("saves only sanitized loadouts: unowned items and unknown slots are dropped", function()
			local player = world.join("Rookie", 501)
			local ok = call("ApplyLoadout", player, "sentinel", { paint = "paint_white", spoiler = "huge_wing" })
			expect(ok).toBe(true)
			local saved = Data.getProfile(player).vehicles.sentinel.loadout
			expect(saved.paint).toBe("paint_black") -- not owned: default kept
			expect(saved.spoiler).toBeNil()
			setCredits(player, 1_000)
			call("PurchaseItem", player, "paint_white")
			call("ApplyLoadout", player, "sentinel", { paint = "paint_white" })
			expect(Data.getProfile(player).vehicles.sentinel.loadout.paint).toBe("paint_white")
			local loadout = Garage.getLoadout(player, "sentinel")
			expect(loadout.paint).toBe("paint_white")
			local _, code = call("ApplyLoadout", player, "interceptor", { paint = "paint_white" })
			expect(code).toBe("not_owned")
		end)

		t.it("rejects malformed loadouts at the remote boundary", function()
			local player = world.join("Rookie", 501)
			env.advance(1, 2)
			local delivered = env.invokeRemote("ApplyLoadout", player, "sentinel", { paint = 42 })
			expect(delivered).toBe(false)
		end)
	end)

	t.describe("plates", function()
		t.it("requires the custom plates pass and shows a generated plate otherwise", function()
			local player = world.join("Rookie", 501)
			local ok, code = call("SetPlateText", player, "sentinel", "MHP 1")
			expect(ok).toBe(false)
			expect(code).toBe("pass_required")
			local _, plate = Garage.getLoadout(player, "sentinel")
			local PlateRules = world.shared("Progression/PlateRules")
			expect(plate).toBe(PlateRules.generate(501, "sentinel"))
		end)

		t.it("normalises, filters and stores plate text; rejects filtered or invalid text", function()
			env.services.marketplace.grantPass(501, PLATES)
			env.services.text.setBadWords({ "BAD" })
			local player = world.join("Rookie", 501)
			env.advance(0.1, 5)
			local ok, text = call("SetPlateText", player, "sentinel", " mhp  7 ") -- 8 chars: the remote allows at most 8
			expect(ok).toBe(true)
			expect(text).toBe("MHP 7")
			local _, plate = Garage.getLoadout(player, "sentinel")
			expect(plate).toBe("MHP 7")
			expect(Data.getProfile(player).plates.sentinel).toBe("MHP 7")
			local code
			ok, code = call("SetPlateText", player, "sentinel", "BAD 1")
			expect(ok).toBe(false)
			expect(code).toBe("filtered")
			ok, code = call("SetPlateText", player, "sentinel", "MH-7")
			expect(code).toBe("invalid_chars")
			ok, code = call("SetPlateText", player, "sentinel", "M")
			expect(code).toBe("too_short")
			_, plate = Garage.getLoadout(player, "sentinel")
			expect(plate).toBe("MHP 7") -- unchanged by the rejected attempts
		end)

		t.it("keeps the old plate when the filter is down", function()
			env.services.marketplace.grantPass(501, PLATES)
			local player = world.join("Rookie", 501)
			env.advance(0.1, 5)
			call("SetPlateText", player, "sentinel", "OLD 1")
			env.services.text.failFilter(1)
			local ok, code = call("SetPlateText", player, "sentinel", "NEW 2")
			expect(ok).toBe(false)
			expect(code).toBe("filter_unavailable")
			local _, plate = Garage.getLoadout(player, "sentinel")
			expect(plate).toBe("OLD 1")
		end)

		t.it("re-filters saved text on join and falls back when the pass lapses", function()
			env.services.marketplace.grantPass(501, PLATES)
			local player = world.join("Rookie", 501)
			env.advance(0.1, 5)
			call("SetPlateText", player, "sentinel", "COOL 1")
			world.leave(player)
			env.services.text.setBadWords({ "COOL" }) -- the rules changed meanwhile
			player = world.join("Rookie", 501)
			env.advance(0.1, 5)
			local _, plate = Garage.getLoadout(player, "sentinel")
			local PlateRules = world.shared("Progression/PlateRules")
			expect(plate).toBe(PlateRules.generate(501, "sentinel"))
			env.services.text.setBadWords({})
			call("SetPlateText", player, "sentinel", "FINE 1")
			env.services.marketplace.revokePass(501, PLATES)
			world.Monetization.checkPassAsync(player, "custom_plates")
			_, plate = Garage.getLoadout(player, "sentinel")
			expect(plate).toBe(PlateRules.generate(501, "sentinel"))
			expect(Data.getProfile(player).plates.sentinel).toBe("FINE 1") -- kept for when it comes back
		end)
	end)
end
