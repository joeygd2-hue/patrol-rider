---
aliases: [Never Trust the Client, Authoritative Server]
tags:
  - roblox-dev
  - security/authority
type: architecture
last_updated: 2026-12-12
status: complete
---
# Server Authority
> The server owns all game state that matters; clients are input devices and renderers whose claims are requests, never facts.

Up: [[MOC_Networking_Security]]

## Overview
A Roblox client is under the player's control, including a hostile one who can run arbitrary code locally, read every LocalScript, and call any remote with any arguments. Security therefore depends on one rule: decide outcomes on the server. The client may suggest ("I want to buy sword 3"); the server verifies and executes. This underlies [[Server_Validation]], [[Economy_Exploit_Prevention]] and [[Anti_Cheat_Architecture]], and it is why [[Exploit_Taxonomy]] catalogues the mistakes.

## How it works
- **State ownership:** currency, inventory, health, cooldowns, positions that matter and round state live in server scripts or server-only storage ([[Storage_Containers]] such as ServerStorage, which never replicates).
- **Client as input:** send intent ("use ability 2", "aim here"), not results ("I dealt 50 damage"). The server computes the result from its own state.
- **Derive, do not accept:** compute prices, damage and rewards on the server; take only identifiers from the client and look everything up.
- **Check preconditions:** distance, line of sight, cooldown, ownership, level, stock; each action runs these server-side ([[Cooldowns_and_Abilities]]).
- **Physics caveat:** parts the client has [[Network_Ownership|network ownership]] of are simulated by that client, so their position is a claim; verify with [[Movement_Sanity_Checks]] or keep critical objects server-owned.
- **Cosmetics are free:** the client can predict effects and UI, since mistakes there do not change state ([[Client_Prediction_and_Reconciliation]]).

## Example
```lua
--!strict
-- Server: client sends only an item id; the server decides everything else.
local Prices = { sword = 100, shield = 80 }
local coins: { [Player]: number } = {}

local function buy(player: Player, itemId: unknown)
	if typeof(itemId) ~= "string" then return end
	local price = Prices[itemId]
	if not price then return end
	if (coins[player] or 0) < price then return end
	coins[player] -= price
	-- grant item here, then persist
end
```

## Gotchas and best practices
- `LocalScript` checks are UX only; duplicate them on the server.
- Hiding a remote's name or obfuscating code does not secure it.
- ReplicatedStorage and anything the client can see can be read; keep secrets in ServerStorage or [[Secrets_Store]].
- Treat character-derived values (Humanoid.WalkSpeed, position) as client-influenced unless the server sets and watches them.
- Log rejected requests; patterns reveal both bugs and attackers.
- Free models can add server backdoors; see [[Backdoors_and_Malicious_Models]].

## Related
- [[Server_Validation]] — how to check each input
- [[Exploit_Taxonomy]] — what goes wrong
- [[Economy_Exploit_Prevention]] — money paths
- [[Anti_Cheat_Architecture]] — detection layers
- [[Network_Ownership]] — where the client simulates
- [[Storage_Containers]] — what replicates
- [[Cooldowns_and_Abilities]] — server-enforced cooldowns
- [[Backdoors_and_Malicious_Models]] — server-side compromise
