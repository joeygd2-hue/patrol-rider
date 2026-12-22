---
aliases: [AnalyticsService, Custom Events, Economy Events, Funnels]
tags:
  - roblox-dev
  - monetization/analytics
type: api
last_updated: 2026-12-12
status: complete
---
# AnalyticsService
> AnalyticsService logs custom, economy, funnel and progression events from the server so you can see them in the Creator Dashboard analytics.

Up: [[MOC_Monetization_Compliance]]

## Overview
Dashboard defaults show players, retention and revenue, but not why. AnalyticsService adds your own measurements: where players quit in the tutorial, how currency flows, which levels are hard. The exact method signatures, field names, limits and the dashboard views evolve; check current docs (and the Studio autocomplete) before relying on any signature below. Events are server-side; never log from the client alone ([[Server_Authority]]).

## Key API
- **Custom events**: `AnalyticsService:LogCustomEvent(player, eventName, value?, customFields?)` for arbitrary named actions (for example, "BossDefeated").
- **Economy events**: `LogEconomyEvent(player, flowType, currencyType, endingBalance, amount, transactionType, itemSku?, customFields?)` for sources and sinks, with `Enum.AnalyticsEconomyFlowType` (Source / Sink) and transaction types ([[Economy_Design]]).
- **Funnel events**: `LogFunnelStepEvent(player, funnelName, funnelSessionId?, step, stepName?, customFields?)` to measure step-by-step completion (onboarding, store flow).
- **Progression events**: `LogProgressionStartEvent`, `LogProgressionCompleteEvent`, `LogProgressionFailEvent` for levels and quests.
- **Limits**: custom field counts, name lengths and event rates are capped; check current docs.

## Example
```lua
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local function logTutorialStep(player: Player, step: number, name: string)
	local ok, err = pcall(function()
		AnalyticsService:LogFunnelStepEvent(player, "Tutorial", nil, step, name)
	end)
	if not ok then
		warn("analytics failed:", err)
	end
end

local function logCoinsSpent(player: Player, endingBalance: number, amount: number, sku: string)
	pcall(function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Sink,
			"Coins",
			endingBalance,
			amount,
			Enum.AnalyticsEconomyTransactionType.Shop.Name,
			sku
		)
	end)
end

Players.PlayerAdded:Connect(function(p)
	logTutorialStep(p, 1, "Joined")
end)
```

## Gotchas and best practices
- Wrap calls in `pcall`; analytics must never break gameplay ([[Error_Handling_pcall_xpcall]]).
- Plan event names up front and keep them stable; renaming splits your history.
- Log sources and sinks symmetrically, or economy charts mislead ([[Economy_Design]], [[Economy_Exploit_Prevention]]).
- Do not log personal data or free-text user content; respect privacy ([[Privacy_GDPR_and_Data_Deletion]]).
- Throttle high-frequency events ([[Rate_Limiting]]) and batch or sample.
- Compare with dashboard metrics ([[Creator_Dashboard_Metrics]]) and tie product events to purchases ([[ProcessReceipt_Handling]]).
- For external pipelines use [[HttpService_and_External_APIs]] cautiously.

## Related
- [[Creator_Dashboard_Metrics]] — where results appear
- [[Economy_Design]] — what economy events measure
- [[ProcessReceipt_Handling]] — log successful purchases
- [[Privacy_GDPR_and_Data_Deletion]] — what not to collect
- [[Rate_Limiting]] — event throttling
