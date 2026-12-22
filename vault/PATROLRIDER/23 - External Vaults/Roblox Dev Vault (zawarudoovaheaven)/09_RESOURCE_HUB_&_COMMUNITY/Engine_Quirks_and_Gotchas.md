---
aliases: [Engine Quirks and Gotchas, Roblox Gotchas, Common Pitfalls]
tags:
  - roblox-dev
  - community/quirks
type: forum-archive
last_updated: 2026-12-12
status: complete
---
# Engine Quirks and Gotchas
> The surprising behaviors that nearly every Roblox developer trips over eventually, each with the fix.

Up: [[MOC_Resource_Hub]]

Synthesized community consensus, not quotes. Behavior can change; check current docs.

## Overview
These are not bugs so much as consequences of the engine's design: replication, the scheduler, physics ownership and instance lifetime. Learning them early prevents long debugging sessions.

## How it works
- **Clients see partial or late worlds.** Instances replicate over time and, with [[StreamingEnabled]], can vanish. Use `WaitForChild` with timeouts or event-driven setup; see [[DataModel_Hierarchy]].
- **Yielding inside signal handlers.** Handlers run on their own threads, but `RemoteFunction` calls and `WaitForChild` yield; do not assume order. See [[Signals_and_Events]] and [[Coroutines]].
- **Parent last.** Set properties before `Parent` to avoid replicating many partial states; see [[Instance_Lifecycle_and_Destroy]].
- **Destroy versus `Parent = nil`.** Only `Destroy` disconnects connections and locks the parent; unreferenced instances with live connections can leak ([[Memory_Leaks]]).
- **Table identity over remotes.** Tables are copied; metatables, functions and mixed keys are lost, and numeric dictionary keys can become strings. See [[RemoteEvents]].
- **Network ownership.** The client simulating a part can move it freely, so exploiters can too; see [[Network_Ownership]].
- **Touched is unreliable for logic.** Fires per part pair and for unanchored contacts only; prefer spatial queries per [[Hitbox_Systems]].
- **Characters respawn.** `ResetOnSpawn` on ScreenGuis destroys UI each life; cached Humanoid references break after respawn. See [[GUI_Fundamentals]] and Humanoid and Characters.
- **Floating point.** Large coordinates lose precision far from the origin; see Number Precision and Math.
- **Heartbeat order and deferred events.** Event timing differs between immediate and deferred signal modes; see Task Scheduler.

## Example
Robust character-dependent setup that survives respawns:
```lua
--!strict
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local function onCharacter(char: Model)
	local humanoid = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then return end
	humanoid.Died:Once(function()
		-- cleanup for this life only
	end)
end

if player.Character then task.spawn(onCharacter, player.Character) end
player.CharacterAdded:Connect(onCharacter)
```

## Gotchas and best practices
- When something "works in Studio but not live", suspect replication timing, client/server context, or DataStore API access settings.
- `Instance.new` with a parent argument is discouraged for the replication reason above.
- Test with multiple clients and artificial latency, not only a lone Play session.
- Search the forum for the symptom before assuming it is your code; community write-ups catalog many of these.
- Verify details at https://create.roblox.com/docs when exact limits matter.

## Related
- [[Historical_Engine_Changes]] — why some quirks exist
- [[Deprecated_APIs_and_Migrations]] — quirks of old APIs
- [[Server_Authority]] — the design response to client-side quirks
- [[Replication_Engine]] — the root of many surprises
