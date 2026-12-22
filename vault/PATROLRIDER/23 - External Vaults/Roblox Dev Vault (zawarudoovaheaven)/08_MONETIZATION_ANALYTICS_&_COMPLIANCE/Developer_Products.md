---
aliases: [Developer Products, Dev Products, PromptProductPurchase]
tags:
  - roblox-dev
  - monetization/products
type: api
last_updated: 2026-12-12
status: complete
---
# Developer Products
> Developer Products are repeatable in-experience purchases (currency packs, boosts, revives) sold with Robux and fulfilled by the server through the ProcessReceipt callback.

Up: [[MOC_Monetization_Compliance]]

## Overview
Unlike a one-time [[Gamepasses|game pass]], a developer product can be bought many times, so Roblox does not remember ownership: your own data must record what was granted. Products are created in the Creator Dashboard and referenced by `ProductId`. The platform's cut and payout details change, so check current docs rather than relying on remembered figures.

## Key API
- `MarketplaceService:PromptProductPurchase(player, productId)`: client-triggered or server-triggered prompt; the purchase happens on Roblox, not in your code.
- `MarketplaceService.ProcessReceipt`: a single server callback you assign. It receives a receipt table (`PlayerId`, `PurchaseId`, `ProductId`, `CurrencySpent`, ...) and must return `Enum.ProductPurchaseDecision.PurchaseGranted` only after the grant is durably saved, otherwise `NotProcessedYet`. Details in [[ProcessReceipt_Handling]].
- `MarketplaceService:GetProductInfoAsync(id, Enum.InfoType.Product)`: name, description, price for UI; wrap in `pcall` and cache ([[Error_Handling_pcall_xpcall]]).
- `MarketplaceService.PromptProductPurchaseFinished` fires on the client but is not a reliable grant signal; only `ProcessReceipt` is authoritative.

## Example
```lua
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local handlers: { [number]: (player: Player) -> boolean } = {
	[1234567] = function(player: Player): boolean
		-- grant 100 coins; return true only if saved
		return true
	end,
}

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local handler = handlers[receipt.ProductId]
	if handler and handler(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end
```

## Gotchas and best practices
- Set `ProcessReceipt` once, in one script; a second assignment overwrites the first.
- Grants must be idempotent: Roblox retries unprocessed receipts, so record `PurchaseId` in the player's data ([[ProcessReceipt_Handling]], [[DataStoreService]]).
- Never return `PurchaseGranted` before data is saved ([[Data_Loss_Prevention]]).
- Never let the client tell the server a purchase happened ([[Server_Authority]], [[Economy_Exploit_Prevention]]).
- Loot-box style products must follow odds and policy rules ([[PolicyService_and_Paid_Random_Items]]).
- Price for your audience and test with [[Price_Optimization]] tools; track conversion in [[Creator_Dashboard_Metrics]] and [[AnalyticsService]].
- Design sinks so currency packs have value ([[Economy_Design]]).

## Related
- [[ProcessReceipt_Handling]] — the idempotent grant pattern
- [[Gamepasses]] — one-time purchases
- [[Economy_Exploit_Prevention]] — transaction safety
- [[Session_Locking]] — safe saves around purchases
- [[Economy_Design]] — what products should buy
- [[Price_Optimization]] — pricing tools
