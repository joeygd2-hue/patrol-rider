---
aliases: [Economy Design, Game Economy, Sources and Sinks]
tags:
  - roblox-dev
  - systems/economy
type: concept
last_updated: 2026-12-12
status: complete
---
# Economy Design
> A healthy game economy balances faucets (sources) against drains (sinks) so currency keeps value, progression keeps pace, and no single loop makes everything else pointless.

Up: [[MOC_Game_Systems]]

## Overview
Every currency has **sources** (quests, drops, passive income, selling) and **sinks** (shop purchases, upgrades, repair, fees, consumables, rebirth costs). If sources outrun sinks, inflation follows: prices feel meaningless and veterans hoard. If sinks outrun sources, players stall and quit. Design the loop first, then numbers, and instrument it so you can retune with real data ([[AnalyticsService]]).

## How it works
- **Progression curves.** Cost of level n is usually exponential or polynomial: `cost = base * growth^n` (growth 1.1-1.5) or `base * n^p`. Match income growth to cost growth so time per level stays in your target band (for example, a few minutes early, longer later). Plot time-to-next-upgrade in a spreadsheet before coding.
- **Multiple currencies.** Soft currency (earned freely), hard or premium currency (bought with Robux through [[Developer_Products]]), and prestige currency (earned by resetting). Keep conversion one-way where possible to avoid arbitrage.
- **Sinks that feel good.** Cosmetics, upgrades with visible effect, optional gambling-free convenience. Avoid sinks that merely punish; require paid random items to comply with disclosure rules ([[PolicyService_and_Paid_Random_Items]]).
- **Pacing and soft caps.** Diminishing returns, daily limits, and offline-income caps keep casual and heavy players within one design.
- **Trading economies** add price discovery, scams, and dupes; any trading feature multiplies the exploit surface ([[Economy_Exploit_Prevention]]) and needs inventory support ([[Inventory_Systems]]).
- **Monetization fit.** Convenience (skips, boosts) should save time, not gate the main loop; see [[Price_Optimization]] and [[Gamepasses]].

## Example
```lua
local function upgradeCost(level: number): number
	return math.floor(100 * 1.35 ^ level)
end

local function incomePerSecond(level: number): number
	return 5 * 1.28 ^ level
end

-- seconds to afford the next level at the current rate
local function timeToNext(level: number): number
	return upgradeCost(level) / incomePerSecond(level)
end
-- Tune the two growth constants until timeToNext stays in your target band.
```

## Gotchas and best practices
- Use integers or fixed-point; very large numbers need abbreviation and care above 2^53 ([[Number_Precision_and_Math]]).
- All currency changes are server-side and logged as source/sink events to find imbalance ([[AnalyticsService]], [[Creator_Dashboard_Metrics]]).
- Test with a simulation script before launch; patch balance with data tables, not code ([[Data_Versioning_and_Migration]]).
- Watch for inflation sources added by updates, such as events or new currencies, that bypass sinks.

## Related
- [[Inventory_Systems]] — what currency buys
- [[Economy_Exploit_Prevention]] — protecting the balance
- [[AnalyticsService]] — economy events
- [[Developer_Products]] — premium currency sales
- [[Price_Optimization]] — pricing tools
- [[Number_Precision_and_Math]] — large numbers
