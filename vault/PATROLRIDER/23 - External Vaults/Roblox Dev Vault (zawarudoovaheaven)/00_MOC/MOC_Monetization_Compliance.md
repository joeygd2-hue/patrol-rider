---
aliases: [Monetization, Analytics and Compliance]
tags:
  - roblox-dev
  - monetization/moc
type: architecture
last_updated: 2026-12-12
status: complete
---
# Monetization, Analytics and Compliance
> Earning fairly and staying within the rules: products and passes, payouts, ads, analytics, and policy, maturity and privacy compliance.

Up: [[Roblox_Dev_Home]]

## Selling
- [[Developer_Products]] — MarketplaceService, PromptProductPurchase, ProcessReceipt contract
- [[ProcessReceipt_Handling]] — Idempotent grants, purchase history store, NotProcessedYet
- [[Gamepasses]] — UserOwnsGamePassAsync, prompt, caching ownership, gifting
- [[Subscriptions]] — Experience subscriptions, entitlement checks, renewals
- [[UGC_and_Avatar_Marketplace]] — UGC items, in-experience avatar shops, AvatarEditorService
- [[Price_Optimization]] — Regional/dynamic pricing tools, price testing ethics

## Other revenue
- [[Premium_Payouts]] — Engagement-based payouts, Premium benefits, MembershipType
- [[Immersive_and_Rewarded_Ads]] — Ad units in-experience, rewarded video, eligibility, placement
- [[DevEx]] — Developer Exchange program, eligibility, Robux to cash

## Engagement and data
- [[Badges]] — BadgeService AwardBadge, creation cost, design uses
- [[AnalyticsService]] — Custom events, economy events, funnel events, progression events
- [[Creator_Dashboard_Metrics]] — Retention D1/D7, session length, ARPDAU, conversion, benchmarks

## Compliance
- [[PolicyService_and_Paid_Random_Items]] — GetPolicyInfoForPlayerAsync, loot box rules, odds disclosure
- [[Content_Maturity_and_Guidelines]] — Maturity labels, questionnaire, community standards
- [[Privacy_GDPR_and_Data_Deletion]] — Right-to-erasure requests, deleting user data keys, data minimization

## Bridges to other areas
- [[Economy_Design]] — Sources and sinks, inflation, pacing, progression curves
- [[Economy_Exploit_Prevention]] — Atomic transactions, dupe prevention, purchase validation, trading safety
- [[DataStoreService]] — GetAsync/SetAsync/UpdateAsync, limits, budgets, keys, metadata
- [[Text_Filtering_TextService]] — FilterStringAsync, TextChatService, compliance requirement for user text

## Notes in this folder (live)
```dataview
TABLE type, file.mtime AS "edited" FROM "08_MONETIZATION_ANALYTICS_&_COMPLIANCE" SORT file.name ASC
```
_The table needs the Dataview plugin; the lists above work without it._
