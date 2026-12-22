---
aliases: [Cooldowns, Ability System, Input Buffering]
tags:
  - roblox-dev
  - systems/combat
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Cooldowns and Abilities
> Cooldowns must be enforced by timestamps on the server, with abilities defined as data and the client mirroring state purely for display and input buffering.

Up: [[MOC_Game_Systems]]

## Overview
A client-side cooldown is a UI hint, not a rule: an exploiter simply fires the remote again. The authoritative cooldown lives on the server as "the time this ability may next be used" per player. Comparing `os.clock()` (monotonic, server-local) against that stored deadline needs no timers, no cleanup, and survives lag spikes.

## How it works
- **Ability table.** One ModuleScript maps `abilityId` to `{ cooldown, cost, castTime, requires, ... }`. Systems read the table; none hardcode numbers ([[Combat_Framework_Design]]).
- **State.** `cooldowns[player][abilityId] = readyAt`. Check `os.clock() >= readyAt`, then set `readyAt = now + cooldown`. Clear the table on `PlayerRemoving`.
- **Client mirror.** The server tells the client `{ id, readyAtServerTime }` or just the duration; the client animates the radial UI with a tween ([[TweenService]]). Use the duration plus a local clock, not raw server timestamps, to avoid clock skew.
- **Input buffering.** If the player presses an ability within about 150-250 ms before it becomes available, queue it and fire when ready. Buffer on the client for feel, and let the server accept a request slightly early (a small tolerance) so latency does not eat inputs.
- **Shared and global cooldowns.** Add a global recovery timer plus per-ability timers; resources (mana, stamina) are checked in the same atomic function.

## Example
```lua
local Abilities = {
	Fireball = { cooldown = 4, mana = 20 },
	Dash = { cooldown = 1.5, mana = 0 },
}
local readyAt: { [Player]: { [string]: number } } = {}
local TOLERANCE = 0.1 -- seconds of latency slack

local function tryCast(player: Player, id: string): boolean
	local def = Abilities[id]
	if not def then return false end
	local t = readyAt[player]
	if not t then t = {}; readyAt[player] = t end
	local now = os.clock()
	if now + TOLERANCE < (t[id] or 0) then return false end
	t[id] = now + def.cooldown
	return true
end

game:GetService("Players").PlayerRemoving:Connect(function(p) readyAt[p] = nil end)
```

## Gotchas and best practices
- Never use `task.wait` loops to count down cooldowns; deadlines scale to thousands of players with no per-cooldown threads.
- Validate that `id` is a string you know before indexing ([[Server_Validation]]), and throttle spam ([[Rate_Limiting]]).
- Haste or cooldown-reduction effects change the cooldown at start time or scale the remaining time; model that through [[Status_Effects]].
- Persist only long-lived cooldowns (daily rewards) via [[DataStoreService]] using `os.time()`.
- Input on touch, gamepad, and keyboard should route through one action layer ([[Input_Handling]]).

## Related
- [[Combat_Framework_Design]] — consumer pipeline
- [[Status_Effects]] — cooldown-altering effects
- [[Input_Handling]] — buffering on the client
- [[Rate_Limiting]] — request throttling
- [[TweenService]] — cooldown UI
- [[Server_Validation]] — argument checks
