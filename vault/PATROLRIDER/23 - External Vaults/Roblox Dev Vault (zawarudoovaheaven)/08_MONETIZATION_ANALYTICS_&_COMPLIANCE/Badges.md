---
aliases: [Badges, BadgeService, AwardBadge]
tags:
  - roblox-dev
  - monetization/engagement
type: api
last_updated: 2026-12-12
status: complete
---
# Badges
> Badges are achievements you create for an experience and award to players through BadgeService; they drive goals, discovery and social proof.

Up: [[MOC_Monetization_Compliance]]

## Overview
A badge is created in the Creator Dashboard (name, description, icon), possibly with a creation fee in Robux that has changed over time, so check current docs. Awarding is server-side. Players see badges on their profiles and in your experience's page, which gives social proof and helps retention. Good badges reward behavior you want: welcome, first win, milestones, exploration, events. Use them in analytics funnels too ([[AnalyticsService]]).

## Key API
- `BadgeService:AwardBadge(userId, badgeId)`: server-only; returns success or throws on error; wrap in `pcall` ([[Error_Handling_pcall_xpcall]]).
- `BadgeService:UserHasBadgeAsync(userId, badgeId)`: check ownership; yields and may fail.
- `BadgeService:GetBadgeInfoAsync(badgeId)`: name, description, enabled state, awarded counts.
- Awarding a badge a player already has is harmless but wasteful; rate limits apply (check current docs).

## Example
```lua
local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")

local WELCOME_BADGE = 1234567

local function award(player: Player, badgeId: number)
	local okHas, has = pcall(function()
		return BadgeService:UserHasBadgeAsync(player.UserId, badgeId)
	end)
	if okHas and has then
		return
	end
	local ok, err = pcall(function()
		BadgeService:AwardBadge(player.UserId, badgeId)
	end)
	if not ok then
		warn("badge failed", badgeId, err)
	end
end

Players.PlayerAdded:Connect(function(player)
	task.defer(award, player, WELCOME_BADGE)
end)
```

## Gotchas and best practices
- Only the server awards badges; never let a remote name the badge ID ([[Server_Authority]], [[RemoteEvents]]).
- Cache "already awarded" flags in player data to avoid repeat calls ([[DataStoreService]]).
- Do not award on conditions the client can fake; validate milestones server-side ([[Economy_Exploit_Prevention]]).
- Welcome and early-session badges improve first-time experience; pair with onboarding and [[Creator_Dashboard_Metrics]] retention tracking.
- Badges for gamepass/product purchases are fine but must not be misleading ([[Content_Maturity_and_Guidelines]]).
- Avoid awarding in tight loops; space calls, and handle failure with retry via [[Task_Library]].
- A badge is a reward, not currency: do not let it replace in-game progression systems ([[Economy_Design]]).

## Related
- [[AnalyticsService]] — track badge funnel events
- [[Economy_Design]] — pacing and rewards
- [[Creator_Dashboard_Metrics]] — retention impact
- [[Players_Service]] — join hook
- [[Task_Library]] — deferred/retried awards
