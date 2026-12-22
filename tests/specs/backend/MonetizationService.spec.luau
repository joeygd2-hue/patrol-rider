-- MonetizationService: pass ownership cache (retries, trials, purchases,
-- refresh, never persisted) and idempotent developer-product receipts.

return function(t)
	local expect = t.expect
	local Backend = t.load("specs/backend/support/Backend")
	local world, env, Money, Data

	local VIP, PLATES, BUNDLE = 9001, 9002, 7001

	local function start(datastore)
		world = Backend.start(t, {
			datastore = datastore,
			services = { "MonetizationService" },
			configure = function(e)
				local Monetization = e.require("ReplicatedStorage/Shared/Config/Monetization")
				Monetization.passes[1].id = VIP -- vip
				Monetization.passes[2].id = PLATES -- custom_plates
				Monetization.products[1].id = BUNDLE
				Monetization.products[1].items = { "paint_black", "no_such_item" }
			end,
		})
		env = world.env
		Money = world.Monetization
		Data = world.Data
	end

	local function receipt(userId, purchaseId)
		local decision
		env.task.spawn(function()
			decision = env.services.marketplace.simulateReceipt({
				PlayerId = userId,
				ProductId = BUNDLE,
				PurchaseId = purchaseId,
			})
		end)
		env.advance(0.5, 80)
		return decision and decision.Name
	end

	t.describe("passes", function()
		t.beforeEach(function()
			start(false)
		end)

		t.it("reads ownership on join and exposes it in the public profile only", function()
			env.services.marketplace.grantPass(501, VIP)
			local player = world.join("Rookie", 501)
			env.advance(0.1, 5)
			expect(Money.hasPass(player, "vip")).toBe(true)
			expect(Money.hasPass(player, "VIP")).toBe(true) -- any spelling
			expect(Money.hasPass(player, "custom_plates")).toBe(false)
			expect(Money.hasPass(player, "lighting_lab")).toBe(false) -- id 0: never owned
			expect(#env.services.marketplace.calls("UserOwnsGamePassAsync")).toBe(2) -- only configured passes
			local public = Data.getPublic(player)
			expect(public.passes.vip).toBe(true)
			expect(public.garageSlots).toBe(6)
			expect(Data.getProfile(player).passes).toBeNil()
			expect(Money.garageSlots(player)).toBe(6)
		end)

		t.it("retries a failing ownership check with back-off", function()
			env.services.marketplace.grantPass(501, PLATES)
			env.services.marketplace.failNext(2, "UserOwnsGamePassAsync")
			local player = world.join("Rookie", 501)
			expect(Money.hasPass(player, "custom_plates")).toBe(false)
			env.advance(0.5, 10)
			expect(Money.hasPass(player, "custom_plates")).toBe(true)
		end)

		t.it("counts a free trial as access, updates on purchase, and notices a lapse at refresh", function()
			env.services.marketplace.startTrial(501, VIP)
			local player = world.join("Rookie", 501)
			env.advance(0.1, 5)
			expect(Money.hasPass(player, "vip")).toBe(true)
			local changes = {}
			Money.PassChanged:Connect(function(_, key, owned)
				table.insert(changes, key .. "=" .. tostring(owned))
			end)
			env.services.marketplace.finishPassPrompt(player, PLATES, true)
			expect(Money.hasPass(player, "custom_plates")).toBe(true)
			expect(env.lastSent("Notify", player).args[1].title).toContain("Custom Plates")
			-- trial ends (no event fires, research/05 §7.3)
			env.services.marketplace.revokePass(501, VIP)
			env.advance(10, 31)
			expect(Money.hasPass(player, "vip")).toBe(false)
			expect(changes).toEqual({ "custom_plates=true", "vip=false" })
			expect(Money.checkPassAsync(player, "custom_plates")).toBe(true)
		end)

		t.it("ignores a cancelled prompt and prompts only configured passes", function()
			local player = world.join("Rookie", 501)
			env.services.marketplace.finishPassPrompt(player, VIP, false)
			expect(Money.hasPass(player, "vip")).toBe(false)
			expect(Money.promptPass(player, "lighting_lab")).toBe(false)
			expect(Money.promptPass(player, "vip")).toBe(true)
			expect(env.services.marketplace.prompts()[1].id).toBe(VIP)
		end)
	end)

	t.describe("receipts", function()
		t.beforeEach(function()
			start(true)
		end)

		t.it("grants once, records the purchase id durably, and answers replays without granting again", function()
			local player = world.join("Rookie", 501)
			expect(receipt(501, "P-1")).toBe("PurchaseGranted")
			local profile = Data.getProfile(player)
			expect(profile.items.paint_black).toBe(true)
			expect(profile.items.no_such_item).toBeNil()
			expect(profile.products.bundle_night_shift).toBe(1)
			expect(table.find(world.saved(501).receipts, "P-1")).toBeTruthy() -- saved before acknowledging
			expect(receipt(501, "P-1")).toBe("PurchaseGranted")
			expect(Data.getProfile(player).products.bundle_night_shift).toBe(1)
			-- after a rejoin the replay is still recognised
			world.leave(player)
			local again = world.join("Rookie", 501)
			expect(receipt(501, "P-1")).toBe("PurchaseGranted")
			expect(Data.getProfile(again).products.bundle_night_shift).toBe(1)
		end)

		t.it("serialises two deliveries of the same receipt in flight", function()
			local player = world.join("Rookie", 501)
			env.services.dataStores.setLatency(0.5)
			local a, b
			env.task.spawn(function()
				a = env.services.marketplace.simulateReceipt({ PlayerId = 501, ProductId = BUNDLE, PurchaseId = "P-2" })
			end)
			env.task.spawn(function()
				b = env.services.marketplace.simulateReceipt({ PlayerId = 501, ProductId = BUNDLE, PurchaseId = "P-2" })
			end)
			env.advance(0.5, 60)
			expect(a.Name).toBe("PurchaseGranted")
			expect(b.Name).toBe("PurchaseGranted")
			expect(Data.getProfile(player).products.bundle_night_shift).toBe(1)
		end)

		t.it("a failed save never grants: rolls back and leaves the receipt pending", function()
			local player = world.join("Rookie", 501)
			env.services.dataStores.failAll({ method = "UpdateAsync", store = world.STORE })
			expect(receipt(501, "P-3")).toBe("NotProcessedYet")
			local profile = Data.getProfile(player)
			expect(profile.items.paint_black).toBeNil()
			expect(profile.products.bundle_night_shift).toBeNil()
			expect(table.find(profile.receipts, "P-3")).toBeNil()
			env.services.dataStores.clearFailures()
			local decisions
			env.task.spawn(function()
				decisions = env.services.marketplace.replayPending(501)
			end)
			env.advance(0.5, 40)
			expect(decisions[1].Name).toBe("PurchaseGranted")
			expect(Data.getProfile(player).products.bundle_night_shift).toBe(1)
		end)

		t.it("leaves receipts pending for absent players and unknown products", function()
			expect(receipt(501, "P-4")).toBe("NotProcessedYet") -- not in the server
			world.join("Rookie", 501)
			local decision
			env.task.spawn(function()
				decision =
					env.services.marketplace.simulateReceipt({ PlayerId = 501, ProductId = 4242, PurchaseId = "P-5" })
			end)
			env.advance(0.5, 4)
			expect(decision.Name).toBe("NotProcessedYet")
		end)

		t.it("waits for a profile that is still loading", function()
			local player = env.addPlayer("Rookie", 501)
			expect(receipt(501, "P-6")).toBe("PurchaseGranted")
			expect(Data.getProfile(player).products.bundle_night_shift).toBe(1)
		end)
	end)
end
