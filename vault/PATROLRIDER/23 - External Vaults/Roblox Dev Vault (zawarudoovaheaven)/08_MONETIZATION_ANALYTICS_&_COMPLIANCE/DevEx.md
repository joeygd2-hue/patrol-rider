---
aliases: [DevEx, Developer Exchange, Robux to cash]
tags:
  - roblox-dev
  - monetization/payouts
type: concept
last_updated: 2026-12-12
status: complete
---
# DevEx
> The Developer Exchange (DevEx) program lets eligible creators convert earned Robux into real-world currency under rules Roblox sets and updates.

Up: [[MOC_Monetization_Compliance]]

## Overview
DevEx is how Robux earned from [[Developer_Products]], [[Gamepasses]], [[Subscriptions]], [[Premium_Payouts]], ads ([[Immersive_and_Rewarded_Ads]]) and other sources becomes cash. The exchange rate, minimum balance, eligibility criteria (account age, identity verification, historically Premium membership, tax information, country support) and processing times are controlled by Roblox and change; always check current docs. Do not rely on figures from memory, forum posts or videos.

## How it works
- **Eligibility**: you need an eligible account and typically a verified identity and tax details, plus a minimum amount of earned Robux. Group-owned experiences have their own payout settings; check current docs for how group funds are shared.
- **Earned vs purchased**: DevEx applies to Robux you earned, not Robux you bought.
- **Process**: request through the Creator Dashboard, Roblox reviews it, then pays out via a supported method. Timing and fees vary.
- **Business implications**: the platform fee on sales and DevEx rate together decide real revenue per sale, so model them in your pricing ([[Price_Optimization]]) and economy ([[Economy_Design]]).
- **Team splits**: if several people share revenue, use group payouts or contracts; Roblox provides tools for group revenue distribution (check current docs).
- **Compliance**: tax obligations are your own responsibility; keep records. Robux earned through exploits or prohibited practices can be reversed ([[Economy_Exploit_Prevention]]).

## Gotchas and best practices
- Treat DevEx as a policy-driven pipeline, not an API; you generally cannot automate requests in code, though Open Cloud and dashboard analytics help with reporting ([[Open_Cloud]]).
- Never promise players or contractors specific payouts; rates change.
- Keep track of revenue by source with [[Creator_Dashboard_Metrics]] and your own events ([[AnalyticsService]]).
- Privacy law affects what personal data you keep about paid contributors ([[Privacy_GDPR_and_Data_Deletion]]).
- Do not build schemes involving off-platform payment for in-game benefits; this can violate terms ([[Content_Maturity_and_Guidelines]]).
- Plan cash flow around payout delays and holds.
- Fraud and chargebacks can lead to adjustments; protect your purchase flow with [[ProcessReceipt_Handling]].

## Related
- [[Premium_Payouts]] — a major earnings source
- [[Price_Optimization]] — pricing under fees
- [[Creator_Dashboard_Metrics]] — revenue reporting
- [[Open_Cloud]] — programmatic data access
- [[Privacy_GDPR_and_Data_Deletion]] — personal data duties
