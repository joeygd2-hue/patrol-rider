# 28 Monetization

There are two things you can sell on Roblox, and they fail differently. A
gamepass is permanent ownership you check. A developer product is a consumable
receipt you process exactly once. Most monetization bugs come from treating one
like the other.

## The two rules

| | Gamepass | Developer product |
|---|---|---|
| Nature | permanent, bought once | consumable, bought repeatedly |
| Examples | VIP area, extra save slot | coin pack, revive, crate key |
| Check | `UserOwnsGamePassAsync`, pcall and cached | receipt through `ProcessReceipt` |
| Grant timing | on join and on purchase finished | in the receipt handler, idempotently |
| Duplicate risk | low, ownership is a boolean | high without PurchaseId records |

If a player should own it forever and you check ownership, it is a gamepass. If
each purchase delivers an amount, it is a developer product. Subscriptions are a
third category; do not fake them with either.

## Decide what you are selling

| Offer | Vehicle | Fairness note |
|---|---|---|
| Permanent VIP area | gamepass | cosmetic and social, low harm |
| Extra inventory slots | gamepass | convenience; base slots must suffice |
| Currency pack | developer product | cap the impact on competitive balance |
| Revive or retry | developer product | do not design failure that forces the buy |
| Random crate | developer product plus odds | prefer a direct purchase alternative |
| Strongest weapon in PvP | neither | pay-to-win basics, do not sell |

Sell convenience, cosmetics, content and time, not wins over other players. Core
progression stays earnable. If the shop is the only path to competing, you built
a different game than the thumbnail promised.

## One config, real prices

```lua
-- ReplicatedStorage/MonetizationConfig.lua
-- IDs are public; grant logic is not.
return {
	GamePasses = {
		VIP = { Id = 0, Key = "vip" }, -- replace 0 with the real id
	},
	Products = {
		Coins100 = { Id = 0, Key = "coins_100", Coins = 100 },
	},
}
```

Every pass and product ID lives here, and nowhere else. No magic numbers in
scripts, because a wrong ID grants the wrong product and support cannot tell
which one the player meant.

Displayed prices come from `GetProductInfo`, wrapped in `pcall` and cached. A
hardcoded price drifts when someone changes the dashboard, and a player charged
a different price has a legitimate complaint. If the lookup fails, show an error
state, not a guess.

## Gamepasses: check, cache, apply

On join, after the profile loads, call `UserOwnsGamePassAsync` for each pass
inside `pcall` and cache the boolean for the session. On
`PromptGamePassPurchaseFinished`, update the cache and apply the benefit
immediately. Benefits apply on the server; the client only reflects them.

If the ownership call errors, the answer is unknown: do not grant, and do not
strip a benefit the player may own. Never call `UserOwnsGamePassAsync` in a loop
or per frame; it throttles and makes the shop feel slow.

## Developer products: one handler, exactly once

The rules, in order:

1. Exactly one `ProcessReceipt` assignment in the experience, on the server. A
   second silently replaces the first and one product line stops granting.
2. Route by `ProductId` through a table built from the config.
3. If the player or profile is not ready, return `NotProcessedYet`; Roblox
   retries later.
4. If the `PurchaseId` is already recorded, return `PurchaseGranted` without
   granting again.
5. Grant and record the `PurchaseId` in active profile data, then acknowledge.
   No yield between the check and the write.
6. Unknown product: log it and return `NotProcessedYet`. Never acknowledge a
   purchase you did not grant.

```lua
-- server: the only ProcessReceipt assignment in the experience
MarketplaceService.ProcessReceipt = function(receipt)
	local product = productById[receipt.ProductId]
	if not product then
		warn("Unknown product", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local profile = player and PlayerData.get(player)
	if not profile or not profile:IsActive() then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	profile.Data.ProcessedPurchases = profile.Data.ProcessedPurchases or {}
	local processed = profile.Data.ProcessedPurchases
	if processed[receipt.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local ok = pcall(grantProduct, profile, product)
	if not ok then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	processed[receipt.PurchaseId] = os.time()
	return Enum.ProductPurchaseDecision.PurchaseGranted
end
```

`ProcessedPurchases` belongs in the profile template, and the reconcile step
adds it to old saves. Without that, the first purchase after a migration errors
and the receipt retries forever.

## Paid random items

If you sell a random outcome, the odds come from the actual loot table and are
displayed where the player decides, in percentages a child can read. Check
`PolicyService:ArePaidRandomItemsRestricted(player)` inside `pcall`; if it
errors, treat the player as restricted. A restricted player is never sold a paid
random item.

Log every roll on the server so support can verify an outcome. Consider selling
the item directly instead: simpler, fairer, and one less policy surface.

## Premium

Premium members generate engagement-based payouts to experiences they play. Check
`player.MembershipType` on the server if you offer Premium benefits, never a
client claim. Do not design AFK loops to farm payouts, and do not quote a payout
rate you have not verified in current docs.

## The shop screen

Show name, icon, price from `GetProductInfo`, ownership state for passes, odds
for random items, and a clear error when a price cannot be fetched. Disable buy
buttons for owned passes, and hide restricted items with a plain explanation.

No fake discounts. A strikethrough price is honest only if it is a real price you
charged. No countdown that resets on rejoin, and no prompt designed to catch a
misclick.

## Test the ugly paths

- First purchase grants once, and the item appears after a rejoin.
- The same `PurchaseId` delivered twice grants once.
- A receipt arrives before the profile loads: `NotProcessedYet`, then a retry.
- A purchase lands while the player is leaving.
- A pass bought while the player was offline is applied on next join.
- A restricted player sees no paid random items.

## Support and metrics

Every purchase must be traceable by `PurchaseId`: was the receipt seen, was the
profile loaded, did the grant error, what was returned. Without that trail,
support is guessing.

Watch receipt outcomes, duplicate receipt hits, grant error rate, support tickets
per purchase, conversion by product and refunds. These are your numbers. No
external benchmark tells you whether your shop is healthy.

## Do this now

Search for `ProcessReceipt`. If there is not exactly one assignment, fix that
first. Then trace one receipt from arrival to grant and write down every return
value.

## Failure modes

- Two `ProcessReceipt` assignments, so one product line is silently dead.
- Acknowledging before granting, so a crash loses a paid purchase.
- No `PurchaseId` record, so receipt retries double-grant.
- Granting into a profile that has not loaded, then overwritten by the load.
- Uncached ownership checks in a loop, causing throttling and lag.
- Paid random items without odds or a restriction check.
- Client-decided grants, which are free items for exploiters.

Handoff: `skills/monetization-gamepasses` for the full implementation and
policy checklist, `skills/datastore-profileservice` for `ProcessedPurchases` and
reconcile, `skills/anti-exploit-security` for shop remotes,
`skills/roblox-analytics-retention` for purchase metrics, and
[29 Publishing](29-publishing.md) for the launch checks.
