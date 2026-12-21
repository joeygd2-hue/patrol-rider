# Monetization

What PATROLRIDER sells, why, at what price, and how purchases are validated. Config: 
`src/shared/Config/Monetization.luau`. Code: `src/server/Services/MonetizationService.luau`. No revenue
figure in this document is a forecast; benchmarks are prices observed in other games
(`research/01-reference-games.md` §D.3).

## Principles (GAME_DESIGN §7)

- **Cosmetic or convenience only.** Nothing sold changes a payout, a speed, an arrest, a rank gate or a
  leaderboard result. Every vehicle is earned with credits.
- **Not sold:** currency packs, XP/credit multipliers, timed boosts, performance tiers, rank or vehicle
  skips, loss-recovery ("save your streak") products, paid random items. Currency packs are an owner
  decision recorded here as *not planned*; if the owner reverses it, the benchmarks are in research/01 §D.3
  and `Economy` must be re-simulated.
- **Ownership is never persisted.** Passes are checked live (`UserOwnsGamePassAsync`) on join, on purchase
  and every five minutes; free trials (Dec 2026) and refunds make ownership non-permanent
  (research/05 §7.3). A lapsed pass simply stops applying; saved data is untouched (e.g. typed plate text
  is kept for when the pass returns).
- **Nothing permanent is granted from a pass.** Pass benefits are runtime only.
- All-ages audience: no dark patterns, no countdown pressure, no prompts while driving.

## Catalogue

| Key | Kind | Intended price | Benchmark (observed) | What it does in code |
|---|---|---|---|---|
| `vip` | pass | 199 R$ | VIP 150–500, most often 199 | `hasPass("vip")`: VIP cosmetics (items with `passKey = "vip"`), +2 loadout preset slots (`GarageSlots.bonus.vip`), VIP tag (UI) |
| `custom_plates` | pass | 129 R$ | cosmetic passes 79–199 | `GarageService.setPlateText` allowed; plate shown only while owned |
| `lighting_lab` | pass | 149 R$ | custom light patterns 72–350 | Customization items with `passKey = "lighting_lab"` |
| `siren_pack` | pass | 99 R$ | cosmetic passes 79–199 | Customization items with `passKey = "siren_pack"` |
| `garage_plus` | pass | 99 R$ | "customize anywhere" 75–199 | +4 loadout preset slots |
| `private_patrol` | pass | 399 R$ | private-server control 49–699 | private-server controls (UI/owner: modes) |
| `bundle_night_shift` | developer product | 149 R$ | cosmetic bundles | grants the listed Customization items once per purchase |
| `bundle_heritage` | developer product | 149 R$ | cosmetic bundles | same |
| `bundle_season` | developer product | 199 R$ | weekly limited items 599–2,299 (we price far lower: cosmetic only) | rotated by live ops (`docs/LIVE_OPS.md`) |

`id = 0` everywhere until the owner creates the items in the Creator Dashboard: an unconfigured pass is
owned by nobody, an unconfigured product cannot be granted, and no MarketplaceService call is made for it.
Bundle item lists stay empty until the art owner's `Config/Customization` catalogue is final; an empty
bundle must not be put on sale.

## Purchase validation

**Passes.** `PromptGamePassPurchase` (client or `MonetizationService.promptPass`). On
`PromptGamePassPurchaseFinished(player, id, true)` the cache is set at once and a toast shown. Checks that
fail are retried with back-off (1, 2, 4 s); a pass whose check never succeeded counts as not owned until
the next refresh — the player loses a cosmetic for a few minutes, never data.

**Developer products** (`ProcessReceipt`, set once in `MonetizationService.Init`):

1. Unknown product id or buyer not in this server → `NotProcessedYet` (Roblox re-delivers on the next
   join/purchase).
2. Wait for the buyer's session-locked profile (up to 60 s).
3. If the `PurchaseId` is already in `profile.receipts` → make sure that save is durable → `PurchaseGranted`
   (no second grant).
4. Otherwise, in one profile mutation: grant the items, count the product, append the `PurchaseId`
   (last 100 kept).
5. Force saves until the **saved** copy contains the `PurchaseId` (`DataService.persist`, 30 s).
   Success → `PurchaseGranted`. Failure → roll the grant back and return `NotProcessedYet`.
6. Two deliveries of the same receipt on one server are serialised; on two servers the session lock
   makes only one of them able to write.

Offline evidence: `tests/specs/backend/MonetizationService.spec.luau` (replay twice grants once, failed save
never grants, concurrent duplicates, absent buyer, loading profile). In-engine: `docs/TESTING.md` M1/M2.

## Before anything goes on sale (owner)

1. Create the passes and products in the Creator Dashboard (owner's approval; never by an agent).
2. Paste the ids into `Config/Monetization.luau`; fill bundle `items`.
3. Test in Studio with test purchases (TESTING M1, M2); test a refund/trial lapse on a test account.
4. Check `PolicyService` restrictions are respected where relevant (no paid random items exist, so
   `ArePaidRandomItemsRestricted` needs no handling today).
5. Follow `docs/RELEASE_CHECKLIST.md`.

## Analytics

Robux purchases are not logged as economy events (those are for credits). `MonetizationService` logs
custom events `PassPurchased` and `ProductGranted` with the key as a field; Roblox's own monetization
dashboards cover revenue.
