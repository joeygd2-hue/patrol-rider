---
aliases: [Immersive Ads, Rewarded Ads, In-experience Ads]
tags:
  - roblox-dev
  - monetization/ads
type: concept
last_updated: 2026-12-12
status: complete
---
# Immersive and Rewarded Ads
> Roblox offers in-experience ad formats (immersive world ads and opt-in rewarded video) that earn creators revenue, subject to eligibility, placement rules and age restrictions.

Up: [[MOC_Monetization_Compliance]]

## Overview
Two main ideas exist. **Immersive ads** place ad units (billboards, portals) in the 3D world that are rendered and measured by Roblox. **Rewarded video** lets a player opt in to watch an ad in exchange for an in-game reward such as a revive or bonus. Which formats are available, the eligibility rules (including the minimum age of players who see ads and the creator account requirements), the payout and the API surface change over time; check current docs before designing around them. Do not build custom or third-party ad systems that violate platform policy ([[Content_Maturity_and_Guidelines]]).

## How it works
- **Placement**: ad units are objects you place (and configure) in the world; Roblox serves the content and counts impressions that meet visibility criteria. Poor placement (hidden, too small, off the main path) earns little.
- **Rewarded video**: a client-visible prompt, an opt-in request through the supported API, and a result callback. Reward grants must happen on the server after a verified completion ([[Server_Authority]]).
- **Eligibility by player**: some players, by age or region, will not see ads; always have a fallback path ([[PolicyService_and_Paid_Random_Items]] shows the policy-check pattern; check current docs for ads-specific policy checks).
- **Design**: rewarded offers should be optional, clearly labeled, and capped per day ([[Economy_Design]]).
- **Measurement**: compare ad-driven revenue with purchases and retention ([[Creator_Dashboard_Metrics]], [[AnalyticsService]]).

## Gotchas and best practices
- Never force an ad or hide the close/skip control; never fake a reward flow.
- Do not reward in the client; use a server-side grant keyed to the verified result, and make grants idempotent ([[ProcessReceipt_Handling]] for the principle).
- Respect load: ad content costs memory and network; avoid heavy placements on mobile ([[Rendering_and_Mobile_Performance]]).
- Do not reduce paid-product value so ads feel necessary ([[Developer_Products]], [[Gamepasses]]).
- Keep placements out of areas for young players if policy requires; confirm via current docs.
- Test the experience with ads unavailable (offline, ineligible) so UI does not break ([[Responsive_and_Mobile_UI]]).
- Earnings feed into [[DevEx]] like other Robux income.
- Track sessions around ad moments to detect churn ([[Creator_Dashboard_Metrics]]).

## Related
- [[Developer_Products]] — alternative monetization
- [[Premium_Payouts]] — engagement revenue
- [[DevEx]] — cashing out
- [[Creator_Dashboard_Metrics]] — measuring ad impact
- [[PolicyService_and_Paid_Random_Items]] — policy gating pattern
