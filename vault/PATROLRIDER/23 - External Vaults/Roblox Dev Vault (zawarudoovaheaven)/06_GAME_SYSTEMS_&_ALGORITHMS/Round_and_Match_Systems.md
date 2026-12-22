---
aliases: [Round System, Match Loop, Lobby and Intermission]
tags:
  - roblox-dev
  - systems/gameplay
type: architecture
last_updated: 2026-12-12
status: complete
---
# Round and Match Systems
> A round system is a server-owned loop of lobby, intermission, round, and results, replicating its phase and timer to clients and tearing everything down cleanly each cycle.

Up: [[MOC_Game_Systems]]

## Overview
Many experiences are round-based: lobby fills, countdown, players are assigned and teleported into an arena, win conditions end the round, rewards are granted, repeat. The server runs one authoritative state machine ([[Finite_State_Machines]]); clients only render the phase, timer, and results. Keeping the controller in one module avoids the classic mess of scattered `wait()` calls.

## How it works
1. **Phases.** `Waiting` (not enough players), `Intermission` (countdown), `Starting` (team assignment, spawn, load map), `Playing`, `Ending` (winner, rewards), then back.
2. **Replication.** Write phase and `endsAt` timestamp to [[Attributes]] on a replicated folder or to `ReplicatedStorage` values; clients compute the remaining time locally from the deadline instead of receiving a tick per second.
3. **Player handling.** Maintain a participants set; remove on `PlayerRemoving`, death, or elimination, and re-evaluate win conditions each time. Late joiners spectate until the next round.
4. **Win conditions.** Last team standing, score limit, objective complete, or timeout. Check on events, not polling, and guard so the round ends exactly once.
5. **Map lifecycle.** Clone a map from [[Storage_Containers|ServerStorage]], vote or random-pick, and `Destroy` it afterwards. Reset per-round state (cooldowns, [[Status_Effects]], inventories).
6. **Cleanup.** Track connections and tasks in a per-round scope, disconnecting at the end ([[Cleanup_Libraries]]).

## Example
```lua
local Players = game:GetService("Players")
local state = workspace -- carries replicated attributes

local function setPhase(name: string, duration: number)
	state:SetAttribute("Phase", name)
	state:SetAttribute("EndsAt", workspace:GetServerTimeNow() + duration)
end

local function runLoop()
	while true do
		repeat
			setPhase("Waiting", 0)
			task.wait(1)
		until #Players:GetPlayers() >= 2

		setPhase("Intermission", 15)
		task.wait(15)

		local participants = Players:GetPlayers()
		if #participants >= 2 then
			setPhase("Playing", 120)
			playRound(participants, 120) -- yields until a win condition or timeout
			setPhase("Ending", 8)
			task.wait(8)
		end
	end
end
task.spawn(runLoop)
```

## Gotchas and best practices
- Use `workspace:GetServerTimeNow()` for shared deadlines ([[Workspace]]) so clients agree regardless of local clocks.
- Teleporting between places for matches is a different flow: reserved servers ([[TeleportService_and_Matchmaking]]).
- Award rewards once, server-side, and persist via [[DataStoreService]] or [[Badges]].
- Handle zero-player and mid-round-empty cases; most dev bugs live there.
- Do not wait on yielding calls without a timeout ([[Task_Library]]).

## Related
- [[Finite_State_Machines]] — phase machine
- [[TeleportService_and_Matchmaking]] — match servers
- [[Cleanup_Libraries]] — per-round teardown
- [[Attributes]] — phase replication
- [[Status_Effects]] — state reset each round
- [[Badges]] — round achievements
