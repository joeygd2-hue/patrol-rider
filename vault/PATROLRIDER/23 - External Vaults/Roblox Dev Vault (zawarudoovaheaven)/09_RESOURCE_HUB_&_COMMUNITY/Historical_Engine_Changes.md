---
aliases: [Historical Engine Changes, Roblox History, Engine Timeline]
tags:
  - roblox-dev
  - community/history
type: forum-archive
last_updated: 2026-12-12
status: complete
---
# Historical Engine Changes
> The handful of engine and language shifts that explain why Roblox code and advice look the way they do today.

Up: [[MOC_Resource_Hub]]

Synthesized community history, not quotes. Dates are approximate; verify in release notes and docs.

## Overview
Much confusing legacy advice makes sense once you know what changed. These shifts are the ones that most affect how you write code now.

## How it works
- **FilteringEnabled became mandatory (around 2018).** Before it, client changes could replicate to the server freely, which made exploits trivial. Afterwards, client changes stay local and the server must be told through remotes. This created today's [[Server_Authority]] model and the [[RemoteEvents|remote]]-based architecture. See [[Replication_Engine]].
- **Luau replaced stock Lua 5.1 as the scripting language (introduced around 2019, open-sourced later).** It added typing, a faster VM and sandboxing; see [[Luau_Language_Overview]] and [[Luau_Bytecode_and_VM]]. Features since then (generalized iteration, string interpolation, buffers, type functions) are tracked in [[Notable_Luau_RFCs]].
- **The task library and scheduler changes.** `wait`, `spawn` and `delay` were superseded by [[Task_Library]] with more predictable resumption; see [[Task_Scheduler]].
- **Deferred signal behavior.** Workspace `SignalBehavior` gained a Deferred mode so event handlers run at a defined resumption point rather than immediately; new work should assume deferred semantics. See [[Signals_and_Events]].
- **Constraints replaced BodyMovers** as the supported physics movers; see [[Constraints_and_Mechanisms]].
- **Parallel Luau** (Actors) arrived for multithreaded scripting; see [[Parallel_Luau]].
- **New type solver** development improved inference and error messages; modes are covered in Type Checking Modes. Check current docs for its rollout state.
- **Audio API** introduced composable audio instances (AudioPlayer, wires) beside classic Sound; see Sound and Audio API.
- **TextChatService** replaced the legacy chat system.
- **Data tools**: DataStore best practices evolved toward session locking; see ProfileStore and Digest DataStore Best Practices.
- **Open Cloud** exposed REST APIs for automation; see Open Cloud.

## Example
A concrete before and after, showing why FilteringEnabled shaped everything:
```lua
--!strict
-- Client: asks, never decides.
local remote = game.ReplicatedStorage:WaitForChild("BuyItem") :: RemoteEvent
remote:FireServer("Sword")

-- Server: validates and applies.
remote.OnServerEvent:Connect(function(player: Player, itemId: unknown)
	if typeof(itemId) ~= "string" then return end
	-- check price, ownership, then grant
end)
```

## Gotchas and best practices
- When you see a 2015-era tutorial with client-side currency edits, discard it.
- Defaults changed over time; old places keep legacy settings, so check Workspace properties on inherited projects.
- Do not rely on memory of "how it used to work"; confirm current behavior.
- Learn the history to read old modules correctly; see Deprecated APIs and Migrations.

## Related
- [[Engine_Quirks_and_Gotchas]] — current behaviors that stem from this history
- [[Release_Notes_and_Beta_Tracking]] — how to follow future changes
- [[Server_Validation]] — the practice FilteringEnabled forced
