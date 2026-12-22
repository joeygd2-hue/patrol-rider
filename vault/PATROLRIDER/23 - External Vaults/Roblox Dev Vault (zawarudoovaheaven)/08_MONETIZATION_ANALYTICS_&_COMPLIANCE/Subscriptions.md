---
aliases: [Experience Subscriptions, Recurring Purchases]
tags:
  - roblox-dev
  - monetization/products
type: api
last_updated: 2026-12-12
status: complete
---
# Subscriptions
> Experience subscriptions let players pay on a recurring schedule for ongoing benefits; your server checks entitlement and applies or removes perks as the subscription changes.

Up: [[MOC_Monetization_Compliance]]

## Overview
A subscription is a recurring product configured in the Creator Dashboard. The player authorizes renewal through Roblox, so your game does not process payments; it only asks whether a player's subscription is active. Eligibility, availability by region or age, billing periods and platform fees can change, so check current docs for the current rules and APIs before building.

## How it works
- Create the subscription in the dashboard and note its ID (a string of the form `EXP-...`).
- Prompt with `MarketplaceService:PromptSubscriptionPurchase(player, subscriptionId)`; the result arrives via a purchase-finished event on `MarketplaceService`.
- Query status with `MarketplaceService:GetUserSubscriptionStatusAsync(player, subscriptionId)`, which returns a table with fields such as `IsSubscribed` and whether renewal is on or it is in a grace period (check current docs for the exact fields).
- Re-check status on join and when `Players.UserSubscriptionStatusChanged` fires (with an occasional poll as backup), since a subscription can lapse mid-session; handle cancellation (still active until period end) vs expired.
- Benefits are typically time-limited entitlements such as a daily currency stipend, a cosmetic aura or extra slots ([[Economy_Design]]).

## Example
```lua
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local SUB_ID = "EXP-0000000" -- placeholder
local subscribed: { [Player]: boolean } = {}

local function refresh(player: Player)
	local ok, status = pcall(function()
		return MarketplaceService:GetUserSubscriptionStatusAsync(player, SUB_ID)
	end)
	if ok then
		subscribed[player] = status.IsSubscribed
		player:SetAttribute("Subscriber", status.IsSubscribed)
	end
end

Players.PlayerAdded:Connect(refresh)
Players.PlayerRemoving:Connect(function(p) subscribed[p] = nil end)

task.spawn(function()
	while true do
		task.wait(300)
		for _, p in Players:GetPlayers() do
			refresh(p)
		end
	end
end)
```

## Gotchas and best practices
- Treat the subscription as the source of truth; do not persist "is subscriber" in saved data forever ([[DataStoreService]]).
- Grant stipends once per period using a stored timestamp; combine with [[Data_Loss_Prevention]] and idempotence, like [[ProcessReceipt_Handling]].
- Handle API errors with `pcall` and retries, without removing perks on a transient failure ([[Error_Handling_pcall_xpcall]]).
- Do not paywall essential gameplay; subscribers should feel rewarded rather than normal players punished ([[Creator_Dashboard_Metrics]]).
- Compare with [[Gamepasses]] (one-time) and [[Premium_Payouts]] (Roblox Premium engagement).
- Follow the platform's marketing and age rules ([[Content_Maturity_and_Guidelines]]).

## Related
- [[Gamepasses]] — one-time unlocks
- [[Premium_Payouts]] — Premium engagement revenue
- [[Developer_Products]] — consumables
- [[Economy_Design]] — balancing stipends
- [[DataStoreService]] — storing timestamps safely
