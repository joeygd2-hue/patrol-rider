---
aliases: [UGC, Avatar Shop, AvatarEditorService]
tags:
  - roblox-dev
  - monetization/ugc
type: concept
last_updated: 2026-12-12
status: complete
---
# UGC and Avatar Marketplace
> UGC items are creator-made avatar assets sold on the Marketplace, and experiences can embed avatar shops, try-on and outfit features through MarketplaceService and AvatarEditorService.

Up: [[MOC_Monetization_Compliance]]

## Overview
Two related ideas. First, **creating UGC**: eligible creators upload accessories, clothing and bodies to the Marketplace under rules on eligibility, moderation, pricing and fees that change often; check current docs. Second, **selling or showing avatar items inside your experience**: shops that browse the catalog, prompt purchases, or let players try items on. These tie into [[Humanoid_and_Characters]] (`HumanoidDescription`) and the purchase flows in [[Developer_Products]].

## How it works
- **Prompting purchase of catalog assets**: `MarketplaceService:PromptPurchase(player, assetId)` for an item; `PromptBundlePurchase` for bundles; results arrive through events such as `PromptPurchaseFinished`. Ownership of a catalog item is a platform fact, so use the platform's ownership check rather than a custom record.
- **Browsing**: `AvatarEditorService` provides catalog search and avatar-editing functions that run on the client; its availability, request limits and permissions vary, so check current docs.
- **Try-on**: apply `HumanoidDescription` to a dummy rig or the player's character with `Humanoid:ApplyDescription`, using a viewport preview ([[ViewportFrames]]). Do not mutate real characters without consent.
- **Asset info**: `MarketplaceService:GetProductInfoAsync(assetId)` returns name, price and creator for UI ([[Error_Handling_pcall_xpcall]]).
- **Creator-side**: UGC creators own the asset IDs; experiences may feature but not copy or re-upload others' items.

## Example
```lua
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")

local function tryOn(character: Model, assetId: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end
	local ok, desc = pcall(function()
		return humanoid:GetAppliedDescription()
	end)
	if not ok then return end
	-- this edits a dummy copy; do not apply to the real player without consent
	desc.HatAccessory = tostring(assetId)
	humanoid:ApplyDescription(desc)
end

local function buy(player: Player, assetId: number)
	MarketplaceService:PromptPurchase(player, assetId)
end
```

## Gotchas and best practices
- Prompt on the server or from a validated request; do not let a client choose arbitrary price-affecting IDs ([[Server_Authority]]).
- Respect content rules: filter text in names/outfits ([[Text_Filtering_TextService]]) and check [[Content_Maturity_and_Guidelines]].
- Avatar changes should not break animation rigs; test R6 vs R15 ([[Humanoid_and_Characters]], [[Animation_System]]).
- Many accessories hurt performance; cap them in crowds ([[Rendering_and_Mobile_Performance]], [[Level_of_Detail]]).
- Track shop conversion with [[AnalyticsService]].
- Do not misrepresent items; show real prices ([[Price_Optimization]]).

## Related
- [[Humanoid_and_Characters]] — HumanoidDescription
- [[Developer_Products]] — in-experience purchases for comparison
- [[ViewportFrames]] — previews
- [[Content_Maturity_and_Guidelines]] — rules for items and text
- [[Meshes_and_Assets]] — asset basics
