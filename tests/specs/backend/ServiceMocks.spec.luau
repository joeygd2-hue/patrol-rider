-- The service mocks in tests/harness/Services.luau are test infrastructure the
-- backend specs depend on, so their own contract is pinned here.

return function(t)
	local expect = t.expect
	local env
	local Enum

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		Enum = env.roblox.Enum
	end)

	t.describe("DataStoreService mock", function()
		t.it("stores copies, not references, and reports key info", function()
			local store = env.game:GetService("DataStoreService"):GetDataStore("Things")
			local value = { a = 1, list = { 1, 2, 3 } }
			local version = store:SetAsync("k", value, { 42 })
			expect(version).toBeType("string")
			value.a = 2
			local read, info = store:GetAsync("k")
			expect(read.a).toBe(1)
			expect(info:GetUserIds()).toEqual({ 42 })
			expect(info.Version).toBe(version)
			read.list[1] = 99
			expect(store:GetAsync("k").list[1]).toBe(1)
			expect(env.services.dataStores.get("Things", "k").a).toBe(1)
		end)

		t.it("returns the same store object for the same name and nil for missing keys", function()
			local service = env.game:GetService("DataStoreService")
			expect(service:GetDataStore("A")).toBe(service:GetDataStore("A"))
			expect(service:GetDataStore("A")).never.toBe(service:GetDataStore("B"))
			local value, info = service:GetDataStore("A"):GetAsync("missing")
			expect(value).toBeNil()
			expect(info).toBeNil()
		end)

		t.it("rejects values a real DataStore cannot serialise", function()
			local store = env.game:GetService("DataStoreService"):GetDataStore("Things")
			expect(function()
				store:SetAsync("nan", { x = 0 / 0 })
			end).toThrow("NaN")
			expect(function()
				store:SetAsync("mixed", { 1, 2, x = 3 })
			end).toThrow("mixed")
			expect(function()
				store:SetAsync("gap", { [1] = 1, [3] = 3 })
			end).toThrow("gaps")
			expect(function()
				store:SetAsync("vector", { p = env.roblox.Vector3.new(1, 2, 3) })
			end).toThrow("cannot store")
			expect(function()
				store:SetAsync(string.rep("k", 51), 1)
			end).toThrow("50 character")
		end)

		t.it("UpdateAsync follows the transform contract", function()
			local store = env.game:GetService("DataStoreService"):GetDataStore("Things")
			local seen = {}
			local value = store:UpdateAsync("counter", function(current, info)
				table.insert(seen, { current, info })
				return (current or 0) + 1, { 7 }
			end)
			expect(value).toBe(1)
			expect(seen[1][1]).toBeNil()
			expect(seen[1][2]).toBeNil()

			-- returning nil cancels the write
			local cancelled = store:UpdateAsync("counter", function()
				return nil
			end)
			expect(cancelled).toBeNil()
			expect(store:GetAsync("counter")).toBe(1)

			-- a write conflict runs the transform twice on fresh data
			env.services.dataStores.setConflicts(1)
			local calls = 0
			local after = store:UpdateAsync("counter", function(current)
				calls += 1
				return current + 1
			end)
			expect(calls).toBe(2)
			expect(after).toBe(2)

			-- a yielding transform is an error, as in the engine
			expect(function()
				store:UpdateAsync("counter", function(current)
					env.task.wait(0.1)
					return current
				end)
			end).toThrow("yielded")
		end)

		t.it("IncrementAsync and RemoveAsync behave like the engine", function()
			local store = env.game:GetService("DataStoreService"):GetDataStore("Things")
			expect(store:IncrementAsync("n")).toBe(1)
			expect(store:IncrementAsync("n", 5)).toBe(6)
			local removed = store:RemoveAsync("n")
			expect(removed).toBe(6)
			expect(store:GetAsync("n")).toBeNil()
		end)

		t.it("injects failures before or after the write and clears them", function()
			local store = env.game:GetService("DataStoreService"):GetDataStore("Things")
			local data = env.services.dataStores
			data.failNext(2, "SetAsync")
			expect(function()
				store:SetAsync("k", 1)
			end).toThrow("502")
			expect(store:GetAsync("k")).toBeNil() -- other methods are unaffected
			expect(function()
				store:SetAsync("k", 1)
			end).toThrow()
			store:SetAsync("k", 1) -- third attempt succeeds
			expect(store:GetAsync("k")).toBe(1)

			data.failAfterWrite(1, { method = "SetAsync", key = "k" })
			expect(function()
				store:SetAsync("k", 2)
			end).toThrow()
			expect(store:GetAsync("k")).toBe(2) -- the write landed, the reply was lost

			data.failAll({ store = "Things" })
			expect(function()
				store:GetAsync("k")
			end).toThrow()
			data.clearFailures()
			expect(store:GetAsync("k")).toBe(2)
		end)

		t.it("applies latency on the virtual clock", function()
			local store = env.game:GetService("DataStoreService"):GetDataStore("Things")
			env.services.dataStores.setLatency(0.5)
			local done = false
			env.task.spawn(function()
				store:SetAsync("k", 1)
				done = true
			end)
			env.advance(0.25)
			expect(done).toBe(false)
			expect(env.services.dataStores.get("Things", "k")).toBeNil()
			env.advance(0.3)
			expect(done).toBe(true)
		end)

		t.it("fails every request without API access, with the message Studio gives", function()
			env.services.dataStores.setApiAccess(false)
			local store = env.game:GetService("DataStoreService"):GetDataStore("Things")
			expect(function()
				store:SetAsync("k", 1)
			end).toThrow("403")
		end)

		t.it("logs requests and reports budgets", function()
			local service = env.game:GetService("DataStoreService")
			local store = service:GetDataStore("Things")
			store:SetAsync("a", 1)
			store:GetAsync("a")
			expect(#env.services.dataStores.calls("SetAsync", "Things")).toBe(1)
			expect(#env.services.dataStores.calls()).toBe(2)
			expect(service:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.StandardWrite)).toBeGreaterThan(0)
			env.services.dataStores.setBudget("StandardWrite", 3)
			store:SetAsync("a", 2)
			expect(service:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.StandardWrite)).toBe(2)
			expect(function()
				service:GetRequestBudgetForRequestType("StandardWrite")
			end).toThrow()
		end)
	end)

	t.describe("OrderedDataStore mock", function()
		t.it("sorts, pages and accepts integers only", function()
			local ordered = env.game:GetService("DataStoreService"):GetOrderedDataStore("Board")
			for index = 1, 7 do
				ordered:SetAsync("user" .. index, index * 10)
			end
			expect(function()
				ordered:SetAsync("bad", 1.5)
			end).toThrow("integers")
			local pages = ordered:GetSortedAsync(false, 3)
			local first = pages:GetCurrentPage()
			expect(#first).toBe(3)
			expect(first[1]).toEqual({ key = "user7", value = 70 })
			expect(pages.IsFinished).toBe(false)
			pages:AdvanceToNextPageAsync()
			expect(pages:GetCurrentPage()[1].key).toBe("user4")
			pages:AdvanceToNextPageAsync()
			expect(#pages:GetCurrentPage()).toBe(1)
			expect(pages.IsFinished).toBe(true)
			expect(function()
				pages:AdvanceToNextPageAsync()
			end).toThrow()

			local ascending = ordered:GetSortedAsync(true, 100, 20, 40):GetCurrentPage()
			expect(#ascending).toBe(3)
			expect(ascending[1].value).toBe(20)
			expect(function()
				ordered:GetSortedAsync(false, 101)
			end).toThrow("PageSize")
		end)
	end)

	t.describe("MemoryStoreService mock", function()
		t.it("expires items on the virtual clock and ranges a sorted map", function()
			local service = env.game:GetService("MemoryStoreService")
			local map = service:GetSortedMap("Live")
			map:SetAsync("a", { name = "A" }, 10, 5)
			map:SetAsync("b", { name = "B" }, 60, 9)
			local range = map:GetRangeAsync(Enum.SortDirection.Descending, 10)
			expect(range[1].key).toBe("b")
			expect(range[2].sortKey).toBe(5)
			env.advance(11)
			expect(map:GetAsync("a")).toBeNil()
			expect(map:GetSizeAsync()).toBe(1)

			local hash = service:GetHashMap("Cache")
			hash:SetAsync("k", 1, 30)
			expect(hash:UpdateAsync("k", function(old)
				return old + 1
			end, 30)).toBe(2)
			hash:RemoveAsync("k")
			expect(hash:GetAsync("k")).toBeNil()
			expect(function()
				hash:SetAsync("k", 1, 0)
			end).toThrow("expiration")
		end)
	end)

	t.describe("MessagingService mock", function()
		t.it("loops published messages back to subscribers, never synchronously", function()
			local messaging = env.game:GetService("MessagingService")
			local received = {}
			local connection = messaging:SubscribeAsync("topic", function(message)
				table.insert(received, message)
			end)
			messaging:PublishAsync("topic", { n = 1 })
			expect(#received).toBe(0)
			env.advance(0.1)
			expect(#received).toBe(1)
			expect(received[1].Data.n).toBe(1)
			expect(received[1].Sent).toBeGreaterThan(0)
			connection:Disconnect()
			messaging:PublishAsync("topic", { n = 2 })
			env.advance(0.1)
			expect(#received).toBe(1)
			expect(#env.services.messaging.published("topic")).toBe(2)
		end)
	end)

	t.describe("MarketplaceService mock", function()
		t.it("answers pass ownership, with trials counting as owned but not Owned", function()
			local market = env.game:GetService("MarketplaceService")
			local player = env.addPlayer("Buyer", 77)
			expect(market:UserOwnsGamePassAsync(77, 1001)).toBe(false)
			env.services.marketplace.grantPass(77, 1001)
			expect(market:UserOwnsGamePassAsync(77, 1001)).toBe(true)
			env.services.marketplace.startTrial(77, 1002)
			expect(market:UserOwnsGamePassAsync(77, 1002)).toBe(true)
			expect(market:GetPassOwnershipAsync(player, 1002)).toEqual({ Owned = false, Active = true })
			env.services.marketplace.failNext(1, "UserOwnsGamePassAsync")
			expect(function()
				market:UserOwnsGamePassAsync(77, 1001)
			end).toThrow()
		end)

		t.it("fires PromptGamePassPurchaseFinished and records prompts", function()
			local market = env.game:GetService("MarketplaceService")
			local player = env.addPlayer("Buyer", 78)
			local fired
			market.PromptGamePassPurchaseFinished:Connect(function(who, passId, purchased)
				fired = { who, passId, purchased }
			end)
			market:PromptGamePassPurchase(player, 5)
			expect(env.services.marketplace.prompts()[1].id).toBe(5)
			env.services.marketplace.finishPassPrompt(player, 5, true)
			expect(fired).toEqual({ player, 5, true })
			expect(market:UserOwnsGamePassAsync(78, 5)).toBe(true)
		end)

		t.it("delivers receipts to ProcessReceipt and replays ungranted ones", function()
			local market = env.game:GetService("MarketplaceService")
			local decision = env.services.marketplace.simulateReceipt({ PlayerId = 1, ProductId = 9 })
			expect(decision).toBeNil() -- no handler: the purchase would be lost

			local seen = {}
			local grant = false
			market.ProcessReceipt = function(receipt)
				table.insert(seen, receipt.PurchaseId)
				return if grant
					then Enum.ProductPurchaseDecision.PurchaseGranted
					else Enum.ProductPurchaseDecision.NotProcessedYet
			end
			local first, receipt =
				env.services.marketplace.simulateReceipt({ PlayerId = 2, ProductId = 9, CurrencySpent = 99 })
			expect(first).toBe(Enum.ProductPurchaseDecision.NotProcessedYet)
			expect(receipt.CurrencySpent).toBe(99)
			grant = true
			local replayed = env.services.marketplace.replayPending(2)
			expect(#replayed).toBe(1)
			expect(replayed[1]).toBe(Enum.ProductPurchaseDecision.PurchaseGranted)
			expect(seen[1]).toBe(seen[2])
			expect(#env.services.marketplace.replayPending(2)).toBe(0)
		end)
	end)

	t.describe("AnalyticsService mock", function()
		t.it("records calls and rejects the documented misuse", function()
			local analytics = env.game:GetService("AnalyticsService")
			local player = env.addPlayer("Rookie", 5)
			analytics:LogEconomyEvent(
				player,
				Enum.AnalyticsEconomyFlowType.Source,
				"Credits",
				250,
				1250,
				Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
				"arrest"
			)
			local call = env.services.analytics.calls("LogEconomyEvent")[1]
			expect(call.flowType).toBe("Source")
			expect(call.transactionType).toBe("Gameplay")
			expect(call.amount).toBe(250)

			expect(function()
				-- the transaction type is a string parameter, not an EnumItem
				analytics:LogEconomyEvent(
					player,
					Enum.AnalyticsEconomyFlowType.Source,
					"Credits",
					250,
					1250,
					Enum.AnalyticsEconomyTransactionType.Gameplay
				)
			end).toThrow("string parameter")
			expect(function()
				analytics:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Sink, "Credits", 0, 10, "Shop")
			end).toThrow("positive")
			expect(function()
				analytics:LogOnboardingFunnelStepEvent(player, 0, "x")
			end).toThrow("1 to 100")
			expect(function()
				analytics:LogCustomEvent(player, "Event", 1, { Outcome = "x" })
			end).toThrow("customFields key")
			expect(function()
				analytics:LogCustomEvent(player, "Event", 1, { CustomField01 = 5 })
			end).toThrow("strings")

			analytics:LogCustomEvent(player, "Event", nil, { CustomField01 = "Outcome - Caught" })
			analytics:LogOnboardingFunnelStepEvent(player, 1, "Joined")
			analytics:LogFunnelStepEvent(player, "FirstPursuit", "session", 2, "Lights on")
			analytics:LogProgressionEvent(
				player,
				"Rank",
				Enum.AnalyticsProgressionType.Complete,
				3,
				"Trooper First Class"
			)
			expect(#env.services.analytics.calls(nil, player)).toBe(5)
			expect(env.services.analytics.calls("LogCustomEvent")[1].value).toBe(1)
		end)
	end)

	t.describe("TextService mock", function()
		t.it("filters bad words and can fail at either step", function()
			local text = env.game:GetService("TextService")
			local player = env.addPlayer("Author", 9)
			env.services.text.setBadWords({ "bad" })
			local result = text:FilterStringAsync("A BAD 1", player.UserId, Enum.TextFilterContext.PublicChat)
			expect(result:GetNonChatStringForBroadcastAsync()).toBe("A ### 1")
			expect(result:GetNonChatStringForUserAsync(9)).toBe("A ### 1")

			env.services.text.failFilter(1)
			expect(function()
				text:FilterStringAsync("ok", player.UserId, Enum.TextFilterContext.PublicChat)
			end).toThrow()
			env.services.text.failBroadcast(1)
			local second = text:FilterStringAsync("ok", player.UserId, Enum.TextFilterContext.PublicChat)
			expect(function()
				second:GetNonChatStringForBroadcastAsync()
			end).toThrow()
			expect(second:GetNonChatStringForBroadcastAsync()).toBe("ok")

			-- the author has to be in the server
			expect(function()
				text:FilterStringAsync("ok", 123456, Enum.TextFilterContext.PublicChat)
			end).toThrow("not in this server")
		end)
	end)

	t.describe("BadgeService and PolicyService mocks", function()
		t.it("awards a badge once to a present player", function()
			local badges = env.game:GetService("BadgeService")
			env.addPlayer("Rookie", 11)
			expect(badges:AwardBadgeAsync(11, 500)).toBe(true)
			expect(badges:AwardBadgeAsync(11, 500)).toBe(false)
			expect(badges:UserHasBadgeAsync(11, 500)).toBe(true)
			expect(badges:AwardBadgeAsync(999, 500)).toBe(false)
			expect(env.services.badges.has(11, 500)).toBe(true)
		end)

		t.it("returns policy info with per-user overrides", function()
			local policy = env.game:GetService("PolicyService")
			local player = env.addPlayer("Rookie", 12)
			expect(policy:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted).toBe(false)
			env.services.policy.set(12, { ArePaidRandomItemsRestricted = true })
			expect(policy:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted).toBe(true)
			env.services.policy.failNext(1)
			expect(function()
				policy:GetPolicyInfoForPlayerAsync(player)
			end).toThrow()
		end)
	end)

	t.describe("shutdown helper", function()
		t.it("removes players and runs BindToClose callbacks to completion", function()
			local players = env.game:GetService("Players")
			local removed = 0
			players.PlayerRemoving:Connect(function()
				removed += 1
			end)
			local finished = false
			env.game:BindToClose(function()
				env.task.wait(1)
				finished = true
			end)
			env.addPlayer("A", 1)
			env.addPlayer("B", 2)
			env.services.shutdown()
			expect(removed).toBe(2)
			expect(env.services.closed()).toBe(false)
			env.advance(1.1)
			expect(finished).toBe(true)
			expect(env.services.closed()).toBe(true)
		end)
	end)
end
