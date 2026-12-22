---
aliases: [PolicyService, Paid Random Items, Loot Box Rules]
tags:
  - roblox-dev
  - compliance/policy
type: api
last_updated: 2026-12-12
status: complete
---
# PolicyService and Paid Random Items
> PolicyService tells you, per player, which features policy restricts (such as paid random items or certain links), and paid randomized items must disclose odds and be hidden where required.

Up: [[MOC_Monetization_Compliance]]

## Overview
Laws and Roblox policy differ by region and player age. Instead of guessing, ask the platform. `PolicyService:GetPolicyInfoForPlayerAsync(player)` returns a table of flags for that player, for example whether paid random items are restricted, whether ads are allowed, or whether external social links may be shown. Field names and requirements change; check current docs for the exact list. Paid random items (loot boxes, gacha crates and eggs bought with Robux) require odds disclosure and must not be offered to players for whom they are restricted.

## Key API
- `PolicyService:GetPolicyInfoForPlayerAsync(player)`: yields; returns policy flags such as `ArePaidRandomItemsRestricted` (verify names in docs).
- Region-specific flags such as `IsSubjectToChinaPolicies` are fields of the same returned table, not separate methods (check current docs).
- Use results on the server (authority) and mirror to the client UI via [[Attributes]] or a remote ([[RemoteEvents]]).
- Odds disclosure: show the probability of each outcome, per item or rarity tier, before purchase; keep the disclosed odds identical to the real table in code.

## Example
```lua
local PolicyService = game:GetService("PolicyService")
local Players = game:GetService("Players")

local restricted: { [Player]: boolean } = {}

local function load(player: Player)
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	-- default to restricted when unknown: fail closed
	restricted[player] = if ok then info.ArePaidRandomItemsRestricted else true
	player:SetAttribute("PaidRandomRestricted", restricted[player])
end

Players.PlayerAdded:Connect(load)
Players.PlayerRemoving:Connect(function(p) restricted[p] = nil end)

local function canBuyCrate(player: Player): boolean
	return restricted[player] == false
end
```

## Gotchas and best practices
- Fail closed: if the policy lookup errors, hide or block paid random items ([[Error_Handling_pcall_xpcall]]).
- Enforce on the server in the purchase path ([[Developer_Products]], [[ProcessReceipt_Handling]]), not only by hiding buttons ([[Server_Authority]]).
- Odds must match code; centralize the loot table in one module used by both server roll and UI display ([[Economy_Design]], [[Procedural_Generation]]).
- Randomized outcomes should use server-side `Random` and be unseedable by clients ([[Server_Validation]]).
- Offer a non-random alternative path, such as buying the item directly.
- Re-check policy if a player's status could change during a session.
- Log restricted attempts for compliance review ([[AnalyticsService]]).

## Related
- [[Developer_Products]] — typical crate purchase vehicle
- [[Content_Maturity_and_Guidelines]] — broader rules
- [[Economy_Design]] — designing drop tables
- [[Server_Authority]] — enforcement location
- [[Privacy_GDPR_and_Data_Deletion]] — related regional obligations
