---
aliases: [Game Passes, Gamepasses, UserOwnsGamePassAsync]
tags:
  - roblox-dev
  - monetization/products
type: api
last_updated: 2026-12-12
status: complete
---
# Gamepasses
> Game passes are one-time Robux purchases that permanently unlock perks in an experience; ownership is stored by Roblox and queried through MarketplaceService.

Up: [[MOC_Monetization_Compliance]]

## Overview
Use passes for permanent benefits: VIP areas, extra inventory, double speed, cosmetics. For consumables or repeatable purchases use [[Developer_Products]]; for recurring benefits use [[Subscriptions]]. Because Roblox stores ownership, you do not need a purchase history, but you must check it and apply the benefit at the right moments. Platform fees and pricing rules change; check current docs.

## Key API
- `MarketplaceService:UserOwnsGamePassAsync(userId, passId)`: yields, can fail; wrap in `pcall` and cache the result per player ([[Error_Handling_pcall_xpcall]]).
- `MarketplaceService:PromptGamePassPurchase(player, passId)`: opens the purchase prompt.
- `MarketplaceService.PromptGamePassPurchaseFinished(player, passId, wasPurchased)`: fires on the server when the prompt closes; use it to refresh your cache, but verify with an ownership check before granting.
- `GetProductInfoAsync(passId, Enum.InfoType.GamePass)`: name, price, icon for UI.
- Passes also work from the Creator Dashboard for pricing, regional pricing and sales analytics ([[Price_Optimization]], [[Creator_Dashboard_Metrics]]).

## Example
```lua
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local VIP_PASS = 1234567
local ownsVip: { [Player]: boolean } = {}

local function refreshVip(player: Player)
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, VIP_PASS)
	end)
	if ok then
		ownsVip[player] = owns
		player:SetAttribute("IsVip", owns)
	end
end

Players.PlayerAdded:Connect(refreshVip)
Players.PlayerRemoving:Connect(function(player) ownsVip[player] = nil end)

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if passId == VIP_PASS and purchased then
		refreshVip(player)
	end
end)
```

## Gotchas and best practices
- Check ownership on the server; client-side checks are for UI only ([[Server_Authority]]).
- Cache ownership to avoid repeated yields and rate issues, and refresh after purchase.
- A purchase made while the player is in a server should apply immediately without rejoin.
- Handle `pcall` failure by retrying later rather than denying a paying player.
- Passes sold through the experience Store page can be bought outside the game; check ownership on join, not only on prompt.
- Gifting is limited by platform features; check current docs and never promise it.
- Consider passes in [[Economy_Design]]: avoid pay-to-win that kills retention ([[Creator_Dashboard_Metrics]]).
- Track purchase intent and conversion with [[AnalyticsService]].

## Related
- [[Developer_Products]] — repeatable purchases
- [[Subscriptions]] — recurring benefits
- [[Attributes]] — replicating perk state to the client
- [[Players_Service]] — join/leave hooks
- [[Price_Optimization]] — pricing
