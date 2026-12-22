---
aliases: [Creator Dashboard, Retention Metrics, ARPDAU]
tags:
  - roblox-dev
  - monetization/analytics
type: concept
last_updated: 2026-12-12
status: complete
---
# Creator Dashboard Metrics
> The Creator Dashboard reports acquisition, engagement, retention and revenue; knowing what each metric means (and its caveats) tells you what to fix next.

Up: [[MOC_Monetization_Compliance]]

## Overview
Metrics are for decisions, not vanity. Roblox's dashboards (available in Creator Hub) typically show concurrent users, visits, playtime, retention, monetization and traffic sources; the available charts change, so check current docs. Pair them with your own events ([[AnalyticsService]]).

## How it works
- **Retention (D1/D7/D30)**: the fraction of a day's new players who return on day N. D1 reflects first-session quality (tutorial, hook); D7 reflects the core loop and goals. Benchmarks vary widely by genre and age group; do not trust a single universal number, compare against your own history and similar experiences.
- **Session length and playtime**: long average sessions raise [[Premium_Payouts]]; short ones suggest onboarding or performance problems ([[Rendering_and_Mobile_Performance]]).
- **Conversion**: percent of players who buy at least once. Break down by product ([[Developer_Products]], [[Gamepasses]], [[Subscriptions]]).
- **ARPDAU / ARPPU**: average revenue per daily active user / paying user; use to judge pricing ([[Price_Optimization]]).
- **Acquisition**: sources (home recommendations, search, friends, ads); a spike from ads may carry poor retention ([[Immersive_and_Rewarded_Ads]] covers in-experience ads, a different thing).
- **Platform and device breakdown**: crash and performance issues often hide in a low-end mobile cohort.
- **Cohorts and releases**: tag your updates, then compare retention before and after.

## Gotchas and best practices
- Small samples produce noise; compare like with like (same weekday, same traffic source).
- Dashboard data can lag; check current docs for update cadence.
- Retention improves through design (onboarding, goals, social), not only content volume; study Badges and daily goals ([[Badges]]).
- Do not optimize revenue at the cost of retention; watch both.
- Use the Developer Console and logs ([[MicroProfiler]]) to confirm performance suspicions raised by crash or playtime drops.
- Keep a changelog and A/B notes so metric shifts can be explained.
- Revenue figures relate to payouts via [[DevEx]] and platform fees; check current docs.
- Respect privacy when exporting data ([[Privacy_GDPR_and_Data_Deletion]]).

## Related
- [[AnalyticsService]] — custom events for deeper analysis
- [[Price_Optimization]] — acting on conversion
- [[Premium_Payouts]] — engagement-based revenue
- [[Badges]] — retention tools
- [[Network_Performance]] — technical causes of drop-off
