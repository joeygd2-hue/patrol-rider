---
aliases: [ProcessReceipt, Receipt Handling, Idempotent Purchases]
tags:
  - roblox-dev
  - monetization/products
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# ProcessReceipt Handling
> Handle purchases idempotently: record each PurchaseId with the grant in one atomic save, return PurchaseGranted only after it persists, and return NotProcessedYet for anything uncertain.

Up: [[MOC_Monetization_Compliance]]

## Pattern
`MarketplaceService.ProcessReceipt` can be called more than once for the same purchase (retry after a failed callback, rejoin, server crash). If your grant is not idempotent, players receive duplicates or lose what they paid for. The pattern:
1. Look up the player. If they left or their profile is not loaded, return `NotProcessedYet`; Roblox retries later.
2. Check whether `receipt.PurchaseId` is already in the player's purchase history; if so, return `PurchaseGranted` (already given).
3. Apply the grant and add the PurchaseId to history in the same data change.
4. Save durably; only then return `PurchaseGranted`.
5. On any error, return `NotProcessedYet` and log it ([[Error_Handling_pcall_xpcall]]).

## Example
```lua
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

type Data = { coins: number, purchases: { [string]: boolean } }
local profiles: { [Player]: Data } = {} -- filled by your data layer

local function saveNow(player: Player): boolean
	-- call your DataStore/ProfileStore save and return success
	return true
end

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and profiles[player]
	if not (player and data) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local key = tostring(receipt.PurchaseId)
	if data.purchases[key] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local ok = pcall(function()
		if receipt.ProductId == 1234567 then
			data.coins += 100
		else
			error("unknown product")
		end
		data.purchases[key] = true
	end)
	if not ok then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if not saveNow(player) then
		-- roll back in-memory grant so a retry does not double give
		data.purchases[key] = nil
		data.coins -= 100
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end
```

## Gotchas and best practices
- The callback may yield (saves do), but a very long yield delays Roblox's follow-up; keep it tight and bounded.
- Prune the purchase history carefully: keep enough IDs to cover retry windows (check current docs for the retry behavior).
- Combine with [[Session_Locking]] and [[ProfileStore]] so two servers cannot both grant against stale data ([[Data_Loss_Prevention]]).
- Persist via [[DataStoreService]] `UpdateAsync` for atomic read-modify-write.
- Never trust the client for prices or product IDs ([[Server_Authority]], [[Economy_Exploit_Prevention]]).
- Record revenue events for analytics only after success ([[AnalyticsService]]).
- Gift or "buy for friend" flows need an explicit target stored with the prompt, since the receipt only names the buyer; see [[Developer_Products]].

## Related
- [[Developer_Products]] — the products being fulfilled
- [[Session_Locking]] — cross-server safety
- [[DataStoreService]] — atomic saves
- [[ProfileStore]] — managed data layer with purchase hooks
- [[Economy_Exploit_Prevention]] — broader transaction safety
