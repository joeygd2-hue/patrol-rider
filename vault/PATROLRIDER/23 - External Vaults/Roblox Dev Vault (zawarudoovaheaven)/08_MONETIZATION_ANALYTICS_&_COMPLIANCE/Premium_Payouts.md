---
aliases: [Premium Payouts, Engagement Payouts, Roblox Premium]
tags:
  - roblox-dev
  - monetization/payouts
type: concept
last_updated: 2026-12-12
status: complete
---
# Premium Payouts
> Premium Payouts reward creators with Robux based on the engagement time Roblox Premium subscribers spend in their experience, rather than on direct purchases.

Up: [[MOC_Monetization_Compliance]]

## Overview
Roblox shares part of Premium subscription revenue with creators in proportion to Premium members' time in the experience. It rewards retention and session length, not paywalls. The payout formula, the share of revenue and eligibility rules are set by Roblox and change over time, so check current docs for the numbers; this note covers how to design for it, not the rates.

## How it works
- Payout is driven by Premium user engagement time; you earn more from long, repeat sessions by Premium players.
- Nothing in your game "claims" it; the Creator Dashboard shows the earnings. You can detect Premium membership to add benefits.
- `Player.MembershipType` returns `Enum.MembershipType.Premium` (or `None`). It is available on the server and updates when membership changes, but do not treat it as security-critical.
- `MarketplaceService.PromptPremiumPurchase(player)` opens the Premium purchase flow; `Players.PlayerMembershipChanged` fires when status changes (check current docs for event availability).
- Typical benefits: a cosmetic badge, a small daily bonus, an exclusive room. Keep benefits fair so non-Premium players are not alienated ([[Economy_Design]]).
- Measure impact with retention and session length ([[Creator_Dashboard_Metrics]]) and your own events ([[AnalyticsService]]).

## Example
```lua
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")

local function applyPremium(player: Player)
	local isPremium = player.MembershipType == Enum.MembershipType.Premium
	player:SetAttribute("IsPremium", isPremium)
end

Players.PlayerAdded:Connect(applyPremium)

-- prompt a non-Premium player from a UI button via a remote you validate server-side
local function offerPremium(player: Player)
	if player.MembershipType ~= Enum.MembershipType.Premium then
		MarketplaceService:PromptPremiumPurchase(player)
	end
end
```

## Gotchas and best practices
- Optimize for engagement: good onboarding, social features and update cadence raise Premium time; see [[Creator_Dashboard_Metrics]].
- Do not gate core gameplay behind Premium; use cosmetic or convenience perks.
- Do not store Premium status as permanent data; re-read it on join ([[DataStoreService]]).
- Premium prompts must respect platform rules and not be spammed ([[Content_Maturity_and_Guidelines]]).
- Compare income streams: [[Developer_Products]], [[Gamepasses]], [[Subscriptions]], ads ([[Immersive_and_Rewarded_Ads]]); earnings cash out via [[DevEx]].
- Replicate perks with [[Attributes]]; the server remains authoritative ([[Server_Authority]]).

## Related
- [[DevEx]] — converting earnings
- [[Subscriptions]] — direct recurring revenue
- [[Immersive_and_Rewarded_Ads]] — another engagement-based stream
- [[Creator_Dashboard_Metrics]] — measuring engagement
- [[Players_Service]] — membership data on Player
